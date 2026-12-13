class_name WhiteSearch
extends RefCounted
## Par search shared by the games (design 16.21): breadth-first, iterative deepening, beam and greedy. A game gives
## its moves as children: Callable(state) -> Array of [move: int, next state], in the order it wants them tried, and
## is_goal: Callable(state) -> bool. Limits are counts, never time. No state is kept between calls.


## Fewest moves by breadth-first search; the goal test runs when a state is generated, goal states are never stored.
## opts: max_states (200000), count ("seen": distinct states stored, checked after each expansion; "expanded":
## states expanded, checked before each expansion), max_depth (-1 = none), count_ways (false: stop at the first
## goal; true: finish the goal level and count shortest solutions), ways_cap (1 << 40), cap_after_goal (false; true:
## the "seen" cap also stops counting once a goal is found), key (Callable(state) -> dict key, or null = the state).
## {par (-1 none), path, solutions, states (distinct states stored), capped}; capped only when no goal was found.
static func bfs(start: Variant, children: Callable, is_goal: Callable, opts := {}) -> Dictionary:
	if is_goal.call(start):
		return {"par": 0, "path": PackedInt32Array(), "solutions": 1, "states": 1, "capped": false}
	var max_states: int = opts.get("max_states", 200000)
	var by_expanded: bool = opts.get("count", "seen") == "expanded"
	var max_depth: int = opts.get("max_depth", -1)
	var count_ways: bool = opts.get("count_ways", false)
	var ways_cap: int = opts.get("ways_cap", 1 << 40)
	var cap_after_goal: bool = opts.get("cap_after_goal", false)
	var key_fn: Variant = opts.get("key")
	var keyed := key_fn is Callable
	var k0: Variant = key_fn.call(start) if keyed else start
	var dist := {k0: 0}
	var ways := {k0: 1}
	var parent := {}
	var frontier: Array = [start]
	var depth := 0
	var expanded := 0
	var goal_ways := 0
	var goal_parent: Array = []
	var capped := false
	while not frontier.is_empty() and (max_depth < 0 or depth < max_depth) and goal_parent.is_empty() \
			and not capped:
		var next: Array = []
		for s in frontier:
			if by_expanded:
				expanded += 1
				if expanded > max_states:
					capped = true
					break
			var sk: Variant = key_fn.call(s) if keyed else s
			var n_ways: int = ways[sk] if count_ways else 1
			for kid in children.call(s):
				var t: Variant = kid[1]
				if is_goal.call(t):
					goal_ways = mini(goal_ways + n_ways, ways_cap)
					if goal_parent.is_empty():
						goal_parent = [sk, kid[0]]
					if not count_ways:
						break
					continue
				var tk: Variant = key_fn.call(t) if keyed else t
				if not dist.has(tk):
					dist[tk] = depth + 1
					parent[tk] = [sk, kid[0]]
					next.append(t)
					if count_ways:
						ways[tk] = n_ways
				elif count_ways and dist[tk] == depth + 1:
					ways[tk] = mini(ways[tk] + n_ways, ways_cap)
			if not count_ways and not goal_parent.is_empty():
				break
			if not by_expanded and dist.size() > max_states and (goal_parent.is_empty() or cap_after_goal):
				capped = true
				break
		frontier = next
		depth += 1
	if goal_parent.is_empty():
		return {"par": -1, "path": PackedInt32Array(), "solutions": 0, "states": dist.size(), "capped": capped}
	var path := PackedInt32Array([goal_parent[1]])
	var cur: Variant = goal_parent[0]
	while parent.has(cur):
		var p: Array = parent[cur]
		path.append(p[1])
		cur = p[0]
	path.reverse()
	return {"par": path.size(), "path": path, "solutions": goal_ways, "states": dist.size(), "capped": false}


