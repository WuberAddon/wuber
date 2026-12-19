2.8.2 makes **Wuber Eats** work for everyone in Simple mode, lets **BALLER MODE** shades last 3 days for all to see, and gives drivers new choices: alerts in battlegrounds, guild rides on the house, who gets two whispers, and "Oops, false lead". No new addon files: a `/reload` after updating is enough.

### Wuber Eats
- **Works in Simple mode:** The Wuber Eats card was missing from Ride home in Simple mode, the mode everyone starts in. Clicking the Wuber Eats mark by the minimap, or a food or water card, now opens Ride home on the page with the order card, and an order arriving for a Mage (or a Mage's accept) brings that page up. The card also appears as soon as the first Mage is heard, without waiting for the page to be redrawn.
- **Away Mages are paused:** A Mage the game marks Away is not offered to buyers, and an order that reaches them is answered busy at once. A Mage who lets 2 orders in a row run out has Delivering switched off, with a line saying so.
- **Mage logged out mid-order:** The buyer is told within about a minute and can order from another Mage, instead of waiting 30 minutes.
- **No Conjure spell yet:** A Mage with no Conjure Water or Conjure Food spell (and nothing conjured) sees Start delivering turned off, with the reason, and the Delivering pill on the Mage console looks off too.
- The first-session tips and the "Have a Warlock friend?" card wait while an Eats offer or order is live.

### BALLER MODE
- **Shades last 3 days:** The Gold Aviator Shades now last 3 days of real time after a paid BALLER MODE ride (was 10 minutes), for every character on your account, through `/reload` and logging out. A new BALLER ride starts the 3 days again.
- **Everyone sees them:** Every Wuber player near you sees your shades, not only your driver, and players who come by later see them too. Your own shades now show over your own head.
- **One neat stack:** The shades, crowns, badges and Pioneer emblems over a head share one stack, so none covers or pushes off another.
- **Time left:** Hover the Silver Badge on your Trips card to see how long your shades still last.
- **Two new settings under Riding:** "Show my BALLER shades" and "Show shades on other players". The shades stay hidden in combat and inside instances.
- **Tip in a second trade:** The +5g tip can now come in a second trade with your driver or their crew within 3 minutes of paying the fare, even after you close the ride screen, and counts just as if it had been paid with the fare. A `/reload` inside those 3 minutes no longer loses it.

### Driving
- **Alerts in battlegrounds:** New setting in Settings, Driving (off by default). With it on, inside a battleground you hear and see possible buyers, favourite drivers online, watched places and the riders-waiting note as in the open world. Pop-ups still wait until the fight ends, arenas, dungeons and raids stay quiet, and Wuber never invites or whispers anyone for you inside any instance.
- **Guild rides on the house:** New driver setting in Settings, Driving (off by default). Riders from your own guild then see "On the house (guild)" instead of a price and have nothing to pay; they can still tip with BALLER MODE. Your queue says "Guildie: on the house" and your earnings log keeps the ride at 0g. Everyone else pays your normal price. A guildie whose gift arrives after they opened a trade still has time to tip before the ride ends.
- **Choose who gets two whispers:** New driver settings "Whisper to riders already in a group" and "Whisper about paying by mail" (Settings, Driving, Advanced), each Everyone (the default), Wuber users only, or Nobody. Only the whisper changes: the rider stays on your list and what they owe stays the same. Also as `/wuber drive busywhisper` and `/wuber drive mailwhisper` with everyone, wuber or nobody.
- **"Oops, false lead":** A lead heard in chat that turns out to be no ride request can be dismissed from its row menu. The same words from that player are not listed as a lead again until you reload; nobody is whispered and it never counts as a wrong invite. Portal sellers' "pay what you feel" and "also carry" adverts are no longer listed as leads at all. Long lines in a row menu now wrap instead of being cut short.
- **Water and food asks:** Portal requests that also ask for a Mage's water or food are spotted more often ("bread", misspelt and joined words such as "watter" or "magewater"). A request that only mentions water breathing, water walking or similar is now a plain portal request. A buyer who asks "do you also carry water?" is listed as a lead again.
- **Crew list on time:** The driver window's crew list shows a crew member who has gone quiet, and new Soul Shard counts, within a second or two instead of up to 30 seconds later.

### Wuber Helper
- **Works before you pick a realm type:** The Helper's driver list is used again when the game names no realm and you have not picked a realm type in Settings: the list for your character's side is used.
- **Clear amber hint:** When the Helper is running but its list is for another realm type or side, the signal bars turn amber and their tip says which list it has and what to do, instead of saying the Helper is not installed. Picking a realm type in Settings loads the list at once.

### Azeroth Wrapped
- A month in which you only drove now shows the month, your driving slide and the summary, without rider slides that did not apply.
- The Trips page no longer re-reads months of earnings on every refresh, so it no longer stutters for drivers with a long history.
- A tip on a guild ride now shows in the month's gold.

### Languages and screens
- German and other longer languages no longer cut off or overlap text on the driver screens, the crew setup, the booking dial and the bird's-eye view.
- The Drive tab's welcome for characters who are not Warlocks keeps the Wuber logo at full size; in German and French the "Set up driving" button no longer sits over the "What you need" card, and in German the "Just help a friend's summons" link is no longer cut short. The Russian lines there are shorter so the page fits.
- In German, the "Auto-block summon scroll abusers" switch sits under its name so the name is never cut, and the shard warning slider shows its whole value.
- Translation fixes in Chinese (Simplified) and Brazilian Portuguese.

### Smaller fixes and speed
- A portal request with a dash between two places ("OG-UC") is read as "from one to the other", so a request that names more than one place is no longer invited automatically.
- **Lighter refreshes:** The driver window and its side pane, Customers, the Demand card, map pins, driver cards and Ride home skip updates that would change nothing, so busy screens do less work.
- Removing a summoner from the crew list updates every screen that shows it, and a Warlock without Ritual of Summoning shows as a helper in their own crew list, as the rest of the crew sees them.
- Blocked-list dates keep their date and newest-first order; rainchecks a rider used still count toward the day's three; old mail debts no longer match later mail; with "Whisper about paying by mail" on Wuber users only, riders who booked through Wuber get that whisper.
- Riders no longer see a stale ride step a moment after their state went back; a shift's Fair split is logged once even after a `/reload`.
- `/wuber drive ad <channels>` (and `ad none`) only sets the advert channels and no longer puts an advert in the chat box.
- The alert character gets the button's action once it is set; an automatic line held back by the per-rider limit is no longer sent late.
- Ride totals saved before 2.6.0 keep their longest streak; hidden names for streaming no longer replace a name twice; flight paths are recorded on non-English clients when the other faction has a place with the same name.
- The BALLER shades no longer check every nameplate while nobody is in BALLER MODE, and a list of drivers kept while driving no longer grows over a long session.
