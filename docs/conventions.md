# Conventions

How code, tests, releases and branches are handled in this repository. The design is in `docs/design.md`; decisions
are in `docs/adr/`.

## Engine and layout

- Godot 4.7.2, GDScript only. The version is pinned for the whole series in `ci/setup-godot/action.yml`. The test
  runner needs Godot 4.5 or later from kit 0.2.0 on (ADR 0005).
- The repository root is the addon root, installed in games at `res://addons/potion/` (fixed path). There is no
  `project.godot` and no `plugin.cfg` in the repository.

| Folder | Content |
|---|---|
| `core/` | Day, seed, random generator, puzzle store, rules interface, attempt, progress file, texts, formatting. No scenes, no nodes, no input, no rendering. Only `WhiteProgress` touches `user://`, and only the path it is given. |
| `ui/` | Theme, widget factory, the shared day screen and (0.3.0) the safe area helper and the tile view base class; (0.5.0) art helpers, options panel and shot capture. Depends on `core/`, never the other way round. |
| `tools/` | Headless scripts (`extends SceneTree`): the precompute skeleton, the reference vector printer, the screenshot comparison (0.3.0); shell scripts: the local host script and the screenshot tool (0.3.0); the Python reference; (0.5.0) `app_icons.gd` (icon rendering, games `preload` it) and `check.sh` (local check); (0.6.0) `workflow_drift.sh` (game workflows against the templates). |
| `tests/` | Kit test runner, suites and fixtures; `platform_checks.gd` (0.5.0) is shared with the games' icon and boot tests, (0.6.0) also their export preset and project checks. Excluded from every game's export. |
| `ci/` | Composite GitHub Actions used by games and by the kit's own CI. Has a `.gdignore`. |
| `templates/` | Game workflow templates (`ci.yml`, (0.6.0) `ios.yml`), local check script (`check.sh`, copy to a game's `tools/`) and the host project for the kit's tests. Has a `.gdignore`. |
| `docs/` | Design, conventions, glossary, ADRs. Has a `.gdignore`. |
| `build/` | Local output (host project). Ignored by git. |

- Godot's `.uid` files (`<script>.gd.uid`) are committed next to their script. Run `tools/kit_host.sh` (which imports)
  before committing a new or renamed script, so its `.uid` exists and is committed in the same commit. Without them a
  game's first import writes them into the submodule, which then shows as modified.
- Shell scripts under `tools/` are committed with the executable bit (`git update-index --chmod=+x`).

## Licence

- There is no licence file: all rights are reserved, as stated in the README. Do not add a `LICENSE` file or licence
  headers, and do not copy third-party code into the kit (published algorithms such as xoshiro128** and FNV-1a are
  implemented from their specification).

## GDScript style

- Godot style guide: tabs for indentation, `snake_case` for functions and variables, `PascalCase` for classes and
  enums, `UPPER_CASE` for constants and enum values. Lines within 120 characters.
- Static typing everywhere: typed parameters and return types, `:=` for inferred locals, typed arrays where practical.
- Every global class has a `class_name` with the prefix `White` (`WhiteDaily`, `WhiteRng`, ...). File names are the
  class name without the prefix in `snake_case` (`core/daily.gd`, `ui/tile_view.gd`).
- Members and functions internal to a class start with `_`. Virtual hooks that games override also start with `_` and
  are listed in the design; nothing else with `_` may be called from a game. Kit tests may call internal functions
  (for example `WhitePrecompute._run`, `WhiteDayScreen._insets_for`).
- A game reacts to screen events through the screen's signals (`level_shown`, `attempt_solved`, `progress_saved`,
  `refreshed`) or hooks, never by overriding internal functions such as `_refresh` or `_open_day`.
- Classes in `core/` extend `RefCounted` and mostly expose static functions; `WhiteAttempt`, `WhiteRng` and
  `WhitePuzzleStore` are instances.
- Look values of `WhiteTileView` (colours, sizes, timings) are public members with White Tally's values as defaults, so
  a game tunes its look in `_init()` without a kit release. New look values are added the same way, never as
  constants that a game cannot change.
- Kit code compiles without warnings under Godot's default warning settings (the host project uses the defaults).
  Intended integer divisions carry `@warning_ignore("integer_division")`.
- Kit code produces no engine error output on expected input, including invalid user input that it rejects (for
  example `WhiteDaily` checks the date parts itself before calling `Time`). `push_error` is only for programming
  errors: an unimplemented hook, an impossible `range_int` range, an invalid date passed to `WhiteDaily.number` or
  `add_days`, an unknown view step kind.
- A public function that rejects invalid input returns a defined value together with its `push_error` (ADR 0006): the
  first argument (`range_int`), 0 (`number`) or the input unchanged (`add_days`). When that value is also a valid
  result, the documentation says so and names the check a caller uses first (`WhiteDaily.is_date`).
- Documentation comments use `##` on the class and on public functions; ordinary comments use `#`. All comments and
  identifiers are in English.
