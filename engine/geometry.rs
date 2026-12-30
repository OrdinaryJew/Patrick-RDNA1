//! Diagnostic only. A matching binding fingerprint is a lead for a later
//! source/content check. GPU-written argument and descriptor data can change
//! even when the addresses, constants and pipeline objects match exactly.
//! Only versioned structural family IDs leave this module, never binding values.
use std::collections::BTreeMap;
use std::fs::File;
use std::io::{self, BufWriter, Write};
use std::path::PathBuf;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::mpsc::{SyncSender, sync_channel};
use std::time::{SystemTime, UNIX_EPOCH};

const STRIDE: u64 = 31;
const MAX_SAMPLES: usize = 2048;
const MAX_LAYOUTS: usize = 128;
const SLOTS: usize = 65536;
const FAMILY_HEADER: &str = "UtcMs,Frame,Family,Path,Dispatch,Phase3Class,DepthCommutative,GroupBytes,MaxPrimitives,Draws,DirectGroups,IndirectCapSum,ComputeAcross,FullAcross,DroppedDrawsTotal";
const HEADER: &str = "UtcMs,Frame,Path,Dispatch,Phase3Class,DepthCommutative,GroupBytes,MaxPrimitives,Draws,DirectGroups,IndirectCapSum,ComputeAcross,FullAcross,FullSameFrame,ComputeEvictions,FullEvictions,DroppedDrawsTotal";

#[derive(Clone, Copy, Debug, Eq, Hash, Ord, PartialEq, PartialOrd)]
pub(crate) struct Layout {
    pub path: &'static str,
    pub dispatch: &'static str,
    pub class: u8,
    pub depth: bool,
    pub bytes: u32,
    pub primitives: u32,
}

const OTHER: Layout = Layout {
    path: "overflow", dispatch: "mixed", class: 0, depth: false, bytes: 0, primitives: 0,
};

pub(crate) struct Probe {
    pub layout: Layout,
    pub family: u64,
    pub groups: u32,
    pub cap: u32,
    pub compute: u64,
    pub full: u64,
}

#[derive(Default)]
struct Counts {
    draws: u64,
    groups: u64,
    caps: u64,
    compute_across: u64,
    full_across: u64,
    full_same: u64,
    compute_evicted: u64,
    full_evicted: u64,
}

#[derive(Debug, PartialEq)]
enum Hit { New, Same, Across, Eviction }

// Direct-mapped, per-process history. Collisions evict, never count as a hit
// merely because two unrelated draws used the same slot.
struct History(Vec<Option<(u64, u64)>>);

impl History {
    fn new() -> Self {
        Self(vec![None; SLOTS])
    }

    fn visit(&mut self, key: u64, frame: u64) -> Hit {
        let slot = &mut self.0[(key as usize) % SLOTS];
        match slot.replace((key, frame)) {
            None => Hit::New,
            Some((old, _)) if old != key => Hit::Eviction,
            Some((_, last)) if last == frame => Hit::Same,
            Some(_) => Hit::Across,
        }
    }
}

struct Survey {
    compute: History,
    full: History,
    rows: BTreeMap<Layout, Counts>,
    families: BTreeMap<u64, (Layout, Counts)>,
}

impl Survey {
    fn new() -> Self {
        Self { compute: History::new(), full: History::new(), rows: BTreeMap::new(), families: BTreeMap::new() }
    }

