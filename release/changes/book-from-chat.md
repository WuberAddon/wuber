For: riders
Changelog: [Wuber] driver adverts in chat end with a clickable [Book] link that opens that driver's page in Wuber.
# Wuber/Net/Outreach.lua:bookChatFilter appends |Haddon:wuber:book:<key>|h[Book]|h only for confirmed open drivers in W.drivers on CHAT_MSG_CHANNEL, CHAT_MSG_SAY and CHAT_MSG_YELL; onBookLinkClick opens W.UI.Show("confirm", key) out of combat and refuses with a toast in combat.
Player text: **Book from chat**: `[Wuber]` adverts from open drivers in chat now end with a clickable `[Book]` link that opens that driver's page in Wuber. Players without Wuber see the chat line unchanged.
# Wuber/Net/Outreach.lua:bookChatFilter modifies only the local chat display via ChatFrame_AddMessageEventFilter; Wuber/Net/Outreach.lua:onBookLinkClick opens confirm via W.UI.Show("confirm", key).
Restart: no
