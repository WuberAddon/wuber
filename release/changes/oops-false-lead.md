Version: 2.8.2
For: Drivers
Changelog: A ride request heard in chat that turns out to be no request (a seller's advert, say) can now be dismissed from its row menu with "Oops, false lead". The lead goes, and the same words from that player are not listed as a lead again until you reload; anything else they say is still heard as usual. Nobody is whispered, nobody is held back and it never counts as a wrong invite. Portal sellers' "pay what you feel" and "also carry" adverts are no longer listed as leads at all. A long line in a driver's row menu now wraps onto as many lines as it needs instead of being cut short.
# Wuber/UI/Driver/Sheets.lua:587 (the "Oops, false lead" row and its second line), Wuber/UI/Driver/Sheets.lua:679 (offered on a lead only, never with the wrong-invite Oops)
# Wuber/Drive/Careful.lua:443 DR.CanFalseLead (a lead heard with words, never invited), Wuber/Drive/Careful.lua:449 DR.MarkFalseLead, :462 (the lead is taken off the list)
# Wuber/Drive/Careful.lua:407 (kept for the session only, never in saved data), Wuber/Drive/Careful.lua:417 DR.FalseLead (the same player and the same words only)
# Wuber/Drive/Queue.lua:734 (public chat), Wuber/Drive/Leads.lua:300 (lines a crew window passes on): the marked words are no lead again
# No whisper, no hold, no wrong-invite record: Wuber/Drive/Careful.lua:449-465 calls none of them; tests/bugsnext/false_lead_1131_test.lua proves each
# Wuber/Drive/Careful.lua:30-31 (the seller phrases), tests/bugsnext/false_lead_1131_test.lua (the advert is no lead; real requests still are)
# Wuber/UI/Driver/Sheets.lua s.layout (a wrapped second line takes the lines its words need, the row grows and the rows under it move down)
Player text: Got a lead that is no ride request? "Oops, false lead" in its row menu dismisses it and keeps the same words from that player off your list until you reload.
Restart: no
