For: riders
Changelog: The tooltip of "Show sellers heard in chat" (and the matching lines in the player guide and the privacy page) no longer says nothing about those sellers is saved. It now says nothing about them is sent, and that on this PC Wuber only remembers who you already thanked.
# Wuber/UI/Settings/Rows.lua:1665 (heardSellers tooltip)
# Wuber/Net/Heard.lua (W.db.sellersThanked is the one thing kept)
Player text: The "Show sellers heard in chat" tooltip now tells the truth: nothing about those sellers is sent, and Wuber only remembers on this PC who you already thanked.
Restart: no
