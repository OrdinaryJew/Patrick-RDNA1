//! Patrick's first Navi topology pass. Nothing here writes a draw argument,
//! bypasses a dispatch or persists vertex IDs. Only the list completion path
//! may read the private staging buffer. Reset without completion discards it.
use crate::host::{HostList, host};
use crate::mesh_emu::{
    ARENA_CURSOR_OFFSET, ARENA_DISPATCH_BYTES, ARENA_DISPATCH_STRIDE, ARENA_HDR_STRIDE,
    ARENA_MAX_DRAWS, Buffers, PendingMeshDraw, transition,
};
use std::collections::HashMap;
use std::fs::File;
use std::io::{self, BufWriter, Write};
use std::path::PathBuf;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::mpsc::{Receiver, SyncSender, sync_channel};
use windows::Win32::Graphics::Direct3D12::*;

pub(crate) fn enabled() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("PATRICK_GEOMETRY_CSV").is_some())
}

// Versioned little-endian FNV-1a identifier for structural grouping only.
pub(crate) struct Schema(pub u64);

impl Schema {
    pub fn bytes(&mut self, bytes: &[u8]) {
        for b in bytes {
            self.0 = (self.0 ^ u64::from(*b)).wrapping_mul(0x100000001b3);
        }
    }
    pub fn words(&mut self, words: &[u32]) {
        for word in words {
            self.bytes(&word.to_le_bytes());
        }
    }
}

pub(crate) fn program<'a, I: Iterator<Item = &'a str>>(stages: impl FnOnce() -> I) -> u64 {
    if !enabled() {
        return 0;
    }
    let mut key = Schema(0xcbf29ce484222325);
    for shader in stages() {
        key.words(&[shader.len() as u32]);
        key.bytes(shader.as_bytes());
    }
    key.0
}

// Four spaced arena batches on a sampled frame, 32 draws each. Only fully
// contained index ranges are eligible. Never treat a prefix as a whole draw.
const INDEX_BYTES: u64 = 128 * 1024;
const INDEX_OFFSET: u64 = ARENA_CURSOR_OFFSET + ARENA_DISPATCH_BYTES;
const BYTES: u64 = INDEX_OFFSET + INDEX_BYTES;
const MAX_DRAWS: usize = 32;
static BUDGET: AtomicU64 = AtomicU64::new(0);
static LIVE: AtomicU64 = AtomicU64::new(0);
static LOST: AtomicU64 = AtomicU64::new(0);
static WORKER: OnceLock<Option<SyncSender<Vec<Observation>>>> = OnceLock::new();

fn select(frame: u64, budget: &AtomicU64) -> bool {
    let Ok(old) = budget.fetch_update(Relaxed, Relaxed, |n| {
        let last = n >> 32;
        if last > frame || (last == frame && n as u32 >= 256) {
            return None;
        }
        Some(if last == frame { n + 1 } else { (frame << 32) | 1 })
    }) else { return false };
    let at = if old >> 32 == frame { old as u32 } else { 0 };
    at == 0 || (at / 64 != 0 && at % 64 == (frame as u32 % 64))
}

struct Draw {
    family: u64,
    slot: usize,
    direct: u32,
    cap: u32,
    primitives: u32,
    base: u32,
    compacted: bool,
}

pub(crate) struct Pending {
    buffer: ID3D12Resource,
    frame: u64,
    ms: u128,
    draws: Vec<Draw>,
}

impl Drop for Pending {
    fn drop(&mut self) {
        LIVE.fetch_sub(1, Relaxed);
    }
}

