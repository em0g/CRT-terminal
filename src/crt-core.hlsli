// CRT-terminal: the look of cool-retro-term, as a pixel shader for Windows Terminal.
//
// The effects are ported from cool-retro-term's shaders (app/shaders/terminal_static.frag,
// terminal_dynamic.vert, terminal_dynamic.frag and terminal_frame.frag),
// Copyright (c) 2013-2026 Filippo Scognamiglio, GPL-3.0-or-later.
// https://github.com/Swordfish90/cool-retro-term
//
// Changes for Windows Terminal: HLSL for its experimental.pixelShaderPath setting; the static,
// frame and dynamic passes run in one pixel shader; the noise comes from a hash shaped like
// cool-retro-term's 512x512 noise texture instead of the image; the bloom is approximated with
// samples around each pixel; there is no burn-in, since the shader sees only the current frame.
//
// A profile file sets the CRT_* values below with #define and then includes this file.

Texture2D shaderTexture : register(t0);
SamplerState samplerState;

cbuffer PixelShaderSettings {
    float  Time;          // seconds
    float  Scale;         // DPI / 96
    float2 Resolution;    // of shaderTexture, in pixels
    float4 Background;
};

// ---- the profile, as in cool-retro-term's profiles (0..1 unless noted) ----
#ifndef CRT_FONT_COLOR
#define CRT_FONT_COLOR float3(1.0, 0.506, 0.0)
#endif
#ifndef CRT_BACKGROUND_COLOR
#define CRT_BACKGROUND_COLOR float3(0.0, 0.0, 0.0)
#endif
#ifndef CRT_FRAME_COLOR
#define CRT_FRAME_COLOR float3(0.812, 0.812, 0.812)
#endif
#ifndef CRT_CHROMA_COLOR
#define CRT_CHROMA_COLOR 0.2
#endif
#ifndef CRT_SATURATION_COLOR
#define CRT_SATURATION_COLOR 0.2
#endif
#ifndef CRT_CONTRAST
#define CRT_CONTRAST 0.8
#endif
#ifndef CRT_BRIGHTNESS
#define CRT_BRIGHTNESS 0.5
#endif
#ifndef CRT_BLOOM
#define CRT_BLOOM 0.6
#endif
#ifndef CRT_FLICKERING
#define CRT_FLICKERING 0.1
#endif
#ifndef CRT_HORIZONTAL_SYNC
#define CRT_HORIZONTAL_SYNC 0.1
#endif
#ifndef CRT_JITTER
#define CRT_JITTER 0.2
#endif
#ifndef CRT_STATIC_NOISE
#define CRT_STATIC_NOISE 0.1
#endif
#ifndef CRT_GLOWING_LINE
#define CRT_GLOWING_LINE 0.2
#endif
#ifndef CRT_RGB_SHIFT
#define CRT_RGB_SHIFT 0.0
#endif
#ifndef CRT_SCREEN_CURVATURE
#define CRT_SCREEN_CURVATURE 0.2
#endif
#ifndef CRT_SCREEN_RADIUS
#define CRT_SCREEN_RADIUS 0.1
#endif
#ifndef CRT_AMBIENT_LIGHT
#define CRT_AMBIENT_LIGHT 0.3
#endif
#ifndef CRT_FRAME_SIZE
#define CRT_FRAME_SIZE 0.1
#endif
#ifndef CRT_FRAME_SHININESS
#define CRT_FRAME_SHININESS 0.3
#endif
// 0 none, 1 scanlines, 2 pixels, 3 sub-pixels, 4 modern (none: for fonts drawn at full resolution)
#ifndef CRT_RASTERIZATION
#define CRT_RASTERIZATION 0
#endif
// The space between the text and the edge of the glass. Windows Terminal puts its own padding
// outside the shader, so the shader makes the space by drawing the terminal a little smaller: the
// mouse then lands a little off near the edges, by up to the margin (about 17 logical pixels at
// 0.3). 0 puts the text against the frame. CRT_EXACT_MOUSE (below) leaves it out.
#ifndef CRT_MARGIN
#define CRT_MARGIN 0.3
#endif
// cool-retro-term makes the whole screen this transparent, from 0.7 (at 0) to 1. Windows Terminal
// shows it as it is only with the profile's opacity at 0, which install.ps1 sets for these profiles:
// with any other value below 100, its own background layer under the shader lets less through.
#ifndef CRT_WINDOW_OPACITY
#define CRT_WINDOW_OPACITY 1.0
#endif

