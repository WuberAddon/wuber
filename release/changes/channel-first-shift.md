For: everyone
Changelog: Drivers who open Wuber before going online get onto the hidden channel without a long wait, riders who open it right after logging in find their drivers sooner, and one player sending messages over and over can no longer keep drivers' listings off it.
# Wuber/Net/ChannelSlots.lua (the rider's failed-join wait holds no open driver; one failed join told twice within 5 s counts once; a rider's failed join inside the loading-screen quiet is looked at again when it ends), Wuber/Net/ChannelScale.lua (the rate counts only D, X and our own echo, 2 a minute per sender; a first D is never held); tests/net/slots_sweep_265_test.lua
Player text: Drivers reach the hidden channel sooner after going online, and no single player can crowd their listings off it.
Restart: no
