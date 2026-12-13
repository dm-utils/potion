extends RefCounted
## WhiteSearch on small graphs (design 16.21): states are ints, a graph maps a state to its [move, next] pairs

const LINE := {0: [[10, 1]], 1: [[11, 2]], 2: [[12, 3]], 3: [[13, 4]], 4: [[14, 5]]}
# two routes merge in 3 before the goal 4; a second goal route from 1
const DIAMOND := {0: [[0, 1], [1, 2]], 1: [[2, 3]], 2: [[3, 3]], 3: [[4, 4]]}
# goal 9 found while expanding 1; 1 and 2 both reach it, 1 also adds 5 and 6
const WIDE := {0: [[0, 1], [1, 2]], 1: [[2, 9], [3, 5], [4, 6]], 2: [[5, 9]]}

var _check: Callable


func run(check: Callable, _node: Node) -> void:
	_check = check
	_bfs_basics()
	_bfs_caps()
	_iddfs()
	_beam_and_greedy()
	_repeatable()


func _kids(graph: Dictionary) -> Callable:
	return func(s: Variant) -> Array: return graph.get(s, [])


func _goal(g: Variant) -> Callable:
	return func(s: Variant) -> bool: return s == g


func _bfs_basics() -> void:
	var r := WhiteSearch.bfs(0, _kids(LINE), _goal(5))
	_check.call(r.par == 5 and r.path == PackedInt32Array([10, 11, 12, 13, 14]), "bfs line: par 5 and the path")
	_check.call(r.solutions == 1 and r.states == 5 and not r.capped, "bfs line: one solution, goal not stored")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(0))
	_check.call(r.par == 0 and r.path.is_empty() and r.solutions == 1 and r.states == 1, "bfs start is goal: par 0")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(7))
	_check.call(r.par == -1 and r.path.is_empty() and r.solutions == 0 and not r.capped,
			"bfs unreachable goal: par -1, not capped")
	r = WhiteSearch.bfs(0, _kids(DIAMOND), _goal(4), {"count_ways": true})
	_check.call(r.par == 3 and r.solutions == 2 and r.path == PackedInt32Array([0, 2, 4]),
			"bfs diamond: two shortest ways, path through the first child")
	r = WhiteSearch.bfs(0, _kids(DIAMOND), _goal(4))
	_check.call(r.solutions == 1, "bfs diamond without count_ways: stops at the first goal")
	r = WhiteSearch.bfs(0, _kids(DIAMOND), _goal(4), {"count_ways": true, "ways_cap": 1})
	_check.call(r.solutions == 1 and r.par == 3, "bfs ways_cap caps the count")
	r = WhiteSearch.bfs(0, _kids(WIDE), _goal(9), {"count_ways": true})
	_check.call(r.par == 2 and r.solutions == 2 and r.path == PackedInt32Array([0, 2]) and r.states == 5,
			"bfs counts goal ways over the whole goal level")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(3), {"max_depth": 2})
	_check.call(r.par == -1 and not r.capped, "bfs max_depth below par: -1, not capped")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(3), {"max_depth": 3})
	_check.call(r.par == 3, "bfs max_depth equal to par finds it")
	var arr_kids := func(s: Array) -> Array: return [[1, [s[0] + 1, "x"]], [2, [s[0] + 1, "y"]]] if s[0] < 3 else []
	var by_first := func(s: Array) -> int: return s[0]
	r = WhiteSearch.bfs([0, "x"], arr_kids, func(s: Array) -> bool: return s[0] == 3, {"key": by_first})
	_check.call(r.par == 3 and r.states == 3 and r.path == PackedInt32Array([1, 1, 1]),
			"bfs key function merges states with the same key")


func _bfs_caps() -> void:
	# goal 5 is generated while expanding 4: seen holds 0..4 (5 states) after expanding 3, 5 expansions in all
	var r := WhiteSearch.bfs(0, _kids(LINE), _goal(5), {"max_states": 5})
	_check.call(r.par == 5 and not r.capped, "bfs seen cap equal to the states needed: found")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(5), {"max_states": 4})
	_check.call(r.par == -1 and r.capped and r.path.is_empty(), "bfs seen cap one below: capped, par -1")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(5), {"max_states": 5, "count": "expanded"})
	_check.call(r.par == 5 and not r.capped, "bfs expanded cap equal to the expansions needed: found")
	r = WhiteSearch.bfs(0, _kids(LINE), _goal(5), {"max_states": 4, "count": "expanded"})
	_check.call(r.par == -1 and r.capped, "bfs expanded cap one below: capped, par -1")
	r = WhiteSearch.bfs(0, _kids(WIDE), _goal(9), {"count_ways": true, "max_states": 4})
	_check.call(r.par == 2 and r.solutions == 2 and not r.capped, "bfs seen cap after a goal: level still counted")
	r = WhiteSearch.bfs(0, _kids(WIDE), _goal(9), {"count_ways": true, "max_states": 4, "cap_after_goal": true})
	_check.call(r.par == 2 and r.solutions == 1 and not r.capped,
			"bfs cap_after_goal: counting stops at the cap, result not capped")


