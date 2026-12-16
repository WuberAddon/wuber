<#
  SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
  set-kit-folder.ps1: makes ready-to-import copies of the two scene collections that point at the folder you unzipped the kit into.

  The shipped files hold the placeholder WUBER_KIT_FOLDER where your folder goes, because OBS needs the full path of the overlay pages.
  This script writes Wuber-stream-1080p-READY.json and Wuber-stream-4k-READY.json next to the originals and leaves the originals alone.
  It never overwrites a file that exists already (it stops and says so).

  Most people never need this: double-clicking START HERE in the kit folder puts the scenes into OBS by itself.
  Run it from the kit folder:   powershell -ExecutionPolicy Bypass -File advanced\obs\set-kit-folder.ps1
  Pass -Folder with the kit folder if the overlay folder is somewhere else.
#>
param([string]$Folder = "")
$ErrorActionPreference = 'Stop'
if (-not $Folder) { $Folder = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }   # the kit folder: two up from advanced\obs
$Folder = (Resolve-Path -LiteralPath $Folder).Path
$overlay = Join-Path $Folder 'overlay'
if (-not (Test-Path -LiteralPath (Join-Path $overlay 'masks.html'))) { throw "No overlay\masks.html in $Folder. Pass -Folder with the kit folder." }
if (-not (Test-Path -LiteralPath (Join-Path $overlay 'wuber-logo.png'))) {
  throw "No overlay\wuber-logo.png in $Folder. Use the download zip, which has it, or copy the Wuber logo there first (see README.md)."
}
$fwd = $Folder.Replace('\', '/').TrimEnd('/')
foreach ($name in 'Wuber-stream-1080p', 'Wuber-stream-4k') {
  $in = Join-Path $PSScriptRoot ($name + '.json')
  $out = Join-Path $PSScriptRoot ($name + '-READY.json')
  if (-not (Test-Path -LiteralPath $in)) { throw "Missing $in" }
  if (Test-Path -LiteralPath $out) { throw "$out exists already: delete or rename it first (nothing is overwritten)" }
  $text = [System.IO.File]::ReadAllText($in, [System.Text.Encoding]::UTF8)
  if ($text.IndexOf('WUBER_KIT_FOLDER') -lt 0) { throw "$in has no WUBER_KIT_FOLDER placeholder (already filled in?)" }
  # the file is JSON: a forward-slash path needs no escaping
  $text = $text.Replace('WUBER_KIT_FOLDER', $fwd)
  [System.IO.File]::WriteAllText($out, $text, (New-Object System.Text.UTF8Encoding($false)))
  Write-Output "wrote $out"
}
Write-Output "Now in OBS: Scene Collection, Import, pick one of the -READY.json files."
