-- realwords(T, fn): runs fn with the shipped fonts' real widths (the layout check's own model), so that words wrap in the fake game
-- where they wrap in the real one. Everything is put back whatever happens.
return function(T, fn)
	local H = T.H
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local was = H.textMetrics
	H.textMetrics = TL
	local went, err = pcall(fn)
	H.textMetrics = was
	if not went then error(err, 0) end
end
