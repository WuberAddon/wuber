-- Perf tests: count the game calls Wuber makes on a set of frames, and take a snapshot of how they look. A snapshot
-- of the same screen reached by different roads must be the same text; the count is what a change must lower.
-- Usage: local CC = dofile(T.dir .. "/lib/callcount.lua"); local objs = CC.collect(root); local n = CC.count(objs);
-- n.on = true ... n.on = false; n.all is the sum, n[name] one method's count; CC.look(objs) is the snapshot text.
local M = {}

local METHODS = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight",
	"SetAlpha", "SetText", "SetFormattedText", "SetVertexColor", "SetTextColor", "SetDesaturated", "SetTexture", "SetTexCoord",
	"SetFont", "SetWordWrap", "SetMaxLines", "SetJustifyH", "SetColorTexture", "SetRotation", "SetScale", "SetParent",
	"IsShown", "IsVisible", "GetWidth", "GetHeight", "GetStringWidth", "GetStringHeight", "GetNumLines", "GetLeft",
	"GetRight", "GetTop", "GetBottom", "GetParent", "GetPoint", "GetNumPoints", "GetText", "GetAlpha", "GetCenter", "GetRect" }

-- plain tables that hold parts (a card's cached badge marks, a pin's crowns and badges, the aura ring's frames)
local HOLDERS = { marks = true, crowns = true, badges = true, auraRing = true, arcs = true }

local function isObject(x)
	return type(x) == "table" and type(x.GetObjectType) == "function"
end

-- every frame and region reachable from root by fields (and its regions and children), root first, in a fixed order
-- (what: objects held in fields, by the field's name; the objects are named by that path, so two cards compare)
function M.collect(root, skip)
	local list, seen = {}, {}
	list.path = {}
	local walk
	local function walkHolder(t, depth, path)
		if depth > 4 then return end
		local names = {}
		for name in pairs(t) do if type(name) == "string" or type(name) == "number" then names[#names + 1] = name end end
		table.sort(names, function(a, b) return tostring(a) < tostring(b) end)
		for _, name in ipairs(names) do
			local v = t[name]
			if isObject(v) then walk(v, depth + 1, path .. "." .. tostring(name))
			elseif type(v) == "table" and HOLDERS[name] then walkHolder(v, depth + 1, path .. "." .. tostring(name)) end
		end
	end
	function walk(x, depth, path)
		if not isObject(x) or seen[x] or depth > 4 or (skip and skip[x]) then return end
		seen[x] = true
		list[#list + 1] = x
		list.path[x] = path
		local keys = {}
		for k, v in pairs(x) do
			if type(k) == "string" and (isObject(v) or HOLDERS[k]) and type(v) == "table" then keys[#keys + 1] = k end
		end
		table.sort(keys)
		for _, k in ipairs(keys) do
			if isObject(x[k]) then
				walk(x[k], depth + 1, path .. "." .. k)
			else
				walkHolder(x[k], depth + 1, path .. "." .. k)
			end
		end
	end
	walk(root, 0, "root")
	return list
end

-- wraps the listed methods on each object (the object's own copy); counts only while n.on is true
function M.count(objs)
	local n = { all = 0, on = false }
	for _, x in ipairs(objs) do
		for _, m in ipairs(METHODS) do
			local f = x[m]
			if type(f) == "function" then
				x[m] = function(...)
					if n.on then
						n[m] = (n[m] or 0) + 1
						n.all = n.all + 1
					end
					return f(...)
				end
			end
		end
	end
	return n
end

local function num(v)
	if type(v) ~= "number" then return tostring(v) end
	return ("%.3f"):format(v)
end

-- how the objects that can be seen look: size, alpha, anchors (to the other object's path), text, colours
function M.look(objs)
	local out = {}
	for _, x in ipairs(objs) do
		if x.IsVisible and x:IsVisible() then
			local line = { objs.path[x], x:GetObjectType() }
			if x.GetWidth then line[#line + 1] = num(x:GetWidth()) .. "x" .. num(x:GetHeight()) end
			if x.GetAlpha then line[#line + 1] = "a" .. num(x:GetAlpha()) end
			if x.GetNumPoints then
				for p = 1, x:GetNumPoints() do
					local pt, rel, rp, px, py = x:GetPoint(p)
					line[#line + 1] = ("%s>%s.%s %s,%s"):format(tostring(pt), tostring(objs.path[rel] or (rel and "out") or "-"), tostring(rp), num(px), num(py))
				end
			end
			if x.GetText then line[#line + 1] = "t[" .. tostring(x:GetText()) .. "]" end
			if x.GetVertexColor then line[#line + 1] = "v" .. table.concat({ x:GetVertexColor() }, ",") end
			if x.GetTextColor then line[#line + 1] = "c" .. table.concat({ x:GetTextColor() }, ",") end
			out[#out + 1] = table.concat(line, " ")
		end
	end
	table.sort(out)
	return table.concat(out, "\n")
end

return M
