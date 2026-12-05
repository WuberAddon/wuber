# The Wuber website

The source of https://wuberaddon.github.io/wuber/, published by `.github/workflows/pages.yml` with GitHub Pages
(Settings, Pages, Source: GitHub Actions). Nothing here goes into the addon: the release zip takes only `Wuber/`
(`tools/make_release_zip.py` refuses any other path).

## Build it

    python tools/build-site.py --check          # builds into _site/ and checks every link
    python tools/build-site.py --out <folder>   # somewhere else

Python 3.8+, standard library only. To look at it the way GitHub serves it (under /wuber/), build into
`<folder>/wuber` and run `python -m http.server --directory <folder>`, then open http://localhost:8000/wuber/.

## What is where

| Path | What |
|---|---|
| `site.json` | The base URL (change `base_url` to move the site to its own domain; every canonical, sitemap and social link follows), the CurseForge, Discord, GitHub and YouTube (channel and live stream) links, the theme colour. `other_stores` is the slot for Wago or WowUp: add `{"name": "Wago", "url": "..."}` once Wuber is really listed there and the install card shows a button for it. |
| `templates/base.html` | The page frame: head, meta and social tags, header, footer. |
| `templates/install.html` | The install card at the end of every guide (`{{install}}` in a page). |
| `templates/llms.txt` | The summary for AI search tools, written to `/llms.txt`. |
| `pages/` | One file per page. Each starts with `<!--meta {...}-->`: `path`, `title`, `description`, `crumb` and `crumbs` (the breadcrumb trail), `schema` (`software`, `article`, `faq`). `{{root}}` before an internal link makes it work under any base path. A `<details class="faq">` becomes a FAQPage entry when the page lists `faq` in `schema`. |
| `assets/` | CSS, the one small script, the Inter subset (400 and 700, Latin, from `Wuber/Media/fonts`, SIL OFL in `assets/fonts/OFL.txt`) and the images. |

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

The screens in `assets/img` are Wuber's own window with the addon's demo data, drawn from the code on main
(2.5.2) by the offline preview renderer, cropped to the window. They carry no game art and no real player's name.
`tools/site-images.py --screens <renderer output folder>` rebuilds the phone pictures (both sizes) from the renderer's
screens: it keys out the renderer's checkerboard and shadow and makes everything outside the phone's rounded outline
fully transparent, so the page's own shadow and the portal glow show round the phone. `tools/site-images.py --check`
fails on any visible pixel outside a phone (needs Pillow, numpy and scipy).
Replace them with English in-game shots from a photo tour when there are some. The crest (`logo-*`, `og-1200x630.png`,
`portal-*`) comes from `brand/Wuberlogo-square-512.png` and `brand/Wuberlogo-wide-1280.jpg`.
