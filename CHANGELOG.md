# Changelog

## 0.7.0

Level progress and shared tools (design 16.22 kit part, 16.24). Additions only: a game that uses none of them
behaves as with 0.6.1. No breaking change.

- `WhiteLevelProgress` (`core/level_progress.gd`): progress of a level game keyed by level id in
  `user://level_progress.json` (`{"format": 1, "kind": "levels", "levels": {...}}`), a file of its own so a game
  with `WhiteProgress` and levels never shares one: `empty`, `sanitize`, `read` (missing or damaged file gives
  `empty()`), `write`, `record` (keeps the better result: lower count, then lower time; a count or time below 1 is
  unknown and loses to a known one, so a time-only game keeps its best time) and `first_open` (first unsolved id,
  else the last). Ids the game no longer lists and unknown keys are kept. Differs from design note 16.22: `sanitize`
  and `read` take no id list, as no rule depends on it; the default path and the rule for unknown counts were set in
  review.
- Shared tools from Cap, Lie and Glove in `tools/`, run from the game root: `i18n_sync.py --ns <namespace>
  [--csv i18n/strings.csv] push|pull` (empty and short CSV lines are skipped), `contact_sheet.py <dir> [title]`,
  `check_budgets.py [--budgets tools/budgets.json] [web dir]` with the limits in a game's `budgets.json` (kinds
  `size`, `area`, `count`, `web_mb`; globs honour `**`; exit 1 over budget, exit 2 for a config error, including a
  glob that matches nothing), `gen_sin_table.py [out]`.
- `fetch_ci_shots.sh -R <owner/repo> <dest> [branch] [--workflow ci.yml] [--artifact smoke-shots] [--title <text>]`:
  works from any folder and takes the latest completed run of one workflow (fix: it took the latest run of any
  workflow, which in Cap had no screenshots). It downloads into `<run>.part` and renames on success, so a missing
  artifact, a failed or an interrupted download leaves nothing behind and is fetched again next time.
- Kit CI and `tools/check.sh` run the Python tool tests (`tests/test_i18n_sync.py`, `tests/test_budgets.py`,
  `tests/test_tools.py`) and `tests/fetch_ci_shots_test.sh` (fake `gh`). Kit CI, `templates/ci.yml` and
  `templates/ios.yml`: `--min-checks` raised to 1407.

## 0.6.1

Bug fix in the help panel (design 16.19). No API change.

- `WhiteHelpPanel.open`: size and slide target are computed after the wrapping lines are laid out. Before, long rule
  lines were measured at width 0, which gave a panel far taller than the screen with its close button off screen and
  the dimmer blocking all input.
- Kit CI, `templates/ci.yml` and `templates/ios.yml`: `--min-checks` raised to 1358.

## 0.6.0

Help panel, language choice, shared platform checks and CI templates, shared par search (design 16.19 to 16.21). All
additions are backward compatible: a game that uses none of them behaves as with 0.5.0. No breaking change; the
updated `templates/ci.yml` replaces a game's own `ci.yml` (see below).

- `WhiteSettings`: keys `lang` (default `nl`, kept when `WhiteText.has_lang`) and `help_seen` (default false).
  `read_raw_keys` gives the keys as stored; `migrate_cfg` takes `[ui] lang` and `[help] seen` from an old
  `user://settings.cfg` for keys absent in the JSON file, never touches the cfg file and logs nothing for a key
  absent in the cfg.
- `WhiteHelpPanel` (`ui/help_panel.gd`): help panel that slides up over a dimmer (at once with motion off), close
  button, Escape; `closed` emitted once; a second `open` returns the open panel; a panel freed without `close()`
  takes its dimmer along.
- `WhiteHelpToggle` (`ui/help_toggle.gd`): inline help button with the text below it; `set_open`, `set_lines`, signal
  `toggled_open`.
- `WhiteUi.lang_button(on_change)`: cycles `WhiteText.lang` and calls back with the new code. New kit text `help`
  (NL/EN); `lang` unchanged.
- `WhiteSearch` (`core/search.gd`): `bfs` (cap on seen or expanded states, depth limit, shortest-way count, key
  function), `iddfs` with transposition table and beam fallback, `beam`, `greedy`. Games keep their solver as a thin
  wrapper; the proof per game is a golden fixture of the old solver (design 16.21).
