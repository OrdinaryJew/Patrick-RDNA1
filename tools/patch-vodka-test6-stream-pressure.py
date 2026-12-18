#!/usr/bin/env python3
"""Apply Patrick Test 6's early middle-band streaming policy.

The reconstructed candidate already contains the verified VRAM-margin,
card-pressure, and paging-stall implementation. This patch deliberately
leaves those mechanisms untouched and changes only the level-3 band response.
"""
from __future__ import annotations

import argparse
from pathlib import Path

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

STREAMED_DROP = r'''
/// At level 3, the normal far-band drop can be saturated by stream_band's
/// subtraction. With the existing VRAM margin active, also thin the middle
/// band while preserving the nearest band's selected detail level.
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
        assert_eq!(streamed_drop(0, 2, 2, true), adaptive_drop(2, 2));
    }
'''

def apply(source: Path) -> None:
    path = source / "crates" / "larp-gpu" / "src" / "cardmem.rs"
    if not path.is_file():
        raise SystemExit(f"Not a prepared Vodka candidate (missing {path})")
    text = path.read_text(encoding="utf-8")

    if "fn streamed_drop(" in text or "fn test6_early_pressure_targets_middle_band" in text:
        raise SystemExit("Test 6 band policy is already present; refusing to apply it twice")

    if text.count(OLD_BAND_DROP) != 1:
        raise SystemExit("Expected exactly one pinned band_drop body; source differs, no files changed")
    if text.count("fn stream_margin_pct()") != 1:
        raise SystemExit("Expected the existing single stream_margin_pct implementation; no files changed")
    if text.count("fn adaptive_drop(") != 1:
        raise SystemExit("Expected the existing single adaptive_drop implementation; no files changed")

    text = text.replace(OLD_BAND_DROP, NEW_BAND_DROP, 1)

    streamed_anchor = "/// Bands chosen since the start, for the pressure's periodic line."
    if text.count(streamed_anchor) != 1:
        raise SystemExit("Could not locate the band helper insertion point; no files changed")
    text = text.replace(streamed_anchor, STREAMED_DROP + "\n" + streamed_anchor, 1)

    test_anchor = "    #[test]\n    fn far_bands_are_thinned_first_and_the_nearest_last()"
    if text.count(test_anchor) != 1:
        raise SystemExit("Could not locate the first cardmem streaming-pressure test; no files changed")
    text = text.replace(test_anchor, TESTS + "\n" + test_anchor, 1)

    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"Applied Test 6 middle-band policy: {path}")
    print("Existing margin, card-pressure, and paging-stall code was preserved.")
    print("Next: cargo test --locked -p larp-gpu --lib cardmem::tests")

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True, help="prepared Vodka candidate source directory")
    args = parser.parse_args()
    apply(args.source.resolve())

if __name__ == "__main__":
    main()
