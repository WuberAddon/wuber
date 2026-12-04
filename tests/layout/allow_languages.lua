-- Allowed layout problems of the languages pass of the layout check (tools/layout-check.lua --locales, a full run's "languages" pass,
-- --languages-only). Merged into tests/layout/allow.lua; locale = the client language the entry is for. Only INTENDED overlaps go here
-- (reason = ...). The known problems (real, not fixed yet) are on the text fit gate's known list, tests/locale/fit_known.lua: keyed by
-- language, shot and the label's source line, and a listed line that passes fails the run, so that list only shrinks. The entries the
-- first sweep of the language simulation wrote here (4 Dec 2026) moved there, measured with the languages pass's margin.
return {
}
