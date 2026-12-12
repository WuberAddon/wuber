For: drivers
Changelog: Public-chat leads forwarded by your crew never queue the "already in a group" whisper; a clicker's "heard by" name stays visible on forwarded leads across row widths instead of dropping for a bare quote; that "heard by" name also stays on the row after you invite them through payment; Shift-clicking a player on the Clickers tab opens the name copy box instead of sending an offer; portal requests can still be invited automatically when automatic replies are off; and public questions about weapon or spell trainers no longer appear as summon leads.
Player text: **Six driver fixes:** public-chat leads from your crew no longer queue the "already in a group" whisper; a clicker's "heard by" name stays visible on forwarded leads instead of dropping for a bare quote; that "heard by" name stays on the row after you invite them through payment; Shift-clicking a player on the Clickers tab opens the name copy box instead of sending an offer; portal requests can still be invited automatically when automatic replies are off; and chat questions about trainers are no longer read as summon leads.
# Wuber/Drive/Chat.lua:546-555 (DR.BusyTells), Wuber/Drive/Queue.lua:339,694,1580-1625
# Wuber/UI/Driver/Rows.lua:997-1023,1105-1155 (leadForms, D.PaintRow, paintHeard)
# Wuber/UI/Clickers.lua:121-166,281-295,473-478,508-514 (shiftCopy, wireShiftRow, onAdd, onOffer)
# Wuber/Drive/LineTest.lua:89 (DR.WouldDo portal check without autoReply gate)
# Wuber/Drive/Places.lua:417-435,690-720,735-755,795-855 (markFromAt, isTrainingAsk, trainsPortal, mineKw)
Restart: no
