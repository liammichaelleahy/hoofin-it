extends Control
## The arrival moment: the first time a newly unlocked animal comes in (full game only), a
## spinning yellow sunburst shows it off with its name card. Liam chose C, the badge (Dec 1);
## A and B are kept so they can be flipped back to (keys 7 and 8):
##   A  big reveal       the barn dims, a big sunburst fills the screen behind a centred card;
##                       the clock stops until you click (or after a few seconds)
##   B  behind the hoof  the sunburst spins in the barn behind the hoof, a card at the top;
##                       you can keep working, it fades after a few seconds
##   C  badge            a small sunburst badge pops in at the top with the name, then fades
## Testing: in the barn, U replays the moment for the animal that's up; 7, 8, 9 switch to A, B, C.
## Triggered by Game.animal_arrived (the barn emits it; see barn.gd new_hoof).

const Look := preload("res://scripts/ui/look.gd")

static var look := 2           # C, the badge
const LOOKS := ["A · big reveal", "B · behind the hoof", "C · badge"]

# The rays: alternating bright wedges that turn slowly, fading out from a warm glow in the middle
const RAYS := """
uniform float rays = 14.0;
uniform float spin = 0.03;
uniform float strength = 1.0;
uniform vec4 col_a : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform vec4 col_b : source_color = vec4(1.0, 0.93, 0.6, 1.0);
uniform float blocks = 0.0;       // painted pixels: this many squares across (0 = smooth)
vec4 sunburst(vec2 uv, float time) {
	if (blocks > 0.0) {
		uv = (floor(uv * blocks) + 0.5) / blocks;
		time = floor(time * 12.0) / 12.0;         // and it turns in steps, like an old game
	}
	vec2 p = uv - 0.5;
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x) / 6.2831853 + time * spin;
	float band = fract(a * rays);
	float ray = smoothstep(0.0, 0.05, band) * (1.0 - smoothstep(0.45, 0.5, band));
	float fade = 1.0 - smoothstep(0.2, 1.0, r);
	float glow = 1.0 - smoothstep(0.0, 0.5, r);
	vec3 c = mix(col_a.rgb, col_b.rgb, glow);
	float al = max(ray * fade * 0.85, glow * 0.75);
	if (blocks > 0.0) {
		// see-through by dots instead of by blending
		ivec2 b = ivec2(uv * blocks) % 4;
		float t = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0)[b.y * 4 + b.x];
		al = step((t + 0.5) / 16.0, max(ray * fade * 1.5, glow * 1.3));
		c = mix(col_a.rgb, col_b.rgb, step(0.55, glow + (t / 16.0 - 0.5) * 0.3));
	}
	return vec4(c, al * strength);
}
"""
const RAYS_2D := "shader_type canvas_item;\n" + RAYS + """
void fragment() { COLOR = sunburst(UV, TIME); }
"""
const RAYS_3D := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never;\n" + RAYS + """
void fragment() { vec4 s = sunburst(UV, TIME); ALBEDO = s.rgb; ALPHA = s.a; }
"""

var t := -1.0                 # seconds since the moment started (-1 = nothing showing)
var dur := 4.0                # how long it stays
var blocking := false         # A stops the clock and waits for a click
var paused_before := false
var pop: Control              # the part that pops in (scaled)
var rays3d: MeshInstance3D    # B's sunburst in the barn
var last := -1                # the animal last shown (for the U replay)
var last_at := Vector3.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	Game.animal_arrived.connect(show_arrival)


## Show the moment for ANIMALS[index]; at = where the hoof sits in the barn (for look B)
func show_arrival(index: int, at: Vector3) -> void:
	_finish()
	last = index; last_at = at
	var a: Dictionary = Game.ANIMALS[index]
	visible = true
	modulate.a = 1.0
	t = 0.0
	match look:
		0:
			blocking = true
			dur = 5.0
			mouse_filter = Control.MOUSE_FILTER_STOP
			paused_before = Game.paused
			Game.paused = true
			var dim := ColorRect.new()
			dim.color = Color(0, 0, 0, 0.55)
			dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(dim)
			pop = _centered(Vector2(1100, 1100))
			pop.add_child(_burst(Vector2(1100, 1100), 1.0))
			var card := _card(a, 58)
			pop.add_child(card)
			_center_in(card, pop)
		1:
			blocking = false
			dur = 4.0
			_rays_in_barn(at)
			pop = _top(Vector2(420, 150), 70)
			var card := _card(a, 34)
			pop.add_child(card)
			_center_in(card, pop)
		_:
			blocking = false
			dur = 3.5
			pop = _top(Vector2(400, 400), -90)
			pop.add_child(_burst(Vector2(400, 400), 1.0))
			var card := _card(a, 28)
			pop.add_child(card)
			_center_in(card, pop)
	pop.pivot_offset = pop.size / 2.0
	pop.scale = Vector2(0.4, 0.4)


func _process(dt: float) -> void:
	if t < 0.0: return
	if not blocking and Game.paused: return       # the pause menu or tool shed holds it
	t += dt
	# pop in with a little overshoot, then sit still
	var k := clampf(t / 0.45, 0.0, 1.0)
	var back := 1.0 + 2.2 * pow(k - 1.0, 3) + 1.2 * pow(k - 1.0, 2)
	if is_instance_valid(pop): pop.scale = Vector2.ONE * lerpf(0.4, 1.0, back)
	# fade out at the end
	var out := clampf((dur - t) / 0.5, 0.0, 1.0)
	modulate.a = out
	if is_instance_valid(rays3d):
		(rays3d.material_override as ShaderMaterial).set_shader_parameter("strength", minf(k * 1.5, 1.0) * out)
		var cam := get_viewport().get_camera_3d()
		if cam: rays3d.look_at(cam.global_position)
	if t >= dur: _finish()

func _gui_input(e: InputEvent) -> void:
	if blocking and t > 0.6 and e is InputEventMouseButton and e.pressed:
		t = maxf(t, dur - 0.5)      # click: fade out now
		accept_event()

## Testing: U replays the moment for the animal that's up; 7, 8, 9 switch looks and replay
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed) or Game.scene != "barn": return
	var k: int = e.keycode - KEY_7
	if k >= 0 and k < LOOKS.size(): look = k
	elif e.keycode != KEY_U: return
	var cam := get_viewport().get_camera_3d()
	var at: Vector3 = last_at
	if last < 0 and cam:
		var hoof: Node3D = cam.get_parent().get("hoof")
		if hoof: at = hoof.get_parent().to_global(Vector3.ZERO)
	show_arrival(Game.horse, at)
	get_viewport().set_input_as_handled()

func _finish() -> void:
	if blocking: Game.paused = paused_before
	blocking = false
	t = -1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if is_instance_valid(rays3d): rays3d.queue_free()
	rays3d = null
	pop = null
	visible = false


# ---------- pieces ----------

## The paper name card: "New arrival", the animal's name, its breed
func _card(a: Dictionary, name_size: int) -> PanelContainer:
	var card := Look.card(false)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]: m.add_theme_constant_override("margin_" + side, 12)
	card.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(col)
	# just the kind of animal, no name (Liam, Dec 5: the "Placeholder" names go)
	var top := Look.plate("New arrival", "red", Look.body(true), 14, Look.RUST)
	top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(top)
	var nm := Look.label(a.breed, Look.display(), name_size, Look.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(nm)
	if Look.painted():
		card.add_theme_stylebox_override("panel", Look.menu_box().pad([22, 22, 22, 22], [16, 8, 16, 8]))
		for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 14)
		for side in ["top", "bottom"]: m.add_theme_constant_override("margin_" + side, 2)
		col.add_theme_constant_override("separation", 4)
	return card

func _burst(sz: Vector2, strength: float) -> ColorRect:
	var r := ColorRect.new()
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = RAYS_2D
	mat.set_shader_parameter("strength", strength)
	if Look.painted(): mat.set_shader_parameter("blocks", sz.x / 4.0)
	r.material = mat
	return r

## B: a sunburst standing in the barn just behind the hoof, turned to face you
func _rays_in_barn(at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	rays3d = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.2, 4.2)
	rays3d.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = RAYS_3D
	mat.set_shader_parameter("strength", 0.0)
	if Look.painted(): mat.set_shader_parameter("blocks", 330.0)
	rays3d.material_override = mat
	rays3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.get_parent().add_child(rays3d)
	rays3d.global_position = at + (at - cam.global_position).normalized() * 1.2
	rays3d.look_at(cam.global_position)

## A box of the given size in the middle of the screen
func _centered(sz: Vector2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = sz
	c.position = (size - sz) / 2.0
	add_child(c)
	return c

## A box of the given size centred at the top, y pixels down
func _top(sz: Vector2, y: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = sz
	c.position = Vector2((size.x - sz.x) / 2.0, y)
	add_child(c)
	return c

func _center_in(child: Control, box: Control) -> void:
	await get_tree().process_frame             # (once its letters have their proper size)
	if not is_instance_valid(child): return
	child.reset_size()
	child.position = ((box.size - child.get_combined_minimum_size()) / 2.0).round()
