For: everyone
Changelog: Two new switches in Settings, Sound: Zensunim ping (the sound for a new chat request, on by default) and Play Wuber sounds on the Master channel (hear Wuber with the game's Sound Effects off).
Player text: Two new switches in Settings, Sound: Zensunim ping (the sound for a new chat request, on by default) and Play Wuber sounds on the Master channel (hear Wuber with the game's Sound Effects off).
Restart: no
# Proof: Wuber/UI/Settings/Panel.lua:386-399 (soundMaster and leadSound toggleRow switches on Sound page), Wuber/UI/Settings/Panel.lua:638 (UI.UpdateSettings refresh list); Wuber/Core/Base.lua:388-389 (soundMaster=false, leadSound=true defaults); Wuber/Core/Runtime.lua:385-393 (W.Sound Master channel)