- The kit contains no game-specific code, names or texts. Default texts are generic and exist in Dutch and English with
  the same keys. Optional keys that the screen reads only when a game defines them (`count_final`) are not in the
  defaults.
- Test and fixture scripts declare no `class_name`; they are loaded with `preload` or by path. The single exception is
  `WhiteTestRunner` (`tests/test_runner.gd`), which games extend.
- No credentials, keys or personal data in the repository.

## Determinism

- `core/` and `tools/` never use `RandomNumberGenerator` or the global random functions (`randi`, `randf`,
  `randomize`, `seed`); CI greps for them. Reproducible randomness comes only from `WhiteRng`. `ui/` uses randomness
  only for the random practice start; `ui/tile_view.gd` uses none.
- In `WhiteSeed` and `WhiteRng`, every intermediate value stays within int64 without overflow: 32-bit words are kept
  non-negative and masked with `0xFFFFFFFF`; 32 x 32-bit products are split into 16-bit halves; no left shift may reach
  the sign bit. Arguments from the caller that could overflow (a `range_int` span) are checked first.
- The output of `WhiteSeed` and `WhiteRng` for a given seed is frozen. Changing it is a MAJOR version, and the reference
  vectors in `tests/test_rng.gd` and `tools/reference/white_rng.py` change in the same commit.
- Rules code (in games) is deterministic and integer-based; the kit never compares states itself.
- Published puzzle data is never regenerated; new days are added with the precompute tool's `--merge`, which refuses to
  change an existing key.
- Puzzle data uses JSON integers for whole numbers and strings for integers of 2^53 or more; the merge turns whole
  floats back into integers (design 5.14).
- Debug screenshots are deterministic: the clock is frozen in `--shot` mode (design 14.2) and CI renders under `xvfb`
  with `opengl3` on a fixed 1920x1440 virtual screen.

## Records and saved data

- Record grammar: `z` undo, `r` restart, other lower-case letters reserved for the kit, move tokens of fixed width from
  `[A-Z0-9]` defined by the game. New kit actions get a new lower-case letter; the meaning of a letter never changes.
- The progress file format is stable; a change that old files cannot be read with is a MAJOR version and needs a
  migration in `WhiteProgress.sanitize`.

## Tests

- Run the kit tests locally with the host project (the script imports first):

```bash
tools/kit_host.sh            # creates build/host, imports, runs res://addons/potion/tests/run_kit_tests.tscn
```

- The runner prints `tests: N passed, M failed` and exits with code 1 on any failure. `--min-checks=N` makes it fail
  when fewer checks ran; a value that is not a non-negative integer fails the run before any test runs.
- Thresholds: the game template (`templates/ci.yml`) uses `--min-checks=522`, the check count of tag `v0.2.0`; kit CI
  (`.github/workflows/ci.yml`) uses 635 from the first commit of 0.3.0 and then the current count. A commit that adds
  kit checks raises the kit CI threshold to the new count in the same commit; the template follows at the next tag,
  because a game runs the kit tests of the tag it pins. The threshold is only lowered when checks are removed on
  purpose, with a changelog note. Check counts per moment: design 13.4 and 14.6.
- A GDScript runtime error or parse error during a run counts as a failed check (`FAIL: script error: ...`, ADR 0005);
  `push_error` does not. A test may therefore call kit functions that `push_error` on purpose, and a script error in a
  test is a finding, never something to work around in the runner.
- `check(ok, what)`: `what` describes the expected behaviour in plain words, so a failure message explains itself.
- Every public function and every screen hook and signal has at least one test; every acceptance criterion in the
  design has a test.
- Behaviour that depends on a process exit code or on command-line output (the precompute tool, the runner itself,
  the screenshot comparison, engine output of rejected input) is tested in a child Godot process
  (`OS.execute(OS.get_executable_path(), ...)`), not by calling `quit`.
- View input is tested by passing constructed `InputEventMouseButton`, `InputEventMouseMotion` and `InputEventKey`
  events to the view's `_gui_input` or `key_move` directly; no real window is needed.
- Tests that write files use names under `user://` starting with `potion_test_` and delete them afterwards; they
  never touch `user://progress.json`, because the kit tests also run inside games.
- Reference vectors: CI compares `tools/rng_vectors.gd` with `tools/reference/white_rng.py` line by line.

## Screenshots

- A game lists its debug screenshots in `tools/shots.txt` (design 14.5); CI runs them with
  `addons/potion/tools/shots.sh run . tools/shots.txt build/shots` and uploads them as artifact `shots`.
  Screenshots are never committed.
- Before a game updates its kit pin, compare its screenshots under both versions (needs `xvfb-run` and `godot` on the
  path, and a clean submodule):

```bash
addons/potion/tools/shots.sh before-after . tools/shots.txt v<old> v<new>
```

  Exit code 0 means every shot is pixel-identical. Otherwise the output names the differing shots with pixel count and
  bounding box, and `build/shots/diff/` shows the differing pixels in red. Expected differences are named in the kit
  changelog (for example the clock in shots with `--keys` from 0.3.0).

## Art assets (games, design 16, ADR 0010)

