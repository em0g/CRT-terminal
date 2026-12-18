// CRT-terminal: cool-retro-term's "Commodore 64" profile for Windows Terminal.
// The values are the profile's own, from cool-retro-term's ApplicationSettings.qml.
// Copyright (c) 2013-2026 Filippo Scognamiglio, GPL-3.0-or-later.
//
// The font: Pet Me 64, 18 points (install.ps1 sets it in the profile).
// CRT-terminal Settings changes these values and shows them in Windows Terminal at once.
// settings: {"burnIn":0.1,"fontWidth":1,"lineSpacing":0.1,"blinkingCursor":false,"fontName":"COMMODORE_64_SCALED","fontSource":0}

#define CRT_FONT_COLOR        float3(0.663, 0.655, 1.000)   // #a9a7ff
#define CRT_BACKGROUND_COLOR  float3(0.231, 0.231, 0.561)   // #3b3b8f
#define CRT_FRAME_COLOR       float3(0.600, 0.600, 0.600)   // #999999
#define CRT_CHROMA_COLOR      0.0
#define CRT_SATURATION_COLOR  0.0
#define CRT_CONTRAST          0.7
#define CRT_BRIGHTNESS        0.6
#define CRT_BLOOM             0.4
#define CRT_FLICKERING        0.1
#define CRT_HORIZONTAL_SYNC   0.0
#define CRT_JITTER            0.0
#define CRT_STATIC_NOISE      0.1
#define CRT_GLOWING_LINE      0.1
#define CRT_RGB_SHIFT         0.0
#define CRT_SCREEN_CURVATURE  0.5
#define CRT_SCREEN_RADIUS     0.1
#define CRT_AMBIENT_LIGHT     0.4
#define CRT_FRAME_SIZE        0.5
#define CRT_FRAME_SHININESS   0.0
#define CRT_RASTERIZATION     1
#define CRT_MARGIN            0.3
#define CRT_WINDOW_OPACITY    1.0

// CRT-terminal's own: see crt-core.hlsli
#define CRT_VIRTUAL_PIXEL     3.0   // 24 pixels / the font's 8

#include "crt-core.hlsli"
