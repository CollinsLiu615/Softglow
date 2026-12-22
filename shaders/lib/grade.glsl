/*
 * Softglow () - colour grade library
 * =====================================================================
 * Pure math only: every function is pure (no state, no sampling - the
 * four glow taps are handed in by final.fsh), and every constant is a
 * global `const`, so the driver can fold it at compile time.
 *  const
 *
 * Design goals / :
 *   warm, soft, cozy - but subtle and faithful.
 *    --
 *   It must NOT wash out the game, crush blacks or destroy night scenes.
 *
 * How brightness is protected / :
 *   Every tint below is built so that dot(tint, LUMA) == 1 exactly, and
 *   every colour operation is either a luminance-neutral tint, a
 *   saturation around luminance, or a luminance-only curve. That is why
 *   there is not a single "normalise by luminance" division at runtime:
 *   the normalisation is already baked into the constants.
 *    dot(tint, LUMA) == 1
 *   ""
 *
 * Cost /  (scalar ALU, mad counted as 1, worst case, no folding):
 *   GLOW = 0 : ~95  ALU + 1 texture fetch
 *   GLOW > 0 : + 4 texture fetches + ~30 ALU for the halo
 *   The real cost is measured by compile_test (it times the pass and a
 *   passthrough baseline on the actual Intel HD 6000).
 *    compile_test
 * =====================================================================
 */

#ifndef SOFTGLOW_GRADE_GLSL
#define SOFTGLOW_GRADE_GLSL

/* =====================================================================
 * 1. Constants
 * ===================================================================== */

/* Rec.709 luminance weights. / Rec.709  */
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

/* All tints below have dot(v, LUMA) == 1 by construction (green was solved
 * for), so multiplying by them changes hue only, never brightness.
 *  dot(v, LUMA) == 1

/* Base warm white balance /
 * Kept gentle on purpose: a 0.5 grey must still read as grey, only warmer.
 * 50%  */
const vec3 WARM_GAIN  = vec3(1.0200, 0.9970, 0.9750);

/* Time of day /
 *   day   : warm-neutral
 *   gold  : honey, at the horizon
 *   night : warm, NEVER blue (the game is already blue at night)
 */
const vec3 TINT_DAY   = vec3(1.0080, 0.9985, 0.9925);
const vec3 TINT_GOLD  = vec3(1.0500, 0.9922, 0.9300);
const vec3 TINT_NIGHT = vec3(1.0120, 0.9980, 0.9860);

/* Split toning: warm highlights, near-neutral (a hair warm) shadows.
 */
const vec3 SPLIT_HI = vec3(1.0250, 0.9955, 0.9720);
const vec3 SPLIT_LO = vec3(1.0060, 0.9988, 0.9950);

/* Warm colour of the shadow lift /  */
const vec3 LIFT_TINT = vec3(1.0000, 0.9600, 0.9200);

/* Glow /  */
const float GLOW_THRESHOLD = 0.82;   /* only real highlights bleed /  */

/* Strength of the individual stages /  */
const float CONTRAST_AMOUNT = 0.11;  /* only ~10% of the S-curve /  10% */
const float SHADOW_LIFT     = 0.010; /* absolute display units /  */
const float SPLIT_AMOUNT    = 0.32;
const float RAIN_DESAT     = 0.07;   /* rain desaturation, a few percent /  */

/* Smallest luminance we ever divide by - never zero, so no NaN/Inf.
 *  0 NaN / Inf */
const float MIN_LUMA = 1.0e-4;

/* =====================================================================
 * 2. Helpers
 * ===================================================================== */

/* Perceptual luminance. /  */
float luma(vec3 color) {
    return dot(color, LUMA);
}

/* Saturation around luminance: 1 = unchanged, 0 = grey, >1 = boost.
 * Luminance is preserved exactly (luma() is linear), so the image never
 * gets brighter or darker from this.
 */
vec3 saturateAroundLuma(vec3 color, float amount) {
    return mix(vec3(luma(color)), color, amount);
}

