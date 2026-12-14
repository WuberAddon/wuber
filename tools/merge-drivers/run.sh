#!/bin/sh
# Git merge driver entry for generated files and sorted lists (see tools/merge-drivers/README.md).
# git runs it from the top of the worktree as:  sh tools/merge-drivers/run.sh <kind> %O %A %B %L %P
# It tries tools/merge-drivers/merge_driver.py (Python 3.8+: $PYTHON, python3 or python). When Python is missing or the
# driver is unsure, it fails safe: an ordinary three-way text merge with conflict markers, exactly what git does without
# a driver, and exit 1 so git reports the file as conflicted.
kind=$1
base=$2
ours=$3
theirs=$4
marker=${5:-7}
path=${6:-$kind}
here=$(dirname "$0")
for py in "${PYTHON:-}" python3 python; do
  [ -n "$py" ] || continue
  if "$py" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)' >/dev/null 2>&1; then
    if "$py" "$here/merge_driver.py" "$kind" "$base" "$ours" "$theirs" "$path"; then
      exit 0
    fi
    break
  fi
done
echo "merge driver $kind: $path left as a normal conflict" >&2
git merge-file -L "$path (ours)" -L "$path (base)" -L "$path (theirs)" --marker-size="$marker" "$ours" "$base" "$theirs"
rc=$?
[ $rc -eq 0 ] && exit 0
exit 1
