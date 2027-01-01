class_name Portrait
extends SubViewport
## A little photo booth: a living portrait of someone from the valley for the menus.
## It has its own tiny world, blinks and breathes, and only draws while a menu shows it.

var who := ""
var parts := {}
var _holder: Node3D
var _rest := 0

const BACKS := {"farmer": "cfe5c0", "rosa": "f7cfa8", "bakery": "f9d9b8", "inn": "bfe0d2", "chef": "f6c9bb", "weaver": "d9cdee", "school": "bcdcec", "linden": "d3e4c0", "nell": "bfe3ea", "gus": "ecd6b4"}

func _init() -> void:
	size = Vector2i(384, 384)
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED

static var _snaps := {}

## A small still picture of someone, taken once and kept, for lists of orders and letters.
static func snap(host: Node, id: String, px: float) -> Control:
	var p: Portrait = _snaps.get(id)
	if p == null or not is_instance_valid(p):
		p = Portrait.new()
		p.size = Vector2i(192, 192)
		host.add_child(p)
		p.show_person(id)
		for k in range(12):
			Folk.animate(p.parts, 0.05, 0.0, false)
		(p.parts["face"] as ShaderMaterial).set_shader_parameter("blink", 0.0)
		p.set_process(false)
		p.render_target_update_mode = SubViewport.UPDATE_ONCE
		_snaps[id] = p
	return p.framed(px)

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("bfe0d2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1e0")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.55, 0)
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 0.85
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 21.0
	cam.current = true
	add_child(cam)
	_holder = Node3D.new()
	_holder.rotation.y = 0.16
	add_child(_holder)

## Sits someone down for their picture. A new menu page calls this each time it redraws.
func show_person(id: String) -> void:
	_rest = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if who == id:
		return
	who = id
	for c in _holder.get_children():
		_holder.remove_child(c)
		c.queue_free()
	parts = Folk.make(_holder, id)
	parts["joy"] = 1.2 if size.x > 200 else 0.0
	var eye := 1.5 if id == "chef" else 1.33
	var cam := get_camera_3d()
	cam.position = Vector3(0, eye + 0.02, 3.0)
	for c in get_children():
		if c is WorldEnvironment:
			c.environment.background_color = Color(String(BACKS.get(id, "bfe0d2")))

## The whole farmer, head to boots, for the wardrobe mirror.
func full_length(close: bool) -> void:
	var fresh := who != "farmer"
	show_person("farmer")
	var cam := get_camera_3d()
	var to := Vector3(0, 1.36, 3.9) if close else Vector3(0, 0.96, 5.6)
	if fresh:
		cam.position = to
	elif not cam.position.is_equal_approx(to):
		cam.create_tween().tween_property(cam, "position", to, 0.35).set_trans(Tween.TRANS_SINE)

func turn(a: float) -> void:
	_holder.create_tween().tween_property(_holder, "rotation:y", _holder.rotation.y + a, 0.3).set_trans(Tween.TRANS_SINE)

signal spoke(id: String)

func beam(words: bool = true) -> void:
	if not parts.is_empty():
		if words:
			spoke.emit(who)
		parts["joy"] = 1.8
		parts["talk"] = 2.0 if words else 0.0

## The round, framed picture to put in a menu.
func framed(px: float) -> Control:
	var t := TextureRect.new()
	t.texture = get_texture()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = length(UV - 0.5) * 2.0;
	float e = fwidth(d);
	vec3 ring = mix(vec3(1.0, 0.98, 0.94), vec3(0.894, 0.796, 0.608), smoothstep(0.955 - e, 0.955 + e, d));
	COLOR = vec4(mix(c.rgb, ring, smoothstep(0.9 - e, 0.9 + e, d)), 1.0 - smoothstep(1.0 - e * 1.5, 1.0, d));
}"""
	var mt := ShaderMaterial.new()
	mt.shader = sh
	t.material = mt
	t.set_meta("portrait", true)
	return t

func _process(delta: float) -> void:
	if render_target_update_mode == SubViewport.UPDATE_DISABLED or parts.is_empty():
		return
	Folk.animate(parts, delta, 0.0, false)

func rest() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
