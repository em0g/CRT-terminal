// CRT-terminal: cool-retro-term's "Monochrome Green" profile for Windows Terminal.
// The values are the profile's own, from cool-retro-term's ApplicationSettings.qml.
// Copyright (c) 2013-2026 Filippo Scognamiglio, GPL-3.0-or-later.
//
// The font: DepartureMono Nerd Font Mono, 16.5 points (install.ps1 sets it in the profile).
// CRT-terminal Settings changes these values and shows them in Windows Terminal at once.
// settings: {"burnIn":0.3,"fontWidth":1,"lineSpacing":0.1,"blinkingCursor":false,"fontName":"DEPARTURE_MONO_SCALED","fontSource":0}

#define CRT_FONT_COLOR        float3(0.047, 0.800, 0.408)   // #0ccc68
#define CRT_BACKGROUND_COLOR  float3(0.000, 0.000, 0.000)   // #000000
#define CRT_FRAME_COLOR       float3(0.831, 0.831, 0.831)   // #d4d4d4
#define CRT_CHROMA_COLOR      0.0
#define CRT_SATURATION_COLOR  0.0
#define CRT_CONTRAST          0.8
#define CRT_BRIGHTNESS        0.5
#define CRT_BLOOM             0.5
#define CRT_FLICKERING        0.1
#define CRT_HORIZONTAL_SYNC   0.1
#define CRT_JITTER            0.2
#define CRT_STATIC_NOISE      0.1
#define CRT_GLOWING_LINE      0.2
#define CRT_RGB_SHIFT         0.0
#define CRT_SCREEN_CURVATURE  0.3
#define CRT_SCREEN_RADIUS     0.2
#define CRT_AMBIENT_LIGHT     0.3
#define CRT_FRAME_SIZE        0.1
#define CRT_FRAME_SHININESS   0.1
#define CRT_RASTERIZATION     0
#define CRT_MARGIN            0.3
#define CRT_WINDOW_OPACITY    1.0

// CRT-terminal's own: see crt-core.hlsli
#define CRT_VIRTUAL_PIXEL     2.0   // 22 pixels / the font's 11

#include "crt-core.hlsli"