pub(crate) fn capture(
    list: &HostList, bufs: &Buffers, bank: usize, items: &[PendingMeshDraw],
    frame: u64, ms: u128, family: impl Fn(&PendingMeshDraw) -> u64,
) {
    if !select(frame, &BUDGET) || bufs.fast_arena_bytes < INDEX_BYTES {
        return;
    }
    let (Some(hdr), Some(arena), Some(disp), Some(h)) =
        (&bufs.fast_hdr, &bufs.fast_arena, &bufs.arena_dispatch, host()) else { return };
    let draws: Vec<_> = items.iter().filter_map(|i| {
        let slot = usize::from(i.arena_draw?);
        if slot >= ARENA_MAX_DRAWS || i.multi.is_some() || i.depth_only_commutative || !i.fast?.indices_only {
            return None;
        }
        Some(Draw {
            family: family(i), slot, direct: i.direct_groups, cap: i.cap,
            primitives: i.max_primitives, base: i.direct_base, compacted: i.fast?.compacted,
        })
    }).take(MAX_DRAWS).collect();
    if draws.is_empty() || WORKER.get_or_init(start).is_none() { return; }
    if LIVE.fetch_add(1, Relaxed) >= 16 {
        LIVE.fetch_sub(1, Relaxed);
        LOST.fetch_add(1, Relaxed);
        return;
    }
    let Some(buffer) = h.readback_buffer_now(BYTES) else {
        LIVE.fetch_sub(1, Relaxed);
        LOST.fetch_add(1, Relaxed);
        return;
    };
    let indirect = draws.iter().any(|d| d.direct == 0);
    let pending = Pending { buffer, draws, frame, ms };
    let copy = |src: &ID3D12Resource, state, offset, size| {
        transition(&list.list, src, state, D3D12_RESOURCE_STATE_COPY_SOURCE);
        // SAFETY: all ranges are fixed within the two arena banks and private
        // COPY_DEST. Phase 3 has finished. Restore the exact tracked state.
        unsafe { list.list.CopyBufferRegion(&pending.buffer, offset, src, 0, size); }
        transition(&list.list, src, D3D12_RESOURCE_STATE_COPY_SOURCE, state);
    };
    copy(&hdr[bank], D3D12_RESOURCE_STATE_INDIRECT_ARGUMENT, 0, ARENA_CURSOR_OFFSET);
    if indirect {
        copy(&disp[bank], D3D12_RESOURCE_STATE_INDIRECT_ARGUMENT, ARENA_CURSOR_OFFSET, ARENA_DISPATCH_BYTES);
    }
    copy(&arena[bank], D3D12_RESOURCE_STATE_INDEX_BUFFER, INDEX_OFFSET, INDEX_BYTES);
    list.patrick_sample(pending);
}

struct Observation {
    frame: u64,
    ms: u128,
    draw: Draw,
    groups: u32,
    count: u32,
    status: &'static str,
    indices: Vec<u32>,
}

fn check(draw: &Draw, args: [u32; 5], dispatch: [u32; 3]) -> &'static str {
    let [count, instances, start, vertex, first] = args;
    let [groups, y, z] = dispatch;
    if instances != 1 || vertex != 0 || first != 0 || y != 1 || z != 1 ||
        groups > draw.cap || count % 3 != 0 || draw.primitives == 0 {
        return "Invalid";
    }
    let Some(max) = groups.checked_mul(draw.primitives).and_then(|v| v.checked_mul(3)) else {
        return "Invalid";
    };
    if count > max || (!draw.compacted && count != max) { return "Invalid"; }
    if count == 0 { return "Empty"; }
    if u64::from(start) + u64::from(count) > INDEX_BYTES / 4 { return "Outside"; }
    "Complete"
}

