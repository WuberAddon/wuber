# Change files: one per pull request

A pull request that changes something worth a line in the next changelog adds ONE file here, and nothing else in
`release/`. Each pull request has its own file, so two pull requests never conflict over the changelog.

Name it `<pull request number>.md` (for example `431.md`). While the number is not known yet, use the branch topic
in lower case (for example `crew-offline-line.md`); rename it to the number later if you like.

```
For: drivers
Changelog: The small console's Open is greyed out while the crew is not in the group.
Player text: **Open on the small console** is greyed out while your crew is not in the group.
Restart: no
```

- `For:` drivers, riders, everyone or developers (default everyone). It picks the changelog section.
- `Changelog:` one line for the changelog, in plain words. A numbered file gets `(#<number>)` added when the line
  does not name it already.
- `Player text:` one line for the CurseForge file page, or `none` when players see nothing.
- `Restart:` optional; `yes` when the change adds addon files (then `/reload` is not enough).
- Lines starting with `#` are comments. The text follows the release text rules (`tools/release-text-check.py`).

`python tools/release-warm.py` builds `release/DRAFT-CHANGELOG-<version>.md` and
`release/DRAFT-PLAYER-TEXT-<version>.md` from these files and regenerates the map; `--check` only checks the files.
After a release the maintainer moves the released files out of this folder.
