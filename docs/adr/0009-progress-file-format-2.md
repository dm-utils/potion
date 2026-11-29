# 0009 Progress file format 2

Date: 2026-11-29. Status: accepted. Built in kit 0.4.0 (design 5.8, 6.3, 15).

## Context
- Pulse ADR 0002 D5 (Pulse design §13.5, acceptance AC-S1 to AC-S6) decides why: from the first store build with a
  daily puzzle the app must keep the moment a level was solved, because it is the only part of a solve that cannot
  be reconstructed later. The record, the time and the day key are already stored and stay as they are.
- Kit 0.3.0 writes `{"lang", "days"}` without a version number. `sanitize` keeps only `record` and `time_ms` per
  entry and drops every other key; `WhiteDayScreen._store()` rebuilds each day's list from scratch.
- White Shift is the only game that saves solves today. Installed builds of it and of later games will read files
  written by newer builds once progress is shared between devices.

## Decisions
D1. **The file carries `"format": 2`; a file without `format` is format 1 and is read as before.** Reading does not
depend on the format: the same `sanitize` handles both, and a format-1 file simply has no `solved_at`. Nothing is
migrated or guessed. Every write gives format 2. A later format may only add keys, so that format-2 code can read it;
`sanitize` keeps a whole `format` above 2 as it is. A change that older code cannot read uses a new file name.
  Rejected: convert format-1 files on load (for example `solved_at` from the day key), because the day key says which
  set was played, not when, and a guessed moment is worse than none.
  Rejected: no format number, detect by keys, because the first incompatible change would then have no way to say so.

D2. **Each entry gets `solved_at`: unix time in whole seconds (UTC, device clock), written once by the move that
solves the level, absent while unsolved.** The day screen keeps one value per level next to `times`; later saves,
level switches, language changes and restarts of the app never change it. A level that is already solved on load
cannot receive one, so format-1 solves stay without it. It is never used to rank (Pulse ADR 0002 D2).
  Rejected: set `solved_at` at every save of a solved level, because the moment would move with each level switch.
  Rejected: milliseconds or an ISO text, because seconds are enough for the uses named in Pulse ADR 0002 D5 and an
  integer needs no parsing rules.

D3. **`sanitize` keeps unknown keys at the top level and inside an entry, and the day screen writes them back.**
Known keys are still checked and repaired as in 0.3.0; unknown values are copied unchanged. `_store()` updates the
saved entry of a level instead of replacing it (`WhiteProgress.merged`). So a later field such as `"rev": 2` survives
an older build, and a damaged file still never stops the game.
  Rejected: drop unknown keys as 0.3.0 does, because a build that does not know a field would delete it from a
  profile shared with a newer device.
  Rejected: keep unknown days or non-Array day values too, because the screen cannot use them and keeping damaged
  data would undo the robustness of 5.8.

## Consequences
- MINOR release 0.4.0. Files of 0.3.0 load unchanged; a 0.3.0 build reading a format-2 file still works but drops
  `solved_at` and unknown keys, so a game must not go back to an older kit once it has shipped 0.4.0.
- White Shift updates to 0.4.0 before its store build (AC-S6). White Tally, White Drift and White Sum need 0.4.0 from
  their first build with a daily puzzle.
- Unknown numbers come back from JSON as floats, so a whole number may be written as `2.0`; it is the same JSON value.
