// The CRT-terminal profiles as install.ps1 installed them in Windows Terminal's fragment folder:
// crt-terminal.json with the profiles, and one shader file with the values of each.
//
// Windows Terminal compiles a profile's shader again only when the profile's shader path changes,
// and it reads the fragments again only when its settings.json changes. So to show new values at
// once, they are written to the profile's file, the path in crt-terminal.json switches between
// lower and upper case (the same file), and settings.json gets a new time stamp (its content is
// not touched).
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace CrtTerminal
{
    /// <summary>One CRT-terminal profile of Windows Terminal.</summary>
    internal sealed class TerminalProfile
    {
        public string Name;          // without "CRT-terminal ( )"
        public string ValuesFile;    // the file with its values in the fragment folder, e.g. crt-default-amber.hlsl
        public BuiltinProfile Builtin; // one of cool-retro-term's, or null for one made here
        public bool Edited;          // its file is CRT-terminal Settings' (install.ps1 keeps it)
        public string Face;
        public double Size;
        public string Commandline;   // null: the one install.ps1 gives
        public Profile Look = new Profile();
        public bool Animate = true;
        public int BloomSamples = 12;
        public bool ExactMouse;      // a flat screen, with the text where Windows Terminal has it
        public JsonObject Node;      // its entry in crt-terminal.json

        public FontEntry Font => Fonts.For(Look, Face);

        /// <summary>Installed with install.ps1 -Still: its shader includes its values with nothing moving.</summary>
        public bool Still => ((string)Node?[Fragment.ShaderKey] ?? "").ToLowerInvariant().EndsWith("-still.hlsl");

        public override string ToString() => Name + (Builtin != null && Edited ? "  (changed)" : "");
    }

    /// <summary>A line of src\profiles.csv: one of cool-retro-term's profiles as install.ps1 installs it.</summary>
    internal sealed class BuiltinProfile
    {
        public string Name, Shader, Face;
        public double Size;
    }

    internal sealed class Fragment
    {
        public const string Prefix = "CRT-terminal (";
        public const string EditedMark = "// Edited with CRT-terminal Settings.";
        public const string ShaderKey = "experimental.pixelShaderPath";

        public static string Folder => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Microsoft", "Windows Terminal", "Fragments", "CRT-terminal");
        static string JsonPath => Path.Combine(Folder, "crt-terminal.json");

        public readonly List<TerminalProfile> Profiles = new List<TerminalProfile>();
        JsonObject root;
        JsonArray nodes;
        string defaultCommandline;
        DateTime stamp;   // crt-terminal.json's time when it was last read or written here

        /// <summary>crt-terminal.json was written by something else, install.ps1 for one, since it was read here.</summary>
        public bool ChangedOutside
        {
            get
            {
                try { return File.GetLastWriteTimeUtc(JsonPath) != stamp; }
                catch (IOException) { return false; }
            }
        }

        /// <summary>The command line a profile starts, as Windows Terminal has it.</summary>
        public string CommandlineOf(TerminalProfile p) => p.Commandline ?? defaultCommandline ?? (string)p.Node["commandline"];

        public static readonly IReadOnlyList<BuiltinProfile> Builtins = ReadBuiltins();

        public static Fragment Load()
        {
            if (!File.Exists(JsonPath))
                throw new Exception("CRT-terminal's profiles are not installed in Windows Terminal.\n\nRun install.ps1 first.");
            var f = new Fragment();
            f.stamp = File.GetLastWriteTimeUtc(JsonPath);
            f.root = JsonNode.Parse(File.ReadAllText(JsonPath)) as JsonObject ?? throw new Exception("crt-terminal.json is not what install.ps1 writes.");
            f.nodes = f.root["profiles"] as JsonArray ?? throw new Exception("crt-terminal.json has no profiles.");
            foreach (var n in f.nodes)
            {
                if (n is not JsonObject node) continue;
                string name = (string)node["name"] ?? "";
                string path = (string)node[ShaderKey];
                if (path == null || !name.StartsWith(Prefix) || !name.EndsWith(")")) continue;
                var p = new TerminalProfile
                {
                    Name = name.Substring(Prefix.Length, name.Length - Prefix.Length - 1),
                    ValuesFile = ValuesFileOf(path),
                    Node = node,
                };
                p.Builtin = Builtins.FirstOrDefault(b => string.Equals(b.Shader, p.ValuesFile, StringComparison.OrdinalIgnoreCase));
                if (node["font"] is JsonObject font)
                {
                    p.Face = (string)font["face"];
                    p.Size = Profile.Num(font, "size", 12);
                }
                p.Face ??= p.Builtin?.Face ?? "Terminess Nerd Font Mono";
                if (p.Size <= 0) p.Size = p.Builtin?.Size ?? 18;
                string file = Path.Combine(Folder, p.ValuesFile);
                if (!File.Exists(file)) continue;
                ShaderFile.Read(File.ReadAllText(file), p);
                f.Profiles.Add(p);
            }
            if (f.Profiles.Count == 0) throw new Exception("crt-terminal.json has no CRT-terminal profiles. Run install.ps1 again.");
            // the command line install.ps1 gives the profiles: that of a profile with none of its own
            f.defaultCommandline = f.Profiles.Where(p => p.Commandline == null).Select(p => (string)p.Node["commandline"]).FirstOrDefault(c => c != null);
            return f;
        }

        /// <summary>The file with a profile's values: the path without its folder, and without "-still" (install.ps1 -Still).</summary>
        static string ValuesFileOf(string path)
        {
            string file = Path.GetFileName(path).ToLowerInvariant();
            if (file.EndsWith("-still.hlsl")) file = file.Substring(0, file.Length - "-still.hlsl".Length) + ".hlsl";
            return file;
        }

        // ------------------------------------------------------------------ saving

        /// <summary>Writes a profile's values to its file.</summary>
        public void SaveValues(TerminalProfile p)
        {
            WriteFile(Path.Combine(Folder, p.ValuesFile), ShaderFile.Write(p));
            p.Edited = true;
            // a new spelling of the path makes Windows Terminal compile the shader again
            string path = (string)p.Node[ShaderKey] ?? p.ValuesFile;
            p.Node[ShaderKey] = path == path.ToLowerInvariant() ? path.ToUpperInvariant() : path.ToLowerInvariant();
        }

        /// <summary>Writes crt-terminal.json with every profile's font, opacity and command line, and has Windows Terminal read it.</summary>
        public void SaveJson()
        {
            foreach (var p in Profiles)
            {
                p.Node["name"] = Prefix + p.Name + ")";
                var font = p.Node["font"] as JsonObject ?? new JsonObject();
                font["face"] = p.Face;
                font["size"] = Math.Round(p.Size, 2);
                p.Node["font"] = font;
                // cool-retro-term's window opacity needs the profile's opacity at 0 (see install.ps1)
                p.Node["opacity"] = p.Look.WindowOpacity < 1 ? 0 : 100;
                string command = p.Commandline ?? defaultCommandline;
                if (command != null) p.Node["commandline"] = command;
            }
            WriteFile(JsonPath, root.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
            stamp = File.GetLastWriteTimeUtc(JsonPath);
            Terminal.ReloadSettings();
        }

        /// <summary>Puts one of cool-retro-term's profiles back as install.ps1 installs it.</summary>
        public void Reset(TerminalProfile p)
        {
            if (p.Builtin == null) return;
            string text = DefaultValues(p.Builtin.Shader);
            WriteFile(Path.Combine(Folder, p.ValuesFile), text);
            p.Look = new Profile();
            p.Animate = true;
            p.BloomSamples = 12;
            p.ExactMouse = false;
            p.Commandline = null;
            ShaderFile.Read(text, p);
            p.Edited = false;
            p.Face = p.Builtin.Face;
            p.Size = p.Builtin.Size;
            string path = (string)p.Node[ShaderKey] ?? p.ValuesFile;
            p.Node[ShaderKey] = path == path.ToLowerInvariant() ? path.ToUpperInvariant() : path.ToLowerInvariant();
            SaveJson();
        }

        /// <summary>A new profile, made from another one or from cool-retro-term's values.</summary>
        public TerminalProfile Add(string name, TerminalProfile like, Profile look, FontEntry font, double size)
        {
            name = UniqueName(name);
            var template = like ?? Profiles[0];
            var p = new TerminalProfile
            {
                Name = name,
                ValuesFile = UniqueFile(name),
                Face = font.Face,
                Size = size,
                Commandline = like?.Commandline,
                Look = look.Clone(),
                Animate = like?.Animate ?? true,
                BloomSamples = like?.BloomSamples ?? 12,
                ExactMouse = like?.ExactMouse ?? false,
                Node = template.Node.DeepClone().AsObject(),
            };
            p.Node.Remove("guid");
            p.Node["name"] = Prefix + name + ")";
            if (template.Still)
            {
                string still = p.ValuesFile.Substring(0, p.ValuesFile.Length - ".hlsl".Length) + "-still.hlsl";
                WriteFile(Path.Combine(Folder, still), $"// Made by CRT-terminal Settings: {name}, standing still (install.ps1 -Still).\n#define CRT_ANIMATE 0\n#include \"{p.ValuesFile}\"\n");
                p.Node[ShaderKey] = still;
            }
            else p.Node[ShaderKey] = p.ValuesFile;
            Profiles.Add(p);
            nodes.Add(p.Node);
            WriteFile(Path.Combine(Folder, p.ValuesFile), ShaderFile.Write(p));
            p.Edited = true;
            SaveJson();
            return p;
        }

        /// <summary>Removes a profile made here.</summary>
        public void Remove(TerminalProfile p)
        {
            if (p.Builtin != null) return;
            Profiles.Remove(p);
            nodes.Remove(p.Node);
            string still = p.ValuesFile.Substring(0, p.ValuesFile.Length - ".hlsl".Length) + "-still.hlsl";
            foreach (string f in new[] { p.ValuesFile, still })
            {
                string path = Path.Combine(Folder, f);
                if (File.Exists(path)) File.Delete(path);
            }
            SaveJson();
        }

        string UniqueName(string name)
        {
            name = Regex.Replace(name.Trim(), @"[\r\n\t]", " ");
            if (name.Length == 0) name = "Profile";
            string candidate = name;
            for (int i = 2; Profiles.Any(p => string.Equals(p.Name, candidate, StringComparison.OrdinalIgnoreCase)); i++)
                candidate = name + " " + i;
            return candidate;
        }

        string UniqueFile(string name)
        {
            string slug = Regex.Replace(name.ToLowerInvariant(), "[^a-z0-9]+", "-").Trim('-');
            if (slug.Length == 0) slug = "profile";
            if (slug.Length > 40) slug = slug.Substring(0, 40).Trim('-');
            string file = $"crt-custom-{slug}.hlsl";
            for (int i = 2; File.Exists(Path.Combine(Folder, file)) || Profiles.Any(p => p.ValuesFile == file); i++)
                file = $"crt-custom-{slug}-{i}.hlsl";
            return file;
        }

        /// <summary>Writes a file in one step, so Windows Terminal never reads half of it.</summary>
        static void WriteFile(string path, string text)
        {
            string temp = path + ".tmp";
            File.WriteAllText(temp, text, new UTF8Encoding(false));
            for (int attempt = 0; ; attempt++)
            {
                try
                {
                    File.Move(temp, path, true);
                    return;
                }
                catch (IOException) when (attempt < 10)
                {
                    // Windows Terminal may be reading it right now
                    System.Threading.Thread.Sleep(20);
                }
            }
        }

        // ------------------------------------------------------------------ cool-retro-term's profiles

        static IReadOnlyList<BuiltinProfile> ReadBuiltins()
        {
            var list = new List<BuiltinProfile>();
            using var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("profiles.csv");
            using var r = new StreamReader(s);
            r.ReadLine();   // Name,Shader,Face,Font,Size
            string line;
            while ((line = r.ReadLine()) != null)
            {
                var f = line.Split(',');
                if (f.Length < 5) continue;
                list.Add(new BuiltinProfile { Name = f[0], Shader = f[1], Face = f[2], Size = double.Parse(f[4], CultureInfo.InvariantCulture) });
            }
            return list;
        }

        public static string DefaultValues(string shader)
        {
            using var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("shaders." + shader);
            using var r = new StreamReader(s);
            return r.ReadToEnd().Replace("\r\n", "\n");
        }
    }

    /// <summary>A profile's shader file: cool-retro-term's values as #defines, and a settings line.</summary>
    internal static class ShaderFile
    {
        static readonly (string Define, Func<Profile, string> Get, Action<Profile, string> Set)[] Colors =
        {
            ("CRT_FONT_COLOR", p => p.FontColor, (p, v) => p.FontColor = v),
            ("CRT_BACKGROUND_COLOR", p => p.BackgroundColor, (p, v) => p.BackgroundColor = v),
            ("CRT_FRAME_COLOR", p => p.FrameColor, (p, v) => p.FrameColor = v),
        };

        static readonly (string Define, Func<Profile, double> Get, Action<Profile, double> Set)[] Numbers =
        {
            ("CRT_CHROMA_COLOR", p => p.ChromaColor, (p, v) => p.ChromaColor = v),
            ("CRT_SATURATION_COLOR", p => p.SaturationColor, (p, v) => p.SaturationColor = v),
            ("CRT_CONTRAST", p => p.Contrast, (p, v) => p.Contrast = v),
            ("CRT_BRIGHTNESS", p => p.Brightness, (p, v) => p.Brightness = v),
            ("CRT_BLOOM", p => p.Bloom, (p, v) => p.Bloom = v),
            ("CRT_FLICKERING", p => p.Flickering, (p, v) => p.Flickering = v),
            ("CRT_HORIZONTAL_SYNC", p => p.HorizontalSync, (p, v) => p.HorizontalSync = v),
            ("CRT_JITTER", p => p.Jitter, (p, v) => p.Jitter = v),
            ("CRT_STATIC_NOISE", p => p.StaticNoise, (p, v) => p.StaticNoise = v),
            ("CRT_GLOWING_LINE", p => p.GlowingLine, (p, v) => p.GlowingLine = v),
            ("CRT_RGB_SHIFT", p => p.RgbShift, (p, v) => p.RgbShift = v),
            ("CRT_SCREEN_CURVATURE", p => p.ScreenCurvature, (p, v) => p.ScreenCurvature = v),
            ("CRT_SCREEN_RADIUS", p => p.ScreenRadius, (p, v) => p.ScreenRadius = v),
            ("CRT_AMBIENT_LIGHT", p => p.AmbientLight, (p, v) => p.AmbientLight = v),
            ("CRT_FRAME_SIZE", p => p.FrameSize, (p, v) => p.FrameSize = v),
            ("CRT_FRAME_SHININESS", p => p.FrameShininess, (p, v) => p.FrameShininess = v),
            ("CRT_RASTERIZATION", p => p.Rasterization, (p, v) => p.Rasterization = Math.Clamp((int)Math.Round(v), 0, 4)),
            ("CRT_MARGIN", p => p.Margin, (p, v) => p.Margin = v),
            ("CRT_WINDOW_OPACITY", p => p.WindowOpacity, (p, v) => p.WindowOpacity = v),
        };

        static readonly Regex DefineLine = new Regex(@"^\s*#define\s+(CRT_\w+)\s+(.*?)\s*(//.*)?$");
        static readonly Regex Float3 = new Regex(@"^float3\(\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*\)$");

        /// <summary>Reads a profile's file into the profile.</summary>
        public static void Read(string text, TerminalProfile p)
        {
            var lines = text.Replace("\r\n", "\n").Split('\n');
            p.Edited = lines.Length > 0 && lines[0].TrimEnd() == Fragment.EditedMark;
            foreach (string line in lines)
            {
                if (line.StartsWith("// settings: "))
                {
                    if (JsonNode.Parse(line.Substring("// settings: ".Length)) is JsonObject s)
                    {
                        // cool-retro-term's values that are not #defines (fontName, burnIn, ...)
                        p.Look.Load(s);
                        if (p.Edited && s["commandline"] is JsonValue c && c.TryGetValue(out string cmd)) p.Commandline = cmd;
                    }
                    continue;
                }
                var m = DefineLine.Match(line);
                if (!m.Success) continue;
                string name = m.Groups[1].Value, value = m.Groups[2].Value;
                var color = Colors.FirstOrDefault(c => c.Define == name);
                if (color.Define != null)
                {
                    var f = Float3.Match(value);
                    if (f.Success)
                    {
                        int C(int i) => (int)Math.Round(Math.Clamp(double.Parse(f.Groups[i].Value, CultureInfo.InvariantCulture), 0, 1) * 255);
                        color.Set(p.Look, $"#{C(1):x2}{C(2):x2}{C(3):x2}");
                    }
                    continue;
                }
                if (!double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out double v)) continue;
                var number = Numbers.FirstOrDefault(n => n.Define == name);
                if (number.Define != null) number.Set(p.Look, v);
                else if (name == "CRT_ANIMATE") p.Animate = v != 0;
                else if (name == "CRT_BLOOM_SAMPLES") p.BloomSamples = (int)v;
                else if (name == "CRT_EXACT_MOUSE") p.ExactMouse = v != 0;
            }
        }

        /// <summary>The file for a profile, as CRT-terminal Settings writes it.</summary>
        public static string Write(TerminalProfile p)
        {
            var look = p.Look;
            var font = p.Font;
            var settings = new JsonObject
            {
                ["name"] = p.Name,
                ["face"] = p.Face,
                ["size"] = Math.Round(p.Size, 2),
            };
            if (p.Commandline != null) settings["commandline"] = p.Commandline;
            settings["burnIn"] = Math.Round(look.BurnIn, 4);
            settings["fontWidth"] = Math.Round(look.FontWidth, 4);
            settings["lineSpacing"] = Math.Round(look.LineSpacing, 4);
            settings["blinkingCursor"] = look.BlinkingCursor;
            settings["fontName"] = look.FontName;
            settings["fontSource"] = look.FontSource;

            var sb = new StringBuilder();
            sb.Append(Fragment.EditedMark).Append('\n');
            sb.Append("// settings: ").Append(settings.ToJsonString()).Append('\n');
            sb.Append("// CRT-terminal: the look of \"").Append(p.Name).Append("\" for Windows Terminal, made with CRT-terminal Settings.\n");
            sb.Append("// The values mean what they mean in cool-retro-term's settings. install.ps1 keeps this file.\n\n");
            foreach (var c in Colors)
            {
                var col = Hex.ToColor(c.Get(look));
                string f3 = string.Format(CultureInfo.InvariantCulture, "float3({0:0.000}, {1:0.000}, {2:0.000})", col.R / 255.0, col.G / 255.0, col.B / 255.0);
                sb.Append(Define(c.Define, f3.PadRight(30) + "// " + c.Get(look).ToLowerInvariant()));
            }
            foreach (var n in Numbers)
            {
                double v = n.Get(look);
                sb.Append(Define(n.Define, n.Define == "CRT_RASTERIZATION" ? ((int)v).ToString(CultureInfo.InvariantCulture) : Num(v)));
            }
            sb.Append("\n// CRT-terminal's own: see crt-core.hlsli\n");
            sb.Append(Define("CRT_VIRTUAL_PIXEL", Num(Fonts.VirtualPixel(font, p.Size))));
            if (!p.Animate) sb.Append(Define("CRT_ANIMATE", "0"));
            if (p.BloomSamples != 12) sb.Append(Define("CRT_BLOOM_SAMPLES", p.BloomSamples.ToString(CultureInfo.InvariantCulture)));
            if (p.ExactMouse) sb.Append(Define("CRT_EXACT_MOUSE", "1"));
            sb.Append("\n#include \"crt-core.hlsli\"\n");
            return sb.ToString();
        }

        static string Define(string name, string value) => "#define " + name.PadRight(22) + value + "\n";

        static string Num(double v) => Math.Round(v, 4).ToString("0.0###", CultureInfo.InvariantCulture);
    }

    /// <summary>Windows Terminal itself.</summary>
    internal static class Terminal
    {
        /// <summary>
        /// Has Windows Terminal read its settings again, fragments included: it does when its
        /// settings.json changes, so the file gets a new time stamp. Its content stays as it is.
        /// </summary>
        public static void ReloadSettings()
        {
            foreach (string path in SettingsFiles())
            {
                try { File.SetLastWriteTimeUtc(path, DateTime.UtcNow); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        /// <summary>The settings.json of each Windows Terminal there is: from the Store (and Preview), or unpackaged.</summary>
        static IEnumerable<string> SettingsFiles()
        {
            string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            string packages = Path.Combine(local, "Packages");
            if (Directory.Exists(packages))
            {
                foreach (string dir in Directory.EnumerateDirectories(packages, "Microsoft.WindowsTerminal*"))
                {
                    string path = Path.Combine(dir, "LocalState", "settings.json");
                    if (File.Exists(path)) yield return path;
                }
            }
            string unpackaged = Path.Combine(local, "Microsoft", "Windows Terminal", "settings.json");
            if (File.Exists(unpackaged)) yield return unpackaged;
        }

        /// <summary>Opens a new tab with a profile in the Windows Terminal window last used.</summary>
        public static void Open(TerminalProfile p)
        {
            var psi = new System.Diagnostics.ProcessStartInfo("wt.exe") { UseShellExecute = false };
            foreach (string a in new[] { "-w", "0", "new-tab", "-p", Fragment.Prefix + p.Name + ")" }) psi.ArgumentList.Add(a);
            System.Diagnostics.Process.Start(psi);
        }
    }
}
