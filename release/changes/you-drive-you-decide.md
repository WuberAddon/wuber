For: drivers
Changelog: New: You Drive, You Decide. The first time a character turns driving on, a small window asks a few questions, one at a time, each a real moment from driving: whisper back to people asking in Trade chat, also answer Mage portal requests, invite riders who whisper you, what to do with a rider who leaves without paying, and where to put your driver window. Each answer is a setting, marked in Settings, Driving, where "Run the setup again" asks them again. Drivers from before this update see it once too, with their own choices marked. Nothing is sent while it is open. The driver window has a drag grip: drag it anywhere and it stays there.
# Wuber/UI/Driver/Decide.lua (new: D.SetupDue, D.ShowSetup; once per character, W.Char().youDecide; the pages and their settings)
# Wuber/UI/Driver/State.lua D.SetOnline (the first Open shows the setup; driving starts when it ends), D.AdvertTarget (no advert with that click)
# Wuber/UI/Driver/Decide.lua hold/atLogin (a driver already open is paused while it shows: nothing is sent)
# Wuber/UI/Settings/Rows.lua Mod.youDecideRow (Run the setup again at the top of Driving), Mod.markYouDecide (the mark on the five rows)
# Wuber/Theme/Forms.lua Row:SetMark (a short gold line over a row's bold name)
# Wuber/UI/Driver/Mini.lua (the grip and the first-time "Drag to move"), Wuber/Drive/Button.lua B.StartDrag/B.StopDrag (the place is saved)
# Defaults unchanged: Wuber/Drive/Core.lua DR.OPT_DEFAULTS (autoReply, answerPortals, autoInvite, autoBlock, tellBlocked all on)
# tests/youdecide/you_decide_test.lua
Player text: New to driving? You Drive, You Decide asks a few quick questions, one at a time, about what Wuber does for you: whispers, portal requests, invites and riders who leave without paying. Already driving? You see it once too, with your own choices marked. Every answer is a setting you can change any time in Settings, Driving. Your driver window now has a grip: drag it wherever you like.
Restart: yes (a new file: restart the game once after updating)
