#!/bin/bash
# tools/update-gates.sh: rewrites the rows of the bookkeeping gates (tools/gates.lua lists them) from the repository root.
#   bash tools/update-gates.sh [<gate id> ...] [--raise] [--list] [--help]    (details: tools/update-gates.lua --help)
# A gate's failure message names the command; read the diff before you commit it.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
exec "${WUBER_LUA:-${LUA:-lua5.1}}" tools/update-gates.lua "$@"
