// The settings window, with cool-retro-term's four tabs: General, Terminal, Effects and Advanced
// (its SettingsWindow.qml and Settings*Tab.qml), from cool-retro-term for Windows. Here every
// CRT-terminal profile of Windows Terminal has its own values, and every change shows at once in
// the Windows Terminal tabs with that profile.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Windows.Forms;

namespace CrtTerminal
{
    /// <summary>A slider with its name and value, and a check box that turns it off (SimpleSlider and CheckableSlider).</summary>
    internal sealed class SliderRow
    {
        public readonly Label Name;
        public readonly CheckBox Check;
        public readonly TrackBar Bar;
        public readonly Label ValueLabel;
        readonly double min, step;
        readonly Func<double, string> format;
        bool setting;
        double lastNonZero;

        public event Action<double> Changed;

        public SliderRow(string name, double min, double max, double step, bool checkable, Func<double, string> format = null)
        {
            this.min = min;
            this.step = step;
            this.format = format ?? (v => Math.Round((v - min) / (max - min) * 100) + "%");
            Name = new Label { Text = name, AutoSize = true, Anchor = AnchorStyles.Left, Margin = new Padding(3, 6, 3, 3) };
            if (checkable)
            {
                Check = new CheckBox { Text = name, AutoSize = true, Anchor = AnchorStyles.Left, Margin = new Padding(3, 6, 3, 3) };
                Check.CheckedChanged += (s, e) =>
                {
                    Bar.Enabled = Check.Checked;
                    if (setting) return;
                    double v = Check.Checked ? (lastNonZero > 0 ? lastNonZero : (min + max) / 2) : 0;
                    Set(v);
                    Changed?.Invoke(v);
                };
            }
            int steps = (int)Math.Round((max - min) / step);
            Bar = new TrackBar
            {
                Minimum = 0,
                Maximum = steps,
                TickStyle = TickStyle.None,
                AutoSize = false,
                Height = 28,
                Dock = DockStyle.Fill,
                SmallChange = 1,
                LargeChange = Math.Max(1, steps / 10),
                AccessibleName = name,
            };
            Bar.ValueChanged += (s, e) =>
            {
                double v = Value;
                ValueLabel.Text = this.format(v);
                if (v != 0) lastNonZero = v;
                if (!setting) Changed?.Invoke(v);
            };
            ValueLabel = new Label { AutoSize = true, Anchor = AnchorStyles.Left, Margin = new Padding(3, 6, 3, 3), MinimumSize = new Size(64, 0) };
        }

        public double Value
        {
            get => Math.Round(min + Bar.Value * step, 4);
            set => Set(value);
        }

        void Set(double v)
        {
            setting = true;
            try
            {
                if (v != 0) lastNonZero = v;
                Bar.Value = Math.Clamp((int)Math.Round((v - min) / step), Bar.Minimum, Bar.Maximum);
                ValueLabel.Text = format(Value);
                if (Check != null)
                {
                    Check.Checked = v != 0;
                    Bar.Enabled = Check.Checked;
                }
            }
            finally { setting = false; }
        }

        public bool Enabled
        {
            set
            {
                Bar.Enabled = value && (Check == null || Check.Checked);
                if (Check != null) Check.Enabled = value;
                Name.Enabled = value;
                ValueLabel.Enabled = value;
            }
        }

        public void AddTo(TableLayoutPanel t)
        {
            t.Controls.Add(Check != null ? Check : Name);
            t.Controls.Add(Bar);
            t.Controls.Add(ValueLabel);
        }

        public void Tip(ToolTip tips, string text)
        {
            foreach (Control c in new Control[] { Check != null ? Check : Name, Bar, ValueLabel }) tips.SetToolTip(c, text);
        }
    }

    internal sealed class SettingsForm : Form
    {
        const string NotInTerminal = "Windows Terminal can't draw this: the value is kept, for Export.";

        Fragment fragment;
        TerminalProfile current;
        bool loading;
        readonly List<Action> refreshers = new List<Action>();
        readonly ToolTip tips = new ToolTip { AutoPopDelay = 15000 };

