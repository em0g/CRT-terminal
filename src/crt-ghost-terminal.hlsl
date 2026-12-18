// CRT-terminal: cool-retro-term's "Ghost Terminal" profile for Windows Terminal.
// The values are the profile's own, from cool-retro-term's ApplicationSettings.qml.
// Copyright (c) 2013-2026 Filippo Scognamiglio, GPL-3.0-or-later.
//
// The font: JetBrainsMono Nerd Font Mono, 18 points (install.ps1 sets it in the profile).
// CRT-terminal Settings changes these values and shows them in Windows Terminal at once.
// settings: {"burnIn":0.2,"fontWidth":1,"lineSpacing":0.1,"blinkingCursor":false,"fontName":"JETBRAINS_MONO","fontSource":0}

#define CRT_FONT_COLOR        float3(0.651, 0.702, 0.753)   // #a6b3c0
#define CRT_BACKGROUND_COLOR  float3(0.043, 0.063, 0.078)   // #0b1014
#define CRT_FRAME_COLOR       float3(0.655, 0.655, 0.655)   // #a7a7a7
#define CRT_CHROMA_COLOR      0.0
#define CRT_SATURATION_COLOR  0.0
#define CRT_CONTRAST          0.5
#define CRT_BRIGHTNESS        0.6
#define CRT_BLOOM             0.3
#define CRT_FLICKERING        0.0
#define CRT_HORIZONTAL_SYNC   0.0
#define CRT_JITTER            0.0
#define CRT_STATIC_NOISE      0.1
#define CRT_GLOWING_LINE      0.1
#define CRT_RGB_SHIFT         0.0
#define CRT_SCREEN_CURVATURE  0.0
#define CRT_SCREEN_RADIUS     0.0
#define CRT_AMBIENT_LIGHT     0.3
#define CRT_FRAME_SIZE        0.0
#define CRT_FRAME_SHININESS   0.2
#define CRT_RASTERIZATION     4
#define CRT_MARGIN            0.1
#define CRT_WINDOW_OPACITY    0.7

// CRT-terminal's own: see crt-core.hlsli
#define CRT_VIRTUAL_PIXEL     1.0

#include "crt-core.hlsli"
