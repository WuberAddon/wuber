# tools/release.ps1: tools/release.sh from PowerShell (it needs Git Bash, not WSL's bash). Same arguments:
#   powershell -File tools/release.ps1 2.5.3            prepare the release (up to the maintainer's yes)
#   powershell -File tools/release.ps1 2.5.3 --ship     after the maintainer's yes: merge, check the tree, tag, zip from main
#   powershell -File tools/release.ps1 --help
$bash = Join-Path $env:ProgramFiles "Git\bin\bash.exe"
if (-not (Test-Path $bash)) { $bash = "bash" }
$script = Join-Path $PSScriptRoot "release.sh"
& $bash $script @args
exit $LASTEXITCODE
