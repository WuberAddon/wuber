For: everyone
Changelog: Inside a battleground or an arena, Wuber no longer sets off "Interface action failed because of an AddOn" and "the game blocked one of Wuber's actions" when its window redraws (for example as the battleground's raid group forms). The game restricts addons for the whole match, out of combat too, and a hover helper for cut-off words called a restricted function there. The tooltip of "Alerts in battlegrounds" now says plainly what can reach you in a battleground: Trade chat is not there and the game keeps most chat from addons while a match runs, so possible buyers and riders' requests usually reach you only after you leave.
# Wuber/Core/Runtime.lua (W.Restricted: C_RestrictedActions.IsAddOnRestrictionActive, Combat/Encounter/ChallengeMode/PvPMatch/Map)
# Wuber/Theme/Forms.lua (wholeOwner: no SetPropagateMouseClicks where SetMouseClickEnabled exists or W.Restricted)
# Wuber/UI/Settings/Rows.lua (key capture: no SetPropagateKeyboardInput under W.Restricted; bgAlerts tooltip words)
# Wuber/Locales/*.lua (the new tooltip key, translated in place of the old one)
# tests/harness.lua (C_RestrictedActions, Enum.AddOnRestrictionType; restricted frame methods refused in a battleground or arena)
# tests/quiet/bg_blocked_test.lua
Player text: No more "Interface action failed" from Wuber inside battlegrounds, and the "Alerts in battlegrounds" tooltip now says what can and can't reach you there.
Restart: no
