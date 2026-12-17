For: drivers and riders
Changelog: The "Next stop" card now moves clear of the driver's big round button and its console wherever they were dragged, as the boat and zeppelin card already did. An offer card shown while a Wuber message is still on screen is drawn above that message, so its x and buttons can be clicked.
# Wuber/UI/Bird.lua (placeTop: the dock card's dockOffset placement, shared by the Next stop card; liftOverToasts in Place, placeTop and each card's once-a-second check)
# Wuber/UI/Toasts.lua (UI.ToastFrames: the toasts on screen)
# tests/ui/cards_clear_test.lua
Player text: The "Next stop" card no longer covers your big Wuber button when you dragged the button to the top of the screen. A flight, boat or "Next stop" card that pops up while a Wuber message is still showing can now be closed straight away.
Restart: no
