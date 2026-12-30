# Third-party material and licences

Wuber is under the GNU General Public License, version 3 only (see `LICENSE`). This file lists everything that is not Wuber's own code and the licence it keeps. Checked when the licence changed from MIT to GPL-3.0-only.

| Item | Where | Licence | Shipped in the release zip | Fine inside GPL-3.0? |
|---|---|---|---|---|
| Inter (Regular, Medium, Bold), The Inter Project Authors | `Wuber/Media/fonts/` with `OFL.txt` | SIL Open Font License 1.1 | yes | Yes. The OFL lets fonts be bundled and used with any software; the fonts keep the OFL and are not relicensed. |
| Poppins, The Poppins Project Authors | `tests/round1/` (old test fixture) | SIL Open Font License 1.1 | no | Yes (not shipped). |
| Wuber textures | `Wuber/Media/*.tga`, `Wuber/Media/fx/` | Drawn by the author's scripts or by the author; published under the MIT License | yes | Not relicensed. They keep the terms they were published with (MIT permits use with GPL software). |
| Wuber logo and wordmark | `brand/` | The author's own terms (the wordmark is set in Poppins, OFL) | no | Not relicensed; not part of the addon. |
| Wuber's own sounds (sixteen Ogg Vorbis files) | `Wuber/Media/sound/*.ogg` | Made for Wuber; no third-party source is recorded for any of them. What else it plays are sounds of the game, by their numbers: none of those files is here | yes | Not relicensed. Wuber's own, as its textures are. |
| GLOW UP painted sheets (the five gold stars; the v4 halo, sky beam, feet aura, front embers, SUPERNOVA sheet, feet vortex and front flares; the tier-up burst, floor shockwave and core flash) | `Wuber/Media/fx/glow_up/` | Made for Wuber (generated and hand-curated art, picked by the maintainer) | yes | Yes. Wuber's own art keeps the terms Wuber textures are published under; CC0 material carries no conditions. |
| Polestar's localisation code (string table with English keys and fallback, context keys, the language list, the client font for Cyrillic, Korean and Chinese, the sync and check tools' design), Copyright (c) 2026 The Polestar authors | `Wuber/Core/Locale.lua`, `tools/i18n/i18n.lua`, the layout of `Wuber/Locales/*.lua` (each file's header says what was taken and what changed: "Modified for Wuber") | GNU GPL version 3 (Polestar's LICENSE; its LICENSE-EXCEPTION.md adds permissions for guide packs and skins only, which Wuber does not use) | yes (the Lua files) | Yes: Wuber is GPL-3.0-only, so GPL-3.0 code can be copied with its notice kept. The game-term rows of `docs/localisation/glossary.lua` from "flight path" on are taken from Polestar's `data/i18n/glossary/<locale>.json` (GPL-3.0). No Polestar art, textures, fonts or guide text was copied. |
| Polestar's dock and zeppelin coordinates (`Nav/TravelData.lua`, derived from pfQuest MIT and CMaNGOS classic-db GPL-3.0), Copyright (c) 2026 The Polestar authors | `Wuber/Core/Places.lua` (`W.CROSSINGS` dock spots; the three of 2.7.6 from its 0.4.2) | GNU GPL version 3 | yes (coordinates in `Places.lua`) | Yes: Wuber is GPL-3.0-only. |
| OpenMap | not included | its own licence | no | Only its public API is called when the addon is installed; none of its code is here. |
| Plater, Threat Plates | not included | their own licences | no | Wuber reads the mark they leave on a nameplate they draw; none of their code is here. |
| Addons one feature works with | not included | their own licences | no | Each is named in that feature's own declaration (`Wuber/Features/<Name>/Feature.lua`, `about`): only its public API is called when it is installed. |
| Blizzard art, data and trademarks | not included | Blizzard Entertainment | no | Wuber ships none. |
| Lua libraries (Ace3, LibStub, CallbackHandler and the like) | none | none | no | Wuber bundles no Lua library. |
| Localised client test data (names the game shows in German, French, Spanish, Portuguese, Russian, Korean and Chinese) | `tests/lib/locales/` | Names and texts of the game belong to Blizzard Entertainment; gathered from Polestar's generated name data (GPL-3.0, Copyright (c) 2026 The Polestar authors; its Ding fixtures by Yendi, GPL-3.0, were checked), Questie zone translations (GPL-3.0), the client tables on wago.tools, a public GlobalStrings dump, warcraft.wiki.gg and the locale files of public addons; each file names its sources and every name says where it was seen | no | Yes (test data, not shipped). The fake game's locale layer (`tests/lib/locales.lua`) is Wuber's own code, written after studying how Polestar fakes a language (`tests/helpers/locale.js`); no Polestar code is copied. |
| Python and JavaScript helper tools | `tools/` | Wuber's own code, GPL-3.0-only; they use only each language's standard library or the maker's own installed tools | no | Yes. |

Flagged libraries with an incompatible licence: none found.

## Ideas credited
Flight path knowledge model (known set, continent checked, nearest flight master for the 'new flight path' message) after Polestar, Copyright (c) 2026 The Polestar authors, GPL-3.0-only. No code or data copied.

Effect timings for GLOW UP (Wuber/FX/Nameplates.lua), learned from addons and written anew; no code copied:
- The shine burst's shape (grow while fading in, shrink while fading out) after OmniCC's shine effect, Copyright (c) 2010-2025 Jason Greer and João Cardoso, MIT License.
- Two rings turning at two periods after LibCustomGlow's autocast glow, Copyright (c) 2022 Benjamin Staneck, MIT License.
- Bloom then settle in one group with start delays after LibButtonGlow-1.0 (as bundled in SpellActivationOverlay), Copyright (c) 2015-2020, Hendrik Leppkes, BSD-3-Clause.
- One shared animation driver that sleeps when nothing moves: a common addon pattern (seen in WeakAuras, GPL-2.0; idea only).

## Why art is not relicensed
The GPL covers Wuber's code. The textures and the logo are the author's artwork and stay under the terms they were published with; this change does not touch them. Old tagged releases stay under the MIT License.
