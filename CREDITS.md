# Credits

Every third-party asset shipped in this game is listed here with its source and licence.

**Rule: nothing goes into `assets/` until it has a row in this file.** Steam requires confirming rights to all shipped content at submission. Filling a row in at download time takes seconds; reconstructing it from browser history months later does not.

Add the row in the same commit as the asset.

---

## Art

| Asset / pack | Author | Source | Licence | Attribution required |
|---|---|---|---|---|
| Fish Pack: `assets/sprites/*.png` except `bg_*` named below (fish, seaweed, rocks, bubbles; cropped to content; the fish `zzz.png` is recoloured from blue to goldfish orange) | Kenney | https://kenney.nl/assets/fish-pack (fetched via the CC0 mirror github.com/shorepine/kenney) | CC0 1.0 | No |
| New Platformer Pack: `assets/sprites/fi_*.png` (yellow character frames, Fi) | Kenney | https://kenney.nl/assets/new-platformer-pack (via github.com/shorepine/kenney) | CC0 1.0 | No |
| Board Game Icons + Game Icons: `assets/icons/*.png` (skill tree icons; white silhouettes, tinted in game) | Kenney | https://kenney.nl/assets/board-game-icons and https://kenney.nl/assets/game-icons (via github.com/shorepine/kenney) | CC0 1.0 | No |
| Background Elements Remastered: `assets/sprites/bg_cloud*`, `bg_sun`, `bg_moon`, `bg_palm`, `bg_bush*`, `bg_hills` (cropped/scaled) | Kenney | https://kenney.nl/assets/background-elements-remastered (via github.com/shorepine/kenney) | CC0 1.0 | No |

## Audio

| Asset / pack | Author | Source | Licence | Attribution required |
|---|---|---|---|---|
| Interface Sounds: `assets/audio/kenney_*.wav` | Kenney | https://kenney.nl/assets/interface-sounds (WAV copies from github.com/Calinou/kenney-interface-sounds) | CC0 1.0 | No |
| `gulp`, `trick_chime`, `bubble`, `swish`, `rain_loop`, `water_loop` | Fizzarium (synthesized by `tools/make_sounds.py`) | this repo | CC0 1.0 (our own) | No |

## Fonts

| Font | Author | Source | Licence | Attribution required |
|---|---|---|---|---|
| _none yet_ | | | | |

---

## Engine and libraries

| Component | Licence | Notes |
|---|---|---|
| Godot Engine | MIT | The MIT notice must ship with the game. Godot exposes the full text via `Engine.get_license_text()` — surface it on a credits screen before release. |
| GodotSteam | MIT | Not yet integrated. Steamworks SDK itself is under Valve's SDK Access Agreement and is not redistributable outside a Steam build. |

## Licence quick reference

**CC0 1.0** — public domain dedication. Free for commercial use, no attribution required, no share-alike. Kenney's packs are CC0; crediting him is appreciated rather than required, and this file does it anyway.

**CC-BY 4.0** — free for commercial use, attribution mandatory. Requires author name, asset title, source link and licence link, in a place a user can reach. game-icons.net is CC-BY. Record the exact attribution string in the table, not just the author's handle.

**CC-BY-SA** — attribution plus share-alike. Avoid: the share-alike terms are ambiguous when applied to a game's art and are not worth the argument.

**SIL OFL 1.1** — fonts. Free to use and embed commercially. The font cannot be sold on its own, and if a font file is renamed or modified it must not use the original's reserved name. Google Fonts is almost entirely OFL.

**Anything without an explicit licence** — treat as all rights reserved and do not use it. "It was free to download" is not a licence.

## Checks before shipping

- [ ] Every file under `assets/` traces to a row above
- [ ] Every CC-BY asset's attribution string appears on an in-game credits screen, not only in this file
- [ ] Godot's MIT notice is reachable from that screen
- [ ] Steam build content rights questionnaire matches this file
