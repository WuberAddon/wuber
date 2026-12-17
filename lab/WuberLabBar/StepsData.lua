-- 2.7.4 test build: the channel fix and the "unknown is not zero" riders. About 10 minutes; the Channels check button does the reading.
WuberLabBarSteps = {
	name = "STEPS-2.7.4",
	wuber = "2.7.4",
	rows = {
		{ k = "t", t = "About 10 minutes. A = your driver, in Thunder Bluff. B = your second window as the rider. The Channels check button on the Lab bar only reads the channels and shows the answer in a small box." },
		{ k = "h", t = "A: channels at login" },
		{ k = "s", n = 1, t = "Log A in, in Thunder Bluff, and wait one minute. Click Channels check. Are General, Trade and Services still /1 to /3, with Wuber's channel after them?" },
		{ k = "s", n = 2, t = "Click More, then Reload. Wait one minute, open Ride, then click Channels check. Does it name WuberRideH or WuberLiftH and say Wuber is not on WuberNet?" },
		{ k = "h", t = "Needs your second window as the rider" },
		{ k = "s", n = 3, t = "Log B in next to A. A opens as a driver with room in the group. On B open Ride. Is A listed under \"Open now\" with no \"Group full\"?" },
		{ k = "h", t = "A: a left channel" },
		{ k = "s", n = 4, t = "Leave Trade yourself (chat channel list, or type /leave Trade). Click More, then Reload, wait 75 seconds, click Channels check. Is Wuber's own channel joined?" },
		{ k = "h", t = "The Lab's own guards" },
		{ k = "s", n = 5, t = "Click Network test, then press any channel button in it. Does chat say channel tests are off and name /lab chantests on?" },
		{ k = "s", n = 6, t = "Type /lab chantests off to be sure. With B in your group and targeted, click More, then Send matrix. Does chat show no Say, Yell or Emote line from you?" },
		{ k = "t", t = "Then say \"done\". Anything wrong: click Huh on the Lab bar and say which step." },
	},
}