## Iterative deepening below upper.size() moves (upper: a known solution) with a transposition table keyed by the
## state. Stops deepening when max_expansions is reached; then exact is false and a beam fallback may improve the
## path. opts: table_max (4000000; 0 = no table), beam_width (200; 0 = no fallback), score (Callable(state) -> int,
## lower is closer; the fallback needs it), beam_children (Callable for the fallback; default children).
## {par, exact, path, expansions, capped}; nothing shorter found: upper itself.
static func iddfs(start: Variant, children: Callable, is_goal: Callable, upper: PackedInt32Array,
		max_expansions: int, opts := {}) -> Dictionary:
	var dfs := _Deepening.new(children, is_goal, max_expansions, opts.get("table_max", 4000000))
	var n := upper.size()
	var best := upper
	var exact := true
	for d in range(1, n):
		dfs.line = PackedInt32Array()
		if dfs.run(start, d):
			best = dfs.line
			break
		if dfs.capped:
			exact = false
			break
	var width: int = opts.get("beam_width", 200)
	var score: Variant = opts.get("score")
	if not exact and width > 0 and score is Callable:
		var b := beam(start, opts.get("beam_children", children), is_goal, score, width, n - 1)
		if not b.is_empty() and b.size() < n:
			best = b
	return {"par": best.size(), "exact": exact, "path": best, "expansions": dfs.expansions, "capped": dfs.capped}


## Breadth-first by depth keeping the width lowest-score distinct states, ties in discovery order (children order).
## Start is not tested. Empty array when nothing found within max_depth moves.
static func beam(start: Variant, children: Callable, is_goal: Callable, score: Callable, width: int,
		max_depth: int) -> PackedInt32Array:
	var level: Array = [[start, PackedInt32Array()]]
	var seen := {start: true}
	for depth in max_depth:
		var next: Array = []
		for node in level:
			for kid in children.call(node[0]):
				var c: Variant = kid[1]
				if seen.has(c):
					continue
				seen[c] = true
				var p: PackedInt32Array = node[1].duplicate()
				p.append(kid[0])
				if is_goal.call(c):
					return p
				next.append([c, p, score.call(c), next.size()])
		if next.is_empty():
			break
		next.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or (a[2] == b[2] and a[3] < b[3]))
		level = next.slice(0, width)
	return PackedInt32Array()


## Plays the child with the lowest score as long as it is below the current one (ties: first in children order);
## stops at the goal, when nothing improves or after max_moves. {solved, moves, path}
static func greedy(start: Variant, children: Callable, is_goal: Callable, score: Callable,
		max_moves: int) -> Dictionary:
	var s: Variant = start
	var path := PackedInt32Array()
	while not is_goal.call(s) and path.size() < max_moves:
		var best_n: int = score.call(s)
		var best_m := -1
		var best_s: Variant = s
		for kid in children.call(s):
			var n: int = score.call(kid[1])
			if n < best_n:
				best_n = n
				best_m = kid[0]
				best_s = kid[1]
		if best_m < 0:
			break
		path.append(best_m)
		s = best_s
	return {"solved": is_goal.call(s), "moves": path.size(), "path": path}


# depth-first state of one iddfs call
class _Deepening extends RefCounted:
	var children: Callable
	var is_goal: Callable
	var max_expansions: int
	var table_max: int
	var table := {}
	var expansions := 0
	var capped := false
	var line := PackedInt32Array()

	func _init(kids: Callable, goal: Callable, max_exp: int, t_max: int) -> void:
		children = kids
		is_goal = goal
		max_expansions = max_exp
		table_max = t_max

	# true when a line of at most r moves reaches the goal; the line is left in line
	func run(state: Variant, r: int) -> bool:
		if is_goal.call(state):
			return true
		if r == 0:
			return false
		if table.get(state, 0) >= r:
			return false
		if expansions >= max_expansions:
			capped = true
			return false
		expansions += 1
		for kid in children.call(state):
			line.append(kid[0])
			if run(kid[1], r - 1):
				return true
			line.resize(line.size() - 1)
			if capped:
				return false
		if table.size() < table_max or table.has(state):
			table[state] = maxi(table.get(state, 0), r)
		return false
