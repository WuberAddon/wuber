For: everyone
Changelog: On Christmas Eve and Christmas Day, everyone with Wuber wears a Santa hat.
# Wuber/Core/Base.lua: W.XMAS_HAT_TEX, W.DEFAULTS.xmasHat = true, W.InitDB sanitise, W.IsXmasDay (C_DateAndTime.GetCurrentCalendarTime -> GetServerTime + date -> local date fallback, 24 & 25 Dec every year), W.XmasLab, W.SetXmasLab, W.XmasHatOn
# Wuber/FX/Nameplates.lua: XM pool & self-hat (Wuber/Media/fx/xmas_hat.tga), suppresses crowns/VIG/badges/Pioneer/GLOW UP when W.XmasHatOn(), keeps BALLER shades and stacks hat +24px above shades
# Wuber/FX/Emblem.lua: E.Kind and selfKind suppress Pioneer floating emblem when W.XmasHatOn()
# Wuber/UI/Settings/Rows.lua (buildOverHead, KEYWORDS) and Wuber/UI/Settings/Panel.lua (TOGGLE_KEYS): "Christmas hat" toggle (on by default)
# Wuber/UI/Commands.lua: /wuber lab xmas [on|off|toggle]
# Wuber/Locales/*.lua: hand-written translations for "Christmas hat" row in all 9 locales above the "No longer in the code" marker
# tests/fx/xmas_hat_test.lua
Player text: On Christmas Eve and Christmas Day, everyone with Wuber wears a Santa hat.
Restart: yes
Version: 2.9.0
