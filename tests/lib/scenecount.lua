-- tests/lib/scenecount.lua: what Wuber DOES in one scene of the fake game, as counts (A4 of the testing review).
--   local SC = dofile(T.dir .. "/lib/scenecount.lua")(H)
--   local watch = SC.watch(client)        -- counts this client's output from now on
--   ... play the scene (w:advance, w:chatFrom, w:summon) ...
--   local n = watch:counts()              -- { chat, sound, alert, raid, auto }
--   SC.over(n, budget)                    -- -> list of "name: 7 over 5" lines (empty = inside the budget)
--   SC.mode()                             -- "warn" or "fail" for TIMES only (WUBER_TIME_BUDGETS; CI is always "warn")
-- chat    lines Wuber put into the client's chat window (other players' chat is not counted: the fake game does not print it)
-- sound   PlaySound / PlaySoundFile calls
-- alert   lines on the red error frame (UIErrorsFrame) and popups opened
-- raid    raid-warning lines (RaidNotice_AddMessage calls, the raid-warning sound)
-- auto    things Wuber did without a click: addon messages sent, rule violations the fake game logged
-- Counts are exact in the fake game, so they gate. Wall time is not: it is measured and only warns.
return function(H)
local SC = {}
SC.KEYS = { "chat", "sound", "alert", "raid", "auto" }

local RAID_SOUND = 8959 -- SOUNDKIT.RAID_WARNING

local function wrapField(tbl, name, counter, key)
	local orig = tbl and rawget(tbl, name)
	if type(orig) ~= "function" then return nil end
	tbl[name] = function(...)
		counter[key] = (counter[key] or 0) + 1
		return orig(...)
	end
	return function() tbl[name] = orig end
end

function SC.watch(client, opts)
	opts = opts or {}
	local env = client.env
	local hits = { alert = 0, raid = 0, auto = 0 }
	local undo = {}
	local function add(fn) if fn then undo[#undo + 1] = fn end end
	add(wrapField(env.UIErrorsFrame, "AddMessage", hits, "alert"))
	add(wrapField(env, "RaidNotice_AddMessage", hits, "raid"))
	add(wrapField(env, "StaticPopup_Show", hits, "alert"))
	local w = client.world
	-- addon messages are counted where the world takes them (the addon may keep its own copy of the API function)
	do
		local orig = rawget(w, "sendAddon")
		local sendAddon = w.sendAddon
		w.sendAddon = function(self, cl, ...)
			if cl == client then hits.auto = hits.auto + 1 end
			return sendAddon(self, cl, ...)
		end
		add(function() w.sendAddon = orig end)
	end
	local start = {
		chat = 0, sound = 0, viol = 0,
	}
	if not opts.fromStart then start = { chat = #client.chatLines, sound = #client.sounds, viol = #(w.violations or {}) } end
	local o = {}
	function o:counts()
		local raidSounds = 0
		for i = start.sound + 1, #client.sounds do
			if client.sounds[i] == RAID_SOUND then raidSounds = raidSounds + 1 end
		end
		return {
			chat = #client.chatLines - start.chat, sound = #client.sounds - start.sound,
			alert = hits.alert, raid = hits.raid + raidSounds,
			auto = hits.auto + (#(w.violations or {}) - start.viol),
		}
	end
	function o:close() for i = #undo, 1, -1 do undo[i]() end undo = {} end
	return o
end

-- the keys of n that are above the budget (a key the budget does not name is not judged)
function SC.over(n, budget)
	local out = {}
	for _, k in ipairs(SC.KEYS) do
		local b = budget[k]
		if b ~= nil and (n[k] or 0) > b then out[#out + 1] = k .. ": " .. tostring(n[k]) .. " over " .. tostring(b) end
	end
	return out
end

-- WUBER_TIME_BUDGETS=warn|fail (default warn). On CI (CI is set) a time never fails, whatever the variable says.
function SC.mode()
	local m = (os.getenv("WUBER_TIME_BUDGETS") or "warn"):lower()
	if m ~= "fail" then return "warn" end
	local ci = os.getenv("CI")
	if ci and ci ~= "" and ci ~= "0" and ci:lower() ~= "false" then return "warn" end
	return "fail"
end

-- memory: the figure may grow by 3 % over the frozen one; it moves once per release, at code freeze
SC.MEMORY_SLACK = 0.03
function SC.memoryLimit(frozenKB) return frozenKB * (1 + SC.MEMORY_SLACK) end

-- KB the garbage collector holds, after a full collect
function SC.kb()
	collectgarbage("collect") collectgarbage("collect")
	return collectgarbage("count")
end

return SC
end
