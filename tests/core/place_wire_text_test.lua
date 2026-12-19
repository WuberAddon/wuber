local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("PlaceWireText returns empty string for non-string and empty input", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	eq(W.PlaceWireText(nil), "", "nil returns empty string")
	eq(W.PlaceWireText(123), "", "number returns empty string")
	eq(W.PlaceWireText(true), "", "boolean returns empty string")
	eq(W.PlaceWireText({}), "", "table returns empty string")
	eq(W.PlaceWireText(""), "", "empty string returns empty string")

	T.clean(w)
end)

test("PlaceWireText returns wire string for known place and input for unknown", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	local wire = W.PlaceWire("Orgrimmar")
	ok(type(wire) == "string" and wire ~= "", "Orgrimmar has a wire string")
	eq(W.PlaceWireText("Orgrimmar"), wire, "known place returns its wire string")

	local unknown = "Totally Unknown Spot"
	eq(W.PlaceWireText(unknown), unknown, "unknown place falls back to original text")

	T.clean(w)
end)

test("PlaceWireText falls back to input when PlaceWire returns non-string", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	local orig = W.PlaceWire
	W.PlaceWire = function() return nil end
	eq(W.PlaceWireText("Orgrimmar"), "Orgrimmar", "falls back when PlaceWire returns nil")

	W.PlaceWire = function() return 42 end
	eq(W.PlaceWireText("Orgrimmar"), "Orgrimmar", "falls back when PlaceWire returns non-string")

	W.PlaceWire = function() return "wire-code" end
	eq(W.PlaceWireText("Orgrimmar"), "wire-code", "returns string when PlaceWire returns string")

	W.PlaceWire = orig
	T.clean(w)
end)
