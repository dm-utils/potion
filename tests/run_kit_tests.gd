extends WhiteTestRunner
## Kit tests: godot --headless --path <host> res://addons/potion/tests/run_kit_tests.tscn

const SUITES := [
	"res://addons/potion/tests/test_kit.gd",
	"res://addons/potion/tests/test_daily.gd",
	"res://addons/potion/tests/test_seed.gd",
	"res://addons/potion/tests/test_rng.gd",
	"res://addons/potion/tests/test_puzzle_store.gd",
	"res://addons/potion/tests/test_attempt.gd",
	"res://addons/potion/tests/test_progress.gd",
	"res://addons/potion/tests/test_text_format.gd",
	"res://addons/potion/tests/test_day_screen.gd",
	"res://addons/potion/tests/test_precompute.gd",
	"res://addons/potion/tests/test_independent.gd",
	"res://addons/potion/tests/test_edge.gd",
	"res://addons/potion/tests/test_precompute_edge.gd",
	"res://addons/potion/tests/test_release_020.gd",
	"res://addons/potion/tests/test_retest_020.gd",
	"res://addons/potion/tests/test_safe_area.gd",
	"res://addons/potion/tests/test_tile_view.gd",
	"res://addons/potion/tests/test_shots.gd",
	"res://addons/potion/tests/test_release_030.gd",
	"res://addons/potion/tests/test_independent_030.gd",
	"res://addons/potion/tests/test_progress_format_2.gd",
	"res://addons/potion/tests/test_release_050.gd",
	"res://addons/potion/tests/test_search.gd",
	"res://addons/potion/tests/test_search_oracle.gd",
	"res://addons/potion/tests/test_release_060.gd",
	"res://addons/potion/tests/test_independent_060.gd",
	"res://addons/potion/tests/test_release_061.gd",
	"res://addons/potion/tests/test_level_progress.gd",
]


func _run() -> void:
	for path in SUITES:
		var suite: Variant = load(path)
		if suite == null:
			check(false, "suite loads: " + path)
			continue
		await suite.new().run(check, self)
