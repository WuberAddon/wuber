#!/bin/bash
# tools/text-scope.sh <diff base>: does this change add or change words players see? (text fit gate; one list for
# tools/pr-checks.sh and the hosted layout-languages job in .github/workflows/ci.yml, so the two cannot drift apart)
# Reads, from the repository it is run in, the files changed against <diff base> (committed and uncommitted) plus untracked files.
# The languages pass (lua5.1 tools/layout-check.lua --languages-only) is needed when:
#   - anything under Wuber/Locales/, Wuber/UI/ or Wuber/Theme/ changed (the words, the screens, the fonts and sizes), or a feature's
#     own file (Wuber/Features/<Name>/: its words, rows and card), its tests not;
#   - a Wuber/Drive/*.lua line that was added or removed holds player text: W.L["..."], W.Lf(...), W.LWords, L["..."], or a quoted
#     literal with two words in it ("clickers offline"); a new Drive file always counts. Comment lines do not count;
#   - the gate's own files changed (tools/layout-check.lua, tests/layout/engine.lua, type.lua, allow_languages.lua,
#     tests/lib/locale_font*.lua, tests/locale/fit_*, this file).
# Prints one line, "languages=run <the first file that needs it>" or "languages=skip", and exits 0 (exit 2: no base given).
base="$1"
[ -n "$base" ] || { echo "text-scope: usage: bash tools/text-scope.sh <diff base>"; exit 2; }
files=$( { git diff --name-only "$base" 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null; } | tr -d '\r' | sort -u )
hit=$(printf '%s\n' "$files" | grep -m1 -E '^(Wuber/(Theme|UI|Locales)/|Wuber/Features/[^/]+/[^/]+$|tools/layout-check\.lua$|tools/text-scope\.sh$|tests/layout/(engine|type|allow_languages)\.lua$|tests/lib/locale_font|tests/locale/fit_)')
if [ -n "$hit" ]; then echo "languages=run $hit"; exit 0; fi
untracked=$(git ls-files --others --exclude-standard 2>/dev/null | tr -d '\r')
for f in $(printf '%s\n' "$files" | grep -E '^Wuber/Drive/.*\.lua$'); do
  if printf '%s\n' "$untracked" | grep -qxF "$f" || ! git cat-file -e "$base:$f" 2>/dev/null; then
    echo "languages=run $f (a new Drive file)"; exit 0
  fi
  # added and removed lines, not the +++/--- headers and not comment lines
  if git diff -U0 "$base" -- "$f" 2>/dev/null | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)' | grep -vE '^[+-][[:space:]]*--' |
      grep -qE 'W\.L[f[(]|W\.LWords|(^|[^A-Za-z0-9_.])L\[|"[^"]*[[:alpha:]] +[[:alpha:]][^"]*"'"|'[^']*[[:alpha:]] +[[:alpha:]][^']*'"; then
    echo "languages=run $f (player text in a Drive file)"; exit 0
  fi
done
echo "languages=skip"
