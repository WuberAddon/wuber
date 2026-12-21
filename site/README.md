# The Wuber website

The source of https://wuber.io/, published by `.github/workflows/pages.yml` with GitHub Pages
(Settings, Pages, Source: GitHub Actions). Nothing here goes into the addon: the release zip takes only `Wuber/`
(`tools/make_release_zip.py` refuses any other path).

## Build it

    python tools/build-site.py --check          # builds into _site/ and checks every link
    python tools/build-site.py --out <folder>   # somewhere else

Python 3.8+, standard library only. To look at it the way it is served (from the root of https://wuber.io/), run
`python -m http.server --directory _site` and open http://localhost:8000/.

## What is where

| Path | What |
|---|---|
| `site.json` | The base URL (change `base_url` to move the site to its own domain; every canonical, sitemap and social link follows), the CurseForge (link and listing title), Potato Mode, Discord, GitHub, YouTube (channel and live stream) and Ko-fi links, the theme colour. `other_stores` is the slot for Wago or WowUp: add `{"name": "Wago", "url": "..."}` once Wuber is really listed there and the install card shows a button for it. |
| `site.json` `eats_video`, `eats_video_date`, `baller_video`, `baller_video_date`, `wuber_hour_video`, `wuber_hour_video_date` | The YouTube ids of the Wuber Eats video (on its guide), the WUBER HOUR video (on its guide) and the BALLER MODE video (on the home page) and their upload dates (`YYYY-MM-DD`). While an id is empty, its card, the links to it and the privacy page's line about it are not built. The date is needed for the search engines' video data. |
| `site.json` `addons` | The list behind the Our addons page (`pages/addons.html`) and the footer's "More from the creator of Wuber" block: one line per addon with `name`, `url`, `line` and an optional `image` (a picture in `assets/img/addons/`). A later addon is one more line. |
| `templates/base.html` | The page frame: head, meta and social tags, header, footer. |
| `templates/install.html` | The install card at the end of every guide (`{{install}}` in a page). |
| `templates/llms.txt` | The summary for AI search tools, written to `/llms.txt`. |
| `pages/` | One file per page. Each starts with `<!--meta {...}-->`: `path`, `title`, `description`, `crumb` and `crumbs` (the breadcrumb trail), `schema` (`software`, `article`, `faq`). `{{root}}` before an internal link makes it work under any base path. `video` in the meta block and `{{video}}` in the page show a video card (picture `assets/img/<image>-360.webp` and `-720.webp`, 16:9); it loads nothing from YouTube until it is pressed. `<!--if key-->...<!--/if-->` is built only when `site.json` has a value for `key`. A `<details class="faq">` becomes a FAQPage entry when the page lists `faq` in `schema`. |
| `assets/` | CSS, the one small script, the Inter subset (400 and 700, Latin, from `Wuber/Media/fonts`, SIL OFL in `assets/fonts/OFL.txt`) and the images. |

Every download and "Get Wuber" button points to the CurseForge page (`curseforge` in `site.json`); Wago Addons, WowUp and GitHub Releases stay as small "Also on" links. `pages/press.html` is the press page, linked from the footer, which also carries the "More from the creator of Wuber" block.

The Changelog page is not in `pages/`: the build writes it from `docs/release-notes-<version>.md` (else
`release/CHANGELOG-<version>.md`) for every version with a `v<version>` tag, and from the GitHub Release when the
repository has no notes for a released version.

## Rules for the words

- Every Wuber fact must match the released code and `docs/PLAYER-GUIDE.md`; anything not released is marked planned.
- Every game fact must be checked against a reliable source for WoW Forever, or left out. No invented prices or
  gold-per-hour figures: the calculator takes the reader's own numbers.
- Never describe Wuber's price or call Wuber free (`CODE-RULES.md`, "Marketing wording").
- British English, short sentences, no exclamation marks in body text. No personal names: "the maintainer".

## The pictures

The phone screens in `assets/img` are Wuber's own window with the addon's demo data. Most are in-game Photo tour
shots (2.6.5), cut to the phone's outline so no chat, names or game screen around it is left; the rest are from the
offline preview renderer (`tools/site-images.py --screens`, then `--check`). `--check` looks for the renderer's
tinted rim, so it does not read the in-game shots: look at their corners by eye instead. Before a picture is added,
look at it: no chat, no player names, no guild or realm names. The crest (`logo-*`, `og-1200x630.png`, `portal-*`)
comes from `brand/Wuberlogo-square-512.png` and `brand/Wuberlogo-wide-1280.jpg`.
