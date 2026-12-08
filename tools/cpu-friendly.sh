# tools/cpu-friendly.sh: sourced by tools/pr-checks.sh so a pre-PR run leaves room for the game and for the person at the PC.
# - friendly_lower: drops this shell to below-normal priority once (Windows: tools/below-normal.py on its Windows pid;
#   elsewhere renice +10). Every process it starts after that (lua5.1 shards, the layout check) inherits the class.
#   It never raises a priority (a process already at idle or below normal is left as it is).
# - friendly_wow: 0 when the game (Wow.exe, or WUBER_WOW_EXE) is running. Checked at the start and again before each phase.
#   WUBER_WOW_RUNNING=1 or 0 overrides the check (the tests use it).
# - friendly_shards N: the shard count a --suite run uses (default 8) when the PC is free: at most 8 and never more than the cores; at most 4
#   while another full suite holds or waits for the suite lock (friendly_busy); while the game runs at most 2, and never more than
#   half the cores (so the run stays under about half the CPU), at least 1. Wide mode (--wide, 16 shards) does not come here.
# - friendly_busy: 0 when another full suite holds or waits for WUBER_SUITE_LOCK (suite_others in tools/suite-guard.sh).
#   WUBER_SUITE_BUSY=1 or 0 overrides the check (the tests use it).
# - friendly_beside: 0 when the layout check may run beside the suite (always, unless the game runs on a PC with
#   fewer than 6 cores: then it runs after the suite, so at most half the cores are busy).
# Cores: WUBER_CORES, else nproc, else NUMBER_OF_PROCESSORS, else 4.
friendly_cores() {
  local c="${WUBER_CORES:-}"
  [ -n "$c" ] || c=$(nproc 2>/dev/null)
  [[ "$c" =~ ^[0-9]+$ ]] || c="${NUMBER_OF_PROCESSORS:-}"
  { [[ "$c" =~ ^[0-9]+$ ]] && [ "$c" -ge 1 ]; } || c=4
  echo "$c"
}
friendly_wow() {
  case "${WUBER_WOW_RUNNING:-}" in 1) return 0 ;; 0) return 1 ;; esac
  local exe="${WUBER_WOW_EXE:-Wow.exe}"
  if command -v tasklist.exe >/dev/null 2>&1; then
    local list
    list=$(MSYS_NO_PATHCONV=1 tasklist.exe /FI "IMAGENAME eq $exe" /NH /FO CSV 2>/dev/null)
    list="${list,,}"
    [[ "$list" == *"\"${exe,,}\""* ]] && return 0
    return 1
  fi
  command -v pgrep >/dev/null 2>&1 && pgrep -xi "$exe" >/dev/null 2>&1 && return 0
  return 1
}
friendly_busy() {
  case "${WUBER_SUITE_BUSY:-}" in 1) return 0 ;; 0) return 1 ;; esac
  [ -n "$WUBER_SUITE_LOCK" ] || return 1
  if ! declare -F suite_others >/dev/null; then
    local g; g="$(dirname "${BASH_SOURCE[0]}")/suite-guard.sh"
    [ -f "$g" ] || return 1
    . "$g"
  fi
  [ "$(suite_others)" -gt 0 ]
}
friendly_shards() {
  local want="${1:-8}" cap=8 half cores
  [[ "$want" =~ ^[0-9]+$ ]] && [ "$want" -ge 1 ] || want=8
  cores=$(friendly_cores)
  if friendly_wow; then
    half=$(( cores / 2 )); [ "$half" -lt 1 ] && half=1
    cap=2; [ "$half" -lt "$cap" ] && cap="$half"
  else
    friendly_busy && cap=4
    [ "$cores" -lt "$cap" ] && cap="$cores"
  fi
  [ "$want" -gt "$cap" ] && want="$cap"
  echo "$want"
}
# friendly_jobs N: the --jobs count for a run that is not suite shards (the layout check's languages pass, 8 like the
# hosted job's command): N as asked without the game; while the game runs at most 2, and never more than half the cores, at least 1.
friendly_jobs() {
  local want="${1:-8}" half
  [[ "$want" =~ ^[0-9]+$ ]] && [ "$want" -ge 1 ] || want=8
  if friendly_wow; then
    half=$(( $(friendly_cores) / 2 )); [ "$half" -lt 1 ] && half=1
    [ "$want" -gt 2 ] && want=2
    [ "$want" -gt "$half" ] && want="$half"
  fi
  echo "$want"
}
# friendly_free_gb: free memory in whole GB (WUBER_FREE_GB overrides; /proc/meminfo MemAvailable, else MemFree; 0 when unknown)
friendly_free_gb() {
  local g="${WUBER_FREE_GB:-}" kb
  if ! [[ "$g" =~ ^[0-9]+$ ]]; then
    kb=$(awk '/^MemAvailable:/ { print $2; f = 1; exit } /^MemFree:/ { m = $2 } END { if (!f && m != "") print m }' /proc/meminfo 2>/dev/null | head -n 1)
    [[ "$kb" =~ ^[0-9]+$ ]] && g=$(( kb / 1048576 )) || g=0
  fi
  echo "$g"
}
# friendly_qc_jobs: the process count for tools/quick-check.sh in the light full gate: 12 without the game when 20 GB or more are free
# (the PC's rule for heavy processes), else 8 (quick-check's own default, also while the game runs, as before). A version bump
# selects every test, plain and guarded (about 11,000 test runs): on 8 processes that took about 26 minutes, so the extra 4 bring
# it near a normal full run.
friendly_qc_jobs() {
  if ! friendly_wow && [ "$(friendly_free_gb)" -ge 20 ]; then echo 12; else echo 8; fi
}
friendly_beside() {
  friendly_wow || return 0
  [ "$(friendly_cores)" -ge 6 ]
}
# one line for the log: what the next phase will use
friendly_note() {
  local phase="$1"
  if friendly_wow; then echo "pr-checks: cpu ($phase): Wow.exe running: at most $(friendly_shards 4) shards, below-normal priority"
  elif friendly_busy; then echo "pr-checks: cpu ($phase): game not running, another suite holds the suite lock: at most $(friendly_shards 8) shards, below-normal priority"
  else echo "pr-checks: cpu ($phase): game not running: at most $(friendly_shards 8) shards, below-normal priority"; fi
}
friendly_lower() {
  local here="${1:-$(dirname "${BASH_SOURCE[0]}")}" wp=""
  [ -r /proc/$$/winpid ] && read -r wp < /proc/$$/winpid
  if [ -n "$wp" ]; then
    "${PYTHON:-python}" "$here/below-normal.py" "$wp" >/dev/null 2>&1 || true
  else
    renice -n 10 -p $$ >/dev/null 2>&1 || true
  fi
}
