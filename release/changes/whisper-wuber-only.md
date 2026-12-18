For: Drivers
Version: 2.8.2
Changelog: Two new driver settings choose who gets two of Wuber's whispers: "Whisper to riders already in a group" (the whisper that asks a rider to leave their group and whisper you again) and "Whisper about paying by mail" (the whisper that tells a rider who left owing that they can still pay by mail). Each can be Everyone (the default, as before), Wuber users only (riders Wuber knows run Wuber) or Nobody. Only the whisper changes: the rider stays on your list, what they owe, the mail list and the block stay as they were. Find them in Settings > Driving (Advanced), or type /wuber drive busywhisper or /wuber drive mailwhisper with everyone, wuber or nobody. In German, the "Auto-block summon scroll abusers" switch now sits under its name so the long name is never cut, and the shard warning slider shows its whole value.
# Wuber/Drive/Chat.lua:566 (DR.WhisperChoice), :573 (DR.WhisperAllowed), :584 (busyAllowed: the Wuber users only answer kept per ride), :635 (DR.Pending, kind "busy")
# Wuber/Drive/Mail.lua:316 (DR.MailOwed: only the "mailpay" whisper is held back)
# Wuber/Drive/Book.lua:894 (DR.HasWuber: who counts as a Wuber user)
# Wuber/Drive/Core.lua:102 (busyWhisper, mailWhisper defaults "all"), :155 (DR.CleanOpt)
# Wuber/Drive/Queue.lua:375 (RIDE_KEYS: busyWuber, busyWuberAt cleared with each ride)
# Wuber/Drive/Commands.lua:126 (help line), :420-421 (/wuber drive busywhisper, mailwhisper)
# Wuber/UI/Settings/Rows.lua:1423 (the two rows, buildDriving), :1951 (WHISPER_KEYS, sync8), :221 (a switch under a name with a word too wide), :845 (slider value width)
# tests/drive/whisper_wuber_only_test.lua
Player text: New driver settings: choose who gets the "already in a group" whisper and the "you can still pay by mail" whisper: everyone, Wuber users only, or nobody.
Restart: no
