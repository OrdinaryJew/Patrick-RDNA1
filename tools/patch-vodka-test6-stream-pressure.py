#!/usr/bin/env python3
"""Apply Patrick Test 6's opt-in early streaming-pressure policy to a prepared Vodka candidate.

This deliberately patches only the generated source tree. It refuses unknown source layouts
instead of guessing, and it never edits the currently installed runtime binary.
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

OLD_PRESSURE_FLOOR = """    fn pressure_floor(&self) -> u32 {
        if self.over_budget() {
            MOST_PRESSURE
        } else if self.budget != 0 && self.used > self.target() {
            CARD_OVER_MOST
        } else {
            0
        }
    }"""

NEW_PRESSURE_FLOOR = """    fn pressure_floor(&self) -> u32 {
        card_pressure_floor(self, stream_margin_pct())
    }"""

OLD_BAND_DROP = """pub fn band_drop(band: u32) -> u32 {
    BAND_CALLS.fetch_add(1, Relaxed);
    texture_drop().max(adaptive_drop(PRESSURE_LEVEL.load(Relaxed) as u32, band))
}"""

NEW_BAND_DROP = """pub fn band_drop(band: u32) -> u32 {
    BAND_CALLS.fetch_add(1, Relaxed);
    let level = PRESSURE_LEVEL.load(Relaxed) as u32;
    let early = level == 3 && stream_margin_pct() != 0;
    streamed_drop(texture_drop(), level, band, early)
}"""

HELPERS = r'''
/// Parse the opt-in early streaming-pressure margin. Zero preserves the pinned policy.
fn parse_stream_margin(value: Option<&str>) -> u32 {
    value.and_then(|s| s.trim().parse::<u32>().ok()).filter(|&n| n < 100).unwrap_or(0)
}

fn stream_margin_pct() -> u32 {
    static MARGIN: std::sync::OnceLock<u32> = std::sync::OnceLock::new();
    *MARGIN.get_or_init(|| {
        let margin = parse_stream_margin(std::env::var("LARP_STREAM_PRESSURE_MARGIN_PCT").ok().as_deref());
        tracing::info!(margin_pct = margin, "Patrick Test 6 streaming-pressure margin");
        margin
    })
}

/// Earlier pressure is a mip-selection signal, not a lower allocation cap.
/// Level 3 begins at the earlier of the normal target and budget-minus-margin;
/// level 4 still begins only when actual use reaches the effective budget.
fn card_pressure_floor(f: &Figures, margin_pct: u32) -> u32 {
    if f.over_budget() {
        MOST_PRESSURE
    } else if margin_pct != 0 && f.budget != 0 && f.used != 0 {
        let margin = (u128::from(f.budget) * u128::from(margin_pct) / 100) as u64;
        if f.used >= f.target().min(f.budget.saturating_sub(margin)) {
            3
        } else if f.used > f.target() {
            CARD_OVER_MOST
        } else {
            0
        }
    } else if f.budget != 0 && f.used > f.target() {
        CARD_OVER_MOST
    } else {
        0
    }
}

/// At one player texture-detail level down, level 3's normal middle-band drop
/// would be saturated by the player's request. Under the opt-in early policy,
/// drop that middle band one additional level while keeping the nearest band
/// at the player's selected detail.
fn streamed_drop(requested: u32, level: u32, band: u32, early: bool) -> u32 {
    if early && level == 3 && requested == 1 && band == 2 {
        MOST_TEXTURE_DROP
    } else {
        requested.max(adaptive_drop(level, band))
    }
}
'''

TESTS = r'''
    #[test]
    fn test6_stream_margin_is_opt_in_and_uses_the_effective_budget() {
        let base = Figures { budget: 8000 << 20, system: 8000 << 20, used: 0 };
        let floor = |used, pct| card_pressure_floor(&Figures { used, ..base }, pct);
        assert_eq!(parse_stream_margin(None), 0);
        assert_eq!(parse_stream_margin(Some("0")), 0);
        assert_eq!(parse_stream_margin(Some("5")), 5);
        assert_eq!(parse_stream_margin(Some("5%")), 0);
        assert_eq!(parse_stream_margin(Some("100")), 0);
        assert_eq!(floor(base.target(), 0), 0);
        assert_eq!(floor(base.target() + 1, 0), CARD_OVER_MOST);
        assert_eq!(floor((7600 << 20) - 1, 5), 0);
        assert_eq!(floor(7600 << 20, 5), 3);
        assert_eq!(floor(base.budget - 1, 5), 3);
        assert_eq!(floor(base.budget, 5), MOST_PRESSURE);
        assert_eq!(floor(base.budget + 1, 5), MOST_PRESSURE);
    }

    #[test]
    fn test6_early_pressure_targets_middle_band_before_nearest_band() {
        assert_eq!(streamed_drop(1, 3, 0, true), 2);
        assert_eq!(streamed_drop(1, 3, 1, true), 2);
        assert_eq!(streamed_drop(1, 3, 2, true), 2);
        assert_eq!(streamed_drop(1, 3, 3, true), 1);
        assert_eq!(streamed_drop(1, 3, 2, false), 1);
        assert_eq!(streamed_drop(2, 3, 3, true), 2);
    }
'''

def apply(source: Path) -> None:
    path = source / "crates" / "larp-gpu" / "src" / "cardmem.rs"
    if not path.is_file():
        raise SystemExit(f"Not a prepared Vodka candidate (missing {path})")
    text = path.read_text(encoding="utf-8")

    if "Patrick Test 6 streaming-pressure margin" in text:
        raise SystemExit("Test 6 patch is already present; refusing to apply it twice")

    if text.count(OLD_PRESSURE_FLOOR) != 1:
        raise SystemExit("Expected exactly one pinned Figures::pressure_floor body; source differs, no files changed")
    if text.count(OLD_BAND_DROP) != 1:
        raise SystemExit("Expected exactly one pinned band_drop body; source differs, no files changed")

    text = text.replace(OLD_PRESSURE_FLOOR, NEW_PRESSURE_FLOOR, 1)
    text = text.replace(OLD_BAND_DROP, NEW_BAND_DROP, 1)

    anchor = "/// The free space the streamed textures' heaps are held at while the"
    if text.count(anchor) != 1:
        raise SystemExit("Could not locate the Figures helper insertion point; no files changed")
    text = text.replace(anchor, HELPERS + "\n" + anchor, 1)

    test_anchor = "    #[test]\n    fn zero_budget_skips_pressure_sampling_but_keeps_refusals()"
    if text.count(test_anchor) != 1:
        raise SystemExit("Could not locate the cardmem unit-test insertion point; no files changed")
    text = text.replace(test_anchor, TESTS + "\n" + test_anchor, 1)

    # Write only after every anchor and replacement has been validated.
    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"Applied Test 6 early streaming-pressure patch: {path}")
    print("Next: cargo test --locked -p larp-gpu --lib cardmem::tests")

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True, help="prepared vodka-candidate source directory")
    args = parser.parse_args()
    apply(args.source.resolve())

if __name__ == "__main__":
    main()
