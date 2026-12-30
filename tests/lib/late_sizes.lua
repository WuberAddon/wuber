-- tests/lib/late_sizes.lua: OnSizeChanged as the game tells it. The fake game runs it inside SetWidth and SetHeight, and never for a frame that is sized by
-- its anchors. The game works the sizes out later, and then tells every shown frame whose size is another one, those that hang on two anchors
-- too. So a layout whose own result changes its size again is caught by a "busy" flag here, and goes round and round there.
--   local Late = dofile(T.dir .. "/lib/late_sizes.lua")(H)
--   Late.tell(client[, most]) -> how often a frame was told a size it had not been told, until none is left or `most` (400) is reached
--   Late.advance(w, client, seconds[, most]) -> the most of those in one frame, and all of them (0.05 s a frame)
return function(H)
	local Late = {}
	local told = setmetatable({}, { __mode = "k" })
	function Late.tell(client, most)
		most = most or 400
		local n, any = 0, true
		while any and n < most do
			any = false
			for i = 1, #client.frames do
				local f = client.frames[i]
				local fn = H.state[f] and H.state[f].scripts and f:GetScript("OnSizeChanged")
				if fn and H.visible(f) then
					local w, h = f:GetWidth(), f:GetHeight()
					local was = told[f]
					if not was or math.abs(was[1] - w) > 0.001 or math.abs(was[2] - h) > 0.001 then
						told[f] = { w, h }
						any, n = true, n + 1
						H.runScript(f, "OnSizeChanged", w, h)
						if n >= most then break end
					end
				end
			end
		end
		return n
	end
	function Late.advance(w, client, seconds, most)
		local worst, all = 0, 0
		for _ = 1, math.floor(seconds / 0.05 + 0.5) do
			w:advance(0.05)
			local n = Late.tell(client, most)
			worst, all = math.max(worst, n), all + n
		end
		return worst, all
	end
	return Late
end