// ---- settings of CRT-terminal itself ----
// The size of one pixel of the emulated screen, in Windows' logical pixels: sets the scale of the
// scanlines and of the glowing line. For a pixel font it is the size of one of the font's pixels:
// the font size in pixels (points * 4/3) divided by the font's height in pixels, as 24 / 8 = 3 for
// an 8-pixel font at 18 points. For other fonts, 1.
#ifndef CRT_VIRTUAL_PIXEL
#define CRT_VIRTUAL_PIXEL 2.0
#endif
// How far the bloom reaches, in logical pixels, and how many samples it takes. Windows Terminal
// draws every frame while the shader animates, so the samples are most of what the shader costs:
// 12 look almost like 24 and cost half as much; fewer save more on a slow graphics card.
#ifndef CRT_BLOOM_RADIUS
#define CRT_BLOOM_RADIUS 10.0
#endif
#ifndef CRT_BLOOM_SAMPLES
#define CRT_BLOOM_SAMPLES 12
#endif
// 1: the noise, flickering, horizontal sync, jitter and glowing line move, and Windows Terminal
// draws the window at the screen's refresh rate all the time. 0: a still picture (the noise
// stays as it is, nothing flickers), and Windows Terminal draws only when the text changes.
#ifndef CRT_ANIMATE
#define CRT_ANIMATE 1
#endif
// Windows Terminal finds the text under the mouse on its own flat grid, and a shader can't change
// that. The curvature, the frame and the margin draw the text closer to the middle, so near the
// edges the mouse selects text up to a few rows away from the text it points at. 1: the text is
// drawn where Windows Terminal has it, and the mouse is exact: a flat screen, without the margin
// and the frame's width (CRT_SCREEN_CURVATURE, CRT_MARGIN and CRT_FRAME_SIZE are left out).
#ifndef CRT_EXACT_MOUSE
#define CRT_EXACT_MOUSE 0
#endif

// ---- helpers, as in cool-retro-term ----
float min2(float2 v) { return min(v.x, v.y); }
float max2(float2 v) { return max(v.x, v.y); }
float prod2(float2 v) { return v.x * v.y; }
float rgb2grey(float3 v) { return dot(v, float3(0.21, 0.72, 0.04)); }
float rand2(float2 v) { return frac(sin(dot(v, float2(12.9898, 78.233))) * 43758.5453); }

float2 distortCoordinates(float2 coords, float curvature, float frameSize) {
    float2 paddedCoords = coords * (1.0 + frameSize * 2.0) - frameSize;
    float2 cc = paddedCoords - 0.5;
    float dist = dot(cc, cc) * curvature;
    return paddedCoords + cc * (1.0 + dist) * dist;
}

// cool-retro-term reads its noise from a 512x512 image of random values (four independent
// channels per texel). The same, made from a hash ("Hash without Sine", Dave Hoskins, MIT).
// It takes the nearest texel, where cool-retro-term filters linearly: a texel is only about two
// screen pixels, so it looks the same, and it costs a quarter.
float4 noiseSource(float2 uv) {
    float4 p4 = frac(floor(uv * 512.0).xyxy * float4(0.1031, 0.1030, 0.0973, 0.1099));
    p4 += dot(p4, p4.wzxy + 33.33);
    return frac((p4.xxyz + p4.yzzw) * p4.zywx);
}

