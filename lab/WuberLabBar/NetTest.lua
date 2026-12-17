-- Wuber Lab Bar, "Network test" (developer only, never ship): the 2.6.5 channel checks as buttons, so the tester types
-- no command. More, then Network test. Every line it prints starts with CK and is also saved in
-- WuberLabBarDB.netCheck (per character), so nothing has to be written down. Each press does one thing with the
-- game's own channel calls, on the test channel "WuberCheckA", "WuberNet", "world" or channels named zzSlot<n>.
-- Nothing is sent to another player, except by the "Auto check" buttons (NetAuto.lua), which talk to your own
-- other character.

local T = {}
WuberLabNetTest = T
local CH, FILL, KEEP = "WuberCheckA", "zzSlot", 400
-- (17 Dec 2026) every channel call goes through the Lab's guard (lab/WuberLab/ChanGuard.lua): never on a streaming
-- character, on the live game only with /lab chantests on, never a name of the game's or the player's
-- (looked up at each use: a test loads the bar without the Lab; no guard = every channel call refused)
local NO_GUARD = { allowed = function() return false end, mayTouch = function() return false end,
	join = function() return false end, leave = function() return false end }
local G = setmetatable({}, { __index = function(_, k) return (rawget(_G, "WuberLabChanGuard") or NO_GUARD)[k] end })
local frame, nameBox, listener, closeBox, closeBtn

local function when() return type(date) == "function" and date("%H:%M:%S") or "?" end
local function note(text)
	text = tostring(text)
	print("|cffcd7df5CK|r " .. text)
	WuberLabBarDB = WuberLabBarDB or {}
	local list = WuberLabBarDB.netCheck or {}
	WuberLabBarDB.netCheck = list
	list[#list + 1] = when() .. " " .. text
	while #list > KEEP do table.remove(list, 1) end
end

local function idOf(name)
	if type(GetChannelName) ~= "function" then return 0 end
	local ok, id = pcall(GetChannelName, name)
	return ok and tonumber(id) or 0
end
local function dialog()
	if type(StaticPopup_Visible) ~= "function" then return "?" end
	local ok, v = pcall(StaticPopup_Visible, "CHAT_CHANNEL_PASSWORD")
	return ok and tostring(v or "no") or "?"
end
local function state(name)
	name = name or CH
	note("state " .. name .. " id=" .. idOf(name) .. " password box=" .. dialog())
end

-- one game call; a missing or refused one says what to do instead
local function call(what, fname, instead, ...)
	local name = ...
	if not (G and G.allowed(what)) or (type(name) == "string" and not G.mayTouch(name)) then
		note(what .. ": not done (channel tests are off, or not a test channel)")
		return false
	end
	local f = rawget(_G, fname)
	if type(f) ~= "function" then
		note(what .. ": this game has no " .. fname .. (instead and (": type " .. instead) or ""))
		return false
	end
	local ok, err = pcall(f, ...)
	note(what .. (ok and ": done" or (": failed: " .. tostring(err))))
	return ok
end

-- only what is about the test names: other channels' notices are not kept
local function ours(...)
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" then
			local l = v:lower()
			if l:find("wubercheck", 1, true) or l:find("wubernet", 1, true) or l == "world" or l:find("%. world$") then return true end
		end
	end
	return false
end
local function onEvent(_, event, ...)
	if event == "CHAT_MSG_ADDON" then
		if (...) ~= "WCK" then return end
	elseif event ~= "CHANNEL_PASSWORD_REQUEST" and not ours(...) then
		return
	end
	local a, b = ...
	if event == "CHAT_MSG_CHANNEL_JOIN" then
		-- the owner's name box: the last other player who came into the test channel, as the channel names them
		local me = type(UnitName) == "function" and UnitName("player") or nil
		if nameBox and type(b) == "string" and b ~= "" and not (me and b:find(me, 1, true)) then nameBox:SetText(b) end
		return
	end
	local parts = {}
	for i = 1, math.min(select("#", ...), 9) do parts[i] = tostring((select(i, ...))) end
	note(event .. " " .. table.concat(parts, " | "))
	if closeBox and (event == "CHANNEL_PASSWORD_REQUEST" or a == "WRONG_PASSWORD") and type(StaticPopup_Hide) == "function" then
		StaticPopup_Hide("CHAT_CHANNEL_PASSWORD")
		note("closed the password box")
	end
end
local function listen()
	if listener then return end
	listener = CreateFrame("Frame")
	listener:SetScript("OnEvent", onEvent)
	for _, e in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_ADDON" }) do
		pcall(listener.RegisterEvent, listener, e)
	end
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, "WCK") end
	note("password event in this game: " .. tostring((pcall(listener.RegisterEvent, listener, "CHANNEL_PASSWORD_REQUEST"))))
