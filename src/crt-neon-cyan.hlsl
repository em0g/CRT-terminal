// CRT-terminal: cool-retro-term's "Neon Cyan" profile for Windows Terminal.
// The values are the profile's own, from cool-retro-term's ApplicationSettings.qml.
// Copyright (c) 2013-2026 Filippo Scognamiglio, GPL-3.0-or-later.
//
// The font: IosevkaTerm Nerd Font Mono, 18 points (install.ps1 sets it in the profile).
// CRT-terminal Settings changes these values and shows them in Windows Terminal at once.
// settings: {"burnIn":0.1,"fontWidth":1,"lineSpacing":0.1,"blinkingCursor":false,"fontName":"IOSEVKA","fontSource":0}

#define CRT_FONT_COLOR        float3(0.322, 0.969, 1.000)   // #52f7ff
#define CRT_BACKGROUND_COLOR  float3(0.000, 0.063, 0.094)   // #001018
#define CRT_FRAME_COLOR       float3(0.765, 0.765, 0.765)   // #c3c3c3
#define CRT_CHROMA_COLOR      1.0
#define CRT_SATURATION_COLOR  0.6
#define CRT_CONTRAST          0.9
#define CRT_BRIGHTNESS        0.6
#define CRT_BLOOM             0.6
#define CRT_FLICKERING        0.1
#define CRT_HORIZONTAL_SYNC   0.0
#define CRT_JITTER            0.1
#define CRT_STATIC_NOISE      0.1
#define CRT_GLOWING_LINE      0.2
#define CRT_RGB_SHIFT         0.0
#define CRT_SCREEN_CURVATURE  0.0
#define CRT_SCREEN_RADIUS     0.0
#define CRT_AMBIENT_LIGHT     0.1
#define CRT_FRAME_SIZE        0.0
#define CRT_FRAME_SHININESS   0.2
#define CRT_RASTERIZATION     4
#define CRT_MARGIN            0.1
#define CRT_WINDOW_OPACITY    0.8

// CRT-terminal's own: see crt-core.hlsli
#define CRT_VIRTUAL_PIXEL     1.0

#include "crt-core.hlsli"
