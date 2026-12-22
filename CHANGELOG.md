# Changelog

## 1.2.0 - 2026-12-22

### Fixed

- Removed the remaining glow ghosting at block boundaries. The glow is now depth-aware: on sky pixels it only accepts taps that are also sky, so terrain silhouettes never bleed into the sky, and on terrain it relies on a strict neighbour-luminance gate (0.03-0.14), so hard block edges do not glow.
- The highlight threshold was raised from 0.72 to 0.82, so the bright horizon band of the sky no longer triggers the glow.
- The sky horizon seam is now removed with a proper depth-masked vertical Gaussian blur (offsets -8, -4, 0, +4, +8 px, sigma 6 px) over sky pixels only. Unlike the previous ±5 px step blend, a Gaussian cannot create a new line; the blend weights do not depend on edge detection. Terrain, water, clouds, sun and moon are excluded by depth and colour checks.

### Changed

- Glow radius for the "soft" level is 4.0 px (was 2.8 px), giving a slightly wider and softer halo.
- The glow's terrain path no longer fetches extra depth samples, which keeps the GPU cost down.

### Performance

Measured offscreen at 1440x900 on an Intel HD Graphics 6000 (GPU timer queries, 4 runs x 600 iterations, against a passthrough baseline):

| Mode | Extra GPU time (median) | Of a 60 fps frame |
| --- | ---: | ---: |
| `GLOW=0` | +0.52 ms | 3.1% |
| `GLOW=1` (default) | +1.19 ms | 7.2% |
| `GLOW=2` | +1.22 ms | 7.3% |

Worst single run: +1.38 ms = 8.3% of a 60 fps frame (design cap 10%).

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
