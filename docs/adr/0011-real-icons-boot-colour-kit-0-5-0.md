# 0011 Real icons, boot colour, kit 0.5.0 and required art extras

Date: 2026-12-01. Status: accepted. Amends ADR 0010 (D3, D5, D6, D7). Design 16.5, 16.7, 16.9, 16.11, 16.13 to
16.18; board ticket #118.

## Context
- After #117 all 16 games have their art layer on `feature/art-skin`, but the new app icon only exists as
  `icon_candidate.svg`: the existing icon tests pin the old icon (`tests/ios_tests.gd` expects `#1B1F26` corners,
  `tools/android_icons.gd` strips one top-level `<rect width="128" height="128">` to get the adaptive foreground and
  `tests/android_tests.gd` expects a flat background). The new icons are full-bleed scenes (sky, grass, wood).
- Boot splash, clear colour, iOS launch screen, Android background and the web page background are `#1B1F26` in
  every kit game, so light themes (White Marble `#F4F5F7`) flash dark at start.
- Each game copied the same helpers (`ArtSettings`, `ArtOptions`, `Art.draw_*`), the same minimal `--shot` mode, the
  same icon tools and icon tests, and in family B (Cap, Lie, Glove) the same `platform/` layer, menus and tools. Steef
  (2026-12-01) wants shared functionality and logic in the shared layer, not per game; rules stay in the game.
- Steef wants every optional item of 16.10 that #118 lists built: ambient animations, pictogram headers, simpler
  cargo in White Shift, White Glove import scale and menu contrast. There is no reduced-motion setting yet.
- Explanatory texts name colours and things the art no longer shows ("witte ring", "druppels", "Blauw: alleen
  links/rechts"). Steef chose: White Shift hulls grey as designed, the rule text changes.
- `steef-wt test` finds no check for any White repository in `config/checks.tsv`, so 16 developers ran tests by hand
  without a verifiable `GETEST` line.

## Decisions
D1. **The design icon becomes `icon.svg`, split into a background and a foreground layer by one marker comment; icon
tests check opacity and freshness per size instead of a fixed corner colour.** Everything before
`<!-- foreground -->` is the opaque background (planes, sky), everything after it is the motif. iOS and the main
Android icon render the whole file; the Android adaptive background renders the background layer, the adaptive
foreground renders the motif inside the safe circle. The tests keep their purpose (opaque full square, up to date with
the source, motif inside the safe circle) without pinning a colour. With two themes the default theme's icon is used
(White Flag `snow_valley`, White Glove `golden_hour`): it matches the store screenshots, the boot colour and the first
screen a new player sees, and does not change with a player's choice.
  Rejected: keep a per-game corner colour constant, because full-bleed icons with gradients have no single corner
  colour and the constant would drift from the file.
  Rejected: separate background and foreground files for Android, because two more sources per game drift from
  `icon.svg` (ADR 0010 D5).

D2. **Each theme has a colour key `boot`; project boot splash, clear colour, iOS launch colour, Android background
and the web page colour all equal the default theme's `boot`, checked by a test.** The splash shows before any game
code runs, so it can only follow the default theme.
  Rejected: setting the clear colour at run time, because the splash and the launch screen appear before scripts run.
  Rejected: one series colour for all games, because light and dark themes both exist.

D3. **Kit 0.5.0 takes over every helper that #117 copied into the games and that has one behaviour for all:
settings file, options panel, depth/badge/contrast drawing, debug arguments and screenshot capture, icon rendering,
platform checks, the day screen and tile view hooks and the local check script. A game keeps a local variant only
where moving it would change its screenshots; rules, theme tables and game texts stay in the game.** Larger shared
parts (help panel and language choice, export/platform tests in full, search algorithms for par, progress for the
own-screen games, the family B platform layer) get their own tickets after #118 (design 16.18).
  Rejected: moving the theme tables and game-specific drawing too, because they are content, not shared logic.
  Rejected: doing the whole inventory in #118, because it would hold back the icon and text work of 16 games and
  each part needs its own migration proof (pars, saved data, online behaviour).

D4. **Headers that the designs show as pictures (White Flock, Sheep, Weight, Shift) become pictogram rows; the old
labels stay in the tree and are shown only with the numbers option on.** Existing label tests keep working and
players who read numbers faster keep them (ADR 0010 D4).
  Rejected: removing the labels, because tests, sharing and the numbers option rely on them.

D5. **Ambient animation is real but bounded: drawn only, deterministic from time and index, in its own small node,
off under `--shot` and when the new `motion` option is off.** `motion` lives in `user://settings.json` (default on)
and in the options panel of every game with ambient animation.
  Rejected: reading an operating system reduced-motion setting, because not every target platform exposes it to the
  game; an explicit option works everywhere and can be added to later.

D6. **Explanatory texts describe what the player sees in the default theme by the thing's name and stay true in every
theme: no colour words for pieces or marks except fixed concepts (the white main piece, the black sheep).** NL and EN
change together; share lines and records never change.
  Rejected: colour words matching the current palette, because the next theme or a contrast fix breaks them again.

D7. **Every White repository gets `tools/check.sh` with the CI steps, and `config/checks.tsv` gets one row per
repository that runs it under a per-repository lock.** `steef-wt test <map> test` then gives a verifiable result.
  Rejected: full Godot commands per row in `checks.tsv`, because 17 long copies drift from the CI thresholds.

## Consequences
- Developers can swap the icons and fix the splash without a decision mid-work; the icon tests stay meaningful.
- The kit grows by six helpers and two hooks; 14 kit games migrate in #118 (Drift, Sum and Tally pass 0.4.0 on the
  way, so they must never go back to a kit before 0.4.0).
- Follow-up tickets for the rest of the inventory (16.18).
- Pulse gets one change after the merges: 16 promo icons.
