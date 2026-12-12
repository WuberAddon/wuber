For: drivers
Changelog: The Blocked list now has a search field to filter by player name and lists the newest blocked players first.
Player text: **Blocked list:** search blocked players by name and see the most recently blocked players at the top of the list.
# Proof: DR.BlockedList(filter) filters by player name and sorts newest block date first with undated entries last in alphabetical order (Wuber/Drive/Ready.lua:139-174); D.screens.blocked adds the Search by name field, Nobody by that name empty filter text, 100-row cap notice, and Scroll for N more cue matching the Customers list (Wuber/UI/Driver/Messages.lua:648-803).
Restart: no