- `WhitePlatformChecks` (`tests/platform_checks.gd`): `presets_web`, `presets_ios`, `presets_android` (export
  presets, driven by one `app` dictionary per game), `presets_text` (keys rewritten by the release route exactly
  once, no committed debug package, no old package prefix), `project` (app name, project icon, orientation,
  `.gitignore`) and `run_all`. The union of the checks of the games' `ios_tests.gd` and `android_tests.gd`, the
  strictest rule where games differed (iOS include filter equal to the web one; Android filters equal to Web and iOS);
  messages as before. A game replaces both files by one `tests/platform_tests.gd` with one `run_all` call.
- `templates/ci.yml` brought to what the games run: play version in Cloudflare R2 (skipped when not configured),
  play-URL check, Android debug build with the test app next to the play version, `GODOT_VERSION`; game values only
  in the `env:` block (`GAME`, `GODOT_VERSION`, `MIN_CHECKS`). GitHub Pages is gone from the template.
- `templates/ios.yml` (new, from the games' iOS workflow): env block `MIN_CHECKS`, `APP_NAME`, `APP_LABEL`,
  `BUNDLE_ID`, `MIN_IOS`, `ORIENTATIONS`.
- `tools/workflow_drift.sh`: compares a game workflow with its template without the header comment and the `env:`
  block and prints every difference as a unified diff; an `env:` block without a key of the template fails too. Run by `templates/check.sh` and by a step of
  `templates/ci.yml`; tested in kit CI (`tests/workflow_drift_test.sh`).
- Kit CI and `templates/ci.yml`: `--min-checks` raised to 1350.

## 0.5.0

Shared art, settings and tool helpers (design 16.11; ADR 0011 D3). All additions are backward compatible: a game that
uses none of them behaves as with 0.4.0. No breaking change.

- `WhiteSettings` (`core/settings.gd`): `user://settings.json` with `theme`, `numbers` and `motion`; `defaults`,
  `sanitize`, `read` (a damaged file gives defaults without an engine error), `write`. Unknown keys are kept.
- `WhiteOptionsPanel` (`ui/options_panel.gd`): modal options panel with theme, numbers and motion rows, close button,
  dimmer, Escape; signals `changed(key, value)` and `closed()`. New kit texts (NL/EN): `options`, `theme`,
  `numbers_on`, `numbers_off`, `motion_on`, `motion_off`, `close`; a game's own table still wins.
- `WhiteArt` (`ui/art.gd`): `color`, `draw_depth`, `top_rect`, `draw_badge`, `style_button`, `style_label`,
  `contrast` (WCAG 2.2), `base_size`, `vgradient`; the colour table is passed in.
- `WhiteArgs` (`core/args.gd`): `parse` of `--name=value` debug arguments. `WhiteShot` (`ui/shot.gd`): `capture`.
- `WhiteAppIcons` (`tools/app_icons.gd`, no `class_name`): icon layers split by the marker `<!-- foreground -->`,
  `render`, `opaque`, `background`, `foreground`, `reach`.
- `WhitePlatformChecks` (`tests/platform_checks.gd`, no `class_name`): `icons_ios`, `icons_android` and `boot` for the
  games' export tests.
- `WhiteDayScreen`: member `backdrop`; hooks `_make_backdrop()` (right above the background rect, index 1) and
  `_style_screen()` (end of `_build()`); public `restyle()`. `WhiteTileView`: hook `_draw_board(rect, cell)` for the
  rim and grid.
- `tools/check.sh` (local check of the kit) and `templates/check.sh` (games). Kit CI and `templates/ci.yml`:
  `--min-checks` raised.
- Migration of games: see design 16.11.
- Renamed White Kit to Potion: repository `dm-utils/potion`, addon folder `addons/potion` (was `addons/white_kit`); docs, templates and tools follow. Class names are unchanged. Games update the submodule path in their migration to 0.5.0.

## 0.4.0

Progress file format 2 (design 5.8, 6.3, section 15; ADR 0009). Files of 0.3.0 load unchanged.

- `WhiteProgress`: constant `FORMAT` (2); `empty()` and `sanitize()` give `"format": 2`, a whole `format` above 2 is
  kept. `entry()` takes an optional `solved_at` (unix seconds, key only when above 0). New `merged(old, fresh)`.
- `sanitize` keeps `solved_at` when it is a whole number of at least 1, and keeps unknown keys at the top level and per
  entry (deep copy) instead of dropping them. Unknown whole numbers may come back as `2.0` (same JSON value).
- `WhiteDayScreen`: member `solved_at` per level next to `times`. The solving move sets it once; level switches,
  language changes, practice and reloads leave it unchanged. Levels solved in a format-1 file get none. `_store()`
  merges each level with its saved entry, so unknown keys and saved levels beyond the level count stay; a `solved_at`
  on a record that does not replay to solved is dropped.
- Breaking for a downgrade only: a 0.3.0 build reading a format-2 file drops `solved_at` and unknown keys. A game must
  not go back to an older kit once it has shipped 0.4.0.
- Tests that encoded the 0.3.0 behaviour changed: the empty structure has `format`, extra entry keys are kept, the
  0.3.0 version check accepts later versions.
- Kit CI and `templates/ci.yml`: `--min-checks` raised to 1064.

## 0.3.0

All additions are backward compatible; a game that overrides nothing new behaves as with 0.2.0 (ADR 0007).

- `WhiteTileView` (`ui/tile_view.gd`): board view base class. Layout, tile registry with stable ids, phase animation
  from generic `move` and `vanish` steps (`animate`, `finish_animation`, `busy`, `shown`), shake and nudge, input in two
  modes (`CELL_MOVES`: swipe, tap-tap, keyboard grab; `BOARD_SWIPES`: swipe anywhere or arrows). Games override
  `_is_tile`, `_resolve_cell_move`, `_resolve_board_swipe`, `_draw_static`, `_draw_tile_body`, `_draw_links` and
  `_draw_tile_face`; look and timing are members with White Tally's values as defaults.
- `WhiteSafeArea` (`ui/safe_area.gd`): insets of the display safe area, window-relative, with `--safe=l,t,r,b` override.
- `WhiteDayScreen`: member `margin`, hooks `_max_content_width()` (default 0, no limit) and `_use_safe_area()` (default
  false), `_insets_for()` and `_apply_insets()`; margins follow viewport size changes.
- `WhiteDayScreen`: the clock text is frozen at the stored time in `--shot` mode, so screenshots are deterministic
  (a `--keys` shot shows `0:00` where 0.2.0 could show `0:01`).
- `tools/shots.sh` (`run`, `compare`, `before-after`) and `tools/compare_shots.gd`: debug screenshots from a scenario
  file per game (`tools/shots.txt`), pixel comparison with a diff image, and screenshots before and after a kit update.
- `templates/ci.yml`: screenshot step and artifact when the game has `tools/shots.txt`. The host template has a main
  scene and the series display settings.
- Kit CI: screenshot tool smoke test, `--min-checks` raised to 635 and then to the 0.3.0 count; the template threshold
  equals the count at this tag.

## 0.2.0

- `WhiteDayScreen`: hook `_practice_only() -> bool` (default false). When true the screen opens practice, hides the
  mode button and ignores `_toggle_mode()` (ADR 0004, amendment 2).
- `WhiteTestRunner`: GDScript script errors and parse errors during `_run()` count as failed checks, printed as
  `FAIL: script error: <file>:<line> <message>` (ADR 0005). `push_error` is not counted. `--min-checks` with a value
  that is not a non-negative integer now fails the run.
- `WhiteRng.range_int`: a range whose span overflows int64 is a bad range (`push_error`, returns `from`, draws
  nothing) instead of hanging or dividing by zero. Output for valid ranges is unchanged.
- `WhiteDaily.number` and `add_days`: an invalid date gives `push_error` and a defined result (`number` 0,
  `add_days` the date unchanged) instead of an engine error and a bogus value. Valid dates are unchanged.
- Documented 0.1.0 behaviour: signal `refreshed`, `WhiteDaily.is_date`, precompute merge details.
- Kit CI and `templates/ci.yml`: `--min-checks` raised to 522.

## 0.1.0

First release: `WhiteDaily`, `WhiteSeed`, `WhiteRng`, `WhitePuzzleStore`, `WhiteRules`, `WhiteAttempt` (two count
modes), `WhiteProgress`, `WhiteText`, `WhiteFormat`, `WhiteTheme`, `WhiteUi`, `WhiteDayScreen`, `WhiteTestRunner`,
`WhitePrecompute`, the composite action `ci/setup-godot` and the game workflow template.

`WhiteSeed` and `WhiteRng` output is frozen from this version on; see `docs/design.md` section 8.
