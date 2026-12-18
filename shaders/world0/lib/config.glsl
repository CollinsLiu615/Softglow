/*
 * Softglow () - user options
 * ---------------------------------------------------------------
 * This file is #include'd by final.fsh AFTER the "#version 120" line,
 * so it must never contain a #version directive.
 *  final.fsh  #version 120  #version
 *
 * Option syntax /  (Iris + OptiFine compatible):
 *   #define NAME <default> // [allowed values]
 *   - a list of 3+ numbers  -> slider
 *   - a list of 0/1/2 ints -> discrete values
 * The value in the #define is the DEFAULT. / #define
 */

#ifndef SOFTGLOW_CONFIG_GLSL
#define SOFTGLOW_CONFIG_GLSL

/* ------------------------------------------------------------------ */
/* Colour temperature /                                             */
/* 0 = no warm tint, 1 = Softglow's cozy warmth, 2 = very warm           */
/* 0 = 1 = 2 =                                  */
/* ------------------------------------------------------------------ */
#define WARMTH 1.0 // [0.0 0.5 1.0 1.5 2.0]

/* ------------------------------------------------------------------ */
/* Softness /                                                     */
/* Controls how much of the gentle filmic contrast + highlight roll-off  */
/* is mixed in. 0 = flat original, 1 = maximum softening.               */
/* 0 = 1 =                   */
/* ------------------------------------------------------------------ */
#define SOFTNESS 0.65 // [0.0 0.25 0.5 0.65 0.8 1.0]

/* ------------------------------------------------------------------ */
/* Saturation /                                                   */
/* Applied around luminance, so brightness is preserved.                */
/*  1.0 = unchanged /                     */
/* ------------------------------------------------------------------ */
#define SATURATION 1.05 // [0.8 0.9 1.0 1.05 1.15 1.3]

/* ------------------------------------------------------------------ */
/* Glow /                                                        */
/* 0 = off (cheapest), 1 = soft, 2 = dreamy                              */
/* 0 = 1 = 2 =                                       */
/* MUST stay an integer: it is used in "#if GLOW > 0".                   */
/*  "#if GLOW > 0"                                */
/* ------------------------------------------------------------------ */
#define GLOW 1 // [0 1 2]

/* ------------------------------------------------------------------ */
/* Vignette /                                                       */
/* 0 = none, 1 = strong. Very gentle by default.                        */
/* 0 = 1 =                                             */
/* ------------------------------------------------------------------ */
#define VIGNETTE 0.12 // [0.0 0.1 0.12 0.25 0.4 0.6 0.8 1.0]

/* ------------------------------------------------------------------ */
/* Grain /                                                          */
/* Static interleaved-gradient-noise film grain, strongest in midtones. */
/*  IGN  0 =               */
/* ------------------------------------------------------------------ */
#define GRAIN 0.08 // [0.0 0.02 0.05 0.08 0.12 0.2]

#endif /* SOFTGLOW_CONFIG_GLSL */
