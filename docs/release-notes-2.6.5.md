Paste everything below the line into CurseForge (Markdown), or use the full HTML page when updating the description.


Before release, remove any line below whose change did not land:

<!-- if merged: #821, drop this line otherwise: Finding drivers: **A better cold start:** with no hidden channel and an empty -->
<!-- if merged: #825, drop this line otherwise: Finding drivers: **First driver on screen sooner:** when your list is empty,  -->
<!-- if merged: #821, drop this line otherwise: Finding drivers: **Longer lists with fewer messages:** more drivers in differ -->
<!-- if merged: #822, drop this line otherwise: Chat channels: **It moves on by itself:** if Wuber's hidden channel stops w -->
<!-- if merged: #822, drop this line otherwise: Chat channels: **No password box:** if someone puts a password on one of Wu -->
<!-- if merged: channel power PR (claude/265-channel-power), drop this line otherwise: Chat channels: **Only while you use it:** you are in the hidden channel whi -->
<!-- if merged: channel power PR (claude/265-channel-power), drop this line otherwise: Chat channels: **Quieter and steadier:** only drivers announce there, rider -->
<!-- if merged: channel power PR (claude/265-channel-power), drop this line otherwise: Chat channels: **Your channels are left alone:** Wuber only uses free chann -->
<!-- if merged: #821, drop this line otherwise: Fixes: A driver could ignore you for ten minutes after a cancelled, -->
<!-- if merged: #821, drop this line otherwise: Fixes: A driver could ignore you for ten minutes after you booked s -->
<!-- if merged: #821, drop this line otherwise: Fixes: One lost answer could leave you with no driver listed for se -->
<!-- if merged: #821, drop this line otherwise: Fixes: A channel message held back by the game could delay every wh -->

---

2.6.5 is about finding drivers: faster and more reliably, even when chat channels fail. Riders reach drivers by hidden whispers when the channel is not there, busy drivers spend fewer messages, and there is a long list of fixes.

### Important
- **Exit the game completely and start it again once.** This update adds new addon files, so a `/reload` is not enough.

### Finding drivers
- **One driver's answer fills your list:** while the window is open, Wuber asks one open driver at a time for the drivers they know, so busy drivers get fewer questions.
- **Drivers found soon after you log in:** even when the game is slow to let Wuber into its channel.
- **Wuber Helper gives you a head start:** with no hidden channel, the drivers the Helper heard latest are asked first.
- **A better cold start:** with no hidden channel and an empty list, Wuber asks further down its starter list, and new players no longer all ask the same few drivers first.
- **First driver on screen sooner:** when your list is empty, the first answer is drawn at once.
- **Lighter driver lists on busy realms:** one message carries up to twelve drivers instead of six, names are sent once, and changes travel together as short codes.
- **Longer lists with fewer messages:** more drivers in different places fit into one message.
- **Room for more drivers:** drivers keep one shared network up to 64 open drivers (it was 40).
- **Busy drivers answer sooner:** answers to riders go out ahead of background messages.
- **Works beside older versions** of Wuber.

### Chat channels
- **Whispers carry on without the channel:** if the game will not let your character into Wuber's hidden channel, you can still find drivers and book rides. Wuber tries the channel again quietly later.
- **Lost channel:** if Wuber loses its hidden channel while you play, it quietly joins it again.
- **It moves on by itself:** if Wuber's hidden channel stops working for you, Wuber switches to another of its own channel names, and every half hour or so looks whether an earlier one works again.
- **No password box:** if someone puts a password on one of Wuber's hidden channels, the game's password box is closed and Wuber moves to another one.
- **Only while you use it:** you are in the hidden channel while the window is open or your shift is running, and for two minutes after.
- **Quieter and steadier:** only drivers announce there, riders follow the channel their drivers use, and a lost "closed" message is sent once more.
- **Your channels are left alone:** Wuber only uses free channel slots and never leaves a channel of yours.
- **A tip when your channel slots run low:** a one-time note when fewer than three are free, and the free slots are shown in **Check my game**.

### Fixes
- With no hidden channel, your list could stay empty although drivers you had heard about were open.
- The driver who had just driven you could be missing from your list for ten minutes or more.
- With no hidden channel and several drivers open, some of them might never appear in your list.
- A driver could ignore you for ten minutes after a cancelled, declined or timed-out ride.
- A driver could ignore you for ten minutes after you booked someone else.
- One lost answer could leave you with no driver listed for several minutes.
- A driver who had closed could show as open again when messages arrived out of order.
- An old price or busy state could replace a newer one.
- A driver could be missing from your list, or stay on it after leaving, when list updates arrived in the wrong order.
- A driver who stayed open could drop off some lists for a few minutes and then come back.
- Honest drivers could be dropped from your list by mistake when you looked at every place.
- Names of drivers who had closed or logged off kept being passed around.
- Wuber kept sending hidden whispers to players who had logged off, using up messages that riders were waiting for.
- Busy drivers sent extra updates to riders who had asked earlier, and flight prices nobody had asked for, which slowed their answers.
- A channel message held back by the game could delay every whisper waiting behind it.
- Wuber said "Network offline" or "Can't reach the Wuber network" when it could still find drivers and book rides.
- On small game windows, Wuber's window, big button, driver console and alert banner took up too much of the screen and could overlap. They now size themselves to fit, unless you have chosen a size.
- A busy driver's **Drive** tab and small driver bar took more of your computer's time than they needed to.
- A player who had just left your group or declined before their summon was invited again automatically when they asked. They now wait for you to invite them.
- **Left before the summon** did not show players' full character names.
- An automatic invite passed on by a crew clicker had no **Oops, wrong invite** choice.
- A lead forwarded by your crew could queue an "already in a group" whisper.
- A clicker's "heard by" name could vanish from a forwarded lead on some row widths.
- The "heard by" name was lost from the row after you invited the rider.
- Shift-clicking a player on the **Clickers** tab sent an offer instead of opening the name copy box.
- Portal requests were not invited automatically when automatic replies were off.
- Public questions about weapon or spell trainers showed up as summon leads.
- The **Pin a bounty** button in **More** did not line up with the buttons under it.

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
