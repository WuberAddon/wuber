# Wuber 2.8.1

**Important: after updating, close the game completely and start it again once.** Typing `/reload` is not enough this time, because the update adds new image files.

## Ride home
- **More room for the drivers' list:** The map at the top of Ride home is smaller by default, and the bar at the top of the drivers' list is now a real handle. Drag it up or click it to hide the map and give the list the full screen; drag it down or click it again to bring the map back. Wuber remembers your choice for your account (the handle does nothing during combat).
- **Slimmer search and place chips:** The "Where to?" box and the place chips underneath it are slightly less tall, while the chips stay easy to click.
- **Sort and Open now tucked away:** The Sort and Open now buttons above the drivers' list are off by default so the list keeps its usual order and shows every driver. You can turn them back on in Settings, Riding: "Sort and Open now buttons".

## BALLER MODE
- **Go big on a ride:** Press **BALLER MODE** on the pay card to add a flat **+5g** tip to your trade for that ride. Press it again before trading to undo.
- **Silver Badge and Gold Aviator Shades:** Completing a paid BALLER MODE ride awards the **Silver Badge** on your rider level medal and puts **Gold Aviator Shades** over your nameplate for the ride and 10 minutes after (hidden during combat and inside instances).
- **Driver heads-up:** Drivers see that you went BALLER (+5g) on their queue row, toast, and bell. Drivers on older versions simply see the higher trade amount.

## Memory and performance
- **New `/wuber mem` command:** Type `/wuber mem` to see how much memory Wuber is currently using.
- **Lighter repaints:** Unchanged parts of the driver window's side-pane crew chips, the Riders card and its dividers, driver cards, map pins, Home's destination chips, and the Sort and Open now bar are no longer updated again on every refresh, making busy moments with many riders or drivers smoother.
- **Lower memory churn:** Cleaned up repeated helper allocations, timers, and table growth across the map, pins, minimap button, driver mini console, and Wuber Eats offer card.