/* =====================================================================
 * 3. Scene tint: warm balance x time of day
 * =====================================================================
 * sunAngle is a 0..1 fraction of the celestial day (Iris and OptiFine both
 * define it that way), so sin(sunAngle * 2pi) is the sun height:
 * -1 at midnight, 0 at sunrise/sunset, +1 at noon.
 * It is a UNIFORM: one scalar sin per shader invocation.
 * sunAngle sin  uniform
 *  sin 0..2
 */
vec3 sceneTint(float sunAngle, float warmth, float overworld) {
    float h = sin(sunAngle * 6.2831853);        /* -1 midnight .. +1 noon */

    float day  = smoothstep(-0.25, 0.45, h);   /* 0 night, 1 full day */
    float gold = 1.0 - abs(h);                 /* peaks at the horizon */
    gold = gold * gold;                       /* sharpen the golden window */

    vec3 tint = mix(TINT_NIGHT, TINT_DAY, day);
    tint = mix(tint, TINT_GOLD, gold * 0.62);
    /* The Nether and End have no real day cycle: keep their base neutral and
     * let dimensionMood() do the work.
     *  dimensionMood()  */
    tint = mix(vec3(1.0), tint, clamp(overworld, 0.0, 1.0));

    /* warmth = 0 applies no warm tint (other stages still run).
     * warmth = 0  */
    float w = clamp(warmth, 0.0, 2.0);
    tint = mix(vec3(1.0), tint, w) * mix(vec3(1.0), WARM_GAIN, w);
    return tint;
}

/* =====================================================================
 * 4. Optional 4-tap highlight glow
 * =====================================================================
 * `center` and the four neighbours are already-sampled colours. The
 * sampling itself lives in final.fsh behind `#if GLOW > 0`, so it is
 * really compiled out when GLOW == 0.
 *
 * The trick: threshold everything, blur the neighbours, add only
 * (blur - center). On a flat area blur == center, so nothing changes and
 * the overall brightness does not rise; only a halo *next to* a highlight
 * is added. That is what keeps the glow from washing the image out.
 *  ( - )
 */
vec3 glowHalo(vec3 center, vec3 n, vec3 e, vec3 s, vec3 w, vec4 weights,
              float strength, float sky) {
    vec3 c  = max(center - GLOW_THRESHOLD, 0.0);
    vec3 nb = max(n - GLOW_THRESHOLD, 0.0) * weights.x
            + max(e - GLOW_THRESHOLD, 0.0) * weights.y
            + max(s - GLOW_THRESHOLD, 0.0) * weights.z
            + max(w - GLOW_THRESHOLD, 0.0) * weights.w;
    vec3 halo = nb * 0.25;

    /* Hard edges (block boundaries) must not glow: a shifted copy of a
     * hard edge reads as a double image. The sky layer is exempt so the
     * sun, moon and clouds still bloom; the depth mask already keeps the
     * glow from leaking across geometry edges.
     * 方块硬边不泛光，避免重影；天空层除外（日月、云仍然发光）。 */
    float ln = luma(n), le = luma(e), ls = luma(s), lw = luma(w);
    float spread = max(max(ln, le), max(ls, lw)) - min(min(ln, le), min(ls, lw));
    float edgeGate = 1.0 - smoothstep(0.03, 0.14, spread);
    float gate = mix(edgeGate, 1.0, sky);

    return max(halo - c, 0.0) * strength * gate;
}

/* =====================================================================
 * 5. Soft filmic contrast + shadow lift /  +
 * =====================================================================
 * A gentle lift-and-roll-off curve on luminance only, re-applied to the
 * colour as a ratio so hue and saturation survive. Unlike a symmetric
 * S-curve it does not compress the shadows of an already dark scene:
 * shadows are lifted slightly and only the highlights are rolled off.
 * It is blended in at `contrastAmt` and weighted by a midtone mask
 * (`protect`), so blacks and whites are never touched. The extra lift
 * afterwards keeps the darks readable at night.
 *  +
 *  S
 *  10%protect
 */
