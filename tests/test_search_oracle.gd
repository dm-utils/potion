extends RefCounted
## WhiteSearch against the old game solvers (design 16.21, rule for identical results): the search loops of Press,
## Flip, Shift, Drift, Sum/Tally and Weight as they were at 0.5.0, on seeded random graphs with cycles, self loops and
## every cap from 1 up; each field compared with the options the game wrapper will pass

const TRIALS := 160
const BIG := 1 << 30
const WAYS := 1 << 40

var _check: Callable
var _rng := RandomNumberGenerator.new()
var _graph := {}
var _score := {}
# mismatches and the first one per oracle
var _bad := {}
var _first := {}
# how often each interesting path was hit, so the comparison is not vacuous
var _hits := {}


func run(check: Callable, _node: Node) -> void:
	_check = check
	_rng.seed = 60621
	for t in TRIALS:
		_new_graph()
		_press(t)
		_flip(t)
		_shift(t)
		_drift(t)
		_sum(t)
		_weight(t)
		_greedy(t)
	for name: String in ["press", "flip", "shift", "drift", "sum", "weight", "beam", "greedy"]:
		_check.call(_bad.get(name, 0) == 0, "search oracle %s: same fields as the old solver (%d off; first: %s)"
				% [name, _bad.get(name, 0), _first.get(name, "-")])
	for hit: String in ["press capped", "press found", "flip capped", "flip depth", "shift cap after goal",
			"shift ways > 1", "shift ways capped", "drift capped", "drift depth", "sum capped", "sum beam better",
			"sum table full", "sum exact", "weight none", "weight found", "greedy stuck", "greedy solved"]:
		_check.call(_hits.get(hit, 0) > 0, "search oracle covers: %s (%d)" % [hit, _hits.get(hit, 0)])


func _new_graph() -> void:
	_graph = {}
	_score = {}
	var n := _rng.randi_range(3, 22)
	for s in n:
		var moves: Array = [0, 1, 2, 3, 4, 5]
		var kids: Array = []
		while not moves.is_empty() and kids.size() < 4:
			var m: int = moves.pop_at(_rng.randi_range(0, moves.size() - 1))
			if _rng.randf() < 0.5:
				kids.append([m, _rng.randi_range(0, n - 1)])
		_graph[s] = kids
		_score[s] = 0 if _rng.randf() < 0.1 else _rng.randi_range(1, 6)


func _kids(s: int) -> Array:
	return _graph[s]


# a swipe or tilt that changes nothing is not a move (Shift, Drift)
func _moving(s: int) -> Array:
	return _graph[s].filter(func(k: Array) -> bool: return k[1] != s)


func _goal(s: int) -> bool:
	return _score[s] == 0


func _tiles(s: int) -> int:
	return _score[s]


func _hex(s: int) -> String:
	return "k%d" % s


func _same(name: String, t: int, opts: String, got: Dictionary, want: Dictionary) -> void:
	for f: String in want:
		if var_to_str(got.get(f)) != var_to_str(want[f]):
			_bad[name] = _bad.get(name, 0) + 1
			if not _first.has(name):
				_first[name] = "trial %d %s field %s: %s, old %s" % [t, opts, f, var_to_str(got.get(f)),
						var_to_str(want[f])]
			return


func _hit(name: String) -> void:
	_hits[name] = _hits.get(name, 0) + 1


# --- Press: expanded cap checked before each expansion, hex keys, dedupe before the goal test

func _press(t: int) -> void:
	for cap in [1, 2, 3, 4, 5, 7, 10, 200000]:
		var want := _old_press(0, cap)
		var got := WhiteSearch.bfs(0, _kids, _goal, {"max_states": cap, "count": "expanded", "key": _hex})
		_same("press", t, "cap %d" % cap, got, want)
		_hit("press capped" if want.capped else ("press found" if want.par > 0 else "press other"))


func _old_press(s: int, max_states: int) -> Dictionary:
	if _goal(s):
		return {"par": 0, "path": PackedInt32Array(), "capped": false}
	var parent := {_hex(s): ["", -1]}
	var front: Array = [s]
	var expanded := 0
	while not front.is_empty():
		var nxt: Array = []
		for cur: int in front:
			expanded += 1
			if expanded > max_states:
				return {"par": -1, "path": PackedInt32Array(), "capped": true}
			var ck := _hex(cur)
			for kid: Array in _kids(cur):
				var tk := _hex(kid[1])
				if parent.has(tk):
					continue
				parent[tk] = [ck, kid[0]]
				if _goal(kid[1]):
					var rev := PackedInt32Array()
					var k := tk
					while parent[k][1] >= 0:
						rev.append(parent[k][1])
						k = parent[k][0]
					rev.reverse()
					return {"par": rev.size(), "path": rev, "capped": false}
				nxt.append(kid[1])
		front = nxt
	return {"par": -1, "path": PackedInt32Array(), "capped": false}