        // the changes not yet in Windows Terminal: written at most every 150 ms while a slider moves
        readonly Timer applyTimer = new Timer { Interval = 150 };
        TerminalProfile pending;

        // General
        ListBox profiles;
        Button resetButton, removeButton;
        CheckBox exactMouse;
        SliderRow margin, frameSize, curvature;   // what Exact mouse leaves out
        // Terminal
        RadioButton bundled, system;
        ComboBox rendering, fontName;
        string fontListKey;
        SliderRow saturation;
        // Advanced
        TextBox command;
        CheckBox animate;
        // the bottom
        Label status;

        public SettingsForm(Fragment fragment)
        {
            this.fragment = fragment;
            current = fragment.Profiles[0];

            SuspendLayout();
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            Text = "CRT-terminal Settings";
            using (var s = typeof(SettingsForm).Assembly.GetManifestResourceStream("crt-terminal.ico")) Icon = new Icon(s);
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(660, 700);
            MinimumSize = new Size(580, 560);
            Padding = new Padding(8);

            var tabs = new TabControl { Dock = DockStyle.Fill };
            tabs.TabPages.Add(GeneralTab());
            tabs.TabPages.Add(TerminalTab());
            tabs.TabPages.Add(EffectsTab());
            tabs.TabPages.Add(AdvancedTab());
            Controls.Add(tabs);
            // after the sliders' own refreshers, which enable their bars
            refreshers.Add(ShowExactMouse);

            var bottom = new TableLayoutPanel { Dock = DockStyle.Bottom, AutoSize = true, ColumnCount = 3, Padding = new Padding(0, 6, 0, 0) };
            bottom.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            bottom.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            bottom.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            status = new Label { AutoSize = true, Anchor = AnchorStyles.Left, Text = "Changes show at once in Windows Terminal, in the tabs with the profile." };
            var open = new Button { Text = "Open in Windows Terminal", AutoSize = true, Anchor = AnchorStyles.Right };
            open.Click += (s, e) =>
            {
                Flush();
                try { Terminal.Open(current); }
                catch (Exception ex) { SetStatus("Could not start Windows Terminal: " + ex.Message, true); }
            };
            var close = new Button { Text = "Close", AutoSize = true, Anchor = AnchorStyles.Right };
            close.Click += (s, e) => Close();
            bottom.Controls.Add(status);
            bottom.Controls.Add(open);
            bottom.Controls.Add(close);
            Controls.Add(bottom);
            CancelButton = close;
            ResumeLayout(false);

            applyTimer.Tick += (s, e) => Flush();
            RefreshAll();
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            if (Application.IsDarkModeEnabled)
            {
                int on = 1;
                try { DwmSetWindowAttribute(Handle, 20, ref on, 4); } catch { }
            }
        }

        [DllImport("dwmapi.dll")]
        static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

        protected override void OnActivated(EventArgs e)
        {
            base.OnActivated(e);
            if (pending == null) Reload();
        }

        /// <summary>Reads the profiles again when something else changed them (install.ps1 for one), keeping the one shown.</summary>
        bool Reload()
        {
            if (!fragment.ChangedOutside) return false;
            try
            {
                fragment = Fragment.Load();
            }
            catch (Exception e)
            {
                SetStatus("Could not read the profiles: " + e.Message.Replace("\n\n", " "), true);
                return false;
            }
            current = fragment.Profiles.FirstOrDefault(p => p.Name == current?.Name) ?? fragment.Profiles[0];
            RefreshAll();
            SetStatus("Read the profiles again: they changed outside CRT-terminal Settings.", false);
            return true;
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            Flush();
            base.OnFormClosing(e);
        }

        void RefreshAll()
        {
            if (IsDisposed) return;
            loading = true;
            try { foreach (var r in refreshers) r(); }
            finally { loading = false; }
        }

        /// <summary>Changes the profile shown, and has Windows Terminal show it soon.</summary>
        void Change(Action<TerminalProfile> a)
        {
            if (loading || current == null) return;
            a(current);
            if (pending != null && pending != current) Flush();
            pending = current;
            if (!applyTimer.Enabled) applyTimer.Start();
        }