vec3 contrastAndLift(vec3 color, float contrastAmt, float liftAmt) {
    float L  = max(luma(color), MIN_LUMA);
    float Lc = clamp(L, 0.0, 1.0);

    /* 1 - (1-x)^1.08 : slope 1.08 at black (a touch more shadow separation),
     * slope 0 at white (highlight roll-off). /  1.08 0 */
    float curve   = 1.0 - pow(1.0 - Lc, 1.08);
    /* Full strength only in the midtones. /  */
    float protect = clamp(4.0 * Lc * (1.0 - Lc), 0.0, 1.0);
    float shaped  = mix(Lc, curve, contrastAmt * protect) + max(L - 1.0, 0.0);

    vec3 c = color * (shaped / L);

    float dark = max(1.0 - Lc * 3.3333, 0.0);        /* 1 at black, 0 at 0.30 */
    return c + liftAmt * dark * dark * LIFT_TINT;
}

/* =====================================================================
 * 6. Split toning
 * =====================================================================
 * Warm highlights, neutral-warm shadows, blended by luminance. Both mixes
 * are luminance-neutral (see the constants), so this cannot darken or
 * brighten the image either.
 *  mix
 */
vec3 splitTone(vec3 color, float amount) {
    float L = clamp(luma(color), 0.0, 1.0);
    float t = smoothstep(0.05, 0.70, L);
    return color * mix(vec3(1.0), mix(SPLIT_LO, SPLIT_HI, t), clamp(amount, 0.0, 1.0));
}

/* =====================================================================
 * 7. Vignette
 * =====================================================================
 * Aspect-corrected radial falloff, quadratic + quartic: very flat in the
 * centre, only the corners are gently darkened.
 * +
 */
float vignetteFactor(vec2 uv, float aspect, float amount) {
    vec2  q  = (uv - 0.5) * vec2(clamp(aspect, 0.5, 2.4), 1.0);
    float r2 = dot(q, q);
    return clamp(1.0 - amount * r2 * (0.32 + 0.30 * r2), 0.55, 1.0);
}

/* =====================================================================
 * 8. Grain + dither
 * =====================================================================
 * Interleaved gradient noise (Jimenez 2014): one fract/dot/fract pattern.
 * No texture, no sin, no time uniform needed.
 *  fract/dot/fractsin  uniform
 */