# --- Flip: seen cap checked after each expansion, max_depth, int keys

func _flip(t: int) -> void:
	for depth in [0, 1, 2, 3, 7]:
		for cap in [1, 2, 3, 5, 8, 250000]:
			var want := _old_flip(0, depth, cap)
			var got := WhiteSearch.bfs(0, _kids, _goal, {"max_states": cap, "max_depth": depth,
					"key": func(s: int) -> int: return (1 << 32) | s})
			_same("flip", t, "depth %d cap %d" % [depth, cap], got, want)
			if want.par < 0 and got.capped:
				_hit("flip capped")
			elif want.par < 0 and _old_flip(0, 99, BIG).par > depth:
				_hit("flip depth")


func _old_flip(s: int, max_depth: int, max_nodes: int) -> Dictionary:
	if _goal(s):
		return {"par": 0, "path": PackedInt32Array()}
	var key := func(x: int) -> int: return (1 << 32) | x
	var parent := {key.call(s): [-1, -1]}
	var frontier: Array = [s]
	for d in range(1, max_depth + 1):
		var next: Array = []
		for st: int in frontier:
			var sk: int = key.call(st)
			for kid: Array in _kids(st):
				if _goal(kid[1]):
					var path := PackedInt32Array([kid[0]])
					var k := sk
					while parent[k][0] != -1:
						path.insert(0, parent[k][1])
						k = parent[k][0]
					return {"par": d, "path": path}
				var tk: int = key.call(kid[1])
				if not parent.has(tk):
					parent[tk] = [sk, kid[0]]
					next.append(kid[1])
			if parent.size() > max_nodes:
				return {"par": -1, "path": PackedInt32Array()}
		if next.is_empty():
			break
		frontier = next
	return {"par": -1, "path": PackedInt32Array()}


# --- Shift: count ways, seen cap also after the goal (cap_after_goal), no start test

func _shift(t: int) -> void:
	if _goal(0):
		return
	for ways_cap in [WAYS, 2]:
		for cap in [1, 2, 3, 4, 6, 9, 200000]:
			var want := _old_shift(0, cap, ways_cap)
			var got := WhiteSearch.bfs(0, _moving, _goal, {"max_states": cap, "count_ways": true,
					"cap_after_goal": true, "ways_cap": ways_cap})
			_same("shift", t, "cap %d ways_cap %d" % [cap, ways_cap], got, want)
			if want.par > 0 and want.solutions < _old_shift(0, BIG, WAYS).solutions:
				_hit("shift cap after goal" if ways_cap == WAYS else "shift ways capped")
			if want.solutions > 1 and ways_cap == WAYS:
				_hit("shift ways > 1")


func _old_shift(start: int, max_states: int, ways_cap: int) -> Dictionary:
	var dist := {start: 0}
	var ways := {start: 1}
	var parent := {}
	var frontier: Array = [start]
	var depth := 0
	var goal: Variant = null
	var goal_ways := 0
	var capped := false
	while not frontier.is_empty() and goal == null:
		var next: Array = []
		for s: int in frontier:
			var n_ways: int = ways[s]
			for kid: Array in _kids(s):
				var t: int = kid[1]
				if t == s:
					continue
				if _goal(t):
					goal_ways = mini(goal_ways + n_ways, ways_cap)
					if goal == null:
						goal = t
						parent[t] = [s, kid[0]]
					continue
				if not dist.has(t):
					dist[t] = depth + 1
					ways[t] = n_ways
					parent[t] = [s, kid[0]]
					next.append(t)
				elif dist[t] == depth + 1:
					ways[t] = mini(ways[t] + n_ways, ways_cap)
			if dist.size() > max_states:
				capped = true
				break
		if capped:
			break
		frontier = next
		depth += 1
	if goal == null:
		return {"par": -1, "solutions": 0, "path": PackedInt32Array(), "states": dist.size(), "capped": capped}
	var path := PackedInt32Array()
	var cur: Variant = goal
	while parent.has(cur):
		var p: Array = parent[cur]
		path.insert(0, p[1])
		cur = p[0]
	return {"par": path.size(), "solutions": goal_ways, "path": path, "states": dist.size(), "capped": false}


# --- Drift: count ways, max_depth, seen cap only while no goal