// The margin, as a share of the width and the height; main() sets it.
static float2 gMargin;

// The terminal as Windows Terminal drew it, with the margin around it; black outside.
float2 terminalCoords(float2 uv) { return (uv - 0.5) * (1.0 + 2.0 * gMargin) + 0.5; }
float insideTerminal(float2 t) { float2 s = step(0.0, t) * step(t, 1.0); return s.x * s.y; }

float3 terminalAt(float2 uv) {
    float2 t = terminalCoords(uv);
    return shaderTexture.SampleLevel(samplerState, t, 0).rgb * insideTerminal(t);
}

// cool-retro-term blurs the whole screen for its bloom (FastBlur). Here: Gaussian-weighted samples
// on a spiral, turned a little at every pixel so that the few samples read as grain, not as copies.
// rgb: the blurred picture; a: how much of the blurred area is lit.
float4 bloomAt(float2 uv, float2 pixel, float2 uvPerLogicalPixel) {
    float2 radius = CRT_BLOOM_RADIUS * uvPerLogicalPixel * (1.0 + 2.0 * gMargin);
    float2 center = terminalCoords(uv);
    float turn = rand2(pixel) * 6.2831853;
    float c0 = cos(turn), s0 = sin(turn);
    float4 sum = float4(0.0, 0.0, 0.0, 0.0);
    float weights = 0.0;
    [unroll]
    for (int k = 0; k < CRT_BLOOM_SAMPLES; k++) {
        // the spiral is the same for every pixel: the compiler folds these into constants
        float r = sqrt((k + 0.5) / CRT_BLOOM_SAMPLES);
        float2 dir = float2(cos(k * 2.39996323), sin(k * 2.39996323)) * r;
        float w = exp(-3.0 * r * r);
        float2 t = center + float2(dir.x * c0 - dir.y * s0, dir.x * s0 + dir.y * c0) * radius;
        float3 c = shaderTexture.SampleLevel(samplerState, t, 0).rgb * insideTerminal(t);
        sum += float4(c, max(c.r, max(c.g, c.b))) * w;
        weights += w;
    }
    return sum / weights;
}

// terminal_static.frag: the curved screen, its reflection on the frame, RGB shift and bloom.
float3 staticPass(float2 coords, float2 pixel, float curvature, float frameSize, float bloom, float2 uvPerLogicalPixel) {
    float2 curvatureCoords = distortCoordinates(coords, curvature, frameSize);
    float2 inside = step(0.0, curvatureCoords) - step(1.0, curvatureCoords);
    float shownDraw = max2(inside);
    float isScreen = min2(inside);
    float isReflection = shownDraw - isScreen;
    // cool-retro-term samples outside the screen mirrored, for the reflection on the frame
    float2 txtCoords = 1.0 - abs(1.0 - abs(curvatureCoords));

    float3 txtColor = terminalAt(txtCoords);
    if (CRT_RGB_SHIFT > 0.0) {
        float2 displacement = float2(CRT_RGB_SHIFT * 4.0 * uvPerLogicalPixel.x, 0.0);
        float3 rightColor = terminalAt(txtCoords + displacement);
        float3 leftColor = terminalAt(txtCoords - displacement);
        txtColor.r = leftColor.r * 0.10 + rightColor.r * 0.30 + txtColor.r * 0.60;
        txtColor.g = leftColor.g * 0.20 + rightColor.g * 0.20 + txtColor.g * 0.60;
        txtColor.b = leftColor.b * 0.30 + rightColor.b * 0.10 + txtColor.b * 0.60;
    }

    float3 finalColor = txtColor * shownDraw;

    float4 bloomFull = bloomAt(txtCoords, pixel, uvPerLogicalPixel);
    float3 bloomColor = bloomFull.rgb;
    float bloomAlpha = bloomFull.a;
    finalColor += clamp(bloomColor * isScreen * bloom * bloomAlpha, 0.0, 0.5);
    finalColor /= 1.0 + max(bloom, 0.0);

    float frameShininess = CRT_FRAME_SHININESS * 0.5;
    float3 reflectionColor = lerp(bloomColor * bloomAlpha * 2.0, finalColor, frameShininess * 0.5);
    finalColor = lerp(finalColor, reflectionColor, isReflection);

    finalColor *= lerp(0.5, 1.5, CRT_BRIGHTNESS);
    return saturate(finalColor + (rand2(coords) - 0.5) * 0.025);
}

