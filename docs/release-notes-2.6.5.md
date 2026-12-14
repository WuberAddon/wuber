Paste everything below the line into CurseForge (Markdown), or use the full HTML page when updating the description.

---

2.6.5 is about finding drivers: faster and more reliably, even when chat channels fail. Riders reach drivers by hidden whispers when the channel is not there, busy drivers spend fewer messages, there are new effects for every ride, and there is a long list of fixes.

### Important
- **Exit the game completely and start it again once.** This update adds new addon files, so a `/reload` is not enough.

### New effects
Twelve moments of a ride now have their own effect:
- **A booking is taken.**
- **A driver is found.**
- **The summon opens a new portal.**
- **A portal turns on your driver's nameplate** while their Warlock casts your summon.
- **Beamed up:** a column of light comes down onto your character and lifts you away when your summon arrives. Drivers' crews see it over the rider's name too.
- **You arrive.**
- **Thanks for riding with Wuber**, with your driver's name, after a ride.
- **A fare is paid.**
- **A big tip.**
- **Five stars.**
- **Tonight's goal is reached.**
- **Milestones.**

**Gold for Founders and VIG riders:** with a Founder or VIG driver your summon turns gold, and Founder and VIG riders get gold arrival, thanks, milestone and beam-up moments of their own. **Reduce motion** shows still pictures instead, and the effects never play in combat.

### Finding drivers
- **One driver's answer fills your list:** while the window is open, Wuber asks one open driver at a time for the drivers they know, so busy drivers get fewer questions.
- **A first driver within seconds:** a rider with an empty list asks once when joining Wuber's channel, and a couple of drivers answer straight away.
- **First driver on screen sooner:** when your list is empty, the first answer is drawn at once.
- **Drivers found soon after you log in**, even when the game is slow to let Wuber into its channel.
- **Wuber Helper gives you a head start:** with no hidden channel, the drivers the Helper heard latest are asked first.
- **Lighter driver lists on busy realms:** one message carries up to twelve drivers instead of six, names are sent once, and changes travel together as short codes.
- **Room for more drivers:** drivers keep one shared network up to 64 open drivers (it was 40).
- **Busy drivers answer sooner:** answers to riders go out ahead of background messages.
- **Works beside older versions** of Wuber.

### Chat channels
- Wuber now uses your faction's own channel first. WuberNet stays as a backup while players on older versions are around.
- **Whispers carry on without the channel:** if the game will not let your character into Wuber's hidden channel, you can still find drivers and book rides.
- **It moves on by itself:** if Wuber's hidden channel stops working, drivers move to the next of their faction's channel names and riders follow them.
- **Lost channel:** if Wuber loses its hidden channel while you play, it quietly joins it again.
- **No password box:** if someone puts a password on one of Wuber's hidden channels, the box is closed and Wuber moves on.
- **Only while you use it:** you are in the hidden channel while the window is open or your shift is running, and for two minutes after. A Wuber Eats Mage who is delivering stays in it too.
- **Quieter and steadier:** only drivers announce there, and a change of price or place reaches a busy channel within seconds.
- **Your channels are left alone:** Wuber uses at most two free slots, after the game's own channels, and never leaves a channel of yours.
- **A tip when your channel slots run low:** for the fastest updates, keep 3 chat channel slots free. The free slots are shown in **Check my game**.

### Fixes: finding drivers
- A new player with no Wuber Helper and no saved drivers could see no drivers at all on most kinds of realm.
- A new rider with only one or two free chat channel slots never joined Wuber's channel.
- With nobody on your list, Wuber stopped asking the drivers it already knew about: the Helper's, your favourites and your club's.
- A rider whose saved drivers were online but not driving could miss the drivers the Wuber Helper knew about.
- With no hidden channel, your list could stay empty although drivers you had heard about were open.
- With no hidden channel and several drivers open, some of them might never appear in your list.
- The first full list could take 45 seconds to arrive after you opened Wuber.
- If General and Trade were switched off, Wuber waited a minute before joining its channel.
- The driver who had just driven you could be missing from your list for ten minutes or more.
- A driver could ignore you for ten minutes after a cancelled, declined or timed-out ride.
- A driver could ignore you for ten minutes after you booked someone else.
- One lost answer could leave you with no driver listed for several minutes.
- A driver who had closed could show as open again when messages arrived out of order.
- An old price or busy state could replace a newer one, also when a driver list arrived late.
- A driver could be missing from your list, or stay on it after leaving, when list updates arrived in the wrong order.
- A driver who stayed open could drop off some lists for a few minutes and then come back.
- A driver could vanish from your list because two other players said they had left, even right after you heard from that driver yourself.
- Honest drivers could be dropped from your list by mistake when you looked at every place.
- Made-up drivers from a few players could crowd real ones out of your list.
- A few players whispering junk could switch off Wuber's driver lists for the rest of your session.
- Riders whose driver lists had been switched off no longer got the names of other open drivers.
- A driver who had just opened could answer your question for the list with only part of it.
- One rider who had logged off could hold up a driver's answers to everyone else.
- After updating Wuber and using `/reload` instead of restarting, Wuber showed an error every second and dropped drivers.
- Names of drivers who had closed or logged off kept being passed around.
- Wuber kept sending hidden whispers to players who had logged off, using up messages that riders were waiting for.
- Busy drivers sent extra updates to riders who had asked earlier, and flight prices nobody had asked for, which slowed their answers.

