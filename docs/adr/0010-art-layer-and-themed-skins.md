# 0010 Art layer and themed skins

Date: 2026-12-01. Status: accepted; amended by 0011 (icons, boot colour, motion option, kit 0.5.0, #118). Design
section 16; board ticket #117.

## Context
- Steef chose an illustrated design for 16 White games (ticket #117). The designs are HTML pages with hand-written SVG:
  gradients, `<use>` references, SVG filters for shadows, text, and a 360x720 phone mock-up. Pieces show values as a
  number of things instead of a numeral; boards get a frame, a world around them and depth.
- The games target Web first, then iOS and Android, at base size 720x1280 (Span 960x540) with stretch mode
  `canvas_items`, so one base unit is drawn at about 1.6 to 2.3 device pixels.
- Three screen types exist: `WhiteDayScreen` games (Shift, Tally, Drift, Sum), own-screen kit games (Flag, Flip,
  Flock, Frost, Marble, Press, Sheep, Span, Swing, Weight) and family B without the kit (Cap, Lie, Glove).
- 16 developers start at the same time, one per game; a kit release before they start would block all of them.
- Godot rasterises SVG with ThorVG, at import time (texture importer, `svg/scale`) or at run time
  (`Image.load_svg_from_string`, already used by the icon tools). SVG filters and text are not supported reliably.
  White Glove already ships imported SVG props.
- The kit has no settings screen; language and mode are toggles in the top row. Kit 0.3.0 games drop unknown keys in
  the progress file; 0.4.0 keeps them.

## Decisions
D1. **Illustrations are cleaned standalone SVG files per element, imported by Godot's texture importer at 3x (2x for
large decor) with mipmaps; large planes, shadows and simple shapes are drawn with code.** One source, kept in git,
editable as text and diffable; sharp on every current screen because the texture has at least as many pixels as the
largest device scale and mipmaps keep it smooth when smaller; no extra tool on dev machines or CI; the same files work
for Web, iOS and Android. Cleaning rules (no filters, `use`, text, CSS, images) make the files safe for ThorVG and are
checked by a test. Big areas in code keep memory and pack size low (a full-screen texture at 3x would be 2160x3840).
  Rejected: pre-rendered PNG files made with an external renderer, because that adds a tool and a second source that
  drifts from the SVG, and fixes one resolution.
  Rejected: rasterising SVG at run time at the exact screen size, because it needs a cache, re-rasterising on resize
  and start-up time on Web, for a sharpness gain only above factor 3.
  Rejected: drawing everything with Godot drawing calls, because translating detailed illustrations into code by hand
  costs far more turns per game; it stays the choice for simple shapes.

D2. **The art layer lives only in view and UI code; simulation, rules, data and generators stay untouched, and the
board stays straight from above wherever input points at cells.** Layers: backdrop (no input), restyled screen UI,
frame and board surface, pieces with depth. Hit-testing and layout are unchanged; thickness and shadow are drawn
inside the cell; perspective is for decor, and for the board itself only in games without cell input (White
Marble). Depth comes from code (shadow, side face, gloss) with theme values.
  Rejected: following the mock-ups' perspective boards everywhere, because tapping a cell in perspective is less
  precise and would change hit-testing, which the tests and players rely on.
  Rejected: rebuilding the screen layout to match each mock-up exactly, because it would touch the shared day screen
  flow and texts; the existing layout restyled is recognisably the design.

D3. **A game has a list of themes, the first one is the default; a choice is made in a small options panel and
stored in `user://settings.json`; family B stores it in its profile settings.** Flag and Glove get two themes, the
others one. The options panel also holds the numbers option (D4). A separate settings file is independent of the kit
version (0.3.0 games would drop an unknown progress key) and of the progress format, which is meant for play data
shared later. Debug arguments `--theme` and `--numbers` make every theme screenshot-able.
  Rejected: a top-level `theme` key in the progress file, because kit 0.3.0 drops it and settings are not progress.
  Rejected: one more toggle button per option in the top row, because the row has no room for two more buttons on a
  phone.
  Rejected: a shared kit settings screen now, because it would block 16 developers on a kit release.

D4. **Counts replace numerals where the design shows them, in fixed patterns, never with colour as the only cue; an
option "Show numbers" (off by default) adds a numeral badge.** Contrast at least 4.5:1 for text and 3:1 for pieces
and marks; sizes and buttons not smaller than now; ambient animation optional and off in screenshots.
  Rejected: counts only, because larger values, small screens and players with dyscalculia need the numeral.
  Rejected: numeral and count always together, because it undoes the chosen design and clutters small cells.

D5. **One `icon.svg` per game, from the chosen design, is the source for iOS, Android and the promo site.** The game's
icon tools render the platform icons from it; the promo site copies the file in one later change in pulse. With two
themes the default theme decides the icon.
  Rejected: separate icon artwork per platform or for the site, because the copies drift apart.

D6. **Each game builds a small helper with a fixed interface (`Art`, `ArtSettings`, `ArtOptions`, `ArtBackdrop` in
`ui/art/`) now; the kit takes the shared parts over later (0.5.0) by renaming.** `WhiteDayScreen` games hook in
through `_extra_buttons()`, which runs once during the build after all screen parts exist; tile view games override
`_draw()` and call `super()`. Later the kit adds a backdrop hook, a style hook and a board drawing hook, so these
workarounds go away.
  Rejected: a kit release with the hooks first, because 16 developers would wait for it and a design for many games
  is better extracted from three working ones.
  Rejected: no shared interface at all, because 16 different helpers could not move into the kit without rework.

D7. **Proof per game is an asset test, unchanged existing tests, and screenshots the developer looks at.** The asset
test checks that every listed asset exists, loads, fits 2048 px and follows the cleaning rules, and that the settings
file is robust. `tools/shots.txt` gets scenarios for every theme, the numbers option, a small phone and desktop; games
without a `--shot` mode add a minimal one. Pixel comparison before/after is not used: every shot changes by design.
  Rejected: automated image comparison against the mock-ups, because the mock-ups are sketches in another layout.

## Consequences
- 16 developers can start at once with the same structure, names and checks; their games stay testable and the
  simulation stays bit-identical.
- Each game carries some code that will later move into the kit; until then the four `WhiteDayScreen` games depend on
  `_extra_buttons()` being called during the build, which design 5.12 already guarantees.
- Pack size grows by the imported textures; the budget (6 MB per theme on Web) and the before/after report keep it
  visible.
- The promo sites need one follow-up change in pulse to copy the new icons.
- Follow-up kit work (design 16.11) once three games have the helper.