// The colors the profile's font and background colors become (ApplicationSettings.qml).
float3 saturatedColor() { return lerp(CRT_FONT_COLOR, float3(1.0, 1.0, 1.0), CRT_SATURATION_COLOR * 0.5); }
float3 fontColor() { return lerp(CRT_BACKGROUND_COLOR, saturatedColor(), 0.7 + CRT_CONTRAST * 0.3); }
float3 backgroundColor() { return lerp(saturatedColor(), CRT_BACKGROUND_COLOR, 0.7 + CRT_CONTRAST * 0.3); }

// terminal_frame.frag: the frame around the screen, its shading and the light on the glass.
float roundedRectSdfPixels(float2 p, float2 viewportSize, float radiusPixels) {
    float2 sizePixels = viewportSize;
    float2 centerPixels = 0.5 * viewportSize;
    float2 localPixels = p * viewportSize - centerPixels;
    float2 halfSize = sizePixels * 0.5 - radiusPixels;
    float2 d = abs(localPixels) - halfSize;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - radiusPixels;
}

float4 framePass(float2 staticCoords, float2 viewportSize, float curvature, float frameSize) {
    float2 coords = distortCoordinates(staticCoords, curvature, frameSize);

    float screenRadiusPixels = lerp(4.0, 120.0, CRT_SCREEN_RADIUS);
    float edgeSoftPixels = 1.0;
    float seamWidth = max(screenRadiusPixels, 0.5) / min2(viewportSize);

    float e = min(smoothstep(-seamWidth, seamWidth, coords.x - coords.y),
                  smoothstep(-seamWidth, seamWidth, coords.x - (1.0 - coords.y)));
    float s = min(smoothstep(-seamWidth, seamWidth, coords.y - coords.x),
                  smoothstep(-seamWidth, seamWidth, coords.x - (1.0 - coords.y)));
    float w = min(smoothstep(-seamWidth, seamWidth, coords.y - coords.x),
                  smoothstep(-seamWidth, seamWidth, (1.0 - coords.x) - coords.y));
    float n = min(smoothstep(-seamWidth, seamWidth, coords.x - coords.y),
                  smoothstep(-seamWidth, seamWidth, (1.0 - coords.x) - coords.y));

    float distPixels = roundedRectSdfPixels(coords, viewportSize, screenRadiusPixels);
    float frameShadow = e * 0.66 + w * 0.66 + n * 0.33 + s;
    frameShadow *= smoothstep(0.0, edgeSoftPixels * 5.0, distPixels);

    float frameShininess = CRT_FRAME_SHININESS * 0.5;
    float frameAlpha = 1.0 - frameShininess * 0.4;

    // TerminalFrame.qml: the frame's color, lit by the screen
    float3 staticFrame = CRT_FRAME_COLOR + 0.1;
    float3 light = lerp(fontColor(), backgroundColor(), 0.2);
    float3 frameColor = lerp(light * 0.2, staticFrame, 0.125 + 0.750 * CRT_AMBIENT_LIGHT);

    float inScreen = smoothstep(0.0, edgeSoftPixels, -distPixels);
    float alpha = lerp(frameAlpha, lerp(0.0, 0.3, CRT_AMBIENT_LIGHT), inScreen);
    float glass = saturate(CRT_AMBIENT_LIGHT * sqrt(max(prod2(coords * (1.0 - coords.yx)) * 25.0, 0.0)) * inScreen);
    float3 frameTint = frameColor * frameShadow;
    float noise = rand2(staticCoords * viewportSize) - 0.5;
    frameTint = saturate(frameTint + noise * 0.04);
    float3 color = lerp(frameTint, float3(glass, glass, glass), inScreen);

    return float4(color, alpha);
}