    fn add(&mut self, frame: u64, probe: Probe) {
        let mut key = probe.layout;
        if self.rows.len() >= MAX_LAYOUTS && !self.rows.contains_key(&key) {
            key = OTHER;
        }
        let compute = self.compute.visit(probe.compute, frame);
        let full = self.full.visit(probe.full, frame);
        let c = self.rows.entry(key).or_default();
        // Bound cardinality even in malformed workloads. A missing family is
        // detectable by comparing per-frame draw totals to geometry.csv.
        if self.families.len() < 4096 || self.families.contains_key(&probe.family) {
            let (_, f) = self.families.entry(probe.family).or_insert_with(|| (probe.layout, Counts::default()));
            f.draws += 1;
            f.groups += u64::from(probe.groups);
            if probe.groups == 0 { f.caps += u64::from(probe.cap); }
            f.compute_across += u64::from(compute == Hit::Across);
            f.full_across += u64::from(full == Hit::Across);
        }
        c.draws += 1;
        if probe.groups == 0 {
            c.caps += u64::from(probe.cap);
        } else {
            c.groups += u64::from(probe.groups);
        }
        match compute {
            Hit::Across => c.compute_across += 1,
            Hit::Eviction => c.compute_evicted += 1,
            _ => {}
        }
        match full {
            Hit::Same => c.full_same += 1,
            Hit::Across => c.full_across += 1,
            Hit::Eviction => c.full_evicted += 1,
            _ => {}
        }
    }

    fn emit_families(&mut self, out: &mut impl Write, ms: u128, frame: u64, dropped: u64) -> io::Result<()> {
        let mut ranked: Vec<_> = self.families.iter().collect();
        ranked.sort_by_key(|(id, (_, c))| (std::cmp::Reverse(c.draws), **id));
        for (id, (k, c)) in ranked.into_iter().take(96) {
            writeln!(out, "{ms},{frame},{id:016x},{},{},{},{},{},{},{},{},{},{},{},{dropped}",
                k.path, k.dispatch, k.class, u8::from(k.depth), k.bytes, k.primitives,
                c.draws, c.groups, c.caps, c.compute_across, c.full_across)?;
        }
        self.families.clear();
        out.flush()
    }

    fn emit(&mut self, out: &mut impl Write, ms: u128, frame: u64, dropped: u64) -> io::Result<()> {
        for (k, c) in &self.rows {
            writeln!(out, "{ms},{frame},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{dropped}",
                k.path, k.dispatch, k.class, u8::from(k.depth), k.bytes, k.primitives,
                c.draws, c.groups, c.caps, c.compute_across, c.full_across, c.full_same,
                c.compute_evicted, c.full_evicted)?;
        }
        self.rows.clear();
        out.flush()
    }
}

struct Batch {
    frame: u64,
    ms: u128,
    probes: Vec<Probe>,
}

static DROPPED: AtomicU64 = AtomicU64::new(0);
static SENDER: OnceLock<Option<SyncSender<Batch>>> = OnceLock::new();

fn record(file: File, families: File, receiver: std::sync::mpsc::Receiver<Batch>) -> io::Result<()> {
    let mut out = BufWriter::new(file);
    let mut families = BufWriter::new(families);
    writeln!(families, "{FAMILY_HEADER}")?;
    writeln!(out, "{HEADER}")?;
    out.flush()?;
    let mut survey = Survey::new();
    let mut current: Option<(u64, u128)> = None;
    let mut written = 0;
    for batch in receiver {
        if let Some((frame, ms)) = current {
            if batch.frame < frame {
                DROPPED.fetch_add(batch.probes.len() as u64, Relaxed);
                continue;
            }
            if batch.frame > frame {
                let dropped = DROPPED.load(Relaxed);
                survey.emit_families(&mut families, ms, frame, dropped)?;
                survey.emit(&mut out, ms, frame, dropped)?;
                written += 1;
                if written == MAX_SAMPLES {
                    break;
                }
                current = None;
            }
        }
        current.get_or_insert((batch.frame, batch.ms));
        for probe in batch.probes {
            survey.add(batch.frame, probe);
        }
    }
    // Only publish samples closed by a subsequent frame.
    Ok(())
}

fn start() -> Option<SyncSender<Batch>> {
    let path = PathBuf::from(std::env::var_os("PATRICK_GEOMETRY_CSV")?);
    if !path.is_absolute() {
        return None;
    }
    let (tx, rx) = sync_channel(256);
    std::thread::Builder::new().name("Patrick geometry".into()).spawn(move || {
        if let Err(err) = File::create_new(&path).and_then(|file| record(file, File::create_new(path.with_file_name("families.csv"))?, rx)) {
            eprintln!("Patrick geometry diagnostic disabled: {err}");
        }
    }).ok()?;
    Some(tx)
}

