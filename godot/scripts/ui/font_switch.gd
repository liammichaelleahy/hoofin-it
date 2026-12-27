extends Node
## The game's lettering: evens out the text sizes for the fonts Liam picked (set G in look.gd, Dec 26:
## Hoofin' slab with the plain body font, no effects). It goes over every label and button as it
## appears, because those fonts only look sharp at certain sizes. main.gd makes one of these.

const Look := preload("res://scripts/ui/look.gd")

# the text-size settings a control can have, and which font each one goes with
const SIZES := {"font_size": "font", "normal_font_size": "normal_font", "bold_font_size": "bold_font"}

var pending: Array = []             # controls that just appeared, seen to at the end of the frame


func _ready() -> void:
	Look.use_font_set(Look.PAINTED_FONTS)
	get_tree().node_added.connect(_on_added)
	_walk(get_tree().root)

func _walk(n: Node) -> void:
	if n is Control: touch(n)
	for c in n.get_children(): _walk(c)


# ---------- going over the labels ----------

## A control just appeared: see to it at the end of the frame, once the code that made it has
## set its size and colours
func _on_added(n: Node) -> void:
	if not (n is Control): return
	if pending.is_empty(): _flush.call_deferred()
	pending.append(n)

func _flush() -> void:
	var list := pending
	pending = []
	for n in list:
		if is_instance_valid(n): touch(n)

## Bring one control in line with the fonts: its text sizes scaled for them. Controls that don't use the game's fonts are left alone.
func touch(c: Control) -> void:
	for sz in SIZES:
		var fname: String = SIZES[sz]
		if not c.has_theme_font_override(fname): continue
		# the font the code asked for (a set with "steps", like G, puts another in its place)
		var font := c.get_theme_font(fname)
		if Look.is_step_font(font): font = c.get_meta("fs_font_" + fname, font)
		var r := Look.role_of(font)
		if r == "": continue
		if not c.has_theme_font_size_override(sz): continue
		# remember the size the code asked for; if the code has changed it since, that's the new one
		var now := c.get_theme_font_size(sz)
		var base: int = c.get_meta("fs_base_" + sz, now)
		if now != c.get_meta("fs_size_" + sz, now): base = now
		var ft := Look.fit(r, base)
		c.set_meta("fs_font_" + fname, font)
		c.set_meta("fs_base_" + sz, base)
		c.set_meta("fs_size_" + sz, ft[1])
		var use: Font = ft[0] if ft[0] else font
		if use != c.get_theme_font(fname): c.add_theme_font_override(fname, use)
		if ft[1] != now: c.add_theme_font_size_override(sz, ft[1])