### Fixes: chat channels
- When the game refused Wuber's channel, Wuber kept leaving and joining it over and over.
- Wuber said "Network offline" or "Can't reach the Wuber network" when it could still find drivers and book rides.
- When Wuber could not send messages, some screens blamed the chat channel.
- A channel message held back by the game could delay every whisper waiting behind it.
- A driver kicked from two of Wuber's channels could be stuck for half an hour instead of moving on.
- A driver muted on a Wuber channel could stay there instead of moving to a working one.
- Drivers who go online through another addon did not move on from a channel that had stopped working.
- A driver could move away from the riders when only the spare channel had failed.
- A rider kicked from a channel kept listening there instead of following their drivers to the new one.
- A rider who remembered an old or quiet channel could stay there while the drivers were somewhere else.
- After a loading screen, a broken channel was not checked again for minutes.
- During a fight, Wuber could end up in a third channel of its own.
- Entering a city after logging in elsewhere could push Trade from /2 to /3.
- Leaving a channel after a fight could take you out of one you were using again.
- A driver's price change held back on a busy channel went out minutes late.
- A driver could tell riders about a channel they had been kicked from.
- A few players could pull riders into an empty channel with fake messages.
- One player could keep every driver's announcements off a channel.
- A driver who owned another chat channel could stay inside a passworded Wuber channel.
- The password box could be closed during a fight.
- A rider who failed to join a channel could be kept out of it for ten minutes after going online as a driver.
- Mage couriers show up in buyers' lists again, also when their Wuber window is closed.

### Fixes: booking and payments
- Booking with several drivers could book a driver who had moved to another place or raised the price over your limit.
- Booking with several drivers said "nobody" when the other drivers were only busy for a moment.
- A driver who closed kept riders waiting in line for the whole evening.
- A friend's group invite counted as your driver's invite while you waited in line.
- A failed automatic invite could hide the next invite's window.
- A free coupon ride showed the full fare to the rider.
- After a driver reloaded, a raincheck could be taken twice and the rider and driver saw different fares.
- After a driver reloaded, a rider who was already invited lost the agreed fare.
- Crew windows could count the same part-payment twice.
- A late message could switch whom the rider pays back to the old cashier.
- The second of two riders arriving together got no payment reminder.
- A player who had just left your group or declined was invited again automatically when they asked.
- **Left before the summon** did not show players' full character names.
- An automatic invite passed on by a crew clicker had no **Oops, wrong invite** choice.
- A lead forwarded by your crew could queue an "already in a group" whisper.
- Shift-clicking a player on the **Clickers** tab sent an offer instead of opening the name copy box.
- Portal requests were not invited automatically when automatic replies were off.
- Public questions about weapon or spell trainers showed up as summon leads.

### Fixes: screens and speed
- On small game windows, Wuber's window, big button, driver console and alert banner took up too much of the screen and could overlap. They now size themselves to fit, unless you have chosen a size.
- **Tall** window height was refused on 720p and 800p game windows.
- Opening and closing Wuber's window did too much work at once. It is smoother now.
- Being an open driver on a busy evening took much more of your computer's time than it needed to.
- A busy driver's **Drive** tab and small driver bar redid the same work many times a second.
- Wuber's lists and the **Drive** tab did more work than needed while they sat still.
- A helper's or owed-only row said "Coupon available" when you hovered it.
- The "heard by" name could vanish from a forwarded lead, or from the row after you invited the rider.
- The **Pin a bounty** button in **More** did not line up with the buttons under it.
- Some words were wrong or inconsistent in German, French, Spanish, Russian, Korean and Chinese.

### Smaller things
- **Tonight's goal:** set a gold goal on **Earnings**, watch it on a thin bar on your Drive console, and see progress on the **Shift complete** card. It stays on your computer.
- **Ride coupons:** give any player a free summon from **Customers** or a queue row's Options menu. Coupons stay on your account for your Warlocks, and the ride is marked paid on arrival.
- **Riders waiting:** Warlocks who are online and not driving see when two or more riders wait where no driver is open, with a gold dot on the minimap button, a mark on the **Drive** tab and an occasional quiet note (switch it off in **Settings** under **Driving**).
- **Wishes for full crews:** a quiet note with **Open my shift** when two or more riders pin a wish for the same place.
- **Customers and Blocked:** block or unblock from a customer's record, see who is blocked, and search the **Blocked** list by name, newest first.
- **Payment-ready sound** when a customer's gold is ready to accept on the big button.
- **`/wuber improve`:** copy chat lines Wuber was unsure about, with player names removed, if you want to share examples. `/wuber improve clear` empties the list. Wuber sends nothing.
- **`/wuber netreport`:** a counts-only report of how Wuber's messages went this session, with no player names, for you to copy. Wuber sends it nowhere.
- **Tall window:** choose **Normal** or **Tall** under **Settings** > **Window** so lists show more rows.
- Wuber now remembers each character's side and realm type in its saved settings, ready for the Wuber Helper to fill them in for you.
