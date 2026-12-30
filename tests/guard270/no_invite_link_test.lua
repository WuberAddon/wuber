-- Guard test: no text a player can read holds an invite link to a Discord server: the addon, the website, the README,
-- the streamer kit, the release texts and the CurseForge page.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local WIN = package.config:sub(1, 1) == "\\"
local PLACES = "Wuber site README.md streamer-kit release docs/curseforge-page.md"
-- (the one file that holds such a link as an example of what the chat filter keeps out)
local EXAMPLE = "streamer-kit/advanced/tests/test_popup_filter.py"

-- the tracked and new files of these places with one of the words in them
local function filesWith(...)
	local cmd = 'git -C "' .. T.dir .. '/.." grep -l -i -I -F --untracked'
	for _, word in ipairs({ ... }) do cmd = cmd .. ' -e "' .. word .. '"' end
	cmd = cmd .. " -- " .. PLACES
	local p = assert(io.popen(WIN and ('"' .. cmd .. '"') or cmd, "r"))
	local out = {}
	for line in p:lines() do out[#out + 1] = (line:gsub("\r$", "")) end
	p:close()
	return out
end

test("no invite link: none in the addon, the website, the README, the streamer kit, the release texts and the CurseForge page", function()
	local seen = {}
	for _, path in ipairs(filesWith("wuber.io")) do seen[path:match("^[^/]+")] = true end
	for _, place in ipairs({ "Wuber", "site", "README.md", "streamer-kit", "release", "docs" }) do ok(seen[place], "control: the search reads " .. place) end
	local bad = {}
	for _, path in ipairs(filesWith("discord.gg", "discord.com/invite", "discordapp.com/invite")) do
		if path ~= EXAMPLE then bad[#bad + 1] = path end
	end
	eq(table.concat(bad, ", "), "", "files with an invite link")
end)
