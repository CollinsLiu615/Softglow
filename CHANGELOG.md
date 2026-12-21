# Changelog

## 1.1.0 - 2026-12-22

### Fixed

- Glow no longer produces a shifted "double image" at hard block edges. The halo is now gated by neighbourhood contrast, and the highlight threshold is higher, so only genuinely smooth bright areas bloom.

### Changed

- Slightly cleaner lighting in high-contrast scenes; the glow keeps its four texture taps.

## 1.0.0 - 2026-12-18

First public release.

### Look

- Warm white balance with a time-of-day tint: neutral-warm daylight, honey at sunrise and sunset, warm nights.
- Soft luminance curve: lifted shadows, rolled-off highlights, midtone-weighted; black and white points untouched.
- Split toning (warm highlights, near-neutral shadows) and saturation around Rec.709 luminance.
- Dimension moods: Nether ember and End violet, selected by the dimension program folders.
- Fluid tints inside water, lava and powder snow, with a subtle underwater caustic shimmer.
- Rain lowers saturation slightly and adds a faint cool sheen.
- Horizon-seam softening in the Overworld.
- Four-tap highlight glow with three levels (off / soft / wide), vignette and film grain. The grain also serves as a 1/255 anti-banding dither.

### Added

- Single full-screen `final` pass (GLSL 1.20). No shadow maps, no extra colour buffers, no geometry passes.
- Six options: `WARMTH`, `SOFTNESS`, `SATURATION`, `GLOW`, `VIGNETTE`, `GRAIN`.
- Four profiles: `cozy` (default), `golden`, `fresh`, `lite`.
- Bilingual option UI (`zh_CN` / `en_US`).
- Dimension program folders (`world0`, `world-1`, `world1`) and a `dimension.properties` mapping.

### Performance

One full-screen pass, no extra render targets. At 1440×900 on an Intel HD Graphics 6000 the pass costs roughly 0.5–1.0 ms, about 3–6% of a 60 fps frame, within the 10% design budget.

### Compatibility

- Minecraft 1.12.2 through 26.4, with Iris or OptiFine.
- No mod dependencies; loader-independent; client-side only.

### Notes

- Post-process only: the pack does not add shadows, reflections, refraction or volumetric light. This is the design that keeps it within the performance budget.
- The horizon-seam blend and the underwater caustics are screen-space effects.
