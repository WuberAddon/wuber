-- For pictures only (tests/v3_shell/pictures.py): the drawing lists of the gallery with the masks of each texture. The fake game
-- takes a mask and forgets it, so the gallery draws every round corner square. Every Lua the gallery starts loads this file
-- first (LUA_INIT). To be dropped when tests/gallery/scene.lua writes the masks itself.
local load = loadfile
local held = setmetatable({}, { __mode = "k" })
function loadfile(path, ...)
	local fn, err = load(path, ...)
	if not fn or type(path) ~= "string" or not path:find("tests/gallery/scene.lua", 1, true) then return fn, err end
	return function(H, E)
		local class = H.classes.Texture
		local add, remove = class.AddMaskTexture, class.RemoveMaskTexture
		function class.AddMaskTexture(t, m)
			add(t, m)
			held[t] = held[t] or {}
			held[t][m] = true
		end
		function class.RemoveMaskTexture(t, m)
			remove(t, m)
			if held[t] then held[t][m] = nil end
		end
		local Scene = fn(H, E)
		local take = Scene.take
		function Scene.take(c)
			local scene = take(c)
			for obj, item in pairs(scene and scene.of or {}) do
				for m in pairs(held[obj] or {}) do
					local r, path = H.rect(m), H.state[m].texture
					if r and path then
						item.masks = item.masks or {}
						item.masks[#item.masks + 1] = { path = tostring(path), box = { r.l, r.b, r.l + r.w, r.b + r.h } }
					end
				end
			end
			return scene
		end
		return Scene
	end
end
