# Softglow

![Softglow - snowy plains](screenshots/2026-12-18_02.24.24.png)

[![License: LGPL v3](https://img.shields.io/badge/License-LGPL_v3-blue.svg)](https://www.gnu.org/licenses/lgpl-3.0)

Softglow is a lightweight post-processing shader pack for Minecraft. It applies a warm, soft colour grade in a single full-screen pass, with dimension-aware moods and fluid tints, and is designed to remain usable on integrated graphics.

## Overview

[Download the latest release](https://github.com/CollinsLiu615/Softglow/releases) · [Project page copy](docs/PROJECT_PAGE.md)

Softglow operates on the final rendered image. It adds no geometry, shadow maps, reflections or additional render targets: the whole effect is one fragment-shader pass over the scene, controlled by a small option set. The result is a warmer, gentler picture with a low and predictable GPU cost.

The pack is written to the OptiFine shaderpack format (GLSL 1.20) and also runs under Iris. It is loader-independent and requires no mods.

## Features

- Warm white balance with a time-of-day tint: neutral-warm daylight, honey at sunrise and sunset, and warm nights that do not shift further toward blue.
- A soft tone curve that lifts shadows and rolls off highlights while leaving the black and white points alone.
- Split toning (warm highlights, near-neutral shadows) and saturation around Rec.709 luminance.
- Dimension moods: a Nether ember cast and an End violet cast, selected by the dimension program folders.
- Fluid tints while the camera is inside water, lava or powder snow, with a subtle underwater caustic shimmer.
- Rain adjustment: slightly lower saturation and a faint cool sheen.
- Horizon-seam softening in the Overworld: a depth-masked vertical Gaussian blur over sky pixels only, which turns the hard sky/fog line into a gradient without touching terrain, clouds, sun or moon.
- Optional glow (off / soft / wide): highlight only, depth-aware, so it never bleeds across block boundaries; vignette and film grain.

## Performance

Softglow adds one full-screen pass and no extra render targets. Measured offscreen at 1440×900 on an Intel HD Graphics 6000 with GPU timer queries (`GL_EXT_timer_query`), 4 runs x 600 iterations, against a passthrough-copy baseline:

| Mode | Extra GPU time (median) | Share of a 60 fps frame |
| --- | ---: | ---: |
| `GLOW=0` (no glow) | +0.52 ms | 3.1% |
| `GLOW=1` (default, soft) | +1.19 ms | 7.2% |
| `GLOW=2` (wide) | +1.22 ms | 7.3% |

The worst single run was +1.38 ms, or 8.3% of a 60 fps frame - still within the pack's 10% design budget (1.67 ms at 60 fps, 3.33 ms at 30 fps). The machine was busy during the runs, so the numbers are conservative. These are GPU times for the Softglow pass only; they exclude Iris's own pipeline overhead. Actual frame rate also depends on the CPU, memory, render distance and the integrated server.

## Configuration

Profiles: `cozy` (default), `golden`, `fresh`, `lite`.

| Option | Default | Description |
| --- | ---: | --- |
| `WARMTH` | 1.0 | Strength of the warm tint and dimension moods. 0 applies no warm tint. |
| `SOFTNESS` | 0.65 | Amount of the soft contrast curve and highlight roll-off. |
| `SATURATION` | 1.05 | Saturation around luminance; 1.0 leaves colours unchanged. |
| `GLOW` | 1 | 0 off, 1 soft, 2 wide. |
| `VIGNETTE` | 0.12 | Corner darkening. |
| `GRAIN` | 0.08 | Film grain and anti-banding dither. |

Open the shader pack settings in game to change profiles or individual options.

## Installation

1. Place the `Softglow` folder or the release zip in `<instance>/shaderpacks/`.
2. Launch the game.
3. Press `O` to open the shader selection screen (or use Options → Video Settings → Shader Packs).
4. Select **Softglow** and apply.
5. Press `K` in game to toggle shaders on and off.

To uninstall, delete the folder or zip.

## Compatibility

- Minecraft 1.12.2 through 26.4, with Iris or OptiFine.
- No mod dependencies; the pack is loader-independent.
- Client-side only.

## Repository layout

- `shaders/` - the shader pack itself (Overworld, Nether and End entries, options and lang files).
- `screenshots/` - gallery images used on the project page.
- `docs/` - the project page copy, listing text and screenshot captions.
- `Softglow-1.2.0.zip` - the ready-to-install pack.

## Credits

Author: **CollinsLiu**

Interleaved gradient noise after Jorge Jimenez (2014). Luminance weights: Rec.709.

## License

GNU Lesser General Public License v3.0. See `LICENSE`.
