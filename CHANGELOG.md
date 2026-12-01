# Changelog

## Unreleased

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