# grid 0..3 x 0..3, moves +x (0) and +y (1); many transpositions
func _grid_kids() -> Callable:
	return func(s: Vector2i) -> Array:
		var out: Array = []
		if s.x < 3:
			out.append([0, s + Vector2i(1, 0)])
		if s.y < 3:
			out.append([1, s + Vector2i(0, 1)])
		return out


func _iddfs() -> void:
	var upper := PackedInt32Array([9, 9, 9, 9, 9, 9, 9])
	var r := WhiteSearch.iddfs(0, _kids(LINE), _goal(3), upper, 1000)
	_check.call(r.par == 3 and r.exact and r.path == PackedInt32Array([10, 11, 12]) and not r.capped,
			"iddfs line: par 3 exact")
	r = WhiteSearch.iddfs(0, _kids(LINE), _goal(0), upper, 1000)
	_check.call(r.par == 0 and r.exact and r.path.is_empty(), "iddfs start is goal: par 0")
	r = WhiteSearch.iddfs(0, _kids(LINE), _goal(7), upper, 1000)
	_check.call(r.par == 7 and r.exact and r.path == upper, "iddfs nothing shorter: the upper path")
	var goal := _goal(Vector2i(3, 3))
	var full := WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), goal, upper, 100000)
	var none := WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), goal, upper, 100000, {"table_max": 0})
	var one := WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), goal, upper, 100000, {"table_max": 1})
	_check.call(full.par == 6 and none.par == 6 and one.par == 6 and full.exact and none.exact and one.exact,
			"iddfs grid: par 6 with a full, a one-entry and no table")
	# one entry: only the start is stored (and raised each depth), which never prunes
	_check.call(full.expansions < none.expansions and one.expansions == none.expansions,
			"iddfs table full: no new entries, the stored one still updated (%d < %d == %d)"
			% [full.expansions, one.expansions, none.expansions])
	var dist := func(s: Vector2i) -> int: return 6 - s.x - s.y
	r = WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), goal, upper, 5, {"score": dist})
	_check.call(r.capped and not r.exact and r.expansions == 5 and r.par == 6 and r.path.size() == 6,
			"iddfs capped exactly at max_expansions: beam fallback finds par 6")
	r = WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), goal, upper, 5, {"score": dist, "beam_width": 0})
	_check.call(r.capped and not r.exact and r.par == 7 and r.path == upper, "iddfs capped without beam: upper path")


func _beam_and_greedy() -> void:
	# 0 -> 1 (score 5) and 2 (score 5): tie kept in discovery order, width 1 keeps 1, which is a dead end
	var g := {0: [[0, 1], [1, 2]], 2: [[2, 3]]}
	var score := func(s: int) -> int: return 0 if s == 3 else 5
	var b := WhiteSearch.beam(0, _kids(g), _goal(3), score, 1, 5)
	_check.call(b.is_empty(), "beam width 1: ties in discovery order, dead end gives empty")
	b = WhiteSearch.beam(0, _kids(g), _goal(3), score, 2, 5)
	_check.call(b == PackedInt32Array([1, 2]), "beam width 2 finds the path")
	b = WhiteSearch.beam(0, _kids(g), _goal(3), score, 2, 1)
	_check.call(b.is_empty(), "beam stops at max_depth")
	# scores: 0:9, 1:7, 2:7, 3:4, 4:4 (stuck)
	var sc := {0: 9, 1: 7, 2: 7, 3: 4, 4: 4}
	var h := {0: [[5, 1], [1, 2]], 1: [[3, 3]], 3: [[0, 4]]}
	var gr := WhiteSearch.greedy(0, _kids(h), _goal(-1), func(s: int) -> int: return sc[s], 10)
	_check.call(gr.path == PackedInt32Array([5, 3]) and gr.moves == 2 and not gr.solved,
			"greedy: tie keeps the first child, stops when nothing improves")
	gr = WhiteSearch.greedy(0, _kids(h), _goal(3), func(s: int) -> int: return sc[s], 1)
	_check.call(gr.moves == 1 and not gr.solved, "greedy stops at max_moves")
	gr = WhiteSearch.greedy(0, _kids(h), _goal(3), func(s: int) -> int: return sc[s], 10)
	_check.call(gr.solved and gr.path == PackedInt32Array([5, 3]), "greedy stops at the goal")


func _repeatable() -> void:
	var upper := PackedInt32Array([9, 9, 9, 9, 9, 9, 9])
	var a := WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), _goal(Vector2i(3, 3)), upper, 100000)
	var b := WhiteSearch.iddfs(Vector2i.ZERO, _grid_kids(), _goal(Vector2i(3, 3)), upper, 100000)
	_check.call(var_to_str(a) == var_to_str(b), "iddfs: two runs give the same result")
	var c := WhiteSearch.bfs(0, _kids(DIAMOND), _goal(4), {"count_ways": true})
	var d := WhiteSearch.bfs(0, _kids(DIAMOND), _goal(4), {"count_ways": true})
	_check.call(var_to_str(c) == var_to_str(d), "bfs: two runs give the same result")
