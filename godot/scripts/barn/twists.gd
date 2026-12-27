extends RefCounted
## The mythical animals' own messes that change how you scrape (Liam, Dec 26: day 4 has to feel special,
## each mess coming off its own way). hoof.gd owns one of these and asks it about each point:
##
##   the unicorn's rainbow   six bands across the sole. Only one is loose at a time: red, then orange, then
##                           yellow... Finish one and it bursts, plays the next note, and frees the next.
##   the minotaur's maze     stone walls stand in the dust. The pick can't cut them: follow the passages,
##                           and when a claw's passages are clear its walls come tumbling down. (The
##                           trident smashes straight through.)
##   the pegasus's cloud     it's too light to scrape: the pick pushes it along, off the edge of the hoof.
##
## The things that are stuck in or on the mud (arrows, mushrooms, barnacles) are in barn/stuck.gd.

const BANDS := 6
const BAND_NAMES := ["red", "orange", "yellow", "green", "blue", "violet"]
const BAND_COLS := [Color("f2606c"), Color("f79a4a"), Color("f8da55"), Color("70cf74"), Color("5aa8ee"), Color("b183ea")]
const BAND_DONE := 0.07       # a band counts as finished with this much of it left
const PITCH := 10             # the maze: one square and its wall, in grid points
const WALL_W := 3             # ...how thick a wall is
const MAZE_DONE := 0.18       # a claw's walls fall with this much of its passages left
const WALL := 2               # what hoof.blocked holds at a wall (1 is a stuck thing)

var hoof: Node3D
var events := []              # what just happened, for barn.gd to show: {kind, n, at: [grid points]}
var band := PackedByteArray() # which band each point is in
var band_now := 0
var band_start := []
var band_left := []
var area := PackedInt32Array()    # the maze: which claw's passages (1, 2...) or walls (-1, -2...) a point is in; 0 neither
var halls := {}               # claw -> passage points at the start
var halls_left := {}
var cloud_left := 0
var push := Vector2.ZERO      # which way the pick is going (the cloud goes with it)


func _init(h: Node3D) -> void:
	hoof = h

## A fresh hoof's mud is laid: work out the bands or build the maze
func setup() -> void:
	events.clear()
	band_now = 0; band_start = []; band_left = []; halls = {}; halls_left = {}
	push = Vector2.ZERO
	cloud_left = 0
	if hoof.stack[0] == "cloud": _count_cloud()
	if hoof.stack.has("rainbow"): _lay_bands()
	if hoof.stack.has("stonedust"): _build_maze()


# ---------- the rainbow ----------

func _lay_bands() -> void:
	var n: int = hoof.N * hoof.N
	band.resize(n)
	for b in BANDS: band_left.append(0)
	for k in n:
		var p := Vector2(hoof.vpx(k % hoof.N), hoof.vpy(k / hoof.N))
		var r := p.distance_to(Vector2(150, 300)) + sin(p.x * 0.06) * 3.0
		band[k] = clampi(int((262.0 - r) / 224.0 * BANDS), 0, BANDS - 1)
		if hoof.inside[k] and _is_rainbow(k): band_left[band[k]] += 1
	band_start = band_left.duplicate()
	while band_now < BANDS and band_left[band_now] == 0: band_now += 1

func _is_rainbow(k: int) -> bool:
	return hoof.layers[k] > 0 and hoof.mat_at(hoof.layers[k]) == "rainbow"

## Whether the crust at this point is still held down by the band before it
func held(k: int) -> bool:
	return band[k] != band_now

func band_color(k: int) -> Color:
	return BAND_COLS[band[k]]

func _check_band() -> void:
	if band_now >= BANDS or band_left[band_now] > band_start[band_now] * BAND_DONE: return
	var at := []
	for k in hoof.N * hoof.N:
		if band[k] != band_now or not hoof.inside[k] or hoof.blocked[k] or not _is_rainbow(k): continue
		while _is_rainbow(k): hoof.layers[k] -= 1
		if hoof.layers[k] == 0: hoof.mud -= 1
	for k in hoof.N * hoof.N:
		if band[k] == band_now and hoof.inside[k] and k % 23 == 0: at.append(k)
	events.append({"kind": "band", "n": band_now, "at": at})
	band_now += 1
	while band_now < BANDS and band_left[band_now] == 0: band_now += 1
	hoof.refresh_all()


# ---------- the maze ----------

