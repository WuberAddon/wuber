For: riders
Changelog: The flight, boat and zeppelin offer card no longer has a "Don't show again" link. It sat right on the notification, so one press switched off every flight, boat and zeppelin offer for good. The x now closes just that one card, and its tooltip says where to switch the offers off: Settings, Riding, "Flight offers". The card is also cleaner, with only the Book button and the x, and the big round Wuber button can no longer lie over any part of it, wherever you have dragged that button.
Player text: The flight, boat and zeppelin offer no longer has a "Don't show again" link, so one stray click cannot switch the offers off for good. The x closes just that card; if you do want the offers gone, switch them off in Settings, Riding. If you have already switched them off, they stay off. The offer also keeps clear of the big round Wuber button now: it moves out from under it, wherever you have dragged the button.
# Verified: Wuber/UI/Bird.lua (buildCard has the Book pill and the x only; Mod.Layout; Mod.Place and placeDock keep clear of WuberDriveButton and WuberDriveMini; the once-a-second watch moves the card again)
# Verified: Wuber/Locales/*.lua ("Closes this card. You can turn these off in Settings, Riding." in all nine languages; the link's words are gone)
# tests/ui/offer_card_test.lua
Restart: no
