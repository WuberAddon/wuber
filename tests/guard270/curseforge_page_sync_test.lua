-- Guard test: release/curseforge-page.html must stay in sync with
-- docs/curseforge-page.md (same section headings and links), use only
-- CurseForge-safe HTML, and contain players-only text.
local T = ...
local test, ok = T.test, T.ok

local REQUIRED_PILLS = {
	"https://wuber.io/",
	"https://www.youtube.com/@WuberAddon/live",
	"https://github.com/WuberAddon/wuber",
	"https://ko-fi.com/wuber",
}

local SAFE_TAGS = {
	a = true, br = true, code = true, div = true, em = true,
	h2 = true, hr = true, iframe = true, img = true, li = true,
	p = true, span = true, strong = true, ul = true,
}

local function readAll(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function unescapeHtml(s)
	s = s:gsub("&amp;", "&")
	s = s:gsub("&lt;", "<")
	s = s:gsub("&gt;", ">")
	s = s:gsub("&quot;", '"')
	s = s:gsub("&#39;", "'")
	s = s:gsub("&middot;", "\194\183")
	return s
end

local function extractMdDescription(md)
	return md:match("<!%-%-%s*DESCRIPTION%-START%s*%-%->(.-)<!%-%-%s*DESCRIPTION%-END%s*%-%->")
end

local function extractMdHeadings(desc)
	local out = {}
	for line in (desc .. "\n"):gmatch("(.-)\r?\n") do
		local h = line:match("^##%s+(.+)$")
		if h then
			out[#out + 1] = trim(unescapeHtml(h))
		end
	end
	return out
end

local function extractHtmlHeadings(html)
	local out = {}
	for inner in html:gmatch("<h2[^>]*>(.-)</h2>") do
		local plain = inner:gsub("<[^>]+>", "")
		out[#out + 1] = trim(unescapeHtml(plain))
	end
	return out
end

local function extractMdLinks(desc)
	local set = {}
	for url in desc:gmatch("%[[^%]]+%]%((https?://[^%s%)]+)%)") do
		set[url] = true
	end
	return set
end

local function extractHtmlLinks(html)
	local set = {}
	for attrs in html:gmatch("<a%s+([^>]+)>") do
		local url = attrs:match('href="([^"]+)"') or attrs:match("href='([^']+)'")
		if url then
			set[unescapeHtml(url)] = true
		end
	end
	return set
end

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	return keys
end

test("curseforge page sync: headings and links match docs/curseforge-page.md", function()
	local root = T.dir .. "/.."
	local md = readAll(root .. "/docs/curseforge-page.md")
	local html = readAll(root .. "/release/curseforge-page.html")
	ok(md and #md > 0, "docs/curseforge-page.md exists and is non-empty")
	ok(html and #html > 0, "release/curseforge-page.html exists and is non-empty")
	if not md or not html then return end

	local desc = extractMdDescription(md)
	ok(desc and #desc > 0, "docs/curseforge-page.md has DESCRIPTION-START..DESCRIPTION-END markers")
	if not desc then return end

	-- 1. Section headings must match in exact order and wording.
	local mdHeadings = extractMdHeadings(desc)
	local htmlHeadings = extractHtmlHeadings(html)
	ok(#mdHeadings > 0, "docs/curseforge-page.md has at least one ## section heading")
	ok(#mdHeadings == #htmlHeadings,
		("heading count matches (md=%d, html=%d)"):format(#mdHeadings, #htmlHeadings))

	local headingDiffs = {}
	local maxN = math.max(#mdHeadings, #htmlHeadings)
	for i = 1, maxN do
		if mdHeadings[i] ~= htmlHeadings[i] then
			headingDiffs[#headingDiffs + 1] = ("#%d md=%q vs html=%q"):format(
				i, tostring(mdHeadings[i]), tostring(htmlHeadings[i]))
		end
	end
	ok(#headingDiffs == 0, "section headings match in order: " .. table.concat(headingDiffs, "; "))

	-- 2. Links must match as an exact set (no missing, no stale extra links).
	local mdLinks = extractMdLinks(desc)
	local htmlLinks = extractHtmlLinks(html)
	local missingLinks, extraLinks = {}, {}
	for _, url in ipairs(sortedKeys(mdLinks)) do
		if not htmlLinks[url] then missingLinks[#missingLinks + 1] = url end
	end
	for _, url in ipairs(sortedKeys(htmlLinks)) do
		if not mdLinks[url] then extraLinks[#extraLinks + 1] = url end
	end
	ok(#missingLinks == 0, "no links from docs/curseforge-page.md missing in HTML: " .. table.concat(missingLinks, ", "))
	ok(#extraLinks == 0, "no extra/stale links in release/curseforge-page.html: " .. table.concat(extraLinks, ", "))

	-- 3. Every required link pill is present in release/curseforge-page.html.
	local missingPills = {}
	for _, url in ipairs(REQUIRED_PILLS) do
		if not htmlLinks[url] then missingPills[#missingPills + 1] = url end
	end
	ok(#missingPills == 0, "all required link pills present: " .. table.concat(missingPills, ", "))

	-- 4. Neither page links to a Discord server.
	for name, text in pairs({ ["docs/curseforge-page.md"] = md, ["release/curseforge-page.html"] = html }) do
		ok(not text:lower():find("discord", 1, true), name .. " does not name or link a Discord server")
	end
end)

test("curseforge page sync: CurseForge-safe HTML and players-only text", function()
	local root = T.dir .. "/.."
	local html = readAll(root .. "/release/curseforge-page.html")
	ok(html and #html > 0, "release/curseforge-page.html exists and is non-empty")
	if not html then return end

	local lower = html:lower()
	ok(not lower:find("<script", 1, true), "no <script> tag")
	ok(not lower:find("<style", 1, true), "no <style> tag")
	ok(not lower:find("<link", 1, true), "no <link> external CSS tag")
	for attrs in lower:gmatch("<iframe%s+([^>]+)>") do
		local src = attrs:match('src="([^"]+)"') or attrs:match("src='([^']+)'") or ""
		ok(src:find("^https://www%.youtube%.com/embed/") ~= nil,
			"only YouTube embed <iframe> allowed; found src=" .. tostring(src))
	end
	ok(not lower:find("javascript:", 1, true), "no javascript: URLs")
	ok(not lower:find("%son%a+%s*="), "no inline on*= event handlers")
	-- Disallow raw Markdown ** or backticks inside HTML lines (lines starting with '<').
	for line in (html .. "\n"):gmatch("(.-)\r?\n") do
		if line:match("^%s*<") then
			ok(not line:find("**", 1, true), "no raw Markdown ** markers leaked into HTML line")
			ok(not line:find("`", 1, true), "no raw Markdown backticks leaked into HTML line")
		end
	end

	local badTags = {}
	for tag in lower:gmatch("</?([a-z][a-z0-9]*)") do
		if not SAFE_TAGS[tag] then badTags[tag] = true end
	end
	local badList = sortedKeys(badTags)
	ok(#badList == 0, "only CurseForge-safe HTML tags used; disallowed: " .. table.concat(badList, ", "))

	-- Players-only text: no repo file paths, PR numbers, or maintainer notes.
	local forbidden = {
		{ pat = "contributing%.md", label = "CONTRIBUTING.md" },
		{ pat = "wuber/license", label = "Wuber/LICENSE" },
		{ pat = "docs/", label = "docs/ path" },
		{ pat = "release/", label = "release/ path" },
		{ pat = "tests/", label = "tests/ path" },
		{ pat = "tools/", label = "tools/ path" },
		{ pat = "pr%s*#%d+", label = "PR number" },
		{ pat = "job%s*#%d+", label = "job number" },
		{ pat = "paste from here", label = "maintainer paste note" },
		{ pat = "maintainer notes", label = "maintainer notes" },
	}
	local leaks = {}
	for _, f in ipairs(forbidden) do
		if lower:find(f.pat) then leaks[#leaks + 1] = f.label end
	end
	ok(#leaks == 0, "players-only text (no paths, PR numbers, or maintainer notes); found: " .. table.concat(leaks, ", "))
end)
