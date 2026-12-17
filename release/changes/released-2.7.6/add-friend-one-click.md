For: drivers
Changelog: When somebody joins your group along with a waiting rider, their row ("came with ...?") now has an Add rider button. One click puts them in your queue. The same choice in Options now says Add rider instead of Invite.
# Wuber/UI/Driver/Rows.lua (D.CanAddRider, D.AddRider, the pill: D.RowAction "invite", as the menu's first choice)
# Wuber/UI/Driver/Sheets.lua (the first choice's words for a friend who is in the group)
# Wuber/Drive/Queue.lua DR.Request (in the group already: ready to summon, the crew hears ADD; no invite, no whisper)
# tests/addrider/add_rider_test.lua
Player text: A rider brought a friend? Click Add rider on the friend's row and they are in your queue.
Restart: no
