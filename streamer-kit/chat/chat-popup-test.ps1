<#
  SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
  chat-popup-test.ps1 - a TEST pop-up, made only of Windows' own parts (PowerShell + .NET). Nothing is installed or downloaded,
  nothing goes on the network, nothing reads the game. It shows a few FAKE chat lines in a small window that is
    - always on top, see-through-ish, click-through (your mouse clicks go to the game),
    - never given the keyboard focus (so the stream's auto-protect, which cuts to AFK when another window is in front, does not trigger),
    - gone by itself after about 40 seconds.
  Two jobs: (1) the RECORDING TEST in guides\CHAT-POPUP.md (part A, step 6): prove the OBS recording does not contain this window;
  (2) a safe way to see how big and where a pop-up will sit before you set up the real chat tool.

  Run (from PowerShell, with the game already on screen):   powershell -ExecutionPolicy Bypass -File chat\chat-popup-test.ps1
  Options:  -Corner TopLeft|TopRight|BottomLeft|BottomRight (default TopLeft)   -Hold 6 (seconds each line stays)   -Lines 4 (how many at once)
            -Sound (a soft system beep per line; heard by you only, the stream carries game audio only)
  Pause switch: if the file popups-paused.txt (beside this script) says "paused", nothing is shown (toggle-popups.vbs flips it between paused and on).
#>
param(
  [ValidateSet('TopLeft','TopRight','BottomLeft','BottomRight')][string]$Corner = 'TopLeft',
  [int]$Hold = 6,
  [int]$Lines = 4,
  [switch]$Sound
)
$ErrorActionPreference = 'Stop'
$flag = Join-Path $PSScriptRoot 'popups-paused.txt'

Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Windows.Forms;

public class WuberChatPopup : Form {
  const int WS_EX_TRANSPARENT = 0x20, WS_EX_TOOLWINDOW = 0x80, WS_EX_LAYERED = 0x80000, WS_EX_NOACTIVATE = 0x08000000;
  readonly List<string> lines = new List<string>();
  readonly List<DateTime> born = new List<DateTime>();
  readonly Label label = new Label();
  readonly Timer tick = new Timer();
  readonly string corner, flagPath;
  readonly int holdMs, maxLines;
  readonly bool sound;
  readonly Queue<string> pending = new Queue<string>();
  DateTime nextAt = DateTime.UtcNow;
  DateTime started = DateTime.UtcNow;

  public WuberChatPopup(string corner, int holdSeconds, int maxLines, bool sound, string flagPath, string[] script) {
    this.corner = corner; this.holdMs = holdSeconds * 1000; this.maxLines = maxLines; this.sound = sound; this.flagPath = flagPath;
    foreach (string s in script) pending.Enqueue(s);
    FormBorderStyle = FormBorderStyle.None;
    ShowInTaskbar = false;
    TopMost = true;
    StartPosition = FormStartPosition.Manual;
    BackColor = Color.FromArgb(11, 11, 22);
    Opacity = 0.0;
    label.ForeColor = Color.FromArgb(244, 241, 232);
    label.Font = new Font("Segoe UI", 13f, FontStyle.Regular);
    label.AutoSize = false;
    label.Dock = DockStyle.Fill;
    label.Padding = new Padding(12, 8, 12, 8);
    Controls.Add(label);
    Width = 520; Height = 40;
    tick.Interval = 60;
    tick.Tick += OnTick;
    tick.Start();
  }
  protected override bool ShowWithoutActivation { get { return true; } }
  protected override CreateParams CreateParams {
    get { CreateParams cp = base.CreateParams; cp.ExStyle |= WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW | WS_EX_LAYERED | WS_EX_NOACTIVATE; return cp; }
  }
  void Place() {
    Rectangle a = Screen.PrimaryScreen.WorkingArea;
    int x = corner.EndsWith("Left") ? a.Left + 24 : a.Right - Width - 24;
    int y = corner.StartsWith("Top") ? a.Top + 24 : a.Bottom - Height - 24;
    Location = new Point(x, y);
  }
  void OnTick(object s, EventArgs e) {
    DateTime now = DateTime.UtcNow;
    bool paused = false;
    try { paused = File.Exists(flagPath) && File.ReadAllText(flagPath).Trim().ToLower() == "paused"; } catch (Exception) { paused = true; }
    if (paused) { lines.Clear(); born.Clear(); }
    if (!paused && pending.Count > 0 && now >= nextAt) {
      string l = pending.Dequeue();
      lines.Add(l); born.Add(now);
      if (lines.Count > maxLines) { lines.RemoveAt(0); born.RemoveAt(0); }
      nextAt = now.AddMilliseconds(2500);
      if (sound) System.Media.SystemSounds.Asterisk.Play();
    }
    for (int i = lines.Count - 1; i >= 0; i--) if ((now - born[i]).TotalMilliseconds > holdMs + 1000) { lines.RemoveAt(i); born.RemoveAt(i); }
    if (lines.Count == 0) {
      Opacity = 0.0;
      if (pending.Count == 0 && (now - started).TotalSeconds > 5) { tick.Stop(); Close(); }
      return;
    }
    double newest = (now - born[born.Count - 1]).TotalMilliseconds;
    double op = 0.92;
    if (newest < 250) op = 0.92 * (newest / 250.0);
    double oldest = (now - born[0]).TotalMilliseconds;
    if (oldest > holdMs) op = Math.Min(op, 0.92 * Math.Max(0.0, 1.0 - (oldest - holdMs) / 1000.0));
    label.Text = string.Join("\r\n", lines.ToArray());
    Height = 16 + lines.Count * 28;
    Place();
    Opacity = Math.Max(0.0, op);
  }
}
'@

$script = @(
  'TEST (not real chat) - Viewer1: hi, can I get a summon?',
  'TEST (not real chat) - Viewer2: nice stream',
  'TEST (not real chat) - Viewer3: the Warlock ride is cool',
  'TEST (not real chat) - Viewer4: this line should NOT be in the recording',
  'TEST (not real chat) - Viewer5: if you see this in the video, stop and read guides\CHAT-POPUP.md'
)
if ((Test-Path $flag) -and ((Get-Content $flag -Raw).Trim().ToLower() -eq 'paused')) { Write-Host "Pop-ups are PAUSED (run toggle-popups.vbs to turn them on). Nothing shown."; exit 0 }
$form = New-Object WuberChatPopup($Corner, $Hold, $Lines, [bool]$Sound, $flag, $script)
[System.Windows.Forms.Application]::EnableVisualStyles()
$form.Show()
Write-Host "Test pop-up running (about 40 seconds). Click-through: it does not take the keyboard from the game."
while ($form.Visible) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 30 }
Write-Host "Done."
