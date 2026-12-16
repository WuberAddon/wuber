<#
 SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
 make-template.ps1: turns a screenshot into a template picture for the Advanced Scene Switcher video match.
 It crops to the box you give it and makes chosen areas fully transparent, so the template keeps the SHAPE of the
 box and none of the text inside it (an account name, a character name). It only reads and writes picture files.

 Example (crop the login account box, then blank the text area inside it, coordinates are pixels of the screenshot):
   powershell -File make-template.ps1 -In shot.png -Out templates\login-account-box.png -Crop 700,420,520,90 -Blank 720,445,480,40

 -Crop  x,y,width,height   the part of the screenshot to keep
 -Blank x,y,width,height   an area INSIDE the screenshot (same coordinates as the screenshot, not the crop) to make transparent.
                           Give -Blank more than once by joining them with a semicolon:  -Blank "10,10,50,20;80,10,50,20"
 It refuses to write the template when -Blank is missing unless you also pass -NoBlank (a template with no blanked area can still hold a name).
 After it runs, OPEN the template and look at it. If you can read any name in it, blank more and run it again.
#>
param(
  [Parameter(Mandatory=$true)][string]$In,
  [Parameter(Mandatory=$true)][string]$Out,
  [Parameter(Mandatory=$true)][string]$Crop,
  [string]$Blank = "",
  [switch]$NoBlank
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not $Blank -and -not $NoBlank) { throw 'No -Blank area given. Blank the text inside the box (or pass -NoBlank if the crop has no text at all).' }
function Parse-Rect([string]$s) {
  $p = $s.Split(',') | ForEach-Object { [int]$_.Trim() }
  if ($p.Count -ne 4 -or $p[2] -le 0 -or $p[3] -le 0) { throw "bad rectangle '$s' (want x,y,width,height)" }
  return [System.Drawing.Rectangle]::new($p[0], $p[1], $p[2], $p[3])
}
$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $In).Path)
try {
  $c = Parse-Rect $Crop
  if ($c.X -lt 0 -or $c.Y -lt 0 -or $c.Right -gt $src.Width -or $c.Bottom -gt $src.Height) { throw "crop is outside the picture ($($src.Width)x$($src.Height))" }
  $dst = New-Object System.Drawing.Bitmap($c.Width, $c.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.DrawImage($src, [System.Drawing.Rectangle]::new(0,0,$c.Width,$c.Height), $c, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    if ($Blank) {
      foreach ($b in $Blank.Split(';')) {
        if (-not $b.Trim()) { continue }
        $r = Parse-Rect $b
        for ($y = $r.Top; $y -lt $r.Bottom; $y++) {
          for ($x = $r.Left; $x -lt $r.Right; $x++) {
            $cx = $x - $c.X; $cy = $y - $c.Y
            if ($cx -ge 0 -and $cy -ge 0 -and $cx -lt $c.Width -and $cy -lt $c.Height) { $dst.SetPixel($cx, $cy, [System.Drawing.Color]::FromArgb(0,0,0,0)) }
          }
        }
      }
    }
    $dir = Split-Path -Parent $Out
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (Test-Path -LiteralPath $Out) { throw "$Out exists already: pick another name (nothing is overwritten)" }
    $dst.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
    Write-Output "wrote $Out ($($c.Width)x$($c.Height)). Open it and check that no name is readable."
  } finally { $dst.Dispose() }
} finally { $src.Dispose() }
