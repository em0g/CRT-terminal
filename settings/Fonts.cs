// The fonts: those CRT-terminal installs (cool-retro-term's, under the names Windows Terminal finds
// them by), and the fixed-pitch fonts of Windows.
using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;

namespace CrtTerminal
{
    internal sealed class FontEntry
    {
        public string Id;       // cool-retro-term's fontName, e.g. TERMINESS_SCALED; the family for a font of Windows
        public string Text;     // the name shown
        public string Face;     // the family Windows Terminal finds it by
        public int Grid;        // the height of a pixel font in its own pixels; 0 for a font drawn at full resolution
        public bool IsSystem;

        public bool LowResolution => Grid > 0;
        public override string ToString() => Text;
    }

    internal static class Fonts
    {
        public const int ModernRasterization = 4;

        /// <summary>cool-retro-term's fonts that CRT-terminal installs (fonts\README.md).</summary>
        public static readonly FontEntry[] Bundled =
        {
            new FontEntry { Id = "TERMINESS_SCALED", Text = "Terminess", Face = "Terminess Nerd Font Mono", Grid = 12 },
            new FontEntry { Id = "BIGBLUE_TERMINAL_SCALED", Text = "BigBlue Terminal", Face = "BigBlueTerm437 Nerd Font Mono", Grid = 12 },
            new FontEntry { Id = "COMMODORE_PET_SCALED", Text = "Commodore PET", Face = "Pet Me", Grid = 8 },
            new FontEntry { Id = "APPLE_II_SCALED", Text = "Apple ][", Face = "Print Char 21", Grid = 8 },
            new FontEntry { Id = "ATARI_400_SCALED", Text = "Atari 400-800", Face = "Atari Classic Chunky", Grid = 8 },
            new FontEntry { Id = "COMMODORE_64_SCALED", Text = "Commodore 64", Face = "Pet Me 64", Grid = 8 },
            new FontEntry { Id = "IBM_VGA_8x16", Text = "IBM VGA 8x16", Face = "PxPlus IBM VGA 8x16", Grid = 16 },
            new FontEntry { Id = "DEPARTURE_MONO_SCALED", Text = "Departure Mono", Face = "DepartureMono Nerd Font Mono", Grid = 11 },
            new FontEntry { Id = "TERMINESS", Text = "Terminess", Face = "Terminess Nerd Font Mono" },
            new FontEntry { Id = "HACK", Text = "Hack", Face = "Hack Nerd Font Mono" },
            new FontEntry { Id = "FIRA_CODE", Text = "Fira Code", Face = "FiraCode Nerd Font Mono" },
            new FontEntry { Id = "IOSEVKA", Text = "Iosevka", Face = "IosevkaTerm Nerd Font Mono" },
            new FontEntry { Id = "JETBRAINS_MONO", Text = "JetBrains Mono", Face = "JetBrainsMono Nerd Font Mono" },
            new FontEntry { Id = "IBM_3278", Text = "IBM 3278", Face = "3270 Nerd Font Mono" },
        };

        static List<FontEntry> system;

        /// <summary>The fixed-pitch TrueType and OpenType fonts of Windows, without CRT-terminal's.</summary>
        public static IReadOnlyList<FontEntry> Installed
        {
            get
            {
                if (system != null) return system;
                var bundledFaces = new HashSet<string>(Bundled.Select(f => f.Face), StringComparer.OrdinalIgnoreCase);
                system = SystemMonospaceFamilies()
                    .Where(f => !bundledFaces.Contains(f))
                    .Select(f => new FontEntry { Id = f, Text = f, Face = f, IsSystem = true })
                    .ToList();
                return system;
            }
        }

        /// <summary>The fonts the settings offer for a source and a rasterization, as cool-retro-term filters them.</summary>
        public static List<FontEntry> Filtered(int fontSource, int rasterization)
        {
            if (fontSource != 0) return Installed.ToList();
            bool modern = rasterization == ModernRasterization;
            return Bundled.Where(f => modern == !f.LowResolution).ToList();
        }

        /// <summary>The font a profile means: by cool-retro-term's fontName, else by the face Windows Terminal uses.</summary>
        public static FontEntry For(Profile look, string face)
        {
            if (look.FontSource == 0)
            {
                var byId = Bundled.FirstOrDefault(f => f.Id == look.FontName);
                if (byId != null && string.Equals(byId.Face, face, StringComparison.OrdinalIgnoreCase)) return byId;
            }
            bool lowRes = look.Rasterization != ModernRasterization;
            var byFace = Bundled.Where(f => string.Equals(f.Face, face, StringComparison.OrdinalIgnoreCase))
                .OrderBy(f => f.LowResolution == lowRes ? 0 : 1).FirstOrDefault();
            if (byFace != null) return byFace;
            return Installed.FirstOrDefault(f => string.Equals(f.Face, face, StringComparison.OrdinalIgnoreCase))
                ?? new FontEntry { Id = face, Text = face, Face = face, IsSystem = true };
        }

        /// <summary>The font for a profile from cool-retro-term: its own, or one like it.</summary>
        public static FontEntry ForImport(Profile look)
        {
            if (look.FontSource != 0)
            {
                var sys = Installed.FirstOrDefault(f => string.Equals(f.Id, look.FontName, StringComparison.OrdinalIgnoreCase));
                if (sys != null) return sys;
            }
            var own = Bundled.FirstOrDefault(f => f.Id == look.FontName);
            if (own != null) return own;
            // a font CRT-terminal does not have: Terminess at the same resolution
            bool modern = look.Rasterization == ModernRasterization || look.FontSource != 0;
            return Bundled.First(f => f.Id == (modern ? "TERMINESS" : "TERMINESS_SCALED"));
        }

        /// <summary>The size of a pixel of the emulated screen, in logical pixels: for a pixel font, one of its pixels.</summary>
        public static double VirtualPixel(FontEntry f, double points) =>
            f != null && f.LowResolution ? Math.Round(points * 4 / 3 / f.Grid, 4) : 1.0;

        // ------------------------------------------------------------------ GDI

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct LOGFONT
        {
            public int lfHeight, lfWidth, lfEscapement, lfOrientation, lfWeight;
            public byte lfItalic, lfUnderline, lfStrikeOut, lfCharSet, lfOutPrecision, lfClipPrecision, lfQuality, lfPitchAndFamily;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string lfFaceName;
        }

        delegate int EnumFontProc(ref LOGFONT lf, IntPtr tm, uint fontType, IntPtr lParam);

        [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr hdc);
        [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr hdc);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)]
        static extern int EnumFontFamiliesExW(IntPtr hdc, ref LOGFONT lf, EnumFontProc proc, IntPtr lParam, uint flags);

        static List<string> SystemMonospaceFamilies()
        {
            var result = new List<string>();
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero);
            try
            {
                var lf = new LOGFONT { lfCharSet = 1 /* DEFAULT_CHARSET */, lfFaceName = "" };
                var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                EnumFontProc proc = (ref LOGFONT f, IntPtr tm, uint type, IntPtr l) =>
                {
                    string face = f.lfFaceName;
                    // fixed pitch, TrueType or OpenType, and not a vertical (@) font
                    if ((f.lfPitchAndFamily & 0x3) == 1 && (type & 4) != 0 && !face.StartsWith("@") && seen.Add(face))
                        result.Add(face);
                    return 1;
                };
                EnumFontFamiliesExW(dc, ref lf, proc, IntPtr.Zero, 0);
                GC.KeepAlive(proc);
            }
            finally { DeleteDC(dc); }
            result.Sort(StringComparer.OrdinalIgnoreCase);
            return result;
        }
    }
}
