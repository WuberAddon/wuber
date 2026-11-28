# Third-party material and licences

Wuber is under the GNU General Public License, version 3 only (see `LICENSE`). This file lists everything that is not Wuber's own code and the licence it keeps. Checked when the licence changed from MIT to GPL-3.0-only.

| Item | Where | Licence | Shipped in the release zip | Fine inside GPL-3.0? |
|---|---|---|---|---|
| Inter (Regular, Medium, Bold), The Inter Project Authors | `Wuber/Media/fonts/` with `OFL.txt` | SIL Open Font License 1.1 | yes | Yes. The OFL lets fonts be bundled and used with any software; the fonts keep the OFL and are not relicensed. |
| Poppins, The Poppins Project Authors | `tests/round1/` (old test fixture) | SIL Open Font License 1.1 | no | Yes (not shipped). |
| Wuber textures | `Wuber/Media/*.tga`, `Wuber/Media/fx/` | Drawn by the author's scripts or by the author; published under the MIT License | yes | Not relicensed. They keep the terms they were published with (MIT permits use with GPL software). |
| Wuber logo and wordmark | `brand/` | The author's own terms (the wordmark is set in Poppins, OFL) | no | Not relicensed; not part of the addon. |
| Sounds | none | none | no | Wuber ships no sound files. |
| OpenMap | not included | its own licence | no | Only its public API is called when the addon is installed; none of its code is here. |
| Blizzard art, data and trademarks | not included | Blizzard Entertainment | no | Wuber ships none. |
| Lua libraries (Ace3, LibStub, CallbackHandler and the like) | none | none | no | Wuber bundles no Lua library. |
| Python and JavaScript helper tools | `tools/` | Wuber's own code, GPL-3.0-only; they use only each language's standard library or the maker's own installed tools | no | Yes. |

Flagged libraries with an incompatible licence: none found.

## Why art is not relicensed
The GPL covers Wuber's code. The textures and the logo are the author's artwork and stay under the terms they were published with; this change does not touch them. Old tagged releases stay under the MIT License.
