# Patrick 1.0.2 · Test 63

Patrick now builds its Windows compatibility runtime from [Larp-Navi v17.6](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a). This prerelease targets the Radeon RX 5500 XT. The first validation uses RDNA1 Optimized, Series S, 1920×1080 FSR Native, frame generation off and borderless fullscreen.

The [previous implementation](legacy/) and [development history](legacy/docs/development-log.md) remain available for comparison. The new build starts from a clean source snapshot and applies only the changes in [engine](engine/). Previous cache formats stay separate. The runtime is under Windows validation. No hardware performance result is available yet.
