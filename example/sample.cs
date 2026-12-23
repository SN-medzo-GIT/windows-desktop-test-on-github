// Copyright (c) 2026 Médoune Mitchell Fall — MIT License
// Small app for the example test: saves a name, and starts a system tool in a careless way or a careful way.
using System; using System.Diagnostics; using System.Drawing; using System.IO; using System.Runtime.InteropServices; using System.Windows.Forms;
public class Sample : Form {
  [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
  static readonly string Folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "sample-app");
  static readonly string File_ = Path.Combine(Folder, "settings.json");
  readonly TextBox name = new TextBox { Left = 30, Top = 40, Width = 300, AccessibleName = "Name" };
  readonly Label state = new Label { Left = 30, Top = 160, Width = 320, Height = 40, Text = "Ready" };
  Sample() {
    Text = "Sample app"; StartPosition = FormStartPosition.Manual; Location = new Point(200, 150); ClientSize = new Size(380, 220);
    Controls.Add(name); Controls.Add(state);
    Add("Save", 30, delegate { Directory.CreateDirectory(Folder); File.WriteAllText(File_, name.Text); state.Text = "Saved"; });
    Add("Careless", 140, delegate { Run("reg.exe"); });
    Add("Careful", 250, delegate { Run(Path.Combine(Environment.SystemDirectory, "reg.exe")); });
    try { if (File.ReadAllText(File_).StartsWith("{")) state.Text = "Settings ignored"; } catch (IOException) { }
    AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi;
  }
  void Add(string text, int left, EventHandler action) { var b = new Button { Text = text, Left = left, Top = 90, Width = 100, Height = 36 }; b.Click += action; Controls.Add(b); }
  void Run(string tool) { Process.Start(new ProcessStartInfo(tool, "/?") { UseShellExecute = false, CreateNoWindow = true }).WaitForExit(); state.Text = "Tool finished"; }
  [STAThread] public static void Main() { SetProcessDPIAware(); Application.EnableVisualStyles(); Application.Run(new Sample()); }
}