        /// <summary>Writes the changes waiting, and has Windows Terminal read them.</summary>
        void Flush()
        {
            applyTimer.Stop();
            var p = pending;
            if (p == null) return;
            pending = null;
            if (fragment.ChangedOutside)
            {
                // the change goes to the profile as it is now
                var changed = p;
                if (!Reload()) return;
                p = fragment.Profiles.FirstOrDefault(x => x.Name == changed.Name);
                if (p == null) return;
                p.Look = changed.Look;
                p.Face = changed.Face;
                p.Size = changed.Size;
                p.Commandline = changed.Commandline;
                p.Animate = changed.Animate;
                p.BloomSamples = changed.BloomSamples;
                p.ExactMouse = changed.ExactMouse;
                if (p == current) RefreshAll();
            }
            try
            {
                fragment.SaveValues(p);
                fragment.SaveJson();
                SetStatus($"Saved \"{p.Name}\": Windows Terminal shows it in its tabs with the profile.", false);
            }
            catch (Exception e)
            {
                SetStatus("Could not save: " + e.Message, true);
            }
            UpdateListItem(p);
        }

        void SetStatus(string text, bool error)
        {
            status.Text = text;
            status.ForeColor = error ? Color.IndianRed : SystemColors.ControlText;
        }

        // ------------------------------------------------------------------ helpers

        static TableLayoutPanel Grid(int columns) =>
            new TableLayoutPanel { Dock = DockStyle.Top, AutoSize = true, ColumnCount = columns, Padding = new Padding(4) };

        static TableLayoutPanel SliderGrid()
        {
            var t = Grid(3);
            t.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            t.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            t.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            return t;
        }

        static GroupBox Group(string title, Control content)
        {
            var g = new GroupBox { Text = title, Dock = DockStyle.Top, AutoSize = true, Padding = new Padding(8, 4, 8, 8) };
            content.Dock = DockStyle.Top;
            g.Controls.Add(content);
            return g;
        }

        static TabPage Page(string title, params Control[] groups)
        {
            var page = new TabPage(title) { Padding = new Padding(8), AutoScroll = true, UseVisualStyleBackColor = !Application.IsDarkModeEnabled };
            // docked to the top in reverse, so they read from the top down
            for (int i = groups.Length - 1; i >= 0; i--)
            {
                page.Controls.Add(groups[i]);
                if (i > 0) page.Controls.Add(new Panel { Dock = DockStyle.Top, Height = 8 });
            }
            return page;
        }

        SliderRow LookSlider(TableLayoutPanel t, string name, Func<Profile, double> get, Action<Profile, double> set,
            double min = 0, double max = 1, double step = 0.01, bool checkable = false, Func<double, string> format = null)
        {
            var row = new SliderRow(name, min, max, step, checkable, format);
            row.AddTo(t);
            row.Changed += v => Change(p => set(p.Look, v));
            refreshers.Add(() => row.Value = get(current.Look));
            return row;
        }

        /// <summary>A value cool-retro-term has and Windows Terminal can't draw: shown, kept, not changed.</summary>
        void KeptSlider(TableLayoutPanel t, string name, Func<Profile, double> get, double min, double max, double step,
            bool checkable = false, Func<double, string> format = null)
        {
            var row = new SliderRow(name, min, max, step, checkable, format);
            row.AddTo(t);
            row.Tip(tips, NotInTerminal);
            refreshers.Add(() => { row.Value = get(current.Look); row.Enabled = false; });
        }

