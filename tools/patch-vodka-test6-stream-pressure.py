#!/usr/bin/env python3
"""Apply Patrick Test 6's opt-in early streaming-pressure policy to pinned Vodka.

Keep the pinned card-pressure floor intact. The optional margin is an additive
floor in pressure_tick, so a zero margin preserves upstream behavior exactly.
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

PRESSURE_SAMPLE_PATTERN = re.compile(
    r"^(?P<indent>[ \\t]*)let card_floor = card\\.as_ref\\(\\)\\.map_or\\(0, Figures::pressure_floor\\);[ \\t]*$",
    re.MULTILINE,
)
NEW_PRESSURE_SAMPLE = """{indent}let card_floor = card
{indent}    .as_ref()
{indent}    .map_or(0, Figures::pressure_floor)
{indent}    .max(card_pressure_limit(card, stream_margin_pct()));"""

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
/// Parse an integer percentage. Invalid, negative, or implausible values opt out.
fn parse_stream_margin(value: Option<&str>) -> u32 {
    value.and_then(|s| s.trim().parse::<u32>().ok()).filter(|&n| n < 100).unwrap_or(0)
}

/// The optional early streaming-pressure margin, read once per process.
fn stream_margin_pct() -> u32 {
    static MARGIN: std::sync::OnceLock<u32> = std::sync::OnceLock::new();
    *MARGIN.get_or_init(|| {
        parse_stream_margin(std::env::var("LARP_STREAM_PRESSURE_MARGIN_PCT").ok().as_deref())
    })
}

/// An additive card-pressure floor. The pinned Figures::pressure_floor remains
/// authoritative for the original target and over-budget behavior.
fn card_pressure_limit(card: Option<Figures>, margin_pct: u32) -> u32 {
    let Some(f) = card else { return 0 };
    if margin_pct != 0 && f.budget != 0 && f.used != 0 {
        if f.used >= f.budget {
            return MOST_PRESSURE;
        }
        let margin = (u128::from(f.budget) * u128::from(margin_pct) / 100) as u64;
        if f.used >= f.target().min(f.budget.saturating_sub(margin)) {
            return 3;
        }
    }
    0
}
'''

STREAMED_DROP = r'''
/// At one player texture-detail level down, the normal level-3 far-band
/// drop is saturated by stream_band's subtraction. The opt-in policy instead
/// thins the middle band, leaving the nearest band at the player's choice.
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
    fn test6_early_pressure_is_additive_and_preserves_the_pinned_floor() {
        let f = Figures { budget: 8000 << 20, system: 8000 << 20, used: 0 };
        let margin_floor = |used, pct| {
            let card = Figures { used, ..f };
            card.pressure_floor().max(card_pressure_limit(Some(card), pct))
        };
        assert_eq!(margin_floor(0, 5), 0);
        assert_eq!(margin_floor(f.target(), 0), 0);
        assert_eq!(margin_floor(f.target() + 1, 0), CARD_OVER_MOST);
        assert_eq!(margin_floor(f.budget, 0), CARD_OVER_MOST);
        assert_eq!(margin_floor(f.budget + 1, 0), MOST_PRESSURE);
        assert_eq!(margin_floor(7600 << 20, 5), 3);
        assert_eq!(margin_floor(f.budget, 5), MOST_PRESSURE);
        assert_eq!(margin_floor(f.budget + 1, 5), MOST_PRESSURE);
    }

    #[test]
    fn test6_stream_margin_parser_is_opt_in() {
        for value in [None, Some(""), Some("0"), Some("5%"), Some("-5"), Some("100"), Some("512")] {
            assert_eq!(parse_stream_margin(value), 0);
        }
        assert_eq!(parse_stream_margin(Some(" 5 ")), 5);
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

    if "fn streamed_drop(" in text or "fn test6_early_pressure_is_additive" in text:
        raise SystemExit("Test 6 patch is already present; refusing to apply it twice")
    pressure_matches = list(PRESSURE_SAMPLE_PATTERN.finditer(text))
    if len(pressure_matches) != 1:
        raise SystemExit(f"Expected exactly one pinned pressure_tick card-floor sample; found {len(pressure_matches)}, no files changed")
    if text.count(OLD_BAND_DROP) != 1:
        raise SystemExit("Expected exactly one pinned band_drop body; source differs, no files changed")

    text = PRESSURE_SAMPLE_PATTERN.sub(
        lambda match: NEW_PRESSURE_SAMPLE.format(indent=match.group("indent")), text, count=1
    )
    text = text.replace(OLD_BAND_DROP, NEW_BAND_DROP, 1)

    helper_anchor = "impl Default for Pressure {"
    if text.count(helper_anchor) != 1:
        raise SystemExit("Could not locate the pressure helper insertion point; no files changed")
    text = text.replace(helper_anchor, HELPERS + "\n" + helper_anchor, 1)

    streamed_anchor = "/// Bands chosen since the start, for the pressure's periodic line."
    if text.count(streamed_anchor) != 1:
        raise SystemExit("Could not locate the band helper insertion point; no files changed")
    text = text.replace(streamed_anchor, STREAMED_DROP + "\n" + streamed_anchor, 1)

    test_anchor = "    #[test]\n    fn far_bands_are_thinned_first_and_the_nearest_last()"
    if text.count(test_anchor) != 1:
        raise SystemExit("Could not locate the first cardmem streaming-pressure test; no files changed")
    text = text.replace(test_anchor, TESTS + "\n" + test_anchor, 1)

    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"Applied additive Test 6 early-pressure patch: {path}")
    print("Next: cargo test --locked -p larp-gpu --lib cardmem::tests")

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True, help="prepared Vodka candidate source directory")
    args = parser.parse_args()
    apply(args.source.resolve())

if __name__ == "__main__":
    main()