#[inline]
pub(crate) fn batch(frame: impl FnOnce() -> u64, probes: impl Iterator<Item = Probe>) -> Option<(u64, u128)> {
    let tx = SENDER.get_or_init(start).as_ref()?;
    let frame = frame();
    if frame % STRIDE != 1 || frame / STRIDE > MAX_SAMPLES as u64 {
        return None;
    }
    let ms = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_millis();
    let data = Batch { frame, ms, probes: probes.collect() };
    let count = data.probes.len();
    if tx.try_send(data).is_err() {
        DROPPED.fetch_add(count as u64, Relaxed);
        return None;
    }
    Some((frame, ms))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn draw(compute: u64, full: u64) -> Probe {
        let layout = Layout { path: "fast", dispatch: "single", ..OTHER };
        Probe { layout, family: 17, groups: 0, cap: 500, compute, full }
    }

    #[test]
    fn changed_raster_and_same_frame_are_not_full_returns() {
        let mut s = Survey::new();
        s.add(1, draw(2, 3));
        s.add(1, draw(2, 3));
        s.add(32, draw(2, 4));
        s.add(63, draw(2, 4));
        let c = s.rows.values().next().unwrap();
        assert_eq!((c.compute_across, c.full_across, c.full_same), (2, 1, 1));
        assert_eq!((c.draws, c.groups, c.caps), (4, 0, 2000));
    }

    #[test]
    fn family_cap_prioritizes_frequent_draws_and_keeps_addresses_private() {
        let mut s = Survey::new();
        for id in 0..100 {
            let mut p = draw(999123, 999456);
            p.family = id;
            s.add(1, p);
        }
        let mut p = draw(999123, 999456);
        p.family = 99;
        s.add(1, p);
        let mut rows = Vec::new();
        s.emit_families(&mut rows, 7, 1, 0).unwrap();
        let text = String::from_utf8(rows).unwrap();
        assert_eq!(text.lines().count(), 96);
        assert!(text.starts_with("7,1,0000000000000063,fast,single,0,0,0,0,2,0,1000,0,0,0"));
        assert!(text.lines().all(|r| r.split(',').count() == FAMILY_HEADER.split(',').count()));
        assert!(!text.contains("999123") && !text.contains("999456"));
        assert!(s.families.is_empty());
    }

    #[test]
    fn slot_reuse_is_an_eviction() {
        let mut h = History::new();
        assert_eq!(h.visit(0, 1), Hit::New);
        assert_eq!(h.visit(SLOTS as u64, 32), Hit::Eviction);
        assert_eq!(h.visit(0, 63), Hit::Eviction);
    }

    #[test]
    fn bounded_layouts_conserve_draws_and_hide_signatures() {
        let mut s = Survey::new();
        for i in 0..200 {
            let mut p = draw(999123, 999456);
            p.layout.bytes = i;
            p.groups = 2;
            s.add(1, p);
        }
        assert_eq!(s.rows.len(), MAX_LAYOUTS + 1);
        assert_eq!(s.rows[&OTHER].draws, 72);
        assert_eq!(s.rows.values().map(|r| r.groups).sum::<u64>(), 400);
        assert_eq!(s.rows.values().map(|r| r.caps).sum::<u64>(), 0);
        let mut rows = Vec::new();
        s.emit(&mut rows, 42, 1, 5).unwrap();
        let text = String::from_utf8(rows).unwrap();
        assert!(text.lines().all(|line| line.split(',').count() == HEADER.split(',').count()));
        assert!(!text.contains("999123") && !text.contains("999456"));
        assert!(s.rows.is_empty());
        s.add(32, draw(999123, 999456));
        assert_eq!(s.rows.values().next().unwrap().full_across, 1);
    }
}