func _drift(t: int) -> void:
	for depth in [1, 2, 4, 12]:
		for cap in [1, 2, 3, 5, 8, 200000]:
			var want := _old_drift(0, depth, cap)
			var got := WhiteSearch.bfs(0, _moving, _goal, {"max_states": cap, "max_depth": depth, "count_ways": true})
			want.erase("exact")
			_same("drift", t, "depth %d cap %d" % [depth, cap], got, want)
			if want.capped:
				_hit("drift capped")
			elif want.par < 0 and _old_drift(0, 99, BIG).par > depth:
				_hit("drift depth")


func _old_drift(state: int, max_depth: int, max_states: int) -> Dictionary:
	if _goal(state):
		return {"par": 0, "exact": true, "solutions": 1, "path": PackedInt32Array(), "states": 1, "capped": false}
	var dist := {state: 0}
	var ways := {state: 1}
	var parent := {}
	var frontier: Array = [state]
	var depth := 0
	var goal_ways := 0
	var goal_parent: Array = []
	var capped := false
	while not frontier.is_empty() and depth < max_depth and goal_parent.is_empty() and not capped:
		var next: Array = []
		for s: int in frontier:
			var n_ways: int = ways[s]
			for kid: Array in _kids(s):
				var t: int = kid[1]
				if t == s:
					continue
				if _goal(t):
					goal_ways = mini(goal_ways + n_ways, WAYS)
					if goal_parent.is_empty():
						goal_parent = [s, kid[0]]
				elif not dist.has(t):
					dist[t] = depth + 1
					ways[t] = n_ways
					parent[t] = [s, kid[0]]
					next.append(t)
				elif dist[t] == depth + 1:
					ways[t] = mini(ways[t] + n_ways, WAYS)
			if goal_parent.is_empty() and dist.size() > max_states:
				capped = true
				break
		frontier = next
		depth += 1
	if goal_parent.is_empty():
		return {"par": -1, "exact": false, "solutions": 0, "path": PackedInt32Array(), "states": dist.size(),
				"capped": capped}
	var path := PackedInt32Array([goal_parent[1]])
	var cur: int = goal_parent[0]
	while parent.has(cur):
		var p: Array = parent[cur]
		path.insert(0, p[1])
		cur = p[0]
	return {"par": path.size(), "exact": true, "solutions": goal_ways, "path": path, "states": dist.size(),
			"capped": false}


# --- Sum and Tally: iterative deepening with table, children by tiles then code, "only empty at r == 1" left out
# of children (same result), beam fallback over the legal order

# children as Sum orders them: fewer tiles first, then ascending code
func _sum_kids(s: int) -> Array:
	var kids: Array = _kids(s).duplicate()
	kids.sort_custom(func(a: Array, b: Array) -> bool:
		return _tiles(a[1]) * 1024 + a[0] < _tiles(b[1]) * 1024 + b[0])
	return kids


func _sum(t: int) -> void:
	for n in [1, 3, 5, 7]:
		var upper := PackedInt32Array()
		for i in n:
			upper.append(90 + i)
		for table_max in [0, 1, 3, 4000000]:
			for max_exp in [1, 2, 4, 9, 30, 400]:
				var old := _OldSum.new(self, table_max)
				var want := old.solve(0, upper, max_exp)
				var got := WhiteSearch.iddfs(0, _sum_kids, _goal, upper, max_exp, {"table_max": table_max,
						"score": _tiles, "beam_children": _kids})
				_same("sum", t, "upper %d table %d max_exp %d" % [n, table_max, max_exp], got, want)
				if want.capped:
					_hit("sum capped")
				if not want.exact and want.par < n:
					_hit("sum beam better")
				if want.exact and want.par < n:
					_hit("sum exact")
				if table_max > 0 and old.table.size() == table_max and old.refused > 0:
					_hit("sum table full")
		var b := WhiteSearch.beam(0, _kids, _goal, _tiles, 2, n)
		_same("beam", t, "width 2 depth %d" % n, {"p": b}, {"p": _old_beam(0, 2, n)})


func _old_beam(state: int, width: int, max_depth: int) -> PackedInt32Array:
	var level: Array = [[state, PackedInt32Array()]]
	var seen := {state: true}
	for depth in max_depth:
		var next: Array = []
		for node: Array in level:
			for kid: Array in _kids(node[0]):
				var c: int = kid[1]
				if seen.has(c):
					continue
				seen[c] = true
				var p: PackedInt32Array = node[1].duplicate()
				p.append(kid[0])
				if _goal(c):
					return p
				next.append([c, p, _tiles(c), next.size()])
		if next.is_empty():
			break
		next.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or (a[2] == b[2] and a[3] < b[3]))
		level = next.slice(0, width)
	return PackedInt32Array()


# --- Weight: iterative deepening up to the stones left, no table, no cap; empty when nothing wins

