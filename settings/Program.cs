// CRT-terminal Settings: cool-retro-term's settings window for the CRT-terminal profiles of
// Windows Terminal. Every change shows at once in the Windows Terminal tabs with that profile.
using System;
using System.Windows.Forms;

namespace CrtTerminal
{
    internal static class Program
    {
        [STAThread]
        static int Main()
        {
            Application.SetHighDpiMode(HighDpiMode.PerMonitorV2);
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.SetColorMode(SystemColorMode.System);

            Fragment fragment;
            try
            {
                fragment = Fragment.Load();
            }
            catch (Exception e)
            {
                MessageBox.Show(e.Message, "CRT-terminal Settings", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return 1;
            }
            Application.Run(new SettingsForm(fragment));
            return 0;
        }
    }
}
