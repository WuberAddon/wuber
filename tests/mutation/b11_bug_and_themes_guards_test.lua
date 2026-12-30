-- Mutation run guards for newest bug report and theme features:
-- Wuber/UI/Bug.lua (#205), Wuber/Theme/Tokens.lua (#181, #207).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- guards Wuber/Theme/Tokens.lua:1136 (local value -> nil: ApplyTheme mutates T.C colour tables in place for new themes)
-- guards Wuber/Theme/Tokens.lua:1171 (cmp ==->~=: SetTheme persists new theme id in W.db.theme)
test("mutation b11 themes: SetTheme updates T.C tables in place and persists new theme ids", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local Tkn = W.Theme

	local blackRef = Tkn.C.black
	local gotTheme, gotSetting
	W.Listen("THEME", function(id) gotTheme = id end)
	W.Listen("SETTINGS", function(k) if k == "theme" then gotSetting = true end end)

	for _, id in ipairs({ "ember", "contrast", "parchment", "ocean", "rose" }) do
		gotTheme, gotSetting = nil, nil
		eq(Tkn.SetTheme(id), id, "SetTheme returns " .. id)
		eq(W.db.theme, id, "W.db.theme persisted for " .. id)
		eq(gotTheme, id, "THEME event fired for " .. id)
		ok(gotSetting, "SETTINGS event fired for " .. id)
		local info = Tkn.ThemeInfo(id)
		ok(info and info.c and info.c.black, "ThemeInfo has palette for " .. id)
		eq(Tkn.C.black, blackRef, "T.C.black table reference preserved in place for " .. id)
		ok(math.abs(blackRef[1] - info.c.black[1]) < 0.001, "T.C.black[1] updated for " .. id)
	end
	T.clean(w)
end)