impl Pending {
    pub(crate) fn completed(&mut self) {
        if self.draws.is_empty() { return; }
        let mut data = std::ptr::null_mut();
        let mut rows = Vec::with_capacity(self.draws.len());
        // SAFETY: HostList::read_backs runs after the fence for this list.
        // Map just this list's private resource. Copy valid ranges before
        // unmapping and never send mapped pointers to the background worker.
        unsafe {
            if self.buffer.Map(0, None, Some(&mut data)).is_err() || data.is_null() {
                LOST.fetch_add(1, Relaxed);
                self.draws.clear();
                return;
            }
            let words = data.cast::<u32>();
            for draw in self.draws.drain(..) {
                let args = words.add(draw.slot * (ARENA_HDR_STRIDE as usize / 4)).cast::<[u32; 5]>().read_unaligned();
                let dispatch = if draw.direct != 0 { [draw.direct, 1, 1] } else {
                    words.add(ARENA_CURSOR_OFFSET as usize / 4 + draw.slot * (ARENA_DISPATCH_STRIDE as usize / 4))
                        .cast::<[u32; 3]>().read_unaligned()
                };
                let status = check(&draw, args, dispatch);
                let indices = if status == "Complete" {
                    let begin = words.add(INDEX_OFFSET as usize / 4 + args[2] as usize);
                    std::slice::from_raw_parts(begin, args[0] as usize).to_vec()
                } else { Vec::new() };
                rows.push(Observation {
                    frame: self.frame, ms: self.ms, draw, groups: dispatch[0], count: args[0], status, indices,
                });
            }
            self.buffer.Unmap(0, Some(&D3D12_RANGE { Begin: 0, End: 0 }));
        }
        if let Some(Some(tx)) = WORKER.get() && tx.try_send(rows).is_err() {
            LOST.fetch_add(1, Relaxed);
        }
    }
}

// A lossless private index plan. Keep holes, primitive ordering, duplicates,
// winding and all original vertex IDs. Never substitute local IDs into Navi.
struct Plan {
    ids: Vec<u32>,
    indices: Vec<u16>,
}

impl Plan {
    fn generate(input: &[u32]) -> Option<Self> {
        if input.is_empty() || input.len() % 3 != 0 || input.len() > INDEX_BYTES as usize / 4 {
            return None;
        }
        let mut slots = HashMap::new();
        let mut ids = Vec::new();
        let mut indices = Vec::with_capacity(input.len());
        for &id in input {
            let slot = slots.entry(id).or_insert_with(|| {
                ids.push(id);
                (ids.len() - 1) as u16
            });
            indices.push(*slot);
        }
        Some(Self { ids, indices })
    }
    fn matches(&self, input: &[u32]) -> bool {
        self.indices.len() == input.len() && self.indices.iter().zip(input)
            .all(|(&i, v)| self.ids.get(usize::from(i)) == Some(v))
    }
}

fn start() -> Option<SyncSender<Vec<Observation>>> {
    let path = PathBuf::from(std::env::var_os("PATRICK_GEOMETRY_CSV")?);
    if !path.is_absolute() { return None; }
    let (tx, rx) = sync_channel(8);
    std::thread::Builder::new().name("Patrick static generation".into()).spawn(move || {
        if let Err(e) = File::create_new(path.with_file_name("topology.csv")).and_then(|f| record(f, rx)) {
            eprintln!("Patrick static generation unavailable: {e}");
        }
    }).ok()?;
    Some(tx)
}