// terminal_dynamic.frag
float3 applyRasterization(float2 screenCoords, float3 texel, float2 virtualRes, float intensity) {
#if CRT_RASTERIZATION == 0 || CRT_RASTERIZATION == 4
    return texel;
#else
    if (intensity <= 0.0) return texel;
    const float INTENSITY = 0.30;
    const float BRIGHTBOOST = 0.30;
#if CRT_RASTERIZATION == 1
    float3 pixelHigh = ((1.0 + BRIGHTBOOST) - (0.2 * texel)) * texel;
    float3 pixelLow  = ((1.0 - INTENSITY) + (0.1 * texel)) * texel;
    float2 coords = frac(screenCoords * virtualRes) * 2.0 - 1.0;
    float mask = 1.0 - abs(coords.y);
    return lerp(texel, lerp(pixelLow, pixelHigh, mask), intensity);
#elif CRT_RASTERIZATION == 2
    float3 pixelHigh = ((1.0 + BRIGHTBOOST) - (0.2 * texel)) * texel;
    float3 pixelLow  = ((1.0 - INTENSITY) + (0.1 * texel)) * texel;
    float2 coords = frac(screenCoords * virtualRes) * 2.0 - 1.0;
    coords = coords * coords;
    float mask = 1.0 - coords.x - coords.y;
    return lerp(texel, lerp(pixelLow, pixelHigh, mask), intensity);
#else
    const float SUBPIXELS = 3.0;
    float3 offsets = 3.141592654 * float3(0.5, 0.5 - 2.0 / 3.0, 0.5 - 4.0 / 3.0);
    float2 omega = 3.141592654 * 2.0 * virtualRes;
    float2 angle = screenCoords * omega;
    float3 xfactors = (SUBPIXELS + sin(angle.x + offsets)) / (SUBPIXELS + 1.0);
    float3 result = texel * xfactors;
    float3 pixelHigh = ((1.0 + BRIGHTBOOST) - (0.2 * result)) * result;
    float3 pixelLow  = ((1.0 - INTENSITY) + (0.1 * result)) * result;
    float2 coords = frac(screenCoords * virtualRes) * 2.0 - 1.0;
    float mask = 1.0 - abs(coords.y);
    return lerp(texel, lerp(pixelLow, pixelHigh, mask), intensity);
#endif
#endif
}

float randomPass(float2 coords, float virtualHeight, float time) {
    return frac(smoothstep(-120.0, 0.0, coords.y - (virtualHeight + 120.0) * frac(time * 0.15)));
}

float3 convertWithChroma(float3 inColor) {
    float3 font = fontColor();
    float3 back = backgroundColor();
    float grey = rgb2grey(inColor);
    if (CRT_CHROMA_COLOR > 0.0) {
        float3 foregroundColor = lerp(font, inColor * font / max(grey, 0.0001), CRT_CHROMA_COLOR);
        return lerp(back, foregroundColor, grey);
    }
    return lerp(back, font, grey);
}