end

local function channelNames()
	local out = {}
	if type(GetChannelList) ~= "function" then return out end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out end
	for i = 2, table.maxn(res), 3 do
		if type(res[i + 1]) == "string" then out[#out + 1] = res[i + 1] end
	end
	return out
end

local function join(name, fname, pw)
	call("join " .. name .. (pw and " with a wrong password" or "") .. " (" .. fname .. ")", fname, "/join " .. name, name, pw)
	if C_Timer then C_Timer.After(5, function() state(name) end) end
end

-- the owner's actions on the name in the box (filled when the other account joins; else your target)
local function other()
	local n = nameBox and nameBox:GetText() or ""
	if n == "" and type(UnitName) == "function" and type(UnitIsPlayer) == "function" and UnitIsPlayer("target") then
		n = UnitName("target") or ""
		if nameBox then nameBox:SetText(n) end
	end
	return n ~= "" and n or nil
end
local function onOther(what, fname, slash)
	local n = other()
	if not n then note(what .. ": no name yet: target your other character, then press again") return end
	call(what .. " " .. n, fname, slash .. " " .. CH .. " " .. n, CH, n)
end

T.actions = {
	["My Wuber channels"] = function()
		local mine = {}
		for _, n in ipairs(channelNames()) do
			if n:lower():find("^wuber") then mine[#mine + 1] = n end
		end
		note("Wuber channels: " .. (#mine > 0 and table.concat(mine, ", ") or "none") .. " (all channels: " .. #channelNames() .. ")")
	end,
	["Net report"] = function()
		local f = SlashCmdList and SlashCmdList.WUBER
		if f then f("netreport") else note("Wuber is not loaded") end
	end,
	["Fill my slots"] = function()
		if not (G and G.allowed("fill slots")) then note("not done: channel tests are off") return end
		local have, n = #channelNames(), 0
		for i = 1, 20 - have do
			n = i
			C_Timer.After(0.5 * (i - 1), function() G.join(FILL .. i) end)
		end
		note("filling " .. n .. " channel slots")
		C_Timer.After(0.5 * n + 3, function() note("channels joined now: " .. #channelNames() .. " of 20") end)
	end,
	["Free my slots"] = function()
		local n = 0
		for _, name in ipairs(channelNames()) do
			if name:find("^" .. FILL) then
				if G and G.leave(name) then n = n + 1 end
			end
		end
		note("left " .. n .. " filler channels")
	end,
	["Make channel"] = function() join(CH, "JoinTemporaryChannel") end,
	["Set password"] = function() call("set password", "SetChannelPassword", "/password " .. CH .. " wuber1", CH, "wuber1") end,
	["Clear password"] = function() call("clear password", "SetChannelPassword", "/password " .. CH, CH, "") end,
	["Mute"] = function() onOther("mute", "ChannelMute", "/mute") end,
	["Unmute"] = function() onOther("unmute", "ChannelUnmute", "/unmute") end,
	["Kick"] = function() onOther("kick", "ChannelKick", "/ckick") end,
	["Ban"] = function() onOther("ban", "ChannelBan", "/ban") end,
	["Unban"] = function() onOther("unban", "ChannelUnban", "/unban") end,
	["Join"] = function() join(CH, "JoinTemporaryChannel") end,
	["Join wrong password"] = function() join(CH, "JoinTemporaryChannel", "x") end,
	["Join other way"] = function() join(CH, "JoinChannelByName") end,
	["Close box: off"] = function()
		closeBox = not closeBox
		if closeBtn then closeBtn:SetText(closeBox and "Close box: ON" or "Close box: off") end
		note("close the password box for me: " .. (closeBox and "on" or "off"))
	end,
	["State"] = function() state(CH) end,
	["Send"] = function()
		local id = idOf(CH)
		local ok, res = false, "no such call"
		if C_ChatInfo and C_ChatInfo.SendAddonMessage then ok, res = pcall(C_ChatInfo.SendAddonMessage, "WCK", "hi " .. when(), "CHANNEL", id) end
		note("send to id " .. id .. ": " .. (ok and tostring(res) or ("failed: " .. tostring(res))))
	end,
	["Join WuberNet"] = function() join("WuberNet", "JoinTemporaryChannel") end,
	["WuberNet other way"] = function() join("WuberNet", "JoinChannelByName") end,
	["Try world"] = function()
		local id = idOf("world")
		note("world id=" .. id)
		if id > 0 and C_ChatInfo and C_ChatInfo.SendAddonMessage then
			local ok, res = pcall(C_ChatInfo.SendAddonMessage, "WCK", "hi", "CHANNEL", id)
			note("world send: " .. (ok and tostring(res) or ("failed: " .. tostring(res))))
		end
	end,
	["Leave"] = function() call("leave " .. CH, "LeaveChannelByName", "/leave " .. CH, CH) end,
}

local COLUMNS = {
	{ "Both", { "My Wuber channels", "Net report", "Fill my slots", "Free my slots", "Join WuberNet", "WuberNet other way", "Try world", "Leave" } },
	{ "Owner (driver)", { "Make channel", "Set password", "Clear password", "Mute", "Unmute", "Kick", "Ban", "Unban", "Auto check (A)", "Auto check 2 (A)", "Auto check 3 (A)", "Next" } },
	{ "Watcher (second)", { "Join", "Join wrong password", "Join other way", "Close box: off", "State", "Send", "Auto check (B)", "Auto check 2 (B)", "Auto check 3 (B)" } },
}
local function setCloseBox(on)
	closeBox = on and true or false
	if closeBtn then closeBtn:SetText(closeBox and "Close box: ON" or "Close box: off") end
end

-- what NetAuto.lua (the "Auto check" buttons) shares with the manual ones
T.CH, T.note, T.idOf, T.listen, T.setCloseBox = CH, note, idOf, listen, setCloseBox
T.closeBoxOn = function() return closeBox and true or false end
T.buttons = {}

local W_BTN, H_BTN = 190, 26

local function build()
	frame = CreateFrame("Frame", "WuberLabNetTestFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(3 * (W_BTN + 8) + 8, 12 * (H_BTN + 4) + 66)
	frame:SetPoint("LEFT", UIParent, "LEFT", 16, 0)
	frame:SetFrameStrata("HIGH")
	if frame.SetBackdrop then
		frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		frame:SetBackdropColor(0.043, 0.043, 0.086, 0.96)
		frame:SetBackdropBorderColor(0.533, 0.247, 0.855, 0.9)
	end
	for c, col in ipairs(COLUMNS) do
		local x = 8 + (c - 1) * (W_BTN + 8)
		local head = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		head:SetPoint("TOPLEFT", x, -10); head:SetText(col[1])
		for i, label in ipairs(col[2]) do
			local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
			b:SetSize(W_BTN, H_BTN); b:SetPoint("TOPLEFT", x, -30 - (i - 1) * (H_BTN + 4))
			b:SetText(label)
			b:SetScript("OnClick", T.actions[label])
			T.buttons[label] = b
			if label == "Close box: off" then closeBtn = b end
		end
	end
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("BOTTOMLEFT", 8, 14); label:SetText("Other character's name:")
	nameBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	nameBox:SetSize(190, 22); nameBox:SetPoint("BOTTOMLEFT", 160, 8); nameBox:SetAutoFocus(false)
	nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	close:SetSize(80, 22); close:SetPoint("BOTTOMRIGHT", -8, 8); close:SetText("Hide")
	close:SetScript("OnClick", function() frame:Hide() end)
	frame:Hide()
end

function T.Toggle()
	if not frame then build() end
	listen()
	frame:SetShown(not frame:IsShown())
end