fn record(file: File, rx: Receiver<Vec<Observation>>) -> io::Result<()> {
    let mut out = BufWriter::new(file);
    writeln!(out, "UtcMs,Frame,Family,Groups,Indices,Compacted,Status,Topology,UniqueIds,PackedBytes,VerifiedReturn,LostBatches")?;
    // Bounded hot set. A digest alone never licenses a return, even privately.
    let mut plans: HashMap<blake3::Hash, (u64, Plan)> = HashMap::new();
    for rows in rx {
        for row in rows {
            let mut key = String::new();
            let (mut unique, mut packed, mut hit) = (0, 0, false);
            let mut status = row.status;
            if status == "Complete" {
                let mut h = blake3::Hasher::new();
                h.update(b"Patrick/Navi/Topology/v1");
                h.update(&row.draw.family.to_le_bytes());
                h.update(&row.draw.base.to_le_bytes());
                h.update(&row.groups.to_le_bytes());
                for id in &row.indices { h.update(&id.to_le_bytes()); }
                let hash = h.finalize();
                if let Some((frame, plan)) = plans.get(&hash) {
                    if plan.matches(&row.indices) {
                        hit = *frame < row.frame;
                    } else { status = "Mismatch"; }
                } else if let Some(plan) = Plan::generate(&row.indices).filter(|p| p.matches(&row.indices)) {
                    if plans.len() == 128 { plans.clear(); }
                    plans.insert(hash, (row.frame, plan));
                } else { status = "Mismatch"; }
                if status == "Complete" && let Some((_, plan)) = plans.get(&hash) {
                    key = hash.to_hex().to_string();
                    unique = plan.ids.len();
                    packed = unique * 4 + plan.indices.len() * 2;
                }
            }
            writeln!(out, "{},{},{:016x},{},{},{},{},{},{},{},{},{}",
                row.ms, row.frame, row.draw.family, row.groups, row.count, u8::from(row.draw.compacted),
                status, key, unique, packed, u8::from(hit), LOST.load(Relaxed))?;
        }
        out.flush()?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generated_plan_requires_exact_reconstruction() {
        let source = [0xffffffff, 4, 3, 3, 4, 3];
        let plan = Plan::generate(&source).unwrap();
        assert_eq!(plan.ids, [0xffffffff, 4, 3]);
        assert_eq!(plan.indices, [0, 1, 2, 2, 1, 2]);
        assert!(plan.matches(&source));
        assert!(!plan.matches(&[0xffffffff, 3, 4, 3, 4, 3]));
        assert!(!plan.matches(&source[..3]));
        assert!(Plan::generate(&[]).is_none());
        assert!(Plan::generate(&source[..5]).is_none());
    }

    #[test]
    fn readback_rejects_partial_ranges_and_invalid_counts() {
        let d = Draw { family: 2, slot: 0, direct: 0, cap: 5, primitives: 3, base: 0, compacted: true };
        assert_eq!(check(&d, [3,1,0,0,0], [1,1,1]), "Complete");
        assert_eq!(check(&d, [0,1,0,0,0], [5,1,1]), "Empty");
        assert_eq!(check(&d, [3,1,u32::MAX,0,0], [5,1,1]), "Outside");
        assert_eq!(check(&d, [3,2,0,0,0], [5,1,1]), "Invalid");
        assert_eq!(check(&d, [12,1,0,0,0], [1,1,1]), "Invalid");
        assert_eq!(check(&d, [3,1,0,0,0], [6,1,1]), "Invalid");
        assert_eq!(check(&d, [3,1,0,0,0], [1,0,1]), "Invalid");
    }

    #[test]
    fn private_returns_require_the_same_program_base_groups_and_index_order() {
        let path = std::env::temp_dir().join(format!("patrick-static-{}.csv", std::process::id()));
        let make = |frame, family, base, groups, indices: Vec<u32>| Observation {
            frame, ms: 5, groups, count: indices.len() as u32, indices, status: "Complete",
            draw: Draw { family, slot: 0, direct: 0, cap: 4, primitives: 3, base, compacted: true },
        };
        let (tx, rx) = sync_channel(1);
        let ids = vec![981237456, 2, 3, 2, 3, 5];
        tx.send(vec![
            make(1, 3, 4, 2, ids.clone()),
            make(1, 3, 4, 2, ids.clone()),
            make(32, 3, 4, 2, ids.clone()),
            make(32, 3, 5, 2, ids.clone()),
            make(32, 3, 4, 3, ids.clone()),
            make(32, 4, 4, 2, ids),
            make(32, 3, 4, 2, vec![2, 981237456, 3, 2, 3, 5]),
        ]).unwrap();
        drop(tx);
        record(File::create_new(&path).unwrap(), rx).unwrap();
        let report = std::fs::read_to_string(&path).unwrap();
        std::fs::remove_file(path).unwrap();
        assert!(!report.contains("981237456"));
        let hits: Vec<_> = report.lines().skip(1).map(|line| {
            let cols: Vec<_> = line.split(',').collect();
            assert_eq!(cols.len(), 12);
            assert_eq!(cols[7].len(), 64);
            assert_eq!(&cols[8..10], &["4", "28"]);
            cols[10]
        }).collect();
        assert_eq!(hits, ["0", "0", "1", "0", "0", "0", "0"]);
    }

    #[test]
    fn a_late_batch_cannot_reopen_the_frame_budget() {
        let b = AtomicU64::new(0);
        assert_eq!((0..300).filter(|_| select(32, &b)).count(), 4);
        assert!(!select(1, &b));
        assert!(select(63, &b));
    }
}