float4 main(float4 pos : SV_POSITION, float2 tex : TEXCOORD) : SV_TARGET
{
    float2 resolution = max(Resolution, float2(1.0, 1.0));
    float2 viewportSize = resolution / max(Scale, 0.01);           // logical pixels
    float2 uvPerLogicalPixel = 1.0 / viewportSize;
    float2 virtualRes = viewportSize / CRT_VIRTUAL_PIXEL;

    // ApplicationSettings.qml: the margin in logical pixels, with room for the rounded corners
    float marginPixels = lerp(1.0, 40.0, CRT_MARGIN) + (1.0 - 0.70710678) * lerp(4.0, 120.0, CRT_SCREEN_RADIUS);
    gMargin = marginPixels / viewportSize;

    // Geometry.cs / TerminalContainer.qml: the curvature and frame keep their look at any window size
    float normalizedWindowScale = 1024.0 / (0.5 * viewportSize.x + 0.5 * viewportSize.y);
    float curvature = CRT_SCREEN_CURVATURE * 0.6 * normalizedWindowScale;
    float frameSize = CRT_FRAME_SIZE * 0.05 * normalizedWindowScale;
#if CRT_EXACT_MOUSE
    // the text where Windows Terminal has it: nothing moves it from its place
    gMargin = float2(0.0, 0.0);
    curvature = 0.0;
    frameSize = 0.0;
#endif
    float bloom = CRT_BLOOM * 2.5;
    float bloomScale = 1.0 + max(bloom, 0.0);

    // terminal_dynamic.vert: what changes once per frame
#if CRT_ANIMATE
    float time = Time;
    float4 initialNoiseTexel = noiseSource(float2(frac(time / 2.048), frac(time / 1048.576)));
    float brightness = 1.0 + (initialNoiseTexel.g - 0.5) * CRT_FLICKERING;
    float horizontalSyncStrength = lerp(0.05, 0.35, CRT_HORIZONTAL_SYNC);
    float randval = horizontalSyncStrength - initialNoiseTexel.r;
    float distortionScale = step(0.0, randval) * randval * horizontalSyncStrength * CRT_HORIZONTAL_SYNC;
    float distortionFreq = lerp(4.0, 40.0, initialNoiseTexel.g);
#else
    // Time is never read, so Windows Terminal does not draw continuously
    float time = 0.0;
    float brightness = 1.0;
    float distortionScale = 0.0;
    float distortionFreq = 0.0;
#endif

    // terminal_dynamic.frag
    float2 cc = 0.5 - tex;
    float distanceToCenter = length(cc);

    float2 staticCoords = distortCoordinates(tex, curvature, frameSize);
    float2 coords = tex;
    coords.x += sin((coords.y + time) * distortionFreq) * distortionScale;

    float2 scaleNoiseSize = viewportSize * 0.75 / 512.0;
    float4 noiseTexel = noiseSource(scaleNoiseSize * coords + float2(frac(time / 0.051), frac(time / 0.237)));

    float2 jitterDisplacement = float2(0.007, 0.002) * CRT_JITTER;
    float2 txtCoords = coords + (noiseTexel.ba - 0.5) * jitterDisplacement * CRT_JITTER;

    float color = 0.0001;
    color += noiseTexel.a * CRT_STATIC_NOISE * (1.0 - distanceToCenter * 1.3);
    color += randomPass(coords * virtualRes, virtualRes.y, time) * CRT_GLOWING_LINE * 0.2;

    float4 frame = framePass(tex, viewportSize, curvature, frameSize);
    color *= 1.0 - frame.a;

    float3 txtColor = staticPass(txtCoords, pos.xy, curvature, frameSize, bloom, uvPerLogicalPixel) * bloomScale;
    txtColor += color;
    // cool-retro-term's virtual screen includes the margin; here the scanlines follow the terminal's
    // own pixels, so that they line up with the rows of a pixel font
    float density = CRT_VIRTUAL_PIXEL * max(Scale, 0.01);
    txtColor = applyRasterization(terminalCoords(staticCoords), txtColor, virtualRes, smoothstep(2.0, 4.0, density));

    float3 finalColor = convertWithChroma(txtColor) * brightness;
    finalColor = lerp(finalColor, frame.rgb, frame.a);
    // TerminalContainer.qml; Windows Terminal takes the color premultiplied by the alpha
    float alpha = CRT_WINDOW_OPACITY * 0.3 + 0.7;
    return float4(finalColor * alpha, alpha);
}
