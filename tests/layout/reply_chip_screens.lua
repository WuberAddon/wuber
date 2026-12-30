-- Layout scenes for 2.6.3 step 14d: Whisper back chip on the Drive tab (Riders line) and the small window.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local function addAfter(base, s)
		local _, at = screen(base)
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, s)
		added[#added + 1] = s.id
	end

	local cbase = screen("console_open")
	if cbase and type(cbase.run) == "function" then
		local function makeConsole(id, title, on, blocked)
			addAfter("console_open", {
				id = id,
				side = "driver",
				unfold = false,
				title = title,
				run = function(w)
					local r = cbase.run(w)
					if r ~= true then return r end
					local dr, d = w.Drive, w.Driver
					local opts = dr.opts and dr.opts() or {}
					if shotStub(w.db, "advanced", true) == false then return "no shot stub" end
					shotStub(opts, "autoReply", on)
					shotStub(opts, "autoInvite", true)
					shotStub(opts, "watchPublic", not blocked)
					shotStub(opts, "whisperMode", "auto")
					-- Keep 1 rider and trim crew/demand so the scene stays under the Working word budget (70/120) without allow.lua
					local list = dr.Sorted and dr.Sorted() or {}
					if type(list) == "table" and #list > 1 then
						shotStub(dr, "Sorted", function() return { list[1] } end)
					end
					shotStub(dr, "Crew", function() return {} end)
					if type(w.Bounty) == "table" then
						shotStub(w.Bounty, "Demand", function() return nil end)
					end
					if type(d.RefreshNow) == "function" then d.RefreshNow() end
					local ui = type(d.ui) == "table" and d.ui.console
					if not (ui and ui.replyChip and ui.replyChip:IsShown()) then
						return "Drive tab reply chip not shown"
					end
					return true
				end,
			})
		end
		makeConsole("console_reply_off", "Driver console: Riders line with Whisper back: off", false, false)
		makeConsole("console_reply_on", "Driver console: Riders line with Whisper back: on", true, false)
	end

	local fbase = screen("float_open")
	if fbase and type(fbase.run) == "function" then
		local function makeFloat(id, title, on, blocked)
			addAfter("float_open", {
				id = id,
				side = "driver",
				title = title,
				wait = fbase.wait,
				maxWait = fbase.maxWait,
				ready = fbase.ready,
				post = function(w)
					local r = fbase.post(w)
					if r ~= true then return r end
					-- (looked at where the big button floats: while the window has only just gone it still stands beside it, where a large size
					-- can leave no room for this line)
					w.Drive.Button.Place()
					local m = w.Driver and w.Mod("UI.Driver.Screens").st.mini
					if m then m.dirty = true end
					w.Driver.UpdateMini()
					return m and m.reply and m.reply:IsShown() and true or "mini reply chip not shown"
				end,
				run = function(w)
					local r = fbase.run(w)
					if r ~= true then return r end
					local dr = w.Drive
					local opts = dr.opts and dr.opts() or {}
					if shotStub(w.db, "advanced", true) == false then return "no shot stub" end
					shotStub(opts, "autoReply", on)
					shotStub(opts, "autoInvite", true)
					shotStub(opts, "watchPublic", not blocked)
					shotStub(opts, "whisperMode", "auto")
					return true
				end,
			})
		end
		makeFloat("float_reply_blocked", "Floating console: Whisper back: off (blocked by setting)", true, true)
		makeFloat("float_reply_off", "Floating console: Whisper back: off", false, false)
		makeFloat("float_reply_on", "Floating console: Whisper back: on", true, false)
	end

	return added
end

return X