## A maze on each claw: squares of the grid, joined up by a random walk; the walls are what's between
## the squares that weren't joined. Bits of sole too small for a square are plain dust.
func _build_maze() -> void:
	var N: int = hoof.N
	area.resize(N * N); area.fill(0)
	var cells := {}                  # Vector2i -> claw number
	var W: int = N / PITCH + 1
	for y in W:
		for x in W:
			var ci: int = x * PITCH + WALL_W + (PITCH - WALL_W) / 2; var cj: int = y * PITCH + WALL_W + (PITCH - WALL_W) / 2
			if ci < N and cj < N and hoof.inside[cj * N + ci] and not hoof.edge[cj * N + ci]: cells[Vector2i(x, y)] = 0
	var open := {}                   # "square, square" pairs with no wall between them
	var claw := 0
	for c0 in cells.keys():
		if cells[c0] != 0: continue
		claw += 1
		cells[c0] = claw
		var trail := [c0]
		while not trail.is_empty():
			var c: Vector2i = trail[-1]
			var next := []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if cells.get(c + d, -1) == 0: next.append(c + d)
			if next.is_empty(): trail.pop_back(); continue
			var to: Vector2i = next.pick_random()
			cells[to] = claw
			open[[c, to]] = true; open[[to, c]] = true
			trail.append(to)
	for k in N * N:
		if not hoof.inside[k]: continue
		var i := k % N; var j := k / N
		var c := Vector2i(i / PITCH, j / PITCH)
		var in_x := i % PITCH < WALL_W; var in_y := j % PITCH < WALL_W
		var left := Vector2i(c.x - 1, c.y); var up := Vector2i(c.x, c.y - 1); var corner := Vector2i(c.x - 1, c.y - 1)
		var wall := false
		var n: int = cells.get(c, 0)
		if in_x and in_y:
			n = maxi(maxi(n, cells.get(left, 0)), maxi(cells.get(up, 0), cells.get(corner, 0)))
			wall = n > 0
		elif in_x:
			n = maxi(n, cells.get(left, 0))
			wall = n > 0 and not open.has([c, left])       # (the outside of the maze is walled too)
		elif in_y:
			n = maxi(n, cells.get(up, 0))
			wall = n > 0 and not open.has([c, up])
		if n == 0: continue
		area[k] = -n if wall else n
		var full: int = hoof.stack.size()
		if wall:
			hoof.layers[k] = full
			hoof.blocked[k] = WALL
		else:
			hoof.layers[k] = maxi(hoof.layers[k], 2)       # dust all along every passage
			halls[n] = halls.get(n, 0) + 1
	halls_left = halls.duplicate()

func walls_left() -> bool:
	return not halls_left.is_empty()

func _check_maze() -> void:
	for n in halls_left.keys():
		if halls_left[n] <= halls[n] * MAZE_DONE: tumble(n)

## One claw's walls fall: what's left of them, and of the dust, is a thin layer of packed mud
func tumble(n: int) -> void:
	var at := []
	for k in hoof.N * hoof.N:
		if absi(area[k]) != n: continue
		if area[k] < 0:
			if hoof.blocked[k] == WALL: hoof.blocked[k] = 0
			if k % 17 == 0: at.append(k)
		if hoof.layers[k] > 1: hoof.layers[k] = 1
	halls_left.erase(n)
	events.append({"kind": "walls", "n": n, "at": at})
	hoof.refresh_all()

func tumble_all() -> void:
	for n in halls_left.keys(): tumble(n)


# ---------- the cloud ----------

func _count_cloud() -> void:
	cloud_left = 0
	for k in hoof.N * hoof.N:
		if hoof.layers[k] > 0 and hoof.mat_at(hoof.layers[k]) == "cloud": cloud_left += 1

## A puff the pick has lifted at point k goes to the next point ahead that has room for it. Off the edge
## of the hoof, or onto a bare patch, it's gone.
func shove(k: int, r: float) -> void:
	if push == Vector2.ZERO or randf() < 0.22: return          # some of it just melts away
	var N: int = hoof.N
	var p := Vector2(k % N, k / N)
	for s in 5:
		var t := p + push * (r * 1.1 + s * 2.5) + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		var i := roundi(t.x); var j := roundi(t.y)
		if i < 0 or j < 0 or i >= N or j >= N or not hoof.inside[j * N + i]: return
		var q := j * N + i
		var L: int = hoof.layers[q]
		if L == 0: return
		if hoof.blocked[q] or L >= hoof.stack.size() or hoof.mat_at(L + 1) != "cloud": continue
		hoof.layers[q] = L + 1
		hoof.vertex_look(q)
		return


# ---------- what the scraping did ----------

## A layer of this material came off at point k (n: how many layers)
func took(k: int, material: String) -> void:
	if material == "rainbow" and not band_left.is_empty() and not _is_rainbow(k): band_left[band[k]] -= 1
	elif material == "stonedust" and area[k] > 0 and hoof.layers[k] <= 1 and halls_left.has(area[k]): halls_left[area[k]] -= 1

## After a stroke: has a band or a claw's maze been finished?
func check() -> void:
	if not band_left.is_empty(): _check_band()
	if not halls_left.is_empty(): _check_maze()
	if cloud_left > 0: _count_cloud()
