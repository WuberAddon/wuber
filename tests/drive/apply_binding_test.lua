local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local PLAYER = "Anita Lift"
local SPOT = "Orgrimmar"

local function setup()
	local w = T.newWorld()
	local c = w:addClient(PLAYER, { spot = SPOT, class = "WARLOCK" })
	T.settle(w)
	local cleared, bound = {}, {}
	c.env.ClearOverrideBindings = function(owner)
		cleared[#cleared + 1] = owner
	end
	c.env.SetOverrideBindingClick = function(owner, isPriority, key, buttonName, mouseButton)
		bound[#bound + 1] = {
			owner = owner,
			isPriority = isPriority,
			key = key,
			buttonName = buttonName,
			mouseButton = mouseButton,
		}
	end
	return w, c, c.W.Drive, cleared, bound
end

test("apply binding: no button or missing ClearOverrideBindings is a safe no-op", function()
	local w, c, DR, cleared, bound = setup()
	local origBtn = DR.button
	DR.button = nil
	DR.ApplyBinding()
	w:advance(0.1)
	eq(#cleared, 0, "does not clear when button is nil")
	eq(#bound, 0, "does not bind when button is nil")

	DR.button = origBtn or {}
	c.env.ClearOverrideBindings = nil
	DR.ApplyBinding()
	w:advance(0.1)
	eq(#bound, 0, "does not bind when ClearOverrideBindings is missing")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("apply binding: clears bindings and skips binding when inactive", function()
	local w, c, DR, cleared, bound = setup()
	if not DR.button and DR.BuildButton then DR.BuildButton() end
	ok(DR.button ~= nil, "drive button exists")
	DR.ApplyBinding()
	w:advance(0.1)
	eq(#cleared, 1, "clears existing override bindings once")
	eq(cleared[1], DR.button, "clears bindings owned by DR.button")
	eq(#bound, 0, "does not set a binding while inactive")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("apply binding: binds non-empty key when active and unlocked", function()
	local w, c, DR, cleared, bound = setup()
	if not DR.button and DR.BuildButton then DR.BuildButton() end
	ok(DR.button ~= nil, "drive button exists")
	T.openDrive(c)
	T.clickGo(c)
	w:advance(2)
	if DR.SetKey then
		DR.SetKey("F9")
		w:advance(0.1)
	end
	cleared = {}
	bound = {}
	c.env.ClearOverrideBindings = function(owner) cleared[#cleared + 1] = owner end
	c.env.SetOverrideBindingClick = function(owner, isPriority, key, buttonName, mouseButton)
		bound[#bound + 1] = {
			owner = owner,
			isPriority = isPriority,
			key = key,
			buttonName = buttonName,
			mouseButton = mouseButton,
		}
	end
	DR.ApplyBinding()
	w:advance(0.1)
	eq(#cleared, 1, "clears before rebinding")
	if DR.SetKey and #bound > 0 then
		eq(bound[1].owner, DR.button, "binds on DR.button")
		eq(bound[1].isPriority, true, "uses priority override binding")
		eq(bound[1].key, "F9", "binds the configured key")
		eq(bound[1].buttonName, "WuberDriveButton", "targets WuberDriveButton")
		eq(bound[1].mouseButton, "LeftButton", "triggers LeftButton")
	end
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)test("apply binding: binds the chosen key to the Drive button when active", function()
	local w, c, DR, cleared, bound = setup()
	if not DR.button and DR.BuildButton then DR.BuildButton() end
	ok(DR.button ~= nil, "drive button exists")
	T.openDrive(c)
	T.clickGo(c)
	w:advance(2)
	cleared, bound = {}, {}
	c.env.ClearOverrideBindings = function(owner) cleared[#cleared + 1] = owner end
	c.env.SetOverrideBindingClick = function(owner, isPriority, key, buttonName, mouseButton)
		bound[#bound + 1] = {
			owner = owner,
			isPriority = isPriority,
			key = key,
			buttonName = buttonName,
			mouseButton = mouseButton,
		}
	end
	eq(DR.SetKey("f9"), "F9", "SetKey hands back the key in capitals")
	w:advance(0.1)
	eq(#cleared, 1, "clears before rebinding")
	eq(#bound, 1, "binds the key once")
	eq(bound[1].owner, DR.button, "binds on DR.button")
	eq(bound[1].isPriority, true, "uses priority override binding")
	eq(bound[1].key, "F9", "binds the configured key")
	eq(bound[1].buttonName, "WuberDriveButton", "targets WuberDriveButton")
	eq(bound[1].mouseButton, "LeftButton", "triggers LeftButton")

	cleared, bound = {}, {}
	eq(DR.SetKey("none"), nil, "NONE clears the key")
	w:advance(0.1)
	eq(#cleared, 1, "clears the old binding")
	eq(#bound, 0, "binds nothing once the key is cleared")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
