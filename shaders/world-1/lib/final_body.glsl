/*
 * Softglow - shared final-pass body (ASCII only for old drivers).
 * =====================================================================
 * Included by the dimension entry points:
 *   shaders/final.fsh           Overworld (base)
 *   shaders/world0/final.fsh    Overworld (explicit)
 *   shaders/world-1/final.fsh   Nether
 *   shaders/world1/final.fsh    End
 *
 * ONE full-screen post pass. No shadows, no extra buffers, no loops,
 * one colour texture (+2 seam taps, +4 optional glow taps).
 *
 * Uniforms: gcolor (colortex0), viewWidth, viewHeight, sunAngle,
 * rainStrength, isEyeInWater, worldTime.
 */

#include "config.glsl"
#include "grade.glsl"

/* gcolor is the OptiFine/Iris alias of colortex0 and exists on every
 * supported version (colortex0 itself is missing in Iris 1.18.x). */
uniform sampler2D gcolor;
uniform float viewWidth;
uniform float viewHeight;
uniform float sunAngle;
uniform float rainStrength;
uniform int isEyeInWater;
uniform int worldTime;

varying vec2 texcoord;

/*
 * Softens the hard horizontal seam the vanilla sky dome can leave just
 * above the horizon when the horizon colour and the fog colour disagree.
 * A colour guard (both sides must be sky-blue) keeps white cloud edges,
 * the sun, the moon, snow and terrain out of the blend. No depth fetch.
 */
vec3 softenSkySeam(vec3 color, vec2 uv) {
    // Cheap early-out: only blue-ish pixels can be sky.
    if (color.b - color.r < 0.01)
        return color;
    float dy = 5.0 / max(viewHeight, 1.0);
    vec3 up = texture2D(gcolor, uv + vec2(0.0, dy)).rgb;
    vec3 dn = texture2D(gcolor, uv - vec2(0.0, dy)).rgb;
    float edge = abs(luma(up) - luma(dn));
    float k = smoothstep(0.03, 0.10, edge) * 0.75;
    // Both sides must be sky-blue.
    k *= smoothstep(0.01, 0.08, up.b - up.r);
    k *= smoothstep(0.01, 0.08, dn.b - dn.r);
    return mix(color, (up + dn) * 0.5, k);
}

void main() {
    vec2 uv = texcoord;

    // Dimension comes from the entry point's boolean macro, not a uniform:
    // this works on old OptiFine where hasCeiling/hasSkylight do not exist.
    #ifdef SG_DIM_NETHER
        float nether = 1.0;
        float end = 0.0;
    #elif defined(SG_DIM_END)
        float nether = 0.0;
        float end = 1.0;
    #else
        float nether = 0.0;
        float end = 0.0;
    #endif
    float overworld = 1.0 - max(nether, end);

    // 0 none, 1 water, 2 lava, 3 powder snow.
    float water = (isEyeInWater == 1) ? 1.0 : 0.0;
    float lava  = (isEyeInWater == 2) ? 1.0 : 0.0;
    float snow  = (isEyeInWater == 3) ? 1.0 : 0.0;

    // The one mandatory fetch.
    vec3 color = texture2D(gcolor, uv).rgb;

    // Overworld only: no horizon seam to hide in the Nether/End.
    if (overworld > 0.5 && water < 0.5)
        color = softenSkySeam(color, uv);

#if GLOW > 0
    // Local consts, not #defines: OptiFine's option parser only scans
    // #define, so this avoids "ambiguous shader option" warnings.
    #if GLOW == 2
        const float glowRadius = 5.5;
        const float glowStrength = 1.05;
    #else
        const float glowRadius = 2.8;
        const float glowStrength = 0.90;
    #endif
    // 4 extra taps, compiled out entirely when GLOW == 0.
    vec2 texel = vec2(glowRadius) / vec2(max(viewWidth, 1.0), max(viewHeight, 1.0));
    vec3 tapN = texture2D(gcolor, uv + vec2(0.0, texel.y)).rgb;
    vec3 tapE = texture2D(gcolor, uv + vec2(texel.x, 0.0)).rgb;
    vec3 tapS = texture2D(gcolor, uv + vec2(0.0, -texel.y)).rgb;
    vec3 tapW = texture2D(gcolor, uv + vec2(-texel.x, 0.0)).rgb;

    // The End and Nether get a little more halo (crystals, lava).
    float glowScale = 1.0 + 0.35 * end + 0.10 * nether;
    color += glowHalo(color, tapN, tapE, tapS, tapW, glowStrength * glowScale);
#endif

    float aspect = viewWidth / max(viewHeight, 1.0);

    vec3 graded = softglowGrade(color, uv, sunAngle, rainStrength, aspect, overworld);
    graded = softglowFinish(graded, uv, gl_FragCoord.xy, aspect, nether, end,
                            water, lava, snow, worldTime);

    // Never ship NaN or Inf to the screen.
    gl_FragData[0] = vec4(clamp(graded, 0.0, 1.0), 1.0);
}
