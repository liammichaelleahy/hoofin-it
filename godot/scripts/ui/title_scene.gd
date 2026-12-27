extends Control
## The painted farm behind the title and the day cards (Dec 23): a sky, clouds that drift across, and
## Hollis' farm in front, at one of four times of day. The pictures are ui/art/title_<time>_*.png,
## made by blender/title_scene/. Shown at a whole number of screen pixels for each of theirs, and
## cropped evenly when the window isn't 16:9.

const Look := preload("res://scripts/ui/look.gd")
const SKY := {"day": Color("6fc3ea"), "night": Color("1d1f4a"), "dawn": Color("f6a98f"), "dusk": Color("e2704f")}

var time := "day"              # "day", "night", "dawn" or "dusk"
var t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_time(v: String) -> void:
	time = v
	_kept = {}
	queue_redraw()

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	t += dt
	queue_redraw()

var _kept := {}                # this time of day's pictures, kept loaded while they're on screen
func _tex(part: String) -> Texture2D:
	var path := "res://ui/art/title_%s_%s.png" % [time, part]
	if not _kept.has(path): _kept[path] = load(path) if ResourceLoader.exists(path) else null
	return _kept[path]

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SKY[time])
	var sky := _tex("sky")
	if sky == null: return
	var ui := get_window().content_scale_factor
	var k := ceilf(maxf(size.x / 640.0, size.y / 360.0) * ui - 0.02) / ui       # points for each picture pixel
	var full := Vector2(640, 360) * k
	var at := Vector2((size.x - full.x) * 0.5, (size.y - full.y) * 0.62).round()
	draw_texture_rect(sky, Rect2(at, full), false)
	var clouds := _tex("clouds")
	if clouds:
		var x := floorf(fmod(t * 2.2, 640.0)) * k                 # they drift one picture pixel at a time
		for i in [-1, 0]: draw_texture_rect(clouds, Rect2(at + Vector2(x + i * full.x, 0), full), false)
	draw_texture_rect(_tex("land"), Rect2(at, full), false)