        Control ColorButton(string name, Func<Profile, string> get, Action<Profile, string> set)
        {
            var panel = new FlowLayoutPanel { AutoSize = true, FlowDirection = FlowDirection.TopDown, Margin = new Padding(6) };
            var label = new Label { Text = name, AutoSize = true };
            var button = new Button { Width = 90, Height = 30, FlatStyle = FlatStyle.Flat, Text = "" };
            button.Click += (s, e) =>
            {
                using var dlg = new ColorDialog { Color = Hex.ToColor(get(current.Look)), FullOpen = true, AnyColor = true };
                if (dlg.ShowDialog(this) == DialogResult.OK)
                {
                    string hex = Hex.FromColor(dlg.Color);
                    Change(p => set(p.Look, hex));
                    button.BackColor = dlg.Color;
                }
            };
            refreshers.Add(() => button.BackColor = Hex.ToColor(get(current.Look)));
            panel.Controls.Add(label);
            panel.Controls.Add(button);
            return panel;
        }

        // ------------------------------------------------------------------ General (SettingsGeneralTab.qml)

        TabPage GeneralTab()
        {
            var t = Grid(2);
            t.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            t.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            profiles = new ListBox { Dock = DockStyle.Fill, Height = 230, IntegralHeight = false, AccessibleName = "Profiles" };
            profiles.SelectedIndexChanged += (s, e) =>
            {
                if (loading || profiles.SelectedItem is not TerminalProfile p || p == current) return;
                Flush();
                current = p;
                RefreshAll();
            };
            profiles.DoubleClick += (s, e) => { Flush(); try { Terminal.Open(current); } catch { } };
            var buttons = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, AutoSize = true, Dock = DockStyle.Fill };
            Button B(string text, string tip, Action a)
            {
                var b = new Button { Text = text, Width = 110, Height = 30 };
                b.Click += (s, e) => a();
                tips.SetToolTip(b, tip);
                buttons.Controls.Add(b);
                return b;
            }
            B("Save as new", "A new Windows Terminal profile with these values", SaveAsNew);
            resetButton = B("Reset", "Put back cool-retro-term's values for this profile", ResetSelected);
            removeButton = B("Remove", "Remove this profile, made here, from Windows Terminal", RemoveSelected);
            B("Import", "A new profile from a profile exported from cool-retro-term", ImportProfile);
            B("Export", "Save this profile in cool-retro-term's format", ExportSelected);
            t.Controls.Add(profiles);
            t.Controls.Add(buttons);
            refreshers.Add(FillProfiles);

            var screen = SliderGrid();
            LookSlider(screen, "Brightness", p => p.Brightness, (p, v) => p.Brightness = v);
            LookSlider(screen, "Contrast", p => p.Contrast, (p, v) => p.Contrast = v);
            margin = LookSlider(screen, "Margin", p => p.Margin, (p, v) => p.Margin = v);
            LookSlider(screen, "Radius", p => p.ScreenRadius, (p, v) => p.ScreenRadius = v);
            frameSize = LookSlider(screen, "Frame size", p => p.FrameSize, (p, v) => p.FrameSize = v);
            LookSlider(screen, "Opacity", p => p.WindowOpacity, (p, v) => p.WindowOpacity = v);

            // not in cool-retro-term: there the mouse follows the curve
            exactMouse = new CheckBox { Text = "Exact mouse (a flat screen)", AutoSize = true, Margin = new Padding(3, 10, 3, 3) };
            exactMouse.CheckedChanged += (s, e) =>
            {
                if (loading) return;
                Change(p => p.ExactMouse = exactMouse.Checked);
                ShowExactMouse();
            };
            tips.SetToolTip(exactMouse,
                "Windows Terminal finds the text under the mouse as if the screen were flat. With a curved screen, a margin\n" +
                "or a frame, the mouse selects text up to a few rows away from where it points, near the edges.\n" +
                "On: the text is where Windows Terminal has it, so the mouse is exact. The screen is flat, without the\n" +
                "margin and the frame's width; their values are kept for when it is off again.");
            screen.Controls.Add(exactMouse);
            screen.SetColumnSpan(exactMouse, 3);
            refreshers.Add(() => exactMouse.Checked = current.ExactMouse);

            return Page("General", Group("Profile", t), Group("Screen", screen));
        }

        /// <summary>Exact mouse leaves out the curvature, the margin and the frame size: their sliders rest.</summary>
        void ShowExactMouse()
        {
            bool used = !current.ExactMouse;
            margin.Enabled = used;
            frameSize.Enabled = used;
            curvature.Enabled = used;
        }

