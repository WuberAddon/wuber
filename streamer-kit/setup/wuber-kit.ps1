<#
  SPDX-License-Identifier: GPL-3.0-only (Wuber Streamer Kit, see NOTICE.md)
  wuber-kit.ps1: the helper behind "START HERE". Plain Windows PowerShell 5.1: nothing to install, no Python.

  What "START HERE" does (-Do start, the default):
    1. finds OBS's settings folder and waits while OBS is open (it never writes while OBS runs);
    2. reads the picture size (canvas) of your OBS profile;
    3. writes ONE new scene collection, "Wuber stream", into OBS's scene collections folder, already pointing at this kit folder.
       It never overwrites a file and never touches your other scene collections, your profile, your stream key or your settings;
    4. makes it the collection OBS opens on (two lines in OBS's user.ini; a copy of that file is kept in the kit's backups folder);
    5. opens the START HERE page from this PC only (http://127.0.0.1, a random address) with a live checklist, a microphone
       picker and the mask editor. The page talks to this helper and to nothing else. Nothing is sent to the internet.

  Other uses (for the tests and for people who like a command line):
    -Do setup                      steps 1 to 4 only          (-NoWait: stop instead of waiting for OBS to close)
    -Do serve                      step 5 only                (-NoBrowser, -AddressFile FILE, -IdleMinutes N)
    -Do check [-Json]              print the checklist; exit 0 when nothing is left to do
    -Do build -Canvas 2560x1440 -Out FILE     write a collection file for that canvas (to import by hand)
    -Do safety -File FILE          the "only the game is captured" rules on any exported scene collection; exit 0 = OK
    -Do watch [-Seconds N] [-WatchLog FILE] [-WatchEvery MS]   the login cover watcher alone (it also runs inside -Do serve)

  The login cover (fail closed): in Wuber - Live a "Back in a moment" cover (Wuber - Login cover) sits above the game and is ON in the
  saved scene collection. The watcher (below) talks to OBS's own WebSocket server on 127.0.0.1 only, looks at the game capture several
  times a second and takes the cover off only while it sees Wuber's in-world marker (Wuber: Settings, This window, "Streaming: login
  cover marker"): a tiny magenta and green block that Wuber draws in the game's top-left corner while a character is in the world. Addons
  do not run at the login screen, at character select or after a crash, so there the marker cannot be, and the cover stays on. The game
  picture reaches the stream $DelayMs ms late (a Render Delay filter on Wuber - Game feed), so the cover is up before any frame without the
  marker can reach viewers; when the marker comes back, the cover stays until the marker has been seen for longer than that delay, so
  the last frames before it (a login screen) have left the delay too. If the watcher stops, hangs or loses OBS, a page under the cover (overlay\cover.html) covers the game by
  itself within a fraction of a second, because the watcher's heartbeat stops. Setup switches on OBS's WebSocket server with a long
  random password if it is off (its settings file is backed up first). Nothing is sent to the internet.
  -ObsConfig FOLDER   OBS's settings folder (default %APPDATA%\obs-studio; a portable OBS keeps it in config\obs-studio)
  -Kit FOLDER         the kit folder (default: the folder above this script)
#>
param(
  [string]$Do = 'start',
  [string]$ObsConfig = '',
  [string]$Kit = '',
  [string]$ObsProcess = 'obs64,obs32,obs',
  [string]$Canvas = '',
  [string]$Out = '',
  [string]$File = '',
  [string]$Name = 'Wuber stream',
  [string]$AddressFile = '',
  [int]$Port = 0,
  [int]$IdleMinutes = 240,
  [string]$WatchLog = '',
  [int]$WatchEvery = 100,
  [int]$Seconds = 0,
  [switch]$NoBrowser,
  [switch]$NoWait,
  [switch]$Json
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web.Extensions
if ($env:WUBER_KIT_TEST_NO_BROWSER) { $NoBrowser = $true }                 # the tests run START HERE without opening a browser
if ($env:WUBER_KIT_TEST_ADDRESS_FILE -and -not $AddressFile) { $AddressFile = $env:WUBER_KIT_TEST_ADDRESS_FILE }

$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:MicPlaceholder = 'wuber-kit-pick-your-microphone'
$script:MusicFiles = @('.mp3', '.ogg', '.m4a', '.wav', '.flac')
$script:VideoFiles = @('.mp4', '.m4v', '.webm')
# OBS's own numbers (1.0 = the slider at the top). Game sound about 8 dB down (the guides' "70 percent" on a Stream Deck dial); the
# music 9 dB down on the waiting scenes, and overlay\music-core.js takes another 8 dB off in Wuber - Live, so it sits under the game.
$script:GameVolume = 0.398
$script:MusicVolume = 0.355
$script:MusicScenes = @('Wuber - Live', 'Wuber - Starting soon', 'Wuber - Be right back', 'Wuber - Auto away', 'Wuber - Privacy screen')
$script:DelayMs = 500          # the login cover delay: the game picture and sound reach the stream this much later (advanced\obs\build_collection.py DELAY_MS)
$script:MarkSize = 16          # Wuber's in-world marker: two blocks of 16 x 16 screen pixels, magenta then green, top left (Wuber UI/StreamMark.lua)
$script:GameWindow = 'World of Warcraft:GxWindowClass:Wow.exe'
$script:GameExes = @('wow.exe', 'wowclassic.exe', 'wow-64.exe', 'wowb.exe')
$script:ForbiddenIds = @('window_capture', 'monitor_capture', 'display_capture', 'screen_capture', 'xshm_input',
  'pipewire-screen-capture-source', 'pipewire-window-capture-source')
$script:DesktopAudioIds = @('wasapi_output_capture', 'pulse_output_capture', 'coreaudio_output_capture')
$script:BrowserWords = 'chrome|msedge|edge\.exe|firefox|opera|brave|vivaldi|chromium|iexplore|waterfox|librewolf|safari'
$script:ChatWords = 'chat|social[ _-]?stream|socialstream|\bssn\b'

# ---------------------------------------------------------------- small helpers
function Say([string]$text, [string]$colour = 'Gray') { Write-Host $text -ForegroundColor $colour }

function Get-K($dict, [string]$key) {
  if ($null -eq $dict) { return $null }
  if ($dict -is [System.Collections.Generic.IDictionary[string, object]]) { if ($dict.ContainsKey($key)) { return $dict[$key] } else { return $null } }
  if ($dict -is [System.Collections.IDictionary]) { if (([System.Collections.IDictionary]$dict).Contains($key)) { return $dict[$key] } }
  return $null
}

function New-Serializer {
  $s = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $s.MaxJsonLength = [int]::MaxValue
  $s.RecursionLimit = 200
  return $s
}
function Read-Json([string]$path) { return (New-Serializer).DeserializeObject([System.IO.File]::ReadAllText($path, $script:Utf8)) }

function Write-TextNew([string]$path, [string]$text) {      # never overwrites: fails if the file is there
  $bytes = $script:Utf8.GetBytes($text)
  $fs = New-Object System.IO.FileStream($path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
  try { $fs.Write($bytes, 0, $bytes.Length) } finally { $fs.Dispose() }
}
function Write-BytesAtomic([string]$path, [byte[]]$bytes) {   # the old file is replaced in one step, never half written
  $tmp = $path + '.new-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
  [System.IO.File]::WriteAllBytes($tmp, $bytes)
  if (-not (Test-Path -LiteralPath $path)) { [System.IO.File]::Move($tmp, $path); return }
  for ($try = 0; $try -lt 20; $try++) {
    try { [System.IO.File]::Replace($tmp, $path, [NullString]::Value); return } catch { Start-Sleep -Milliseconds 100 }
  }
  [System.IO.File]::Copy($tmp, $path, $true)        # the file was busy every time: write it the plain way
  [System.IO.File]::Delete($tmp)
}
function Write-TextAtomic([string]$path, [string]$text) { Write-BytesAtomic $path $script:Utf8.GetBytes($text) }

function Same-Path([string]$a, [string]$b) {
  if (-not $a -or -not $b) { return $false }
  return ($a.Replace('\', '/').TrimEnd('/').ToLowerInvariant() -eq $b.Replace('\', '/').TrimEnd('/').ToLowerInvariant())
}

function Get-KitFolder {
  $k = $Kit
  if (-not $k) { $k = Split-Path -Parent $PSScriptRoot }
  return (Resolve-Path -LiteralPath $k).Path.TrimEnd('\')
}
function Get-OverlayFwd([string]$kitFolder) { return $kitFolder.Replace('\', '/').TrimEnd('/') + '/overlay' }

function Save-Backup([string]$kitFolder, [string]$path, [string]$stamp) {
  $dir = Join-Path (Join-Path $kitFolder 'backups') $stamp
  [void][System.IO.Directory]::CreateDirectory($dir)
  $to = Join-Path $dir (Split-Path -Leaf $path)
  $n = 1
  while (Test-Path -LiteralPath $to) { $n++; $to = Join-Path $dir ((Split-Path -Leaf $path) + '.' + $n) }
  [System.IO.File]::Copy($path, $to)
  return $to
}

# ---------------------------------------------------------------- OBS's own files (read; two lines written in step 4)
function Read-IniValue([string]$path, [string]$section, [string]$key) {
  if (-not $path -or -not (Test-Path -LiteralPath $path)) { return $null }
  $inside = $false
  foreach ($line in [System.IO.File]::ReadAllLines($path, $script:Utf8)) {
    $t = $line.Trim().TrimStart([char]0xFEFF)
    if ($t.StartsWith('[') -and $t.EndsWith(']')) { $inside = ($t.Substring(1, $t.Length - 2) -ceq $section); continue }
    if ($inside) {
      $i = $t.IndexOf('=')
      if ($i -gt 0 -and $t.Substring(0, $i).Trim() -ceq $key) { return $t.Substring($i + 1).Trim() }
    }
  }
  return $null
}

function Set-IniValues([string]$path, [string]$section, $pairs) {
  $raw = [System.IO.File]::ReadAllBytes($path)
  $bom = ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)
  $skip = 0
  if ($bom) { $skip = 3 }
  $text = $script:Utf8.GetString($raw, $skip, $raw.Length - $skip)
  $nl = [string][char]10
  if ($text.Contains([string][char]13 + [char]10)) { $nl = [string][char]13 + [char]10 }
  $lines = New-Object System.Collections.Generic.List[string]
  foreach ($l in $text.Split([char]10)) { $lines.Add($l.TrimEnd([char]13)) }
  $start = -1; $end = $lines.Count
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $t = $lines[$i].Trim()
    if ($t.StartsWith('[') -and $t.EndsWith(']')) {
      if ($start -ge 0) { $end = $i; break }
      if ($t.Substring(1, $t.Length - 2) -ceq $section) { $start = $i }
    }
  }
  if ($start -lt 0) {
    if ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -ne '') { $lines.Add('') }
    $lines.Add('[' + $section + ']'); $start = $lines.Count - 1; $end = $lines.Count
  }
  foreach ($key in $pairs.Keys) {
    $found = $false
    for ($i = $start + 1; $i -lt $end; $i++) {
      $eq = $lines[$i].IndexOf('=')
      if ($eq -gt 0 -and $lines[$i].Substring(0, $eq).Trim() -ceq $key) { $lines[$i] = $key + '=' + $pairs[$key]; $found = $true; break }
    }
    if (-not $found) {
      $at = $end
      while ($at -gt $start + 1 -and $lines[$at - 1].Trim() -eq '') { $at-- }
      $lines.Insert($at, $key + '=' + $pairs[$key]); $end++
    }
  }
  $body = $script:Utf8.GetBytes([string]::Join($nl, $lines.ToArray()))
  if ($bom) { $body = [byte[]](0xEF, 0xBB, 0xBF) + $body }
  Write-BytesAtomic $path $body
}

function Get-ObsFolder {
  if ($ObsConfig) { return $ObsConfig.TrimEnd('\') }
  return (Join-Path $env:APPDATA 'obs-studio')
}
function Get-MainIni([string]$obs) {      # OBS 31 and newer keep "which collection" in user.ini, older ones in global.ini
  $u = Join-Path $obs 'user.ini'; $g = Join-Path $obs 'global.ini'
  if (Read-IniValue $u 'Basic' 'Profile') { return $u }
  if (Read-IniValue $g 'Basic' 'Profile') { return $g }
  if (Test-Path -LiteralPath $u) { return $u }
  if (Test-Path -LiteralPath $g) { return $g }
  return $null
}
function Get-ProfileIni([string]$obs) {
  $main = Get-MainIni $obs
  $dir = Read-IniValue $main 'Basic' 'ProfileDir'
  $root = Join-Path (Join-Path $obs 'basic') 'profiles'
  if ($dir) { $p = Join-Path (Join-Path $root $dir) 'basic.ini'; if (Test-Path -LiteralPath $p) { return $p } }
  if (Test-Path -LiteralPath $root) {
    foreach ($d in Get-ChildItem -LiteralPath $root -Directory) { $p = Join-Path $d.FullName 'basic.ini'; if (Test-Path -LiteralPath $p) { return $p } }
  }
  return $null
}
function Get-Canvas([string]$obs) {
  $ini = Get-ProfileIni $obs
  $w = 0; $h = 0
  [void][int]::TryParse([string](Read-IniValue $ini 'Video' 'BaseCX'), [ref]$w)
  [void][int]::TryParse([string](Read-IniValue $ini 'Video' 'BaseCY'), [ref]$h)
  if ($w -lt 320 -or $h -lt 240 -or $w -gt 16384 -or $h -gt 16384) { return @(1920, 1080) }
  return @($w, $h)
}
# OBS's own version, as it wrote it in global.ini (LastVersion = major << 24 | minor << 16 | patch); $null when unknown
function Get-ObsVersion([string]$obs) {
  $raw = Read-IniValue (Join-Path $obs 'global.ini') 'General' 'LastVersion'
  $n = [int64]0
  if (-not $raw -or -not [int64]::TryParse([string]$raw, [ref]$n) -or $n -le 0) { return $null }
  return New-Object System.Version ([int]($n -shr 24)), ([int](($n -shr 16) -band 255)), ([int]($n -band 65535))
}
$script:CoverMinObs = New-Object System.Version 30, 2, 0     # OBS keeps its WebSocket settings where the kit writes them from 30.2 on
function Get-OldObsText([System.Version]$v) {
  return ("Your OBS is version $($v.Major).$($v.Minor).$($v.Build). The login cover needs OBS 30.2 or newer. Update OBS (in OBS: Help, Check For Updates, or get it from https://obsproject.com/), open it once, close it, then double-click START HERE again.")
}
function Test-ObsRunning {
  foreach ($n in $ObsProcess.Split(',')) {
    $n = $n.Trim()
    if ($n -and (Get-Process -Name $n -ErrorAction SilentlyContinue)) { return $true }
  }
  return $false
}
function Get-Collections([string]$obs) {
  $scenes = Join-Path (Join-Path $obs 'basic') 'scenes'
  $list = New-Object System.Collections.ArrayList
  if (-not (Test-Path -LiteralPath $scenes)) { return $list }
  foreach ($f in Get-ChildItem -LiteralPath $scenes -File) {
    if ($f.Extension -ne '.json') { continue }
    $info = @{ file = $f.FullName; fileName = $f.Name; name = ''; ours = $false; overlay = ''; data = $null }
    try {
      $d = Read-Json $f.FullName
      $info.data = $d
      $info.name = [string](Get-K $d 'name')
      foreach ($s in @(Get-K $d 'sources')) {
        if ((Get-K $s 'id') -eq 'browser_source' -and (Get-K $s 'name') -eq 'Privacy masks') {
          $lf = [string](Get-K (Get-K $s 'settings') 'local_file')
          if ($lf.Replace('\', '/') -match '^(.*)/masks\.html$') { $info.ours = $true; $info.overlay = $Matches[1] }
        }
      }
    } catch { }
    [void]$list.Add($info)
  }
  return $list
}
function Get-ActiveName([string]$obs) { return [string](Read-IniValue (Get-MainIni $obs) 'Basic' 'SceneCollection') }
function Find-Mine([string]$obs, [string]$kitFolder) {     # the collection in OBS that points at this kit folder
  $overlay = Get-OverlayFwd $kitFolder
  $active = Get-ActiveName $obs
  $mine = $null
  foreach ($c in @(Get-Collections $obs)) {
    if ($c.ours -and (Same-Path $c.overlay $overlay)) {
      if ($null -eq $mine -or $c.name -eq $active) { $mine = $c }
    }
  }
  return $mine
}

# ---------------------------------------------------------------- the scene collection (the same layout as advanced\obs\build_collection.py)
function New-Collection([int]$CW, [int]$CH, [string]$name, [string]$overlay, [string]$mic) {
  $K = [Math]::Min($CW / 1920.0, $CH / 1080.0)
  $HALF = $CH / 2.0
  $colNight = 4279634699; $colGold = 4282303993      # night 0B0B16 and gold F9C53E, the way OBS stores colours

  function Src([string]$nm, [string]$sid, $settings, [bool]$muted = $false, [int]$mixers = 255) {
    $hot = [ordered]@{ 'libobs.mute' = @(); 'libobs.unmute' = @(); 'libobs.push-to-mute' = @(); 'libobs.push-to-talk' = @() }
    if ($sid -eq 'browser_source') { $hot['ObsBrowser.Refresh'] = @() }
    return [ordered]@{
      prev_ver = 520093699; name = $nm; uuid = [guid]::NewGuid().ToString(); id = $sid; versioned_id = $sid
      settings = $settings; mixers = $mixers; sync = 0; flags = 0; volume = 1.0; balance = 0.5
      enabled = $true; muted = $muted; 'push-to-mute' = $false; 'push-to-mute-delay' = 0
      'push-to-talk' = $false; 'push-to-talk-delay' = 0; hotkeys = $hot
      deinterlace_mode = 0; deinterlace_field_order = 0; monitoring_type = 0; private_settings = @{}
    }
  }
  function It($src, [int]$idn, [double]$x = 0, [double]$y = 0, [double]$w = 0, [double]$h = 0, [bool]$fit = $false, [bool]$visible = $true) {
    if ($fit) { $x = 0; $y = 0; $w = $CW; $h = $CH }
    $bt = 0
    if ($w -gt 0) { $bt = 2 }
    return [ordered]@{
      name = $src.name; source_uuid = $src.uuid; visible = $visible; locked = $false; rot = 0.0
      scale_ref = [ordered]@{ x = [double]$CW; y = [double]$CH }; align = 5
      bounds_type = $bt; bounds_align = 0; bounds_crop = $false
      crop_left = 0; crop_top = 0; crop_right = 0; crop_bottom = 0
      id = $idn; group_item_backup = $false
      pos = [ordered]@{ x = $x; y = $y }
      pos_rel = [ordered]@{ x = ($x - $CW / 2.0) / $HALF; y = ($y - $CH / 2.0) / $HALF }
      scale = [ordered]@{ x = 1.0; y = 1.0 }; scale_rel = [ordered]@{ x = 1.0; y = 1.0 }
      bounds = [ordered]@{ x = $w; y = $h }
      bounds_rel = [ordered]@{ x = $w / $HALF; y = $h / $HALF }
      scale_filter = 'disable'; blend_method = 'default'; blend_type = 'normal'
      show_transition = @{ duration = 0 }; hide_transition = @{ duration = 0 }; private_settings = @{}
    }
  }
  function DelayFilter {
    return [ordered]@{
      prev_ver = 520093699; name = 'Login cover delay'; uuid = [guid]::NewGuid().ToString(); id = 'gpu_delay'; versioned_id = 'gpu_delay'
      settings = [ordered]@{ delay_ms = $script:DelayMs }; mixers = 0; sync = 0; flags = 0; volume = 1.0; balance = 0.5
      enabled = $true; muted = $false; 'push-to-mute' = $false; 'push-to-mute-delay' = 0; 'push-to-talk' = $false
      'push-to-talk-delay' = 0; hotkeys = @{}; deinterlace_mode = 0; deinterlace_field_order = 0; monitoring_type = 0; private_settings = @{}
    }
  }
  function Scn([string]$nm, $items) {
    return (Src $nm 'scene' ([ordered]@{ id_counter = @($items).Count; custom_size = $false; items = @($items) }) $false 0)
  }
  $css = 'body { background-color: rgba(0, 0, 0, 0); margin: 0px auto; overflow: hidden; }'
  $zoom = ''
  if ($K -ne 1) { $zoom = ' html { zoom: ' + $K.ToString('0.#####', [System.Globalization.CultureInfo]::InvariantCulture) + '; }' }
  function Page([string]$nm, [string]$fname, [double]$w, [double]$h, [bool]$zoomed = $false) {
    $c = $css
    if ($zoomed) { $c = $css + $zoom }
    return (Src $nm 'browser_source' ([ordered]@{
          is_local_file = $true; local_file = $overlay + '/' + $fname; width = [int][Math]::Floor($w); height = [int][Math]::Floor($h)
          fps_custom = $false; shutdown = $false; restart_when_active = $false; reroute_audio = $false
          css = $c
        }) $true)
  }
  function Colour([string]$nm) { return (Src $nm 'color_source_v3' ([ordered]@{ color = $colNight; width = $CW; height = $CH })) }
  function Txt([string]$nm, [string]$text, [double]$size) {
    return (Src $nm 'text_gdiplus_v3' ([ordered]@{
          text = $text; align = 'center'; valign = 'center'; color = $colGold
          font = [ordered]@{ face = 'Segoe UI'; size = [int][Math]::Floor($size * $K); style = 'Bold'; flags = 1 }; extents = $false
        }))
  }

  $game = Src 'Wow game capture' 'game_capture' ([ordered]@{
      capture_mode = 'window'; window = $script:GameWindow; priority = 2; capture_cursor = $true
      allow_transparency = $false; limit_framerate = $false; capture_overlays = $false; anti_cheat_hook = $true; hook_rate = 1 })
  # the masks are canvas sized: masks.html works out where the game picture sits, so there is no size to type
  $masks = Page 'Privacy masks' 'masks.html' $CW $CH
  $panic = Page 'Privacy masks - PANIC' 'masks-panic.html' $CW $CH
  $panel = Page 'Wuber panel' 'panel.html' (640 * $K) (200 * $K) $true
  $banner = Page 'Back soon banner' 'brb-banner.html' (480 * $K) (300 * $K) $true
  $bar = Page 'Wuber bottom bar' 'bottom-bar.html' $CW $CH
  $night = Colour 'Night background'; $night2 = Colour 'Night cover'; $night3 = Colour 'Night away'
  $nl = [string][char]10
  $soon = Txt 'Starting soon text' ('Starting soon' + $nl + 'WoW Forever with Wuber') 72
  $back = Txt 'Back in a moment text' 'Back in a moment' 110
  # the game sound and the mic live INSIDE the Live scene, so OBS mixes them only while Live is on air
  $gameAudio = Src 'Game audio' 'wasapi_process_output_capture' ([ordered]@{ window = $script:GameWindow; priority = 2 })
  $gameAudio['sync'] = [int64]$script:DelayMs * 1000000          # the sound waits as long as the picture (the login cover delay)
  # the login cover's backup: covers the whole picture unless the watcher's heartbeat says it sees Wuber's marker
  $coverPage = Page 'Login cover backup' 'cover.html' $CW $CH
  $micSrc = Src 'Mic/Aux' 'wasapi_input_capture' ([ordered]@{ device_id = $mic })

  $gameAudio['volume'] = $script:GameVolume
  # the music: the kit's own player page, its sound mixed by OBS as a source of its own (never Desktop Audio)
  $music = Src 'Music' 'browser_source' ([ordered]@{
      is_local_file = $true; local_file = $overlay + '/music.html'; width = 16; height = 16
      fps_custom = $false; shutdown = $false; restart_when_active = $false; reroute_audio = $true; webpage_control_level = 2
      css = $css })
  $music['volume'] = $script:MusicVolume
  # the away videos: 1920 wide at most (OBS scales the page up), and closed by OBS in every scene that does not show it
  $s = [Math]::Min(1.0, 1920.0 / $CW)
  $videos = Src 'Away videos' 'browser_source' ([ordered]@{
      is_local_file = $true; local_file = $overlay + '/videos.html'; width = [int][Math]::Floor($CW * $s + 0.5); height = [int][Math]::Floor($CH * $s + 0.5)
      fps_custom = $false; shutdown = $true; restart_when_active = $false; reroute_audio = $true; webpage_control_level = 2
      css = $css })
  $videos['volume'] = $script:MusicVolume
  $sMasks = Scn 'Wuber - Masks' @((It $masks 1 -fit $true), (It $panic 2 -fit $true -visible $false))
  $PW = 640 * $K; $PH = 200 * $K
  $MX = 0.1 * $CW; $MY = 0.1 * $CH; $MW = 0.8 * $CW; $MH = 0.8 * $CH
  # the game, held back by the login cover delay (the watcher looks at the game capture itself, which is not delayed)
  $sFeed = Scn 'Wuber - Game feed' @((It $game 1 -fit $true))
  $sFeed['filters'] = @(DelayFilter)
  # the login cover: ON in the saved file, so with nothing running the game is hidden; only the watcher takes it off
  $sCover = Scn 'Wuber - Login cover' @((It $night2 1 -fit $true), (It $back 2 $MX $MY $MW $MH),
    (It $panel 3 (($CW - $PW) / 2) ($CH - 260 * $K) $PW $PH))
  # the cover (and its backup page) sit above the masks and the panel: while it is up, viewers see one clean "Back in a moment" card
  $sLive = Scn 'Wuber - Live' @((It $sFeed 1 -fit $true), (It $sMasks 4 -fit $true), (It $panel 5 ($CW - $PW - 20 * $K) ($CH - $PH - 68 * $K) $PW $PH),
    (It $coverPage 2 -fit $true), (It $sCover 3 -fit $true), (It $gameAudio 6), (It $micSrc 7), (It $music 9 0 0 16 16), (It $bar 8 -fit $true))
  $sSoon = Scn 'Wuber - Starting soon' @((It $night 1 -fit $true), (It $soon 2 $MX $MY $MW $MH),
    (It $panel 3 (($CW - $PW) / 2) ($CH - 260 * $K) $PW $PH), (It $music 5 0 0 16 16), (It $bar 4 -fit $true))
  $sPriv = Scn 'Wuber - Privacy screen' @((It $night2 1 -fit $true), (It $back 2 $MX $MY $MW $MH),
    (It $panel 3 (($CW - $PW) / 2) ($CH - 260 * $K) $PW $PH), (It $music 4 0 0 16 16))
  function Away([string]$nm) {
    return (Scn $nm @((It $night3 1 -fit $true), (It $videos 6 -fit $true), (It $banner 2 (($CW - 480 * $K) / 2) (250 * $K) (480 * $K) (300 * $K)),
        (It $panel 3 (($CW - $PW) / 2) ($CH - $PH - 120 * $K) $PW $PH), (It $music 5 0 0 16 16), (It $bar 4 -fit $true)))
  }
  $sBrb = Away 'Wuber - Be right back'
  $sAuto = Away 'Wuber - Auto away'

  $order = @('Wuber - Live', 'Wuber - Starting soon', 'Wuber - Be right back', 'Wuber - Auto away', 'Wuber - Privacy screen', 'Wuber - Masks',
    'Wuber - Game feed', 'Wuber - Login cover')
  return [ordered]@{
    current_scene = 'Wuber - Starting soon'; current_program_scene = 'Wuber - Starting soon'
    scene_order = @($order | ForEach-Object { @{ name = $_ } })
    name = $name
    sources = @($sLive, $sSoon, $sBrb, $sAuto, $sPriv, $sMasks, $sFeed, $sCover, $game, $masks, $panic, $panel, $banner, $bar,
      $night, $night2, $night3, $soon, $back, $coverPage, $gameAudio, $music, $videos, $micSrc)
    groups = @(); quick_transitions = @(); transitions = @(); saved_projectors = @()
    current_transition = 'Fade'; transition_duration = 300; preview_locked = $false
    scaling_enabled = $false; scaling_level = 0; scaling_off_x = 0.0; scaling_off_y = 0.0
    'virtual-camera' = @{ type2 = 3 }; modules = @{}; resolution = [ordered]@{ x = $CW; y = $CH }; version = 2
  }
}

# ---------------------------------------------------------------- the music folder (the streamer's own files; the kit never downloads any)
function Get-Tracks([string]$kitFolder) { return , (Get-Files $kitFolder 'music' $script:MusicFiles) }
function Get-Files([string]$kitFolder, [string]$sub, $types) {          # paths below that folder of the kit, with forward slashes
  $dir = Join-Path $kitFolder $sub
  $list = New-Object System.Collections.Generic.List[string]
  if (Test-Path -LiteralPath $dir) {
    foreach ($f in Get-ChildItem -LiteralPath $dir -File -Recurse -ErrorAction SilentlyContinue) {
      if ($types -notcontains $f.Extension.ToLowerInvariant()) { continue }
      $rel = $f.FullName.Substring($dir.Length + 1).Replace('\', '/')
      if (('/' + $rel).Contains('/_to_delete/')) { continue }
      $list.Add($rel)
    }
  }
  $list.Sort([System.StringComparer]::OrdinalIgnoreCase)
  return , $list.ToArray()
}
# makes the folder and its licence list if they are missing (never changes either), and tells the player page what is in it
function Update-MusicList([string]$kitFolder) {
  $dir = Join-Path $kitFolder 'music'
  [void][System.IO.Directory]::CreateDirectory($dir)
  $lic = Join-Path $dir 'LICENCES.txt'
  if (-not (Test-Path -LiteralPath $lic)) {
    Write-TextNew $lic ("My stream music: where it came from and why I may stream it`r`nTrack or album | Source | Licence`r`n")
  }
  $tracks = Get-Tracks $kitFolder
  $text = 'window.WUBER_MUSIC = ' + (New-Serializer).Serialize(@{ tracks = [object[]]$tracks }) + ';' + [string][char]10
  $f = Join-Path (Join-Path $kitFolder 'overlay') 'music-list.js'
  if (-not (Test-Path -LiteralPath $f) -or [System.IO.File]::ReadAllText($f, $script:Utf8) -cne $text) { Write-TextAtomic $f $text }
  return , $tracks
}
# the away videos: the same for the videos folder and overlay\videos.html
function Update-VideoList([string]$kitFolder) {
  [void][System.IO.Directory]::CreateDirectory((Join-Path $kitFolder 'videos'))
  $videos = Get-Files $kitFolder 'videos' $script:VideoFiles
  $text = 'window.WUBER_VIDEOS = ' + (New-Serializer).Serialize(@{ videos = [object[]]$videos }) + ';' + [string][char]10
  $f = Join-Path (Join-Path $kitFolder 'overlay') 'videos-list.js'
  if (-not (Test-Path -LiteralPath $f) -or [System.IO.File]::ReadAllText($f, $script:Utf8) -cne $text) { Write-TextAtomic $f $text }
  return , $videos
}
function Add-Licence($body) {
  $parts = @()
  foreach ($key in 'track', 'source', 'licence') {
    $v = (([string](Get-K $body $key)) -replace '[\x00-\x1f\x7f|]', ' ').Trim()
    if (-not $v) { return @{ ok = $false; message = 'Fill in all three: the track or album, where it came from, and its licence.' } }
    if ($v.Length -gt 200) { $v = $v.Substring(0, 200) }
    $parts += $v
  }
  $kitFolder = Get-KitFolder
  [void](Update-MusicList $kitFolder)
  $f = Join-Path (Join-Path $kitFolder 'music') 'LICENCES.txt'
  $lead = ''
  $have = [System.IO.File]::ReadAllText($f, $script:Utf8)
  if ($have -and -not $have.EndsWith([string][char]10)) { $lead = "`r`n" }
  [System.IO.File]::AppendAllText($f, $lead + [string]::Join(' | ', $parts) + "`r`n", $script:Utf8)
  return @{ ok = $true; message = 'Added to music\LICENCES.txt.' }
}
function Open-MusicFolder {
  $kitFolder = Get-KitFolder
  [void](Update-MusicList $kitFolder)
  $dir = Join-Path $kitFolder 'music'
  if (-not $NoBrowser) { Start-Process explorer.exe -ArgumentList ('"' + $dir + '"') }
  return @{ ok = $true; message = "Your music folder: $dir" }
}

# ---------------------------------------------------------------- "only the game is captured" (the same rules as advanced\tools\check_collection.py)
function Get-Strings($o) {
  if ($o -is [string]) { return @($o) }
  $out = New-Object System.Collections.ArrayList
  if ($o -is [System.Collections.IDictionary] -or $o -is [System.Collections.Generic.IDictionary[string, object]]) {
    foreach ($k in @($o.Keys)) { [void]$out.Add([string]$k); foreach ($s in @(Get-Strings $o[$k])) { [void]$out.Add($s) } }
  } elseif ($o -is [System.Collections.IEnumerable]) {
    foreach ($v in $o) { foreach ($s in @(Get-Strings $v)) { [void]$out.Add($s) } }
  }
  return $out
}
function Test-Safety($col, [string]$overlay) {
  $p = New-Object System.Collections.ArrayList
  foreach ($key in @($col.Keys)) {
    if ([string]$key -like 'DesktopAudioDevice*') { [void]$p.Add("$($key): Desktop Audio is not allowed (it puts every Windows sound on the stream; set it to Disabled in Settings, Audio)") }
    if ([string]$key -like 'AuxAudioDevice*') { [void]$p.Add("$($key): a microphone set in Settings, Audio is on air in every scene (set Mic/Auxiliary Audio to Disabled there; the kit's Mic/Aux lives inside Wuber - Live)") }
  }
  foreach ($s in @(Get-K $col 'sources')) {
    $sid = [string](Get-K $s 'id'); $nm = [string](Get-K $s 'name'); $st = Get-K $s 'settings'
    $shown = @($nm)
    if ($sid -eq 'browser_source') { $shown += @([string](Get-K $st 'local_file'), [string](Get-K $st 'url')) }
    elseif ($sid.StartsWith('text_') -and ((Get-K $st 'read_from_file') -or (Get-K $st 'from_file'))) { $shown += @([string](Get-K $st 'file'), [string](Get-K $st 'text_file')) }
    if (($sid -eq 'browser_source' -or $sid.StartsWith('text_')) -and (@($shown | Where-Object { $_ -match $script:ChatWords }).Count -gt 0)) {
      [void]$p.Add("$($nm): a chat box is not allowed (viewer chat stays off the stream, on your own screen only)")
    }
    if ($script:DesktopAudioIds -contains $sid) { [void]$p.Add("$($nm): Desktop Audio is not allowed (it puts every Windows sound on the stream)") }
    if ($script:ForbiddenIds -contains $sid) { [void]$p.Add("$($nm): $sid is not allowed (no Display, Window or Monitor Capture, ever)") }
    if ($sid -eq 'browser_source') {
      $lf = [string](Get-K $st 'local_file')
      if (Get-K $st 'url') { [void]$p.Add("$($nm): browser source with a web address (only local files of the kit are allowed)") }
      if (-not (Get-K $st 'is_local_file') -or -not $lf.ToLowerInvariant().EndsWith('.html')) { [void]$p.Add("$($nm): browser source must be a local .html file (tick 'Local file')") }
      elseif ($overlay -and -not $lf.Replace('\', '/').ToLowerInvariant().StartsWith($overlay.Replace('\', '/').TrimEnd('/').ToLowerInvariant() + '/')) {
        [void]$p.Add("$($nm): browser source must be a local file inside $overlay")
      }
    } elseif ($sid -eq 'game_capture') {
      $w = [string](Get-K $st 'window')
      if ((Get-K $st 'capture_mode') -ne 'window') { [void]$p.Add("$($nm): game capture must be 'Capture specific window' (not any fullscreen application)") }
      if ($w -and ($script:GameExes -notcontains $w.Split(':')[-1].ToLowerInvariant())) { [void]$p.Add("$($nm): game capture window '$w' is not the WoW window") }
    } elseif ($sid -eq 'vlc_source') {
      foreach ($e in @(Get-K $st 'playlist')) { if (([string](Get-K $e 'value')).Contains('://')) { [void]$p.Add("$($nm): playlist entry is a web address (use your own files)") } }
    } elseif ($sid -eq 'ffmpeg_source' -or $sid -eq 'media_source') {
      $ilf = Get-K $st 'is_local_file'
      if ((Get-K $st 'input') -or ($null -ne $ilf -and $ilf -eq $false)) { [void]$p.Add("$($nm): media source from a web address") }
    }
    if ($sid -ne 'browser_source' -and $null -ne $st) {
      foreach ($t in @(Get-Strings $st)) { if ($t -match $script:BrowserWords) { [void]$p.Add("$($nm): a setting mentions a web browser"); break } }
    }
  }
  return $p
}

# ---------------------------------------------------------------- microphones (read from the Windows registry: nothing is opened or recorded)
function Get-Mics {
  $list = New-Object System.Collections.ArrayList
  if ($env:WUBER_KIT_TEST_MICS) {      # the tests give a made-up list
    foreach ($m in @((New-Serializer).DeserializeObject($env:WUBER_KIT_TEST_MICS))) {
      [void]$list.Add(@{ id = [string]$m['id']; name = [string]$m['name']; phone = ([string]$m['name'] -match 'Hands-Free|Hands Free|HF Audio') })
    }
    return $list
  }
  $base = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Capture'
  if (-not (Test-Path -LiteralPath $base)) { return $list }
  foreach ($k in Get-ChildItem -LiteralPath $base -ErrorAction SilentlyContinue) {
    try {
      $state = (Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction Stop).DeviceState
      if (([int64]$state -band 15) -ne 1) { continue }                       # 1 = plugged in and switched on
      $pp = Get-ItemProperty -LiteralPath (Join-Path $k.PSPath 'Properties') -ErrorAction Stop
      $desc = [string]$pp.'{a45c254e-df1c-4efd-8020-67d146a850e0},2'
      $iface = [string]$pp.'{b3f8fa53-0004-438e-9003-51a46e139bfc},6'
      $nm = $desc
      if ($iface) { $nm = "$desc ($iface)" }
      if ($nm -match 'Stereo Mix|What U Hear|Wave Out') { continue }          # not microphones: they carry every sound of the PC
      [void]$list.Add(@{ id = '{0.0.1.00000000}.' + $k.PSChildName.ToLowerInvariant(); name = $nm; phone = ($nm -match 'Hands-Free|Hands Free|HF Audio') })
    } catch { }
  }
  return $list
}

# ---------------------------------------------------------------- the login cover: OBS's WebSocket server and the watcher
function Get-WsConfigPath([string]$obs) { return Join-Path (Join-Path (Join-Path $obs 'plugin_config') 'obs-websocket') 'config.json' }
function New-Password {
  $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'
  $bytes = New-Object byte[] 32
  $rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider
  $rng.GetBytes($bytes); $rng.Dispose()
  return -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
}
# OBS's WebSocket server on, with a password. A server that is already on is left exactly as it is (the streamer's own port and
# password, which the watcher then uses). Returns 'kept' or 'on'.
function Set-WsConfig([string]$obs, [string]$kitFolder, [string]$stamp) {
  $f = Get-WsConfigPath $obs
  $cfg = $null
  if (Test-Path -LiteralPath $f) { try { $cfg = Read-Json $f } catch { $cfg = $null } }
  if ($cfg -and (Get-K $cfg 'server_enabled') -eq $true -and [int](Get-K $cfg 'server_port') -gt 0 -and
      ((Get-K $cfg 'auth_required') -ne $true -or [string](Get-K $cfg 'server_password'))) { return 'kept' }
  $new = [ordered]@{ alerts_enabled = $false; auth_required = $true; first_load = $false; server_enabled = $true; server_password = ''; server_port = 4455 }
  if ($cfg) {
    foreach ($k in @($cfg.Keys)) { if (-not $new.Contains([string]$k)) { $new[[string]$k] = $cfg[$k] } }
    if ([int](Get-K $cfg 'server_port') -gt 0) { $new['server_port'] = [int](Get-K $cfg 'server_port') }
    if ([string](Get-K $cfg 'server_password')) { $new['server_password'] = [string](Get-K $cfg 'server_password') }
    [void](Save-Backup $kitFolder $f $stamp)
  }
  $new['server_enabled'] = $true; $new['auth_required'] = $true; $new['first_load'] = $false
  $own = [bool]$new['server_password']
  if (-not $own) { $new['server_password'] = New-Password }
  [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $f))
  Write-TextAtomic $f ($new | ConvertTo-Json)
  if ($own) { return 'on-own' }
  return 'on'
}
function Test-HasCover($col) {
  $names = @{}
  foreach ($s in @(Get-K $col 'sources')) { $names[[string](Get-K $s 'name')] = 1 }
  return ($names.ContainsKey('Wuber - Login cover') -and $names.ContainsKey('Login cover backup') -and $names.ContainsKey('Wuber - Game feed'))
}

# The watcher runs on a thread of its own (a runspace), so the page never slows it down. $shared tells the page what it sees.
$script:WatcherCode = {
  param($shared, [string]$cfgPath, [int]$markSize, [string]$logPath, [int]$everyMs, [int]$delayMs)
  $ErrorActionPreference = 'Stop'
  Add-Type -AssemblyName System.Drawing
  Add-Type -AssemblyName System.Web.Extensions
  $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $ser.MaxJsonLength = [int]::MaxValue
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $LIVE = 'Wuber - Live'; $FEED = 'Wuber - Game feed'; $GAME = 'Wow game capture'; $COVER = 'Wuber - Login cover'
  $none = [System.Threading.CancellationToken]::None
  $buf = New-Object byte[] 262144
  $state = @{ ws = $null; rid = 0 }
  $log = $null
  if ($logPath) { $log = New-Object System.IO.StreamWriter($logPath, $true, $utf8); $log.AutoFlush = $true; $log.WriteLine('utc_start,utc_shot,utc_done,seen,safe,cover_set,shot_ms,source_w') }
  # the stream is $delayMs behind OBS: when the marker comes back, the frames of the last $delayMs (a login screen, say) are still
  # on their way to the stream. So the cover comes off only once the marker has been seen without a break for longer than that.
  $holdMs = $delayMs + 150

  function Send-Text([string]$text) {
    $b = $utf8.GetBytes($text)
    $t = $state.ws.SendAsync([System.ArraySegment[byte]]::new($b), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, $none)
    if (-not $t.Wait(3000)) { throw 'stalled' }
  }
  function Get-Text {
    $ms = New-Object System.IO.MemoryStream
    do {
      $t = $state.ws.ReceiveAsync([System.ArraySegment[byte]]::new($buf), $none)
      if (-not $t.Wait(3000)) { throw 'stalled' }
      $r = $t.Result
      if ($r.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) {
        if ([int]$r.CloseStatus -eq 4009) { throw 'auth' }
        throw 'no-obs'
      }
      $ms.Write($buf, 0, $r.Count)
    } while (-not $r.EndOfMessage)
    return $utf8.GetString($ms.ToArray())
  }
  # one request, one answer (no events are asked for, so answers come in order); a screenshot's answer stays text
  function Ask([string]$type, $data) {
    $state.rid++
    Send-Text ($ser.Serialize(@{ op = 6; d = @{ requestType = $type; requestId = [string]$state.rid; requestData = $data } }))
    $raw = Get-Text
    if ($type -eq 'GetSourceScreenshot') { return $raw }       # read by hand (Test-Mark): it can be big
    $m = $ser.DeserializeObject($raw)
    return $m['d']
  }
  function Connect {
    if (-not (Test-Path -LiteralPath $cfgPath)) { throw 'websocket-off' }
    $cfg = $ser.DeserializeObject([System.IO.File]::ReadAllText($cfgPath, $utf8))
    if ($cfg['server_enabled'] -ne $true) { throw 'websocket-off' }
    $port = [int]$cfg['server_port']
    $ws = New-Object System.Net.WebSockets.ClientWebSocket
    $ws.Options.AddSubProtocol('obswebsocket.json')
    $state.ws = $ws
    try { if (-not $ws.ConnectAsync([Uri]("ws://127.0.0.1:$port"), $none).Wait(2000)) { throw 'x' } } catch { throw 'no-obs' }
    $hello = $ser.DeserializeObject((Get-Text))
    $ident = @{ rpcVersion = 1; eventSubscriptions = 0 }
    $auth = $hello['d']['authentication']
    if ($auth) {
      $sha = [System.Security.Cryptography.SHA256]::Create()
      $secret = [Convert]::ToBase64String($sha.ComputeHash($utf8.GetBytes([string]$cfg['server_password'] + [string]$auth['salt'])))
      $ident['authentication'] = [Convert]::ToBase64String($sha.ComputeHash($utf8.GetBytes($secret + [string]$auth['challenge'])))
    }
    Send-Text ($ser.Serialize(@{ op = 1; d = $ident }))
    $m = $ser.DeserializeObject((Get-Text))
    if ($m['op'] -ne 2) { throw 'auth' }
  }
  # the two blocks of the marker, read in the middle of each, in a screenshot made at a fifth of the game picture's size
  function Test-Mark($raw, [double]$sw) {
    if ($raw -isnot [string]) { return $false }
    $i = $raw.IndexOf('base64,')
    if ($i -lt 0) { return $false }
    $j = $raw.IndexOf('"', $i)
    $bytes = [Convert]::FromBase64String($raw.Substring($i + 7, $j - $i - 7).Replace('\/', '/'))
    $ms = New-Object System.IO.MemoryStream(, $bytes)
    $bmp = New-Object System.Drawing.Bitmap($ms)
    try {
      $s = $bmp.Width / $sw
      $y = [int][Math]::Floor($markSize / 2.0 * $s)
      $xa = [int][Math]::Floor($markSize / 2.0 * $s); $xb = [int][Math]::Floor($markSize * 1.5 * $s)
      if ($bmp.Width -le $xb -or $bmp.Height -le $y) { return $false }
      $a = $bmp.GetPixel($xa, $y); $b = $bmp.GetPixel($xb, $y)
      return ($a.R -ge 180 -and $a.G -le 90 -and $a.B -ge 180 -and $b.R -le 90 -and $b.G -ge 180 -and $b.B -le 90)
    } finally { $bmp.Dispose(); $ms.Dispose() }
  }

  $coverId = 0; $gameId = 0; $sw = 0.0; $lastSize = [DateTime]::MinValue; $want = $true; $lastPush = [DateTime]::MinValue; $seenSince = $null
  while (-not $shared.stop) {
    try {
      if ($null -eq $state.ws -or $state.ws.State -ne [System.Net.WebSockets.WebSocketState]::Open) {
        $shared.connected = $false
        Connect
        $r = Ask 'GetSceneItemId' @{ sceneName = $LIVE; sourceName = $COVER }
        if (-not $r['requestStatus']['result']) { throw 'no-live' }
        $coverId = [int]$r['responseData']['sceneItemId']
        $r = Ask 'GetSceneItemId' @{ sceneName = $FEED; sourceName = $GAME }
        if (-not $r['requestStatus']['result']) { throw 'no-live' }
        $gameId = [int]$r['responseData']['sceneItemId']
        $want = $true; $lastPush = [DateTime]::MinValue; $lastSize = [DateTime]::MinValue; $seenSince = $null
        $shared.connected = $true; $shared.ever = $true; $shared.reason = ''
      }
      $t0 = [DateTime]::UtcNow
      if (($t0 - $lastSize).TotalMilliseconds -ge 2000) {        # the game picture's size, every 2 s (the game window can change)
        $r = Ask 'GetSceneItemTransform' @{ sceneName = $FEED; sceneItemId = $gameId }
        $sw = 0.0
        if ($r['requestStatus']['result']) { $sw = [double]$r['responseData']['sceneItemTransform']['sourceWidth'] }
        $lastSize = $t0
      }
      $seen = $false
      if ($sw -ge 64) {
        $raw = Ask 'GetSourceScreenshot' @{ sourceName = $GAME; imageFormat = 'png'; imageWidth = [int][Math]::Max(64, [Math]::Round($sw * 0.2)) }
        $seen = Test-Mark $raw $sw
      }
      $t1 = [DateTime]::UtcNow
      if (-not $seen) { $seenSince = $null } elseif ($null -eq $seenSince) { $seenSince = $t0 }
      $safe = $seen -and ($t1 - $seenSince).TotalMilliseconds -ge $holdMs
      $set = ''
      if ($want -eq $safe -or ($t1 - $lastPush).TotalMilliseconds -ge 1000) {   # cover on = not safe; again every second in case someone clicked it
        $want = -not $safe
        [void](Ask 'SetSceneItemEnabled' @{ sceneName = $LIVE; sceneItemId = $coverId; sceneItemEnabled = $want })
        $lastPush = $t1; $set = [string]$want
      }
      # the heartbeat for the backup page (overlay\cover.html): it covers the game unless this keeps coming with seen = true
      [void](Ask 'CallVendorRequest' @{ vendorName = 'obs-browser'; requestType = 'emit_event'; requestData = @{ event_name = 'wuber-cover'; event_data = @{ seen = $safe } } })
      $t2 = [DateTime]::UtcNow
      $shared.lastCheck = $t2; $shared.seen = $safe; $shared.checks = [int]$shared.checks + 1
      if ($safe) { $shared.lastSeen = $t2 }
      if ($log) { $log.WriteLine(('{0:o},{1:o},{2:o},{3},{4},{5},{6:0},{7:0}' -f $t0, $t1, $t2, $seen, $safe, $set, ($t1 - $t0).TotalMilliseconds, $sw)) }
      $wait = $everyMs - ($t2 - $t0).TotalMilliseconds
      if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]$wait) }
    } catch {
      $why = [string]$_.Exception.Message
      if (@('no-obs', 'auth', 'websocket-off', 'no-live', 'stalled') -notcontains $why) { $why = 'no-obs' }
      $shared.connected = $false; $shared.reason = $why; $shared.seen = $false
      if ($log) { $log.WriteLine(('{0:o},,,,,error {1},,' -f [DateTime]::UtcNow, $why)) }
      try { if ($state.ws) { $state.ws.Dispose() } } catch { }
      $state.ws = $null
      Start-Sleep -Milliseconds 1000
    }
  }
  if ($log) { $log.Dispose() }
}
function Start-Watcher {
  $script:Shared = [hashtable]::Synchronized(@{ stop = $false; connected = $false; ever = $false; reason = 'starting'; seen = $false; checks = 0
      lastCheck = [DateTime]::MinValue; lastSeen = [DateTime]::MinValue })
  $rs = [runspacefactory]::CreateRunspace()
  $rs.Open()
  $ps = [powershell]::Create()
  $ps.Runspace = $rs
  [void]$ps.AddScript($script:WatcherCode).AddArgument($script:Shared).AddArgument((Get-WsConfigPath (Get-ObsFolder))).AddArgument($script:MarkSize).AddArgument($WatchLog).AddArgument($WatchEvery).AddArgument($script:DelayMs)
  $script:WatcherRun = @{ ps = $ps; handle = $ps.BeginInvoke() }
}
function Get-CoverLine {
  $sh = $script:Shared
  $tail = ' Until it works, your stream shows "Back in a moment" instead of the game.'
  if (-not $sh) { return @('wait', 'Login cover: only the START HERE window watches', 'Keep the black START HERE window open while you stream.') }
  $age = ([DateTime]::UtcNow - [DateTime]$sh.lastCheck).TotalSeconds
  $ver = Get-ObsVersion (Get-ObsFolder)
  if ($ver -and $ver -lt $script:CoverMinObs -and -not ($sh.connected -and $age -lt 2)) { return @('bad', 'Login cover: your OBS is too old', ((Get-OldObsText $ver) + $tail)) }
  if (-not $sh.ever -and -not $sh.connected -and @('no-obs', 'starting') -contains [string]$sh.reason -and -not (Test-ObsRunning)) {
    return @('wait', 'Login cover: waiting for OBS', 'Open OBS (step 2). Until the helper sees your character in the world, your stream shows "Back in a moment" instead of the game.')
  }
  if ($sh.connected -and $age -lt 2) {
    if ($sh.seen) { return @('ok', 'Login cover: working', 'Your game is on stream. If the game goes to the login screen, disconnects, crashes or closes, the stream shows "Back in a moment" by itself.') }
    return @('ok', 'Login cover: working (the game is covered now)', 'The stream shows "Back in a moment" until a character is in the world. Still covered in the world? In Wuber, switch on Settings, This window, "Streaming: login cover marker".')
  }
  $why = @{
    'no-obs' = 'The helper cannot reach OBS. Open OBS. If OBS is open, close it and double-click START HERE again: it switches on what the helper needs (on this PC only).'
    'websocket-off' = 'OBS''s WebSocket server is off. Close OBS and double-click START HERE again.'
    'auth' = 'OBS did not accept the helper''s password. Close OBS and double-click START HERE again.'
    'no-live' = 'OBS is not on the Wuber scenes, or Wuber - Live has no login cover. Close OBS and double-click START HERE again.'
    'stalled' = 'OBS stopped answering the helper. If OBS is still open, wait a moment; if this stays red, restart OBS.'
    'starting' = 'The helper is starting to watch.'
  }
  $reason = [string]$sh.reason
  if ($sh.connected -and $age -ge 2) { $reason = 'stalled' }
  $text = $why[$reason]
  if (-not $text) { $text = $why['no-obs'] }
  return @('bad', 'Login cover: not working', ($text + $tail))
}

# ---------------------------------------------------------------- steps 1 to 4
function Get-FreeName([string]$obs, [string]$want) {
  $taken = @{}
  foreach ($c in @(Get-Collections $obs)) { $taken[$c.name.ToLowerInvariant()] = 1; $taken['file:' + $c.fileName.ToLowerInvariant()] = 1 }
  $scenes = Join-Path (Join-Path $obs 'basic') 'scenes'
  for ($n = 1; $n -lt 500; $n++) {
    $nm = $want
    if ($n -gt 1) { $nm = "$want $n" }
    $fn = ($nm -replace '[^A-Za-z0-9 _-]', '').Replace(' ', '_') + '.json'
    if (-not $taken.ContainsKey($nm.ToLowerInvariant()) -and -not $taken.ContainsKey('file:' + $fn.ToLowerInvariant()) -and -not (Test-Path -LiteralPath (Join-Path $scenes $fn))) {
      return @($nm, $fn)
    }
  }
  throw 'no unused collection name'
}

function Set-Active([string]$obs, [string]$kitFolder, [string]$name, [string]$fileName, [string]$stamp) {
  $main = Get-MainIni $obs
  if (-not $main) { return $false }
  $oldName = Read-IniValue $main 'Basic' 'SceneCollection'
  $oldFile = Read-IniValue $main 'Basic' 'SceneCollectionFile'
  $stem = [System.IO.Path]::GetFileNameWithoutExtension($fileName)
  $value = $fileName                                          # OBS 33 writes "Name.json"; older ones wrote the name without ".json"
  if ($oldFile -and -not $oldFile.ToLowerInvariant().EndsWith('.json')) { $value = $stem }
  if (-not $oldFile -and (Split-Path -Leaf $main) -eq 'global.ini') { $value = $stem }
  if ($oldName -ceq $name -and $oldFile -ceq $value) { return $false }
  [void](Save-Backup $kitFolder $main $stamp)
  Set-IniValues $main 'Basic' ([ordered]@{ SceneCollection = $name; SceneCollectionFile = $value })
  return $true
}

# A collection from an earlier kit had the masks and the panel above the login cover: they showed through "Back in a moment".
# Moves the cover and its backup page up, right above the panel (nothing else changes). Returns $true when it moved something.
function Repair-LiveOrder($data) {
  $live = $null
  foreach ($s in @(Get-K $data 'sources')) { if ((Get-K $s 'name') -eq 'Wuber - Live' -and (Get-K $s 'id') -eq 'scene') { $live = $s } }
  if (-not $live) { return $false }
  $items = @(Get-K (Get-K $live 'settings') 'items')
  $names = @($items | ForEach-Object { [string](Get-K $_ 'name') })
  $top = -1
  foreach ($n in 'Wuber - Masks', 'Wuber panel') { $i = [array]::IndexOf($names, $n); if ($i -gt $top) { $top = $i } }
  $low = [array]::IndexOf($names, 'Wuber - Login cover')
  $b = [array]::IndexOf($names, 'Login cover backup')
  if ($b -ge 0 -and ($low -lt 0 -or $b -lt $low)) { $low = $b }
  if ($top -lt 0 -or $low -lt 0 -or $low -gt $top) { return $false }
  $cover = @($items | Where-Object { @('Login cover backup', 'Wuber - Login cover') -contains [string](Get-K $_ 'name') })
  $rest = New-Object System.Collections.ArrayList
  foreach ($it in $items) {
    if ($cover -contains $it) { continue }
    [void]$rest.Add($it)
    if ([string](Get-K $it 'name') -eq $names[$top]) { foreach ($c in $cover) { [void]$rest.Add($c) } }
  }
  (Get-K $live 'settings')['items'] = $rest.ToArray()
  return $true
}

# Everything START HERE writes is already in place for this kit folder: returns the collection's name, else $null
function Test-AllSet([string]$obs, [string]$kitFolder) {
  $mine = Find-Mine $obs $kitFolder
  if (-not $mine -or -not (Test-HasCover $mine.data)) { return $null }
  $copy = (New-Serializer).DeserializeObject((New-Serializer).Serialize($mine.data))
  if (Repair-LiveOrder $copy) { return $null }
  $cfg = $null
  $f = Get-WsConfigPath $obs
  if (Test-Path -LiteralPath $f) { try { $cfg = Read-Json $f } catch { $cfg = $null } }
  if (-not ($cfg -and (Get-K $cfg 'server_enabled') -eq $true -and [int](Get-K $cfg 'server_port') -gt 0 -and
      ((Get-K $cfg 'auth_required') -ne $true -or [string](Get-K $cfg 'server_password')))) { return $null }
  return $mine.name
}

function Invoke-Setup {
  $kitFolder = Get-KitFolder
  $overlayDir = Join-Path $kitFolder 'overlay'
  foreach ($need in 'masks.html', 'masks-core.js', 'panel.html', 'music.html', 'music-core.js', 'videos.html', 'videos-core.js', 'wuber-logo.png') {
    if (-not (Test-Path -LiteralPath (Join-Path $overlayDir $need))) {
      Say "  This kit folder is not complete: overlay\$need is missing." Red
      Say '  Unzip the whole Wuber Streamer Kit again (right-click the zip, Extract All) and double-click START HERE in the new folder.' Yellow
      return 4
    }
  }
  $obs = Get-ObsFolder
  $profileIni = $null
  if (Test-Path -LiteralPath $obs) { $profileIni = Get-ProfileIni $obs }
  if (-not $profileIni) {
    Say '  OBS is not on this PC yet, or it has never been opened.' Red
    Say '  1. Install OBS Studio from https://obsproject.com/' Yellow
    Say '  2. Open OBS once (answer its first questions any way you like), then close it.' Yellow
    Say '  3. Double-click START HERE again.' Yellow
    return 2
  }
  if (Test-ObsRunning) {
    # the everyday case: OBS already open, the kit already set up. Nothing to write, so no need to close OBS.
    $ready = Test-AllSet $obs $kitFolder
    if ($ready) {
      [void](Update-MusicList $kitFolder)
      [void](Update-VideoList $kitFolder)
      $ver = Get-ObsVersion $obs
      if ($ver -and $ver -lt $script:CoverMinObs) { Say ('  [!!] ' + (Get-OldObsText $ver)) Yellow }
      Say ("  [ok] OBS is open and already has ""$ready"" for this kit folder. Nothing to change.") Green
      if ((Get-ActiveName $obs) -cne $ready) { Say ("  In OBS, open the menu Scene Collection and choose ""$ready"".") Yellow }
      return 0
    }
    if ($NoWait) { Say '  OBS is open. Close OBS, then double-click START HERE again.' Red; return 3 }
    Say '  OBS is open. Please CLOSE OBS now.' Yellow
    Say '  (This window carries on by itself as soon as OBS is closed.)' Gray
    while (Test-ObsRunning) { Start-Sleep -Seconds 1 }
    Start-Sleep -Seconds 2                                     # let OBS finish writing its own files
  }
  [void](Update-MusicList $kitFolder)
  [void](Update-VideoList $kitFolder)
  $canvas = Get-Canvas $obs
  $CW = [int]$canvas[0]; $CH = [int]$canvas[1]
  $profileName = Read-IniValue (Get-MainIni $obs) 'Basic' 'Profile'
  $ver = Get-ObsVersion $obs
  $verText = ''
  if ($ver) { $verText = " $($ver.Major).$($ver.Minor).$($ver.Build)" }
  Say ("  [ok] Found OBS$verText (profile ""$profileName"", picture $CW x $CH)") Green
  if ($ver -and $ver -lt $script:CoverMinObs) {
    Say ('  [!!] ' + (Get-OldObsText $ver)) Yellow
    Say '       Until then the login cover cannot work, so your stream shows "Back in a moment" instead of the game.' Yellow
  }

  $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
  $overlay = Get-OverlayFwd $kitFolder
  $scenes = Join-Path (Join-Path $obs 'basic') 'scenes'
  [void][System.IO.Directory]::CreateDirectory($scenes)
  $mine = Find-Mine $obs $kitFolder
  if (-not $mine) {
    # the kit folder was moved: a Wuber collection whose folder is gone gets its paths put right (a copy is kept first)
    foreach ($c in @(Get-Collections $obs)) {
      if ($c.ours -and -not (Test-Path -LiteralPath ($c.overlay.Replace('/', '\')))) {
        $kept = Save-Backup $kitFolder $c.file $stamp
        $old = $c.overlay.Replace('\', '/').TrimEnd('/').ToLowerInvariant() + '/'
        foreach ($s in @(Get-K $c.data 'sources')) {
          $st = Get-K $s 'settings'
          $lf = ([string](Get-K $st 'local_file')).Replace('\', '/')
          if ((Get-K $s 'id') -eq 'browser_source' -and $lf.ToLowerInvariant().StartsWith($old)) { $st['local_file'] = [string]($overlay + '/' + $lf.Substring($old.Length)) }
        }
        Write-TextAtomic $c.file (New-Serializer).Serialize($c.data)
        Say ("  [ok] You moved the kit folder: ""$($c.name)"" now points at the new place. (Copy of the old file: $kept)") Green
        $mine = Find-Mine $obs $kitFolder
        break
      }
    }
  } elseif (-not (Test-HasCover $mine.data)) {
    # made by an older kit: rebuilt with the login cover, the same name and file, and the microphone the streamer chose
    $kept = Save-Backup $kitFolder $mine.file $stamp
    $micKeep = $script:MicPlaceholder
    foreach ($s in @(Get-K $mine.data 'sources')) {
      if ((Get-K $s 'name') -eq 'Mic/Aux' -and (Get-K $s 'id') -eq 'wasapi_input_capture') { $d = [string](Get-K (Get-K $s 'settings') 'device_id'); if ($d) { $micKeep = $d } }
    }
    $col = New-Collection $CW $CH $mine.name $overlay $micKeep
    $bad = @(Test-Safety ((New-Serializer).DeserializeObject(($col | ConvertTo-Json -Depth 40))) $overlay)
    if ($bad.Count -gt 0) { Say '  The new collection did not pass its own safety check. Please tell us on the Wuber Discord (https://discord.gg/FH6d3977nS):' Red; $bad | ForEach-Object { Say "    $_" Red }; return 5 }
    Write-TextAtomic $mine.file ($col | ConvertTo-Json -Depth 40)
    Say ("  [ok] Added the login cover to ""$($mine.name)"". Your microphone choice was kept. (Copy of the old file: $kept)") Green
    $mine = Find-Mine $obs $kitFolder
  } elseif (Repair-LiveOrder $mine.data) {
    $kept = Save-Backup $kitFolder $mine.file $stamp
    Write-TextAtomic $mine.file (New-Serializer).Serialize($mine.data)
    Say ("  [ok] Updated ""$($mine.name)"": the login cover now also hides the masks and the panel. Nothing else changed. (Copy of the old file: $kept)") Green
    $mine = Find-Mine $obs $kitFolder
  } else {
    Say ("  [ok] OBS already has ""$($mine.name)"" for this kit folder. Nothing was changed in it.") Green
  }
  if (-not $mine) {
    $slot = Get-FreeName $obs $Name
    $col = New-Collection $CW $CH $slot[0] $overlay $script:MicPlaceholder
    $target = Join-Path $scenes $slot[1]
    Write-TextNew $target ($col | ConvertTo-Json -Depth 40)
    $bad = @(Test-Safety (Read-Json $target) $overlay)
    if ($bad.Count -gt 0) { Say '  The new collection did not pass its own safety check. Please tell us on the Wuber Discord (https://discord.gg/FH6d3977nS):' Red; $bad | ForEach-Object { Say "    $_" Red }; return 5 }
    Say ("  [ok] Added the scene collection ""$($slot[0])"" to OBS. Your other scene collections were not touched.") Green
    $mine = Find-Mine $obs $kitFolder
  }
  $wsDone = Set-WsConfig $obs $kitFolder $stamp
  if ($wsDone -eq 'on-own') {
    Say '  [ok] Switched on OBS''s WebSocket server for the login cover (used from this PC only). Your own port and password were kept.' Green
  } elseif ($wsDone -eq 'on') {
    Say '  [ok] Switched on OBS''s WebSocket server for the login cover (used from this PC only, with a long random password).' Green
  } else {
    Say '  [ok] OBS''s WebSocket server is on: the login cover uses it from this PC.' Green
  }
  if (Set-Active $obs $kitFolder $mine.name $mine.fileName $stamp) {
    Say ("  [ok] OBS will open on ""$($mine.name)"". Your old scenes are still in OBS's Scene Collection menu.") Green
  } else {
    Say ("  [ok] OBS opens on ""$($mine.name)"".") Green
  }
  return 0
}

# ---------------------------------------------------------------- the checklist
function Get-LogTail([string]$obs) {
  $dir = Join-Path $obs 'logs'
  if (-not (Test-Path -LiteralPath $dir)) { return '' }
  $f = Get-ChildItem -LiteralPath $dir -File -Filter '*.txt' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if (-not $f) { return '' }
  try {
    $fs = New-Object System.IO.FileStream($f.FullName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
      $max = 600000
      if ($fs.Length -gt $max) { [void]$fs.Seek(-$max, [System.IO.SeekOrigin]::End) }
      $sr = New-Object System.IO.StreamReader($fs, $script:Utf8)
      return $sr.ReadToEnd()
    } finally { $fs.Dispose() }
  } catch { return '' }
}
function Get-MasksInfo([string]$kitFolder) {
  $f = Join-Path (Join-Path $kitFolder 'overlay') 'masks-config.js'
  if (-not (Test-Path -LiteralPath $f)) { return $null }
  $t = [System.IO.File]::ReadAllText($f, $script:Utf8)
  $when = (Get-Item -LiteralPath $f).LastWriteTime
  if ($t -match '"game"\s*:\s*\[\s*(\d+)\s*,\s*(\d+)\s*\]') {
    $w = [int]$Matches[1]; $h = [int]$Matches[2]
    $n = ([regex]::Matches($t, '"name"\s*:')).Count
    if ($n -gt 0 -and $w -gt 0 -and $h -gt 0) { return @{ w = $w; h = $h; boxes = $n; when = $when } }
  }
  return @{ w = 0; h = 0; boxes = 0; when = $when }
}
function Get-ShotFile {
  $dirs = New-Object System.Collections.ArrayList
  if ($env:WUBER_KIT_SHOTS) { [void]$dirs.Add($env:WUBER_KIT_SHOTS) }
  else {
    foreach ($p in @(Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue)) {
      try { if ($p.Path) { [void]$dirs.Add((Join-Path (Split-Path -Parent $p.Path) 'Screenshots')) } } catch { }
    }
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
      if ($d.DriveType -ne 'Fixed') { continue }
      foreach ($root in 'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft', 'World of Warcraft', 'Games\World of Warcraft') {
        $r = Join-Path $d.Name $root
        if (Test-Path -LiteralPath $r) {
          foreach ($sub in Get-ChildItem -LiteralPath $r -Directory -Filter '_*_' -ErrorAction SilentlyContinue) { [void]$dirs.Add((Join-Path $sub.FullName 'Screenshots')) }
        }
      }
    }
  }
  $best = $null
  foreach ($d in $dirs) {
    if (-not (Test-Path -LiteralPath $d)) { continue }
    foreach ($f in Get-ChildItem -LiteralPath $d -File -ErrorAction SilentlyContinue) {
      if (@('.jpg', '.jpeg', '.png') -notcontains $f.Extension.ToLowerInvariant()) { continue }
      if ($null -eq $best -or $f.LastWriteTime -gt $best.LastWriteTime) { $best = $f }
    }
  }
  return $best
}
function Get-Ago([datetime]$when) {
  $m = [int][Math]::Floor(((Get-Date) - $when).TotalMinutes)
  if ($m -lt 1) { return 'just now' }
  if ($m -eq 1) { return '1 minute ago' }
  if ($m -lt 60) { return "$m minutes ago" }
  $hrs = [int][Math]::Floor($m / 60)
  if ($hrs -eq 1) { return '1 hour ago' }
  if ($m -lt 60 * 24) { return "$hrs hours ago" }
  return 'on ' + $when.ToString('d MMM')
}
function Get-RecordingFolder([string]$obs) {
  $ini = Get-ProfileIni $obs
  $dir = $null
  if ((Read-IniValue $ini 'Output' 'Mode') -eq 'Advanced') { $dir = Read-IniValue $ini 'AdvOut' 'RecFilePath' } else { $dir = Read-IniValue $ini 'SimpleOutput' 'FilePath' }
  if (-not $dir) { $dir = Join-Path $env:USERPROFILE 'Videos' }
  return $dir.Replace('\\', '\').Replace('/', '\')
}

function Get-State {
  $kitFolder = Get-KitFolder
  $obs = Get-ObsFolder
  $items = New-Object System.Collections.ArrayList
  function Add([string]$id, [string]$state, [string]$title, [string]$detail) { [void]$items.Add([ordered]@{ id = $id; state = $state; title = $title; detail = $detail }) }
  $open = Test-ObsRunning
  $cl = Get-CoverLine
  Add 'cover' $cl[0] $cl[1] $cl[2]
  $mics = @(Get-Mics)
  $micId = ''
  $mine = $null
  if (Test-Path -LiteralPath $obs) { $mine = Find-Mine $obs $kitFolder }
  $overlay = Get-OverlayFwd $kitFolder
  if (-not $mine) {
    Add 'setup' 'todo' 'OBS has no Wuber scenes for this kit folder yet' 'Close OBS and double-click START HERE in the kit folder.'
  } else {
    Add 'setup' 'ok' ("OBS has the Wuber scenes (""$($mine.name)"")") 'Your other scene collections were not touched.'
    $active = Get-ActiveName $obs
    if ($active -ceq $mine.name) { Add 'active' 'ok' 'OBS is on the Wuber scenes' '' }
    else { Add 'active' 'todo' ("OBS is on another scene collection (""$active"")") ("In OBS, open the menu Scene Collection and choose ""$($mine.name)"".") }
    $bad = @(Test-Safety $mine.data $overlay)
    if ($bad.Count -eq 0) { Add 'safe' 'ok' 'Only the game is captured' 'No screen capture, no browser, no viewer chat and no desktop sound in any scene.' }
    else { Add 'safe' 'bad' 'Something in your scenes could show more than the game' ([string]::Join(' | ', $bad) + ' Remove it in OBS before you go live.') }
    # the microphone
    $micSrc = $null
    foreach ($s in @(Get-K $mine.data 'sources')) { if ((Get-K $s 'name') -eq 'Mic/Aux' -and (Get-K $s 'id') -eq 'wasapi_input_capture') { $micSrc = $s } }
    if ($micSrc) { $micId = [string](Get-K (Get-K $micSrc 'settings') 'device_id') }
    $known = $null
    foreach ($m in $mics) { if ($m.id -eq $micId) { $known = $m } }
    if (-not $micSrc) { Add 'mic' 'warn' 'There is no Mic/Aux in Wuber - Live' 'Your stream has no microphone.' }
    elseif ($micId -eq $script:MicPlaceholder -or -not $micId) { Add 'mic' 'todo' 'No microphone chosen yet' 'Your stream has no microphone until you choose one in step 1. The kit never guesses.' }
    elseif ($micId -eq 'default') { Add 'mic' 'warn' 'Mic/Aux is on "Default"' 'Windows then decides which microphone you get, and it may pick a headset in phone quality. Choose yours by name in step 1.' }
    elseif ($known -and $known.phone) { Add 'mic' 'warn' ("Microphone: $($known.name)") 'This is a Bluetooth headset microphone: it sounds like a phone call. Use another one if you can.' }
    elseif ($known) { Add 'mic' 'ok' ("Microphone: $($known.name)") 'It is on air only in the scene Wuber - Live.' }
    else { Add 'mic' 'warn' 'The microphone you chose is not plugged in' 'Plug it in or switch it on. To choose another one, use step 1.' }
    # the game picture, as far as OBS's own log tells
    $tag = "[game-capture: 'Wow game capture']"
    $seen = 'none'
    if ($open) {
      foreach ($line in (Get-LogTail $obs).Split([char]10)) {
        if (-not $line.Contains($tag)) { continue }
        if ($line.Contains('capture successful')) { $seen = 'yes' }
        elseif ($line.Contains('attempting to hook')) { if ($seen -ne 'yes') { $seen = 'trying' } }
        elseif ($line.Contains('capture stopped') -or $line.Contains('no longer exists')) { $seen = 'none' }
      }
    }
    if ($seen -eq 'yes') { Add 'game' 'ok' 'OBS has the game picture' 'Look at OBS to be sure: you should see your game in Wuber - Live.' }
    elseif ($seen -eq 'trying') { Add 'game' 'warn' 'OBS found the game but has no picture yet' 'Click on the game once. Still black? Close OBS, right-click the OBS icon, choose Run as administrator, and look again.' }
    else { Add 'game' 'wait' 'Game picture: not seen yet' 'Open OBS, click the scene Wuber - Live and start the game. This line turns green when OBS has the picture.' }
  }
  # the music (optional)
  $tracks = Update-MusicList $kitFolder
  $hasMusic = $false
  if ($mine) { foreach ($s in @(Get-K $mine.data 'sources')) { if ((Get-K $s 'name') -eq 'Music') { $hasMusic = $true } } }
  if ($tracks.Count -eq 0) { Add 'music' 'warn' 'Music: none' 'Optional. No music yet: see "Add music" on this page.' }
  elseif ($mine -and -not $hasMusic) { Add 'music' 'warn' "Music: $($tracks.Count) tracks, but no Music source in OBS" 'Your Wuber scenes have no source called Music, so the stream has none. The guide SETUP-OBS says how to add it.' }
  else { Add 'music' 'ok' "Music: $($tracks.Count) tracks" 'It plays from the OBS source called Music. Its slider in the Audio Mixer sets how loud.' }
  # the away videos (optional; nothing is said while there are none)
  $videos = Update-VideoList $kitFolder
  if ($videos.Count -gt 0) {
    $hasVideos = $false
    if ($mine) { foreach ($s in @(Get-K $mine.data 'sources')) { if ((Get-K $s 'name') -eq 'Away videos') { $hasVideos = $true } } }
    if ($mine -and -not $hasVideos) { Add 'videos' 'warn' "Away videos: $($videos.Count), but no Away videos source in OBS" 'Your Wuber scenes have no source called Away videos, so none will play. The guide SETUP-OBS says how to add it.' }
    else { Add 'videos' 'ok' "Away videos: $($videos.Count)" 'They play on Be right back and Auto away, from the OBS source called Away videos.' }
  }
  # the masks
  $mi = Get-MasksInfo $kitFolder
  if (-not $mi) { Add 'masks' 'todo' 'You have not drawn your masks yet' 'The starting boxes are guesses and do not fit your screen. Do step 3 before you record.' }
  elseif ($mi.boxes -lt 1) { Add 'masks' 'bad' 'The saved masks file is damaged' 'OBS hides the whole picture until it is right. Do step 3 again: Draw my masks, Save masks.' }
  else {
    $bx = 'boxes'
    if ($mi.boxes -eq 1) { $bx = 'box' }
    Add 'masks' 'ok' ("$($mi.boxes) mask $bx drawn on a $($mi.w) x $($mi.h) picture") ('Saved ' + (Get-Ago $mi.when) + '. Keep the game window that size.')
    if ($mine) {
      $res = Get-K $mine.data 'resolution'
      $cw = [double](Get-K $res 'x'); $ch = [double](Get-K $res 'y')
      if ($cw -gt 0 -and $ch -gt 0 -and [Math]::Abs(($mi.w / [double]$mi.h) - ($cw / $ch)) -gt 0.02) {
        Add 'shape' 'warn' 'Your game window is a different shape from your stream' ("Game $($mi.w) x $($mi.h), stream $cw x $ch. Viewers see dark bars beside or above the game. The masks still fit. To fill the picture, give the game window the same shape as the stream in the game's graphics options, then draw the masks again.")
      }
    }
  }
  # a test recording
  if ($mine) {
    $recDir = Get-RecordingFolder $obs
    $since = (Get-Item -LiteralPath $mine.file).CreationTime
    if ($mi -and $mi.boxes -gt 0 -and $mi.when -gt $since) { $since = $mi.when }
    $rec = $null
    if (Test-Path -LiteralPath $recDir) {
      $rec = Get-ChildItem -LiteralPath $recDir -File -ErrorAction SilentlyContinue | Where-Object { @('.mkv', '.mp4', '.mov', '.flv', '.ts') -contains $_.Extension.ToLowerInvariant() -and $_.LastWriteTime -gt $since } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    }
    if ($rec) { Add 'recording' 'ok' ("Test recording found: $($rec.Name)") ("It is in $recDir. Play it and pause on the chat. If you can read another player's name or words, draw the masks again and record again.") }
    else { Add 'recording' 'wait' 'No test recording yet' 'Step 4: press Start Recording in OBS (not Start Streaming), play for a minute, press Stop Recording.' }
  }
  $left = @($items | Where-Object { $_.state -eq 'todo' -or $_.state -eq 'bad' }).Count
  $shot = Get-ShotFile
  $shotInfo = @{ found = $false; note = '' }
  if ($shot) { $shotInfo = @{ found = $true; note = ('your newest game screenshot, taken ' + (Get-Ago $shot.LastWriteTime)) } }
  $micList = New-Object System.Collections.ArrayList
  foreach ($m in $mics) { [void]$micList.Add([ordered]@{ id = $m.id; name = $m.name; phone = [bool]$m.phone; picked = ($m.id -eq $micId) }) }
  return [ordered]@{ ok = $true; left = $left; obsOpen = $open; items = $items; mics = $micList; shot = $shotInfo; tracks = $tracks.Count }
}

# ---------------------------------------------------------------- what the page may ask the helper to write
function Set-Mic([string]$id) {
  $kitFolder = Get-KitFolder
  $obs = Get-ObsFolder
  if (Test-ObsRunning) { return @{ ok = $false; message = 'OBS is open. Close OBS, then press the button again. (Or choose it inside OBS: in the scene Wuber - Live, double-click Mic/Aux.)' } }
  $pick = $null
  foreach ($m in @(Get-Mics)) { if ($m.id -ceq $id) { $pick = $m } }
  if (-not $pick) { return @{ ok = $false; message = 'That microphone is not plugged in any more. Choose one from the list.' } }
  $mine = Find-Mine $obs $kitFolder
  if (-not $mine) { return @{ ok = $false; message = 'OBS has no Wuber scenes yet. Double-click START HERE first.' } }
  $done = $false
  foreach ($s in @(Get-K $mine.data 'sources')) {
    if ((Get-K $s 'name') -eq 'Mic/Aux' -and (Get-K $s 'id') -eq 'wasapi_input_capture') {
      $st = Get-K $s 'settings'
      if ($null -eq $st) { $st = New-Object 'System.Collections.Generic.Dictionary[string,object]'; $s['settings'] = $st }
      $st['device_id'] = [string]$pick.id
      $done = $true
    }
  }
  if (-not $done) { return @{ ok = $false; message = 'There is no Mic/Aux source in the Wuber scenes any more.' } }
  [void](Save-Backup $kitFolder $mine.file ((Get-Date).ToString('yyyyMMdd-HHmmss')))
  Write-TextAtomic $mine.file (New-Serializer).Serialize($mine.data)
  return @{ ok = $true; message = ("Done. Your microphone is $($pick.name).") }
}

function Save-Masks($body) {
  $kitFolder = Get-KitFolder
  $game = @(Get-K $body 'game')
  $boxes = @(Get-K $body 'boxes')
  if ($game.Count -ne 2) { return @{ ok = $false; message = 'No picture size: load a screenshot first.' } }
  $picW = [int]$game[0]; $picH = [int]$game[1]
  if ($picW -lt 200 -or $picH -lt 200 -or $picW -gt 20000 -or $picH -gt 20000) { return @{ ok = $false; message = 'That picture size is not a game screenshot.' } }
  if ($boxes.Count -lt 1) { return @{ ok = $false; message = 'Draw at least one box first.' } }
  if ($boxes.Count -gt 80) { return @{ ok = $false; message = 'Too many boxes.' } }
  $rows = New-Object System.Collections.ArrayList
  foreach ($b in $boxes) {
    $x = [int][Math]::Floor([double](Get-K $b 'x')); $y = [int][Math]::Floor([double](Get-K $b 'y'))
    $w = [int][Math]::Ceiling([double](Get-K $b 'w')); $h = [int][Math]::Ceiling([double](Get-K $b 'h'))
    if ($x -lt 0 -or $y -lt 0 -or $w -lt 1 -or $h -lt 1 -or $x + $w -gt $picW -or $y + $h -gt $picH) { return @{ ok = $false; message = 'A box is outside the picture.' } }
    $nm = ([string](Get-K $b 'name')) -replace '[^A-Za-z0-9 /()\-]', ''
    if ($nm.Length -gt 40) { $nm = $nm.Substring(0, 40) }
    if (-not $nm) { $nm = 'Mask' }
    [void]$rows.Add('{"name":"' + $nm + '","x":' + $x + ',"y":' + $y + ',"w":' + $w + ',"h":' + $h + '}')
  }
  $nl = [string][char]10
  $text = '// Your mask boxes, saved by the Wuber Streamer Kit. Measured on a ' + $picW + 'x' + $picH + ' picture of your game.' + $nl +
    'window.WUBER_MASKS = {"game":[' + $picW + ',' + $picH + '],"boxes":[' + $nl + '  ' + [string]::Join(',' + $nl + '  ', $rows.ToArray()) + $nl + ']};' + $nl
  $f = Join-Path (Join-Path $kitFolder 'overlay') 'masks-config.js'
  if (Test-Path -LiteralPath $f) { [void](Save-Backup $kitFolder $f ((Get-Date).ToString('yyyyMMdd-HHmmss'))) }
  Write-TextAtomic $f $text
  $bx = 'boxes'
  if ($rows.Count -eq 1) { $bx = 'box' }
  return @{ ok = $true; message = ("Saved $($rows.Count) $bx. OBS shows them by itself within a few seconds: nothing to move, nothing to type.") }
}

# ---------------------------------------------------------------- step 5: the page, from this PC only
function Send-Bytes($ctx, [int]$code, [string]$type, [byte[]]$bytes) {
  $r = $ctx.Response
  $r.StatusCode = $code
  $r.ContentType = $type
  $r.Headers['Cache-Control'] = 'no-store'
  $r.Headers['X-Content-Type-Options'] = 'nosniff'
  $r.Headers['Referrer-Policy'] = 'no-referrer'
  $r.Headers['Content-Security-Policy'] = "default-src 'self'; img-src 'self' blob: data:; media-src 'self' blob:; style-src 'self' 'unsafe-inline'; connect-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'"
  $r.ContentLength64 = $bytes.Length
  if ($bytes.Length -gt 0) { $r.OutputStream.Write($bytes, 0, $bytes.Length) }
  $r.OutputStream.Close()
}
function Send-Json($ctx, [int]$code, $obj) { Send-Bytes $ctx $code 'application/json; charset=utf-8' $script:Utf8.GetBytes(($obj | ConvertTo-Json -Depth 8 -Compress)) }

function Invoke-Request($ctx, [string]$token, [int]$port) {
  $req = $ctx.Request
  $path = $req.Url.AbsolutePath
  $prefix = "/$token/"
  $none = New-Object byte[] 0
  if (-not $path.StartsWith($prefix)) { Send-Bytes $ctx 404 'text/plain' $none; return }
  $rest = $path.Substring($prefix.Length)
  $kitFolder = Get-KitFolder
  if ($req.HttpMethod -eq 'POST') {
    $origin = $req.Headers['Origin']
    if ($req.Headers['X-Wuber-Kit'] -ne '1' -or ($origin -and $origin -ne "http://127.0.0.1:$port") -or $req.ContentLength64 -gt 300000) { Send-Json $ctx 403 @{ ok = $false; message = 'refused' }; return }
    $sr = New-Object System.IO.StreamReader($req.InputStream, $script:Utf8)
    $body = (New-Serializer).DeserializeObject($sr.ReadToEnd())
    if ($rest -eq 'api/mic') { Send-Json $ctx 200 (Set-Mic ([string](Get-K $body 'id'))); return }
    if ($rest -eq 'api/masks') { Send-Json $ctx 200 (Save-Masks $body); return }
    if ($rest -eq 'api/open-music') { Send-Json $ctx 200 (Open-MusicFolder); return }
    if ($rest -eq 'api/licence') { Send-Json $ctx 200 (Add-Licence $body); return }
    Send-Json $ctx 404 @{ ok = $false; message = 'unknown' }; return
  }
  if ($req.HttpMethod -ne 'GET') { Send-Bytes $ctx 405 'text/plain' $none; return }
  if ($rest -eq 'api/state') { Send-Json $ctx 200 (Get-State); return }
  if ($rest -eq 'api/shot') {
    $shot = Get-ShotFile
    if (-not $shot) { Send-Bytes $ctx 404 'text/plain' $none; return }
    $type = 'image/jpeg'
    if ($shot.Extension -eq '.png') { $type = 'image/png' }
    Send-Bytes $ctx 200 $type ([System.IO.File]::ReadAllBytes($shot.FullName)); return
  }
  # the preview: the list, and a track by its number in that list (the page never names a file)
  if ($rest -eq 'api/tracks') { Send-Json $ctx 200 @{ ok = $true; tracks = [object[]](Get-Tracks $kitFolder) }; return }
  if ($rest -match '^api/track/(\d{1,6})$') {
    $n = [int]$Matches[1]
    $tracks = Get-Tracks $kitFolder
    if ($n -ge $tracks.Count) { Send-Bytes $ctx 404 'text/plain' $none; return }
    $f = Join-Path (Join-Path $kitFolder 'music') ($tracks[$n].Replace('/', '\'))
    $audio = @{ '.mp3' = 'audio/mpeg'; '.ogg' = 'audio/ogg'; '.m4a' = 'audio/mp4'; '.wav' = 'audio/wav'; '.flac' = 'audio/flac' }
    Send-Bytes $ctx 200 $audio[[System.IO.Path]::GetExtension($f).ToLowerInvariant()] ([System.IO.File]::ReadAllBytes($f)); return
  }
  # files of the kit: only these folders, only plain file names, only these kinds
  $types = @{ '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript; charset=utf-8'; '.css' = 'text/css; charset=utf-8'
    '.png' = 'image/png'; '.md' = 'text/plain; charset=utf-8'; '.txt' = 'text/plain; charset=utf-8' }
  if ($rest -match '^(setup|overlay|guides)/([A-Za-z0-9][A-Za-z0-9._-]*)$') {
    $ext = [System.IO.Path]::GetExtension($Matches[2]).ToLowerInvariant()
    $f = Join-Path (Join-Path $kitFolder $Matches[1]) $Matches[2]
    if ($types.ContainsKey($ext) -and (Test-Path -LiteralPath $f -PathType Leaf)) { Send-Bytes $ctx 200 $types[$ext] ([System.IO.File]::ReadAllBytes($f)); return }
  }
  Send-Bytes $ctx 404 'text/plain' $none
}

function Start-Page {
  $listener = $null; $usePort = 0
  $tries = @($Port) + (47800..47860)
  foreach ($p in $tries) {
    if ($p -le 0) { continue }
    try {
      $l = New-Object System.Net.HttpListener
      $l.Prefixes.Add("http://127.0.0.1:$p/")
      $l.Start()
      $listener = $l; $usePort = $p; break
    } catch { }
  }
  $kitFolder = Get-KitFolder
  if (-not $listener) {
    Say '  The live page could not start on this PC, so the page opens as a plain file (its buttons are switched off).' Yellow
    if (-not $NoBrowser) { Start-Process (Join-Path (Join-Path $kitFolder 'setup') 'start-here.html') }
    return 6
  }
  Start-Watcher
  $token = [guid]::NewGuid().ToString('N')
  $url = "http://127.0.0.1:$usePort/$token/setup/start-here.html"
  if ($AddressFile) { [System.IO.File]::WriteAllText($AddressFile, $url, $script:Utf8) }
  Say ''
  Say '  The START HERE page is opening in your browser.' Cyan
  Say '  LEAVE THIS WINDOW OPEN while you set up AND while you stream: it runs the login cover.' Yellow
  Say '  (Closed, your stream shows "Back in a moment" instead of the game, so nothing private can show.)' Gray
  Say '  (The page comes from this PC only. Nothing is sent to the internet.)' Gray
  if (-not $NoBrowser) { try { Start-Process $url } catch { Say "  Open this address in your browser: $url" Yellow } }
  $last = Get-Date
  $listed = Get-Date
  $pending = $listener.BeginGetContext($null, $null)
  try {
    while ($true) {
      if (((Get-Date) - $listed).TotalSeconds -ge 10) {     # new music shows up in OBS also when the page is closed
        $listed = Get-Date
        try { [void](Update-MusicList $kitFolder) } catch { }
        try { [void](Update-VideoList $kitFolder) } catch { }
      }
      if ($pending.AsyncWaitHandle.WaitOne(500)) {
        $ctx = $listener.EndGetContext($pending)
        $pending = $listener.BeginGetContext($null, $null)
        $last = Get-Date
        try { Invoke-Request $ctx $token $usePort }
        catch { try { Send-Json $ctx 500 @{ ok = $false; message = 'The helper hit a problem. Double-click START HERE again.' } } catch { } }
      } elseif (((Get-Date) - $last).TotalMinutes -ge $IdleMinutes -and -not $script:Shared.connected) { break }   # never while it watches OBS
    }
  } finally {
    try { $listener.Stop(); $listener.Close() } catch { }
    if ($script:Shared) { $script:Shared.stop = $true }
  }
  return 0
}

# ---------------------------------------------------------------- main
$code = 0
switch ($Do) {
  'start' {
    Say ''
    Say '  WUBER STREAMER KIT' Magenta
    Say ''
    $code = Invoke-Setup
    if ($code -eq 0) { $code = Start-Page }
  }
  'setup' { $code = Invoke-Setup }
  'serve' { $code = Start-Page }
  'watch' {
    Start-Watcher
    $end = (Get-Date).AddSeconds($Seconds)
    $was = ''
    while ($Seconds -le 0 -or (Get-Date) -lt $end) {
      Start-Sleep -Milliseconds 500
      $cl = Get-CoverLine
      $colour = 'Gray'
      if ($cl[0] -eq 'ok') { $colour = 'Green' } elseif ($cl[0] -eq 'bad') { $colour = 'Red' }
      if ($cl[1] -ne $was) { Say ('  ' + $cl[1]) $colour; $was = $cl[1] }
    }
    $script:Shared.stop = $true
    Start-Sleep -Milliseconds 400
  }
  'check' {
    $st = Get-State
    if ($Json) { $st | ConvertTo-Json -Depth 8 -Compress }
    else {
      $marks = @{ ok = '[ok]  '; todo = '[TODO]'; bad = '[STOP]'; warn = '[look]'; wait = '[ .. ]' }
      $cols = @{ ok = 'Green'; todo = 'Red'; bad = 'Red'; warn = 'Yellow'; wait = 'Gray' }
      foreach ($i in $st.items) {
        Say ("  $($marks[$i.state]) $($i.title)") $cols[$i.state]
        if ($i.detail -and $i.state -ne 'ok') { Say ("         $($i.detail)") Gray }
      }
    }
    if ($st.left -gt 0) { $code = 1 }
  }
  'build' {
    if ($Canvas -notmatch '^(\d+)x(\d+)$') { throw 'Give -Canvas like 1920x1080' }
    $bw = [int]$Matches[1]; $bh = [int]$Matches[2]
    if (-not $Out) { throw 'Give -Out FILE' }
    $col = New-Collection $bw $bh $Name (Get-OverlayFwd (Get-KitFolder)) $script:MicPlaceholder
    Write-TextNew $Out ($col | ConvertTo-Json -Depth 40)
    Say "wrote $Out"
  }
  'safety' {
    $ov = ''
    if ($Kit) { $ov = Get-OverlayFwd (Get-KitFolder) }
    $bad = @(Test-Safety (Read-Json $File) $ov)
    if ($bad.Count -eq 0) { Say "$($File): OK (only the game is captured)" Green } else { Say "$($File): $($bad.Count) problem(s)" Red; $bad | ForEach-Object { Say "  - $_" }; $code = 1 }
  }
  default { throw "Unknown -Do $Do (start, setup, serve, watch, check, build, safety)" }
}
exit $code
