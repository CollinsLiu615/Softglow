/*
 * Softglow - shared final-pass body (ASCII only for old drivers).
 * =====================================================================
 * Included by the dimension entry points:
 *   shaders/final.fsh           Overworld (base)
 *   shaders/world0/final.fsh    Overworld (explicit)
 *   shaders/world-1/final.fsh   Nether
 *   shaders/world1/final.fsh    End
 *
 * ONE full-screen post pass. No shadows, no extra buffers, no loops.
 * One colour texture, one depth texture: the depth texture separates the
 * sky from the scene and keeps the glow from crossing block boundaries.
 *
 * Uniforms: gcolor (colortex0), depthtex0, viewWidth, viewHeight,
 * sunAngle, rainStrength, isEyeInWater, worldTime.
 */

#include "config.glsl"
#include "grade.glsl"

/* gcolor is the OptiFine/Iris alias of colortex0 and exists on every
 * supported version (colortex0 itself is missing in Iris 1.18.x). */
uniform sampler2D gcolor;
uniform sampler2D depthtex0;
uniform float viewWidth;
uniform float viewHeight;
uniform float sunAngle;
uniform float rainStrength;
uniform int isEyeInWater;
uniform int worldTime;

varying vec2 texcoord;

/* The sky is rendered without depth, so its depth stays at 1.0.
 * 天空不写深度，深度恒为 1.0。 */
float isSkyDepth(float d) {
    return step(0.99999, d);
}

/*
 * Softens the hard horizontal seam the vanilla sky dome can leave just
 * above the horizon when the horizon colour and the fog colour disagree.
 *
 * A small vertical Gaussian blur (offsets -8, -4, 0, +4, +8 px, sigma 6)
 * applied ONLY to sky pixels (depth == 1) and only with taps that are
 * also sky. Because the Gaussian weights do not depend on an edge detector,
 * this is a true blur: it cannot create a new line, and terrain, water,
 * clouds, sun and moon are excluded by the depth and colour checks.
 * 只在真正的天空像素上做垂直高斯模糊（-8/-4/0/+4/+8 像素，sigma 6），
 * 采样点也必须是天空。高斯权重与边缘检测无关，是真正的卷积，
 * 不会制造新的线；地形、水、云、日月都被深度与颜色检查排除。
 */
vec3 softenSkySeam(vec3 color, vec2 uv, float centerDepth) {
    if (isSkyDepth(centerDepth) < 0.5)
        return color;
    if (color.b - color.r < 0.01)
        return color;

    float px = 1.0 / max(viewHeight, 1.0);
    vec3 up8 = texture2D(gcolor, uv + vec2(0.0, 8.0 * px)).rgb;
    vec3 dn8 = texture2D(gcolor, uv - vec2(0.0, 8.0 * px)).rgb;

    vec3 up4 = texture2D(gcolor, uv + vec2(0.0, 4.0 * px)).rgb;
    vec3 dn4 = texture2D(gcolor, uv - vec2(0.0, 4.0 * px)).rgb;

    // Gaussian weights for offsets -8, -4, 0, +4, +8 px with sigma = 6 px.
    vec3 acc = color * 0.2921;
    float wsum = 0.2921;

    float w1 = 0.2339
             * isSkyDepth(texture2D(depthtex0, uv + vec2(0.0, 4.0 * px)).r)
             * smoothstep(0.01, 0.08, up4.b - up4.r);
    acc += up4 * w1;
    wsum += w1;

    float w2 = 0.2339
             * isSkyDepth(texture2D(depthtex0, uv - vec2(0.0, 4.0 * px)).r)
             * smoothstep(0.01, 0.08, dn4.b - dn4.r);
    acc += dn4 * w2;
    wsum += w2;

    float w3 = 0.1201
             * isSkyDepth(texture2D(depthtex0, uv + vec2(0.0, 8.0 * px)).r)
             * smoothstep(0.01, 0.08, up8.b - up8.r);
    acc += up8 * w3;
    wsum += w3;

    float w4 = 0.1201
             * isSkyDepth(texture2D(depthtex0, uv - vec2(0.0, 8.0 * px)).r)
             * smoothstep(0.01, 0.08, dn8.b - dn8.r);
    acc += dn8 * w4;
    wsum += w4;

    return acc / max(wsum, 0.0001);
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

    // The one mandatory colour fetch, plus the scene depth.
    vec3 color = texture2D(gcolor, uv).rgb;
    float centerDepth = texture2D(depthtex0, uv).r;
    float skyCenter = isSkyDepth(centerDepth);

    // Overworld only: no horizon seam to hide in the Nether/End.
    if (overworld > 0.5 && water < 0.5)
        color = softenSkySeam(color, uv, centerDepth);

#if GLOW > 0
    // Local consts, not #defines: OptiFine's option parser only scans
    // #define, so this avoids "ambiguous shader option" warnings.
    #if GLOW == 2
        const float glowRadius = 5.5;
        const float glowStrength = 1.00;
    #else
        const float glowRadius = 4.0;
        const float glowStrength = 0.90;
    #endif
    // 4 colour taps + 4 depth checks on sky, all compiled out when GLOW == 0.
    vec2 texel = vec2(glowRadius) / vec2(max(viewWidth, 1.0), max(viewHeight, 1.0));
    vec2 uvN = uv + vec2(0.0, texel.y);
    vec2 uvE = uv + vec2(texel.x, 0.0);
    vec2 uvS = uv + vec2(0.0, -texel.y);
    vec2 uvW = uv + vec2(-texel.x, 0.0);
    vec3 tapN = texture2D(gcolor, uvN).rgb;
    vec3 tapE = texture2D(gcolor, uvE).rgb;
    vec3 tapS = texture2D(gcolor, uvS).rgb;
    vec3 tapW = texture2D(gcolor, uvW).rgb;

    // Same-surface mask. / 同一表面掩码。
    vec4 weights = vec4(1.0);
    if (skyCenter > 0.5) {
        // Sky layer: only other sky pixels may feed the glow, so the sun,
        // moon and clouds bloom but terrain silhouettes never bleed into it.
        // 天空层：只有同为天空的采样点参与泛光，日月云会发光，地形轮廓不会渗进天空。
        weights.x = isSkyDepth(texture2D(depthtex0, uvN).r);
        weights.y = isSkyDepth(texture2D(depthtex0, uvE).r);
        weights.z = isSkyDepth(texture2D(depthtex0, uvS).r);
        weights.w = isSkyDepth(texture2D(depthtex0, uvW).r);
    }
    // Terrain: weights stay 1; the colour-spread gate inside glowHalo removes
    // block edges, so no extra depth fetch is needed here.
    // 地形：权重为 1，由 glowHalo 里的亮度差门控去掉方块边界，不再额外采样深度。

    // The End and Nether get a little more halo (crystals, lava).
    float glowScale = 1.0 + 0.35 * end + 0.10 * nether;
    color += glowHalo(color, tapN, tapE, tapS, tapW, weights,
                      glowStrength * glowScale, skyCenter);
#endif

    float aspect = viewWidth / max(viewHeight, 1.0);

    vec3 graded = softglowGrade(color, uv, sunAngle, rainStrength, aspect, overworld);
    graded = softglowFinish(graded, uv, gl_FragCoord.xy, aspect, nether, end,
                            water, lava, snow, worldTime);

    // Never ship NaN or Inf to the screen.
    gl_FragData[0] = vec4(clamp(graded, 0.0, 1.0), 1.0);
}