        void FillProfiles()
        {
            profiles.BeginUpdate();
            profiles.Items.Clear();
            foreach (var p in fragment.Profiles) profiles.Items.Add(p);
            profiles.SelectedItem = current;
            profiles.EndUpdate();
            resetButton.Enabled = current.Builtin != null && current.Edited;
            removeButton.Enabled = current.Builtin == null;
        }

        void UpdateListItem(TerminalProfile p)
        {
            int i = profiles.Items.IndexOf(p);
            if (i < 0) return;
            loading = true;
            try { profiles.Items[i] = p; }   // shows "(changed)"
            finally { loading = false; }
            if (p == current) resetButton.Enabled = p.Builtin != null && p.Edited;
        }

        void SaveAsNew()
        {
            Flush();
            string name = NameDialog.Ask(this, "Save new profile", "Name:", current.Name + " (mine)");
            if (string.IsNullOrWhiteSpace(name)) return;
            try
            {
                current = fragment.Add(name, current, current.Look, current.Font, current.Size);
                RefreshAll();
                SetStatus($"Made \"{current.Name}\": it is in Windows Terminal's dropdown.", false);
            }
            catch (Exception e) { SetStatus("Could not make the profile: " + e.Message, true); }
        }

        void ResetSelected()
        {
            Flush();
            if (current.Builtin == null) return;
            if (MessageBox.Show(this, $"Put back cool-retro-term's values and font for \"{current.Name}\"?", "Reset",
                MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
            try
            {
                fragment.Reset(current);
                RefreshAll();
                SetStatus($"\"{current.Name}\" has cool-retro-term's values again.", false);
            }
            catch (Exception e) { SetStatus("Could not reset: " + e.Message, true); }
        }

        void RemoveSelected()
        {
            Flush();
            if (current.Builtin != null) return;
            if (MessageBox.Show(this, $"Remove the profile \"{current.Name}\" from Windows Terminal?", "Remove",
                MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
            try
            {
                string name = current.Name;
                fragment.Remove(current);
                current = fragment.Profiles[0];
                RefreshAll();
                SetStatus($"Removed \"{name}\".", false);
            }
            catch (Exception e) { SetStatus("Could not remove: " + e.Message, true); }
        }

        void ImportProfile()
        {
            Flush();
            using var dlg = new OpenFileDialog { Filter = "Profiles (*.json)|*.json|All files (*.*)|*.*", Title = "Import profile" };
            if (dlg.ShowDialog(this) != DialogResult.OK) return;
            try
            {
                var o = JsonNode.Parse(File.ReadAllText(dlg.FileName)) as JsonObject ?? throw new Exception("This is not a profile.");
                string name = (string)o["name"];
                if (string.IsNullOrEmpty(name)) throw new Exception("Profile doesn't have a name");
                int version = o["version"] != null ? (int)Profile.Num(o, "version", 1) : 1;
                if (version != Profile.Version) throw new Exception("This profile is not supported on this version of CRT.");
                var look = new Profile();
                look.Load(o);
                var font = Fonts.ForImport(look);
                look.FontName = font.Id;
                look.FontSource = font.IsSystem ? 1 : 0;
                if (!font.LowResolution) look.Rasterization = Fonts.ModernRasterization;
                else if (look.Rasterization == Fonts.ModernRasterization) look.Rasterization = 0;
                double size = font.Id == "DEPARTURE_MONO_SCALED" ? 16.5 : 18;
                current = fragment.Add(name, null, look, font, size);
                RefreshAll();
                SetStatus($"Imported \"{current.Name}\": it is in Windows Terminal's dropdown.", false);
            }
            catch (Exception e)
            {
                MessageBox.Show(this, e.Message, "File Error", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        void ExportSelected()
        {
            Flush();
            using var dlg = new SaveFileDialog { Filter = "Profiles (*.json)|*.json", Title = "Export profile", FileName = current.Name + ".json", AddExtension = true, DefaultExt = "json" };
            if (dlg.ShowDialog(this) != DialogResult.OK) return;
            try
            {
                var o = current.Look.ToJson();
                o["name"] = current.Name;
                o["version"] = Profile.Version;
                File.WriteAllText(dlg.FileName, o.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
                SetStatus($"Exported \"{current.Name}\".", false);
            }
            catch (Exception)
            {
                MessageBox.Show(this, "There has been an error storing the file.", "File Error", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        // ------------------------------------------------------------------ Terminal (SettingsTerminalTab.qml)

        /// <summary>Gives a profile a font, with the rendering cool-retro-term gives it.</summary>
        static void SetFont(TerminalProfile p, FontEntry f)
        {
            p.Face = f.Face;
            p.Look.FontName = f.Id;
            p.Look.FontSource = f.IsSystem ? 1 : 0;
            if (!f.LowResolution && p.Look.Rasterization != Fonts.ModernRasterization) p.Look.Rasterization = Fonts.ModernRasterization;
            if (f.LowResolution && p.Look.Rasterization == Fonts.ModernRasterization) p.Look.Rasterization = 0;
        }

        /// <summary>Keeps the font if it is in the list, else takes the first, as the list changes.</summary>
        static void KeepOrFirst(TerminalProfile p, List<FontEntry> list)
        {
            if (list.Count == 0) return;
            var f = list.FirstOrDefault(x => string.Equals(x.Face, p.Face, StringComparison.OrdinalIgnoreCase)) ?? list[0];
            SetFont(p, f);
        }

        TabPage TerminalTab()
        {
            var font = Grid(3);
            font.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            font.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            font.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));

            var sourcePanel = new FlowLayoutPanel { AutoSize = true, Margin = new Padding(0) };
            bundled = new RadioButton { Text = "Bundled", AutoSize = true };
            system = new RadioButton { Text = "System", AutoSize = true };
            sourcePanel.Controls.Add(bundled);
            sourcePanel.Controls.Add(system);
            bundled.CheckedChanged += (s, e) =>
            {
                if (!loading && bundled.Checked) { Change(p => KeepOrFirst(p, Fonts.Filtered(0, p.Look.Rasterization))); RefreshAll(); }
            };
            system.CheckedChanged += (s, e) =>
            {
                if (!loading && system.Checked) { Change(p => KeepOrFirst(p, Fonts.Filtered(1, Fonts.ModernRasterization))); RefreshAll(); }
            };
            AddRow(font, "Source", sourcePanel);

            rendering = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill, AccessibleName = "Rendering" };
            rendering.Items.AddRange(new object[] { "Default", "Scanlines", "Pixels", "Sub-Pixels", "Modern" });
            rendering.SelectedIndexChanged += (s, e) =>
            {
                if (loading) return;
                int r = rendering.SelectedIndex;
                Change(p =>
                {
                    p.Look.Rasterization = r;
                    KeepOrFirst(p, Fonts.Filtered(0, r));
                    p.Look.Rasterization = r;
                });
                RefreshAll();
            };
            AddRow(font, "Rendering", rendering);

            fontName = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Dock = DockStyle.Fill, AccessibleName = "Font name" };
            fontName.SelectedIndexChanged += (s, e) =>
            {
                if (loading || fontName.SelectedItem is not FontEntry f) return;
                Change(p => SetFont(p, f));
                RefreshAll();
            };
            AddRow(font, "Name", fontName);
            refreshers.Add(() =>
            {
                var p = current;
                bundled.Checked = p.Look.FontSource == 0;
                system.Checked = p.Look.FontSource != 0;
                rendering.SelectedIndex = Math.Clamp(p.Look.Rasterization, 0, 4);
                rendering.Enabled = p.Look.FontSource == 0;
                string key = p.Look.FontSource + "/" + (p.Look.Rasterization == Fonts.ModernRasterization);
                if (key != fontListKey)
                {
                    // the list changes only with the source and the rendering
                    fontListKey = key;
                    fontName.BeginUpdate();
                    fontName.Items.Clear();
                    foreach (var f in Fonts.Filtered(p.Look.FontSource, p.Look.Rasterization)) fontName.Items.Add(f);
                    fontName.EndUpdate();
                }
                var mine = p.Font;
                fontName.SelectedItem = fontName.Items.Cast<FontEntry>().FirstOrDefault(f => f.Id == mine.Id && f.Face == mine.Face)
                    ?? fontName.Items.Cast<FontEntry>().FirstOrDefault(f => string.Equals(f.Face, mine.Face, StringComparison.OrdinalIgnoreCase));
            });

            // Windows Terminal sizes fonts in points (cool-retro-term's "Scaling" is for all profiles)
            var size = new SliderRow("Size", 6, 48, 0.5, false, v => v.ToString("0.#", System.Globalization.CultureInfo.InvariantCulture) + " pt");
            size.AddTo(font);
            size.Tip(tips, "The font's size in Windows Terminal. A pixel font is sharpest at a whole number of screen pixels per pixel of the font.");
            size.Changed += v => Change(p => p.Size = v);
            refreshers.Add(() => size.Value = current.Size);
            KeptSlider(font, "Font Width", p => p.FontWidth, 0.5, 1.5, 0.05, format: v => Math.Round(v * 100) + "%");
            KeptSlider(font, "Line Spacing", p => p.LineSpacing, 0, 1, 0.01, format: v => Math.Round(v * 100) + "%");

            var colors = SliderGrid();
            LookSlider(colors, "Chroma Color", p => p.ChromaColor, (p, v) => p.ChromaColor = v, checkable: true);
            saturation = LookSlider(colors, "Saturation Color", p => p.SaturationColor, (p, v) => p.SaturationColor = v, checkable: true);
            refreshers.Add(() => saturation.Enabled = current.Look.ChromaColor != 0);

            var swatches = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Top };
            swatches.Controls.Add(ColorButton("Font", p => p.FontColor, (p, v) => p.FontColor = v));
            swatches.Controls.Add(ColorButton("Background", p => p.BackgroundColor, (p, v) => p.BackgroundColor = v));
            swatches.Controls.Add(ColorButton("Frame", p => p.FrameColor, (p, v) => p.FrameColor = v));
            var colorBox = new TableLayoutPanel { AutoSize = true, ColumnCount = 1, Dock = DockStyle.Top };
            colorBox.Controls.Add(colors);
            colorBox.Controls.Add(swatches);
            colors.Dock = DockStyle.Fill;

            return Page("Terminal", Group("Font", font), Group("Colors", colorBox));
        }

        static void AddRow(TableLayoutPanel t, string name, Control c)
        {
            t.Controls.Add(new Label { Text = name, AutoSize = true, Anchor = AnchorStyles.Left, Margin = new Padding(3, 7, 3, 3) });
            t.Controls.Add(c);
            t.SetColumnSpan(c, 2);
        }

        // ------------------------------------------------------------------ Effects (SettingsEffectsTab.qml)

        TabPage EffectsTab()
        {
            var t = SliderGrid();
            LookSlider(t, "Bloom", p => p.Bloom, (p, v) => p.Bloom = v, checkable: true);
            KeptSlider(t, "BurnIn", p => p.BurnIn, 0, 1, 0.01, checkable: true);
            LookSlider(t, "Static Noise", p => p.StaticNoise, (p, v) => p.StaticNoise = v, checkable: true);
            LookSlider(t, "Jitter", p => p.Jitter, (p, v) => p.Jitter = v, checkable: true);
            LookSlider(t, "Glow Line", p => p.GlowingLine, (p, v) => p.GlowingLine = v, checkable: true);
            curvature = LookSlider(t, "Screen Curvature", p => p.ScreenCurvature, (p, v) => p.ScreenCurvature = v, checkable: true);
            LookSlider(t, "Ambient Light", p => p.AmbientLight, (p, v) => p.AmbientLight = v, checkable: true);
            LookSlider(t, "Flickering", p => p.Flickering, (p, v) => p.Flickering = v, checkable: true);
            LookSlider(t, "Horizontal Sync", p => p.HorizontalSync, (p, v) => p.HorizontalSync = v, checkable: true);
            LookSlider(t, "RGB Shift", p => p.RgbShift, (p, v) => p.RgbShift = v, checkable: true);
            LookSlider(t, "Frame Shininess", p => p.FrameShininess, (p, v) => p.FrameShininess = v, checkable: true);
            return Page("Effects", Group("Effects", t));
        }

        // ------------------------------------------------------------------ Advanced (SettingsAdvancedTab.qml)

        TabPage AdvancedTab()
        {
            var misc = new TableLayoutPanel { AutoSize = true, ColumnCount = 1, Dock = DockStyle.Top };
            misc.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            var commandLabel = new Label { Text = "Command line of the profile in Windows Terminal", AutoSize = true, Margin = new Padding(3, 6, 3, 3) };
            command = new TextBox { Dock = DockStyle.Fill, AccessibleName = "Command line" };
            void SetCommand()
            {
                string text = command.Text.Trim();
                if (text.Length == 0 || text == fragment.CommandlineOf(current)) return;
                Change(p => p.Commandline = text);
            }
            command.Leave += (s, e) => SetCommand();
            command.KeyDown += (s, e) =>
            {
                if (e.KeyCode == Keys.Enter) { SetCommand(); e.SuppressKeyPress = true; }
            };
            animate = new CheckBox { Text = "Animate the effects (noise, flickering, jitter, sync, glow line)", AutoSize = true, Margin = new Padding(3, 10, 3, 3) };
            animate.CheckedChanged += (s, e) => Change(p => p.Animate = animate.Checked);
            misc.Controls.Add(commandLabel);
            misc.Controls.Add(command);
            misc.Controls.Add(animate);
            refreshers.Add(() =>
            {
                if (!command.Focused) command.Text = fragment.CommandlineOf(current) ?? "";
                // install.ps1 -Still keeps every profile still
                animate.Checked = current.Animate && !current.Still;
                animate.Enabled = !current.Still;
                tips.SetToolTip(animate, current.Still
                    ? "install.ps1 -Still installed the profiles standing still: run install.ps1 without -Still to have them move."
                    : "Off: a still screen. Windows Terminal then draws only when the text changes, which saves the graphics card.");
            });

            var perf = SliderGrid();
            var bloom = new SliderRow("Bloom Quality", 4, 32, 4, false, v => v + " samples");
            bloom.AddTo(perf);
            bloom.Tip(tips, "How many samples make the glow: more is smoother and costs more.");
            bloom.Changed += v => Change(p => p.BloomSamples = (int)v);
            refreshers.Add(() => bloom.Value = current.BloomSamples);

            return Page("Advanced", Group("Miscellaneous", misc), Group("Performance", perf));
        }
    }

    /// <summary>Asks for a name (InsertNameDialog.qml).</summary>
    internal static class NameDialog
    {
        public static string Ask(IWin32Window owner, string title, string prompt, string text = "")
        {
            using var f = new Form
            {
                Text = title,
                FormBorderStyle = FormBorderStyle.FixedDialog,
                MinimizeBox = false,
                MaximizeBox = false,
                ShowInTaskbar = false,
                StartPosition = FormStartPosition.CenterParent,
                AutoScaleDimensions = new SizeF(96F, 96F),
                AutoScaleMode = AutoScaleMode.Dpi,
                ClientSize = new Size(360, 110),
            };
            var label = new Label { Text = prompt, Left = 12, Top = 12, AutoSize = true };
            var box = new TextBox { Left = 12, Top = 34, Width = 336, Text = text };
            var ok = new Button { Text = "OK", DialogResult = DialogResult.OK, Left = 192, Top = 70, Width = 75 };
            var cancel = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, Left = 273, Top = 70, Width = 75 };
            f.Controls.AddRange(new Control[] { label, box, ok, cancel });
            f.AcceptButton = ok;
            f.CancelButton = cancel;
            box.SelectAll();
            return f.ShowDialog(owner) == DialogResult.OK ? box.Text : null;
        }
    }
}
