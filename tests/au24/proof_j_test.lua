-- Proof tests of job 2620 (audit-241), area J: Shell, maps, toasts, what is new.
local T = ...
local test = T.test
-- r50 (job 2609): these bugs are fixed in 2.4.1; their proofs now run as normal tests
local FIXED = { ["AU24-01"] = true, ["AU24-02"] = true, ["AU24-03"] = true, ["AU24-06"] = true, ["AU24-09"] = true, ["AU24-10"] = true, ["AU24-12"] = true, ["AU24-13"] = true, ["AU24-15"] = true, ["AU24-17"] = true, ["AU24-18"] = true, ["AU24-19"] = true, ["AU24-20"] = true, ["AU24-21"] = true, ["AU24-22"] = true, ["AU24-26"] = true, ["AU24-27"] = true, ["AU24-28"] = true, ["AU24-29"] = true, ["AU24-31"] = true, ["AU24-33"] = true, ["AU24-34"] = true, ["AU24-35"] = true }
local function proof(id, name, fn)
	if os.getenv("WUBER_AU24_PROOF") or FIXED[id] then
		test(id .. ": " .. name, fn)
	else
		test(id .. " (expected fail until fixed): " .. name, function()
			local okp = pcall(fn)
			assert(not okp, id .. " now passes: the bug looks fixed; make this a normal test")
		end)
	end
end
local ok = T.ok

-- AU24-24: Reset says what it did and offers Undo (UI.UndoToast); a portal toast (sticky 8 s) swallows it whole.
test("AU24-24: a reset made while the portal toast is up still shows its message and Undo", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	T.settle(w)
	local UI = r.W.UI
	UI.Toast("Click the portal now", "portal")
	w:advance(2)
	local undone = false
	local t = UI.UndoToast("3 settings reset.", function() undone = true end)
	ok(t ~= nil and UI.UndoPending(), "the reset has no toast and no Undo: the player is told nothing and cannot put the settings back")
	T.clean(w)
end)