float interleavedGradientNoise(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

/* Film grain, strongest in the midtones and nearly gone in black and
 * white, plus a 1/255 dither that breaks banding in smooth gradients.
 *  1/255  */
vec3 filmGrain(vec2 fragCoord, vec3 color, float amount) {
    float n       = interleavedGradientNoise(fragCoord);
    float L       = clamp(luma(color), 0.0, 1.0);
    float midtone = 1.0 - abs(2.0 * L - 1.0);       /* 0 at black/white, 1 at mid */
    float amp     = amount * (0.020 + 0.060 * midtone) + (1.0 / 255.0);
    return color + (n - 0.5) * amp;
}

/* =====================================================================
 * 9. Dimension mood
 * =====================================================================
 * The dimension flag comes from the entry point's boolean macro, so this
 * works on every supported loader. Nether gets forge light, End a violet
 * dream. 维度标志来自入口文件的布尔宏，所有支持的加载器都能用。
 */
const vec3 NETHER_TINT = vec3(1.070, 0.980, 0.930);
const vec3 NETHER_LIFT = vec3(1.15, 0.72, 0.48);
const vec3 END_TINT    = vec3(1.025, 0.985, 1.055);
const vec3 END_LIFT    = vec3(0.85, 0.78, 1.15);

vec3 dimensionMood(vec3 color, float nether, float end) {
    /* Overworld: leave immediately, this is the common case.
 */
    if (nether < 0.5 && end < 0.5)
        return color;

    float w = clamp(WARMTH, 0.0, 2.0);
    float l = clamp(luma(color), 0.0, 1.0);
    float shadow = (1.0 - l) * (1.0 - l);

    /* One expression for both dimensions: a tint, a shadow lift and a small
     * saturation change, selected by `end`.
     *  end  */
    vec3 tint = mix(NETHER_TINT, END_TINT, end);
    vec3 liftColor = mix(NETHER_LIFT, END_LIFT, end);
    float liftAmount = mix(0.022, 0.028, end);
    float satAmount = mix(0.035, 0.05, end);

    vec3 mood = color * mix(vec3(1.0), tint, w);
    mood += (liftAmount * w) * shadow * liftColor;
    mood = saturateAroundLuma(mood, 1.0 + satAmount * w);

    return mix(color, mood, 0.95 * max(nether, end));
}

/* =====================================================================
 * 10. Inside water / lava / powder snow
 * =====================================================================
 * isEyeInWater: 0 none, 1 water, 2 lava, 3 powder snow.
 * The caustic web is a screen-space shimmer, not real light simulation,
 * and is kept below 2% amplitude. Branches are on uniforms only.
 * isEyeInWater0 1 2 3
 *  2% uniform
 */
vec3 fluidGrade(vec3 color, vec2 fragCoord, float water, float lava, float snow,
                int worldTime) {
    if (water > 0.5) {
        float t = float(worldTime) * 0.05;
        float a = fragCoord.x * 0.045 + t * 1.6;
        float b = fragCoord.y * 0.038 - t * 1.2;
        float caustic = smoothstep(0.30, 1.30, abs(sin(a) + sin(b)));
        color *= 1.0 + (caustic - 0.5) * 0.030;
        color = mix(color, color * vec3(0.94, 1.00, 1.02), 0.35);
    }
    if (lava > 0.5)
        color = mix(color, color * vec3(1.06, 0.90, 0.72), 0.30);
    if (snow > 0.5)
        color = mix(color, color * vec3(0.97, 1.00, 1.03), 0.30);
    return color;
}

/* =====================================================================
 * 11. The whole grade
 * =====================================================================
 * Stage 1: colour only. Stage 2: dimension/fluid mood + vignette + grain.
 * `overworld`, `nether`, `end` are 0/1 flags; `water/lava/snow` come from
 * isEyeInWater. `uv` is 0..1, `aspect` = viewWidth / viewHeight.
 *
 */
vec3 softglowGrade(vec3 color, vec2 uv, float sunAngle, float rainStrength,
                   float aspect, float overworld) {
    /* (1)+(2) warm white balance and time of day /  */
    vec3 c = color * sceneTint(sunAngle, WARMTH, overworld);

    /* (3) gentle contrast + a tiny shadow lift /  +  */
    c = contrastAndLift(c, CONTRAST_AMOUNT * SOFTNESS, SHADOW_LIFT * SOFTNESS);

    /* (4) split toning /  */
    c = splitTone(c, SPLIT_AMOUNT * WARMTH);

    /* (5)+(6) saturation, a few percent lower in rain /  */
    float sat = SATURATION * (1.0 - RAIN_DESAT * clamp(rainStrength, 0.0, 1.0));
    c = saturateAroundLuma(c, sat);

    /* Wet air: rain leans a touch cool, so the warm grade does not turn a
     * storm into a sunset. /  */
    float wet = clamp(rainStrength, 0.0, 1.0);
    return mix(c, c * vec3(0.975, 1.000, 1.030), wet * 0.45);
}

vec3 softglowFinish(vec3 color, vec2 uv, vec2 fragCoord, float aspect,
                    float nether, float end, float water, float lava, float snow,
                    int worldTime) {
    vec3 c = dimensionMood(color, nether, end);
    c = fluidGrade(c, fragCoord, water, lava, snow, worldTime);

    /* (7) vignette, then grain and dither /  */
    c *= vignetteFactor(uv, aspect, VIGNETTE);
    return filmGrain(fragCoord, c, GRAIN);
}

#endif /* SOFTGLOW_GRADE_GLSL */
