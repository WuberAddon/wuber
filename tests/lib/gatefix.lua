-- tests/lib/gatefix.lua: what a bookkeeping gate found, for tools/update-gates.lua, and the one command its failure names.
-- Not a test file. A gate test (tools/gates.lua lists them) loads it with  local GF = dofile(T.dir .. "/lib/gatefix.lua")
--   GF.note(id, kind, ...)  when WUBER_GATE_FINDINGS names a file (tools/update-gates.lua sets it), appends one line
--                           "<id> TAB <kind> TAB <field> ..." to it; otherwise does nothing (a normal run writes no file)
--   GF.hint(id)             the line a failure message ends with: the command that rewrites the gate's rows
local GF = {}

local function clean(v) return (tostring(v == nil and "" or v):gsub("[\t\r\n]", " ")) end

function GF.note(id, kind, ...)
	local path = os.getenv("WUBER_GATE_FINDINGS")
	if not path or path == "" then return end
	local parts = { clean(id), clean(kind) }
	for i = 1, select("#", ...) do parts[#parts + 1] = clean((select(i, ...))) end
	local f = io.open(path, "ab")
	if not f then return end
	f:write(table.concat(parts, "\t"), "\n")
	f:close()
end

function GF.hint(id)
	return "\n  rows behind? bash tools/update-gates.sh " .. id .. " rewrites them; read the diff before you commit it"
end

return GF