- Illustrations live in `art/<theme>/` (and `art/shared/`) as one cleaned SVG per element, named
  `piece_*`, `deco_*` or `frame_*` (`[a-z0-9_]+`), sized in base units, with their `.import` files committed.
- No `<filter>`, `<use>`, `href`, `<text>`, `<style>`, `class=` or `<image>` in any SVG under `art/` or in `icon.svg`;
  the game's `tests/test_art.gd` checks it.
- Import at `svg/scale` 3.0 (2.0 for decor above 256 base units) with mipmaps; no imported texture above 2048 px.
- Shadows, thickness, gloss, big planes and gradients are drawn with code from the theme's colour table.
- `sim/`, `data/` and generator tools never change in art work.
- Player choices (theme, numbers, motion) go to `user://settings.json` (`WhiteSettings` from 0.5.0), never into the
  progress file.
- `icon.svg` has the foreground marker `<!-- foreground -->` exactly once (design 16.7); platform icons are always
  rebuilt by the icon tools, never edited by hand.
- Each theme has a `boot` colour; splash, clear colour, launch screen and web page use the default theme's (16.13).
- Explanatory texts name things, not colours (16.14).
- Ambient animation is drawn only, deterministic, and off under `--shot` and with motion off (16.15).
- Shared logic goes into the kit; a game keeps rules, theme tables, texts and game-specific drawing (16.18).

## Branches and releases

- `develop` is the working branch; `main` is protected and updated through pull requests only; CI runs on pushes to
  both, on pull requests to `main` and on tags. This is the same model as the games.
- Semantic versions in `VERSION` and `WhiteKit.VERSION` (always equal; a test checks this). `CHANGELOG.md` has a
  section per version, newest first, with breaking changes marked. A new hook, signal or class is a MINOR version.
- A release is tagged `v<VERSION>` on the commit merged to `main`; CI on the tag checks that the tag matches
  `VERSION`. `v0.1.0`, `v0.2.0` and `v0.5.0` sit on `develop` commits; the pull request that brings them to `main` is therefore a
  merge commit (no squash, no rebase). Tags are never moved.
- Games pin a tag; their CI rejects any other submodule commit.
- Branch names: `feature/<description>`, `fix/<description>`, `chore/<description>`.
- Commit messages in English, imperative, short subject line.
- CI must be green before merging to `main` and before tagging.

## Using the kit in a game

```bash
git submodule add https://github.com/dm-utils/potion.git addons/potion
git -C addons/potion checkout v0.2.0      # v0.3.0 once released, for games that use WhiteTileView
git add .gitmodules addons/potion
```

- Clone a game with `git clone --recurse-submodules`, or run `git submodule update --init` after a plain clone.
- Export preset: add `addons/potion/tests/*,addons/potion/tools/*` to `exclude_filter`.
- CI: copy `templates/ci.yml` to `.github/workflows/ci.yml` and `templates/ios.yml` to `.github/workflows/ios.yml`;
  change only the header comment and the `env:` block (`GAME`, `MIN_CHECKS` the game's own check count; for iOS also
  `APP_NAME`, `APP_LABEL`, `BUNDLE_ID`, `ORIENTATIONS`). `tools/workflow_drift.sh`, run by `tools/check.sh` and by the
  CI step of the template, fails on any other difference and prints it as a unified diff against the template; it
  also fails when the `env:` block lacks a key of the template. A change a game needs goes into the template in a kit
  release.
- Local check: copy `templates/check.sh` (from 0.5.0) to `tools/check.sh`; `config/checks.tsv` in steef-ai has a row
  `white-<name>	test	flock -o -w 900 "$HOME/.cache/godot-white-<name>.lock" timeout 900 bash tools/check.sh`.
- Export tests (from 0.6.0): one `tests/platform_tests.gd` that calls `platform_checks.gd` `run_all` with the `app`
  dictionary (see the script header), the two icon scripts and the boot colour; no own preset checks.
- Level progress (from 0.7.0): a level game keeps its progress with `WhiteLevelProgress` in
  `user://level_progress.json` (`DEFAULT_PATH`), never in the `WhiteProgress` file `user://progress.json`
  (design 16.22).
- Shared tools (from 0.7.0): `tools/check.sh` and CI call `addons/potion/tools/` for `i18n_sync.py --ns <game id>`,
  `contact_sheet.py`, `check_budgets.py` (limits in the game's `tools/budgets.json`), `fetch_ci_shots.sh -R
  <owner/repo>` and `gen_sin_table.py`, from the game root; no own copies (design 16.24).
- Update: `git -C addons/potion fetch --tags && git -C addons/potion checkout v<new>`, copy the new templates and keep
  the `env:` block, run the game tests and the before/after screenshot comparison, commit
  `chore: update Potion to v<new>`.
- Untrusted dates (arguments, files) are checked with `WhiteDaily.is_date` before `number` or `add_days`.
- A grid game's board view extends `WhiteTileView` and sets its look in `_init()`; a game's screen returns 720 from
  `_max_content_width()` and true from `_use_safe_area()` unless its design says otherwise.