func _weight(t: int) -> void:
	for stones in [1, 2, 4]:
		var want := _old_weight(0, stones)
		var dummy := PackedInt32Array()
		dummy.resize(stones + 1)
		dummy.fill(77)
		var r := WhiteSearch.iddfs(0, _kids, _goal, dummy, BIG, {"table_max": 0, "beam_width": 0})
		var got: PackedInt32Array = PackedInt32Array() if r.path == dummy else r.path
		_same("weight", t, "stones %d" % stones, {"path": got}, {"path": want})
		_hit("weight found" if not want.is_empty() else "weight none")


func _old_weight(s: int, stones: int) -> PackedInt32Array:
	if _goal(s):
		return PackedInt32Array()
	for depth in range(1, stones + 1):
		var path := PackedInt32Array()
		if _old_weight_dfs(s, depth, path):
			return path
	return PackedInt32Array()


func _old_weight_dfs(s: int, depth: int, path: PackedInt32Array) -> bool:
	if _goal(s):
		return true
	if depth == 0:
		return false
	for kid: Array in _kids(s):
		path.append(kid[0])
		if _old_weight_dfs(kid[1], depth - 1, path):
			return true
		path.remove_at(path.size() - 1)
	return false


# --- greedy of Sum, Tally and Drift: strict improvement in tiles, ties to the lowest code

func _greedy(t: int) -> void:
	var by_code := func(s: int) -> Array:
		var kids: Array = _kids(s).duplicate()
		kids.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		return kids
	for max_moves in [0, 1, 3, 20]:
		var want := _old_greedy(0, max_moves)
		var got := WhiteSearch.greedy(0, by_code, _goal, _tiles, max_moves)
		_same("greedy", t, "max_moves %d" % max_moves, got, want)
		_hit("greedy solved" if want.solved and want.moves > 0 else ("greedy stuck" if want.moves < max_moves else "-"))


func _old_greedy(state: int, max_moves: int) -> Dictionary:
	var s := state
	var path := PackedInt32Array()
	while not _goal(s) and path.size() < max_moves:
		var best_m := -1
		var best_s := s
		var best_n := _tiles(s)
		for m in 6:
			for kid: Array in _kids(s):
				if kid[0] == m and _tiles(kid[1]) < best_n:
					best_n = _tiles(kid[1])
					best_m = m
					best_s = kid[1]
		if best_m < 0:
			break
		path.append(best_m)
		s = best_s
	return {"solved": _goal(s), "moves": path.size(), "path": path}


# SumSolver of white-sum 0.5.0 on the test graph; TABLE_MAX made a parameter
class _OldSum extends RefCounted:
	var g: RefCounted
	var table := {}
	var table_max := 0
	var refused := 0
	var _expansions := 0
	var _max_expansions := 0
	var _capped := false
	var _line := PackedInt32Array()

	func _init(graph: RefCounted, t_max: int) -> void:
		g = graph
		table_max = t_max

	func solve(state: int, upper_path: PackedInt32Array, max_expansions: int) -> Dictionary:
		_max_expansions = max_expansions
		var upper := upper_path.size()
		var best := upper_path
		var exact := true
		for d in range(1, upper):
			_line = PackedInt32Array()
			if _dfs(state, d):
				best = _line
				break
			if _capped:
				exact = false
				break
		if not exact:
			var b: PackedInt32Array = g._old_beam(state, 200, upper - 1)
			if not b.is_empty() and b.size() < upper:
				best = b
		return {"par": best.size(), "exact": exact, "path": best, "expansions": _expansions, "capped": _capped}

	func _children(state: int, only_empty: bool) -> Array:
		var keys := PackedInt64Array()
		var by_code := {}
		for kid: Array in g._kids(state):
			var n: int = g._tiles(kid[1])
			if only_empty and n != 0:
				continue
			keys.append(n * 1024 + kid[0])
			by_code[kid[0]] = kid[1]
		keys.sort()
		var kids: Array = []
		for k in keys:
			var m := k & 1023
			kids.append([m, by_code[m]])
		return kids

	func _dfs(state: int, r: int) -> bool:
		if g._goal(state):
			return true
		if r == 0:
			return false
		if table.get(state, 0) >= r:
			return false
		if _expansions >= _max_expansions:
			_capped = true
			return false
		_expansions += 1
		for k: Array in _children(state, r == 1):
			_line.append(k[0])
			if _dfs(k[1], r - 1):
				return true
			_line.resize(_line.size() - 1)
			if _capped:
				return false
		if table.size() < table_max or table.has(state):
			table[state] = maxi(table.get(state, 0), r)
		else:
			refused += 1
		return false
