# Steam release checklist (PC)

Researched 2026-12-05 from the Steamworks docs. Steam rules change, so check
the linked pages again before paying.

## Costs and rules
- **Steam Direct fee:** $100 per game, non-refundable. Valve pays it back once
  the game earns $1,000 adjusted gross revenue.
  ([appfee](https://partner.steamgames.com/doc/gettingstarted/appfee))
- **Revenue share:** Valve keeps 30% (lower only above $10M).
- **Onboarding paperwork:** company or personal info, bank details, tax
  interview (W-8BEN for a non-US person), identity verification. Takes
  15 to 30 days. ([Steam Direct](https://partner.steamgames.com/steamdirect))
- **21-day wait** between paying the fee and releasing your first games.
- **Store page review:** about 3 to 5 business days; submit 7+ days before
  you want it live. Build review is separate.
  ([releasing](https://partner.steamgames.com/doc/store/releasing))
- **Coming Soon** page must be public at least **2 weeks** before release.
  ([coming soon](https://partner.steamgames.com/doc/store/coming_soon))
- **Price:** $0.99 is the lowest tier. It allows at most 50% discounts and
  no discounts within 30 days of launch.
  ([pricing](https://partner.steamgames.com/doc/store/pricing))

## Store page assets (Bart + Claude)
- Capsules: header 920x430, small 462x174, main 1232x706, vertical 748x896,
  library capsule 600x900, library hero 3840x1240, library logo 1280x720.
- At least 5 screenshots (1920x1080), a trailer (required for build review).
- Short description, long description, tags, content survey (incl. AI
  disclosure: art is CC0 Kenney, code written with Claude).
- System requirements (Windows 10+, any GPU with OpenGL 3.3).

## Builds (in this repo)
- `.github/workflows/desktop.yml` exports Windows (`Fizzarium.exe`) and Linux
  (`Fizzarium.x86_64`) on every push and PR. Download from the run's Artifacts.
- PC controls: mouse click and drag (same as touch), Esc = menu, F11 or
  Alt+Enter = fullscreen (remembered), Enter/Space starts from the title,
  "Save and quit" in the menu. The window resizes freely (min 960x540) and the
  game fills any aspect ratio.

## Steam achievements
- Once the game has a Steam App ID, add repo variable `STEAM_APP_ID`. CI then
  bundles the GodotSteam GDExtension; `scripts/autoload/steam_bridge.gd`
  unlocks achievements. Create these API names in Steamworks:
  `MILESTONE_01` .. `MILESTONE_12` (the lifetime milestones, in order),
  `REACH_POND`, `REACH_OCEAN`, `THE_END`.
- Uploading builds to Steam (SteamPipe) is a later step: needs a builder
  account, which stays with Bart.
