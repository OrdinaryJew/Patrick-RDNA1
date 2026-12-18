#!/usr/bin/env python3
"""Apply Patrick Test 6's opt-in early streaming-pressure policy to a prepared Vodka candidate.

The pinned source already implements stream_margin_pct() and card_pressure_limit().
This patch reuses those upstream helpers and adds only the Test 6 middle-band policy.
"""
from __future__ import annotations

import argparse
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
        card_pressure_limit(*self, stream_margin_pct())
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

    if "fn streamed_drop(" in text or "Patrick Test 6 streaming-pressure margin" in text:
        raise SystemExit("Test 6 patch is already present; refusing to apply it twice")
    if text.count("fn stream_margin_pct()") != 1 or text.count("fn card_pressure_limit(") != 1:
        raise SystemExit("Expected the pinned source's existing stream-margin and card-pressure helpers; no files changed")
    if text.count(OLD_PRESSURE_FLOOR) != 1:
        raise SystemExit("Expected exactly one pinned Figures::pressure_floor body; source differs, no files changed")
    if text.count(OLD_BAND_DROP) != 1:
        raise SystemExit("Expected exactly one pinned band_drop body; source differs, no files changed")

    text = text.replace(OLD_PRESSURE_FLOOR, NEW_PRESSURE_FLOOR, 1)
    text = text.replace(OLD_BAND_DROP, NEW_BAND_DROP, 1)

    anchor = "/// The least margin between the budget and the target."
    if text.count(anchor) != 1:
        raise SystemExit("Could not locate the module-level helper insertion point; no files changed")
    text = text.replace(anchor, HELPERS + "\n" + anchor, 1)

    test_anchor = "    #[test]\n    fn zero_budget_skips_pressure_sampling_but_keeps_refusals()"
    if text.count(test_anchor) != 1:
        raise SystemExit("Could not locate the cardmem unit-test insertion point; no files changed")
    text = text.replace(test_anchor, TESTS + "\n" + test_anchor, 1)

    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"Applied Test 6 early streaming-pressure patch using pinned upstream helpers: {path}")
    print("Next: cargo test --locked -p larp-gpu --lib cardmem::tests")

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True, help="prepared vodka-candidate source directory")
    args = parser.parse_args()
    apply(args.source.resolve())

if __name__ == "__main__":
    main()
