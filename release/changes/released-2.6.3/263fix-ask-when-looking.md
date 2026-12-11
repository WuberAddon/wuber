For: riders

Opening Wuber now asks every driver you know straight away, so the ones driving show up within the minute.
Restart: no

# Claims verified against code:
# - Opening Wuber runs an opening whisper round of up to 40 known drivers (`NETK.OPEN_MAX = 40`, `Wuber/Net/Discovery.lua:46`, `tickWhisper` `Wuber/Net/Discovery.lua:985-989`), one per second (`NETK.ROUND_STEP = 1`, `Wuber/Net/Discovery.lua:43`), so drivers online show up within ~40 seconds.
# - While the window is closed without an active watch, non-favourite drivers are asked every 600 s (`NETK.CLOSED_OTHERS = 600`, `Wuber/Net/Discovery.lua:48`, `qGap` `Wuber/Net/Discovery.lua:540-543`), while favourites and watched places stay at 300 s (`W.AnyWatch` `Wuber/Net/Favourites.lua:308`).
# - Founders are asked like any other driver in closed and ordinary rounds (`Wuber/Net/Discovery.lua:584,598`).
