extends Node3D
## Willowmere Acres: builds the valley and runs the moment-to-moment game.

const FieldScript := preload("res://scripts/field.gd")
const PlayerScript := preload("res://scripts/player.gd")
const TractorScript := preload("res://scripts/tractor.gd")
const AnimalScript := preload("res://scripts/animal.gd")
const HudScript := preload("res://scripts/hud.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const WoodworkScript := preload("res://scripts/woodwork.gd")
const WildScript := preload("res://scripts/wild.gd")
const LifeScript := preload("res://scripts/life.gd")
const FairScript := preload("res://scripts/fair.gd")
const TourScript := preload("res://scripts/tour.gd")
const PondScript := preload("res://scripts/pond.gd")
const VisitsScript := preload("res://scripts/visits.gd")
const PartyScript := preload("res://scripts/party.gd")
const CoveScript := preload("res://scripts/cove.gd")
const NeighboursScript := preload("res://scripts/neighbours.gd")
const HorseScript := preload("res://scripts/horse.gd")
const FestiveScript := preload("res://scripts/festive.gd")
const LoftScript := preload("res://scripts/loft.gd")
const HomeScript := preload("res://scripts/home.gd")
const StableScript := preload("res://scripts/stable.gd")
const HenhouseScript := preload("res://scripts/henhouse.gd")
const PropsScript := preload("res://scripts/props.gd")

const BOUND := 98.0
# where the neighbours live: flat ground among the hills (neighbours.gd)
const VALLEYS := [Vector2(262, -30), Vector2(-262, -75), Vector2(-20, 268), Vector2(255, 215), Vector2(20, -268), Vector2(-255, 190)]
const HOUSE := Vector3(0, 0, -32)
const BARN := Vector3(-46, 0, -38)
const COOP := Vector3(-24, 0, -40)
const SILO := Vector3(50, 0, -40)
const PUMP := Vector3(40, 0, -33)
const MARKET := Vector3(28, 0, -27)
const POND := Vector3(70, 0, 57)
const POND_R := 15.0
const FAIR_AT := Vector3(18.4, 0, -27.6)
const COW_PEN := Rect2(-70, -78, 34, 26)
const PIG_PEN := Rect2(-30, -80, 20, 18)
const SHEEP_PEN := Rect2(-2, -86, 34, 28)
const SKY_CODE := """
shader_type sky;
uniform vec3 top_col : source_color = vec3(0.24, 0.5, 0.82);
uniform vec3 hor_col : source_color = vec3(0.78, 0.87, 0.93);
uniform vec3 ground_col : source_color = vec3(0.3, 0.33, 0.28);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float cloud_cover = 0.35;
uniform float cloud_dark = 0.0;
uniform float night = 0.0;
uniform float time_off = 0.0;
uniform float rainbow = 0.0;
uniform vec3 star_a = vec3(0.0, 1.0, 0.0);   // a shooting star's tail and head
uniform vec3 star_b = vec3(0.0, 1.0, 0.0);
uniform float star_on = 0.0;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D billow_noise : repeat_enable, filter_linear_mipmap;
// round billows: big soft balls with smaller ones sitting on them
float fbm(vec2 p) {
	float broad = texture(cloud_noise, p * 0.7).r;
	float balls = texture(billow_noise, p * 1.1).r * 0.62 + texture(billow_noise, p * 2.7 + 0.3).r * 0.27 + texture(billow_noise, p * 6.1 + 0.7).r * 0.11;
	return broad * 0.6 + balls * 0.44;
}
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(hor_col, top_col, pow(clamp(h, 0.0, 1.0), 0.45));
	} else {
		col = mix(hor_col, ground_col, clamp(-h * 5.0, 0.0, 1.0));
	}
	float sd = 0.0;
	if (LIGHT0_ENABLED) {
		sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
		float glow = pow(sd, 10.0) * 0.35 + pow(sd, 120.0) * 0.6;
		col += sun_col * glow * (1.0 - night) * (1.0 - cloud_dark * 0.7);
		col += sun_col * smoothstep(0.9993, 0.9996, sd) * 12.0 * (1.0 - night);
		col += vec3(0.85, 0.9, 1.0) * smoothstep(0.9994, 0.9996, sd) * 2.5 * night;
	}
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		vec2 uv = d.xz / (h + 0.18) * 0.18 + vec2(time_off, time_off * 0.37);
		float n = fbm(uv);
		// a broad, slow mask gathers the cloud into separate heaps with clear sky between
		float big = texture(cloud_noise, uv * 0.23 + vec2(0.41, 0.13)).r;
		float dens = n + (big - 0.5) * 0.55;
		float c = smoothstep(1.04 - cloud_cover, 1.09 - cloud_cover, dens);
		// self-shadowing: where the cloud is thicker toward the sun, this side is in shade
		vec2 sdir = vec2(0.6, 0.4);
		if (LIGHT0_ENABLED) {
			sdir = normalize(LIGHT0_DIRECTION.xz + vec2(0.0001));
		}
		float toward = fbm(uv + sdir * 0.035);
		float shade = clamp((toward - n) * 5.0 + 0.35, 0.0, 1.0);
		float under = smoothstep(0.55, 1.05, dens);
		vec3 lit = mix(vec3(1.0), hor_col, 0.18) + sun_col * pow(sd, 6.0) * 0.5;
		vec3 cc = mix(lit, lit * vec3(0.74, 0.8, 0.9), clamp(shade * 0.7 + under * 0.35, 0.0, 1.0));
		// thin edges facing the sun glow
		cc += sun_col * pow(sd, 5.0) * (1.0 - c) * 0.8 * (1.0 - night);
		cc *= mix(1.0, 0.55, cloud_dark);
		cc = mix(cc, mix(top_col, hor_col, 0.4) * (1.15 + 0.35 * (1.0 - shade)), night);   // moonlit blue heaps, not grey ones
		col = mix(col, cc, c * smoothstep(0.0, 0.12, h));
		// round stars of different sizes that wink slowly
		vec3 sp = floor(d * 170.0);
		float st = fract(sin(dot(sp, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		float st2 = fract(st * 917.0);
		float dot_r = length(fract(d * 170.0) - 0.5);
		float wink = 0.7 + 0.3 * sin(time_off * 700.0 * (0.6 + st2) + st2 * 40.0);
		float star = step(0.992, st) * (1.0 - smoothstep(0.12, 0.26 + 0.22 * st2, dot_r)) * wink;
		vec3 star_col = mix(vec3(1.0, 0.9, 0.72), vec3(0.8, 0.9, 1.0), fract(st2 * 7.0));
		col += star_col * star * night * (1.0 - c) * smoothstep(0.02, 0.2, h) * 3.2;
		// a shooting star: bright at the head, thinning along the tail
		vec3 ab = star_b - star_a;
		float along = clamp(dot(d - star_a, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0);
		float off = length(d - star_a - ab * along);
		col += vec3(1.0, 0.95, 0.82) * (1.0 - smoothstep(0.0, 0.0012 + 0.0032 * along, off)) * along * star_on * (1.0 - 0.8 * c) * 3.5;
		// the rainbow stands opposite the sun, soft at its feet and edges
		if (LIGHT0_ENABLED) {
			vec3 axis = normalize(vec3(-LIGHT0_DIRECTION.x, -0.12 * length(LIGHT0_DIRECTION.xz), -LIGHT0_DIRECTION.z) + vec3(0.0001));
			float band = (acos(clamp(dot(d, axis), -1.0, 1.0)) - 0.56) / 0.085;
			vec3 hue = clamp(abs(fract(vec3(0.0, 0.6667, 0.3333) + (0.92 - band) * 0.85) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
			hue = mix(hue, vec3(1.0), 0.18);
			float bow = smoothstep(0.0, 0.18, band) * (1.0 - smoothstep(0.82, 1.0, band)) * smoothstep(0.0, 0.1, h);
			col = mix(col, hue, bow * rainbow * 0.55);
		}
	}
	COLOR = col;
}
"""
const MUD_CODE := """
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	float ang = atan(c.y, c.x);
	float edge = 0.72 + 0.22 * texture(noise, vec2(ang / 6.2832, 0.13)).r + 0.05 * sin(ang * 7.0);
	float t = clamp(r / edge, 0.0, 1.0);
	float n1 = texture(noise, UV * 1.6).r;
	float n2 = texture(noise, UV * 5.0 + 0.37).r;
	// wet centre, drying lighter and crackled towards the rim
	vec3 wet = vec3(0.13, 0.085, 0.05);
	vec3 dry = vec3(0.25, 0.18, 0.115);
	float dryness = smoothstep(0.72, 1.05, t + (n2 - 0.5) * 0.3);
	vec3 col = mix(wet, dry, dryness) * (0.85 + 0.3 * n2);
	float rough = mix(0.35, 0.9, dryness);
	// puddles of standing water in the low spots
	float pud = smoothstep(0.6, 0.64, n1) * (1.0 - smoothstep(0.55, 0.8, t));
	col = mix(col, vec3(0.05, 0.04, 0.028), pud);
	rough = mix(rough, 0.12, pud);
	// trotter prints pressed into the soft mud
	vec2 g = UV * 26.0;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float rnd = h21(cell);
	vec2 o = vec2(h21(cell + 3.1), h21(cell + 7.7)) - 0.5;
	vec2 q = (f - o * 0.4) * vec2(1.0, 0.7);
	float pr = (1.0 - smoothstep(0.1, 0.16, length(q - vec2(0.06, 0.0)))) + (1.0 - smoothstep(0.1, 0.16, length(q + vec2(0.06, 0.0))));
	pr *= step(0.55, rnd) * (1.0 - pud) * (1.0 - smoothstep(0.7, 0.95, t));
	col *= 1.0 - 0.4 * clamp(pr, 0.0, 1.0);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.4, pud);
	// a soft rim (discarding the outside instead crashes some drivers on the phone renderer)
	ALPHA = 1.0 - smoothstep(edge - 0.07, edge, r);
}
"""

const WATER_CODE := """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.07, 0.32, 0.40);
uniform vec3 shallow : source_color = vec3(0.20, 0.50, 0.48);
uniform sampler2D wave_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 center = vec3(0.0);
uniform float radius = 10.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv1 = wp.xz * 0.05 + TIME * vec2(0.011, 0.006);
	vec2 uv2 = wp.xz * 0.09 - TIME * vec2(0.008, 0.013);
	NORMAL_MAP = (texture(wave_n, uv1).rgb + texture(wave_n, uv2).rgb) * 0.5;
	NORMAL_MAP_DEPTH = 0.3;
	float d = clamp(length(wp.xz - center.xz) / radius, 0.0, 1.0);
	float depth = 1.0 - d * d;
	vec3 c = mix(shallow, deep, smoothstep(0.0, 0.7, depth));
	// the sandy bed shows through at the very edge
	c = mix(c, vec3(0.46, 0.52, 0.36), smoothstep(0.86, 1.0, d) * 0.55);
	// a soft white line laps at the bank, and a fainter one follows it in
	float ang = atan(wp.z - center.z, wp.x - center.x);
	float wob = sin(ang * 9.0 + TIME * 0.7) * 0.006 + sin(ang * 23.0 - TIME * 1.1) * 0.004;
	float lap = 0.982 + 0.006 * sin(TIME * 0.9) + wob;
	float foam = 0.6 * smoothstep(lap, lap + 0.004, d) * (1.0 - 0.7 * smoothstep(lap + 0.006, lap + 0.014, d));
	float ring = lap - 0.03 - 0.012 * sin(TIME * 0.5);
	foam = max(foam, 0.3 * smoothstep(0.004, 0.0015, abs(d - ring + wob)));
	// little glints drift about on the surface
	vec3 wv = texture(wave_n, uv1 * 1.7).rgb;
	float glint = smoothstep(0.66, 0.7, wv.r) * (1.0 - smoothstep(0.8, 0.95, d));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(c * (1.0 - fres * 0.25), vec3(0.93, 0.97, 0.96), clamp(foam * 0.85 + glint * 0.22, 0.0, 1.0));
	ROUGHNESS = mix(0.12, 0.8, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.35, 0.6, fres);
}
"""
## Round hay bale: straw fibres wrapping the curved side, a rolled spiral on the ends,
## twine bands, sun-bleached on top and darker where it sits on the ground.
const BALE_CODE := """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float radius = 0.75;
uniform float half_len = 0.6;
varying vec3 lp;
varying vec3 ln;
varying vec3 wn;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float ang = atan(lp.x, lp.z);
	float r = length(lp.xz);
	float circ = ang * radius;
	float side = 1.0 - smoothstep(0.55, 0.85, abs(ln.y));
	// side: long fibres running round the bale
	float f1 = texture(noise_tex, vec2(circ * 0.35, lp.y * 7.0)).r;
	float f2 = texture(noise_tex, vec2(circ * 0.9 + 0.3, lp.y * 19.0)).r;
	float fib_s = f1 * 0.6 + f2 * 0.4;
	// ends: the rolled spiral, with fibre noise along it
	float spiral = sin(6.28318 * (r * 10.0 - ang / 6.28318));
	float f3 = texture(noise_tex, vec2(ang * 1.2, r * 9.0)).r;
	float fib_e = 0.55 + 0.25 * spiral + 0.35 * (f3 - 0.5);
	float fib = mix(fib_e, fib_s, side);
	vec3 straw = mix(vec3(0.50, 0.33, 0.10), vec3(0.86, 0.66, 0.26), clamp(fib, 0.0, 1.0));
	// a few greener and darker wisps
	float wisp = smoothstep(0.7, 0.78, f2) * side;
	straw = mix(straw, vec3(0.55, 0.52, 0.18), wisp * 0.4);
	// twine bands round the side
	float band = 1.0 - smoothstep(0.0, 0.012, abs(fract(lp.y * 3.2 + 0.5) - 0.5) - 0.004);
	straw = mix(straw, vec3(0.6, 0.55, 0.42), band * side * 0.6);
	// bleached where the weather hits, damp and dark at the bottom
	straw = mix(straw, straw * vec3(1.1, 1.1, 1.2) + 0.03, clamp(wn.y, 0.0, 1.0) * 0.6);
	straw *= mix(0.75, 1.0, smoothstep(-0.9, -0.2, wn.y));
	ALBEDO = straw;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
	NORMAL_MAP = normalize(vec3(0.5 + (f2 - 0.5) * 0.5, 0.5 + (fib - 0.5) * 0.4, 1.0));
	BACKLIGHT = vec3(0.08, 0.06, 0.02);
}
"""

const PATH_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec4 col : source_color = vec4(1.0);
uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 size = vec2(5.0, 50.0);
uniform float tex_scale = 0.4;
uniform float ruts = 1.0;
uniform float wet = 0.0;
uniform vec4 grass_col : source_color = vec4(0.42, 0.55, 0.26, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 dd = min(UV, 1.0 - UV) * size;
	float edge = min(dd.x, dd.y);
	float n = texture(noise_tex, wp.xz * 0.04).r;
	float n2 = texture(noise_tex, wp.xz * 0.21).r;
	ALPHA = smoothstep(0.0, 1.1, edge + (n - 0.5) * 1.8 + (n2 - 0.5) * 0.6);
	vec3 t = texture(tex_a, wp.xz * tex_scale).rgb;
	t = mix(vec3(dot(t, vec3(0.33))), t, 0.55) * 1.55;
	// only a hint of the grain: smooth, warm, well-trodden earth
	t = mix(vec3(0.62, 0.47, 0.33), t, mix(0.75, 0.28, ruts));
	vec3 c = t * col.rgb;
	float across = (size.x < size.y) ? UV.x : UV.y;
	float n3 = texture(noise_tex, wp.xz * 0.9).r;
	float n4 = texture(noise_tex, wp.xz * 3.1 + vec2(0.3, 0.6)).r;
	// two wheel ruts, slightly wobbly along their length
	float wob = (n - 0.5) * 0.05;
	float r1 = 1.0 - smoothstep(0.0, 0.075, abs(across - 0.29 - wob));
	float r2 = 1.0 - smoothstep(0.0, 0.075, abs(across - 0.71 - wob));
	float rut = (r1 + r2) * ruts;
	c *= 1.0 - rut * 0.13;
	// grass strip down the middle of the track and creeping in at the edges
	float mid = (1.0 - smoothstep(0.06, 0.13, abs(across - 0.5 - wob))) * ruts;
	float edge_g = (1.0 - smoothstep(0.0, 0.45, edge)) * ruts;
	float gmask = clamp(max(mid, edge_g) * smoothstep(0.25, 0.6, n3 + n4 * 0.3), 0.0, 1.0);
	c = mix(c, grass_col.rgb * (0.8 + 0.4 * n4), gmask * 0.85);
	// scattered pebbles
	float peb = smoothstep(0.78, 0.82, n4) * (1.0 - gmask);
	c = mix(c, vec3(0.80, 0.72, 0.60) * (0.9 + 0.2 * n3), peb * 0.45);
	c *= 0.9 + 0.2 * n2;
	// puddles sit in the rut hollows; bigger after rain
	float pud = smoothstep(0.62 - wet * 0.22, 0.7 - wet * 0.22, n3 * 0.7 + n * 0.3) * rut * (1.0 - gmask);
	float damp = clamp(rut * 0.5 + wet * 0.5, 0.0, 1.0) * (1.0 - gmask);
	c *= 1.0 - damp * 0.25;
	c = mix(c, c * 0.35, pud);
	ALBEDO = c;
	NORMAL_MAP = mix(texture(tex_n, wp.xz * tex_scale).rgb, vec3(0.5, 0.5, 1.0), max(pud, 0.65 * ruts));
	ROUGHNESS = mix(mix(0.97, 0.75, damp), 0.04, pud);
	SPECULAR = mix(0.3, 0.6, pud);
}
"""
const HEN_YARD := Rect2(-29, -55, 10, 9)

var env: Environment
var sky_mat: ShaderMaterial
var cam_attr: CameraAttributesPractical
var sun: DirectionalLight3D
var player: CharacterBody3D
var tractor: CharacterBody3D
var hud: CanvasLayer
var rig: Node3D
var pitch_node: Node3D
var arm: SpringArm3D
var cam: Camera3D
var yaw := 0.5
var pitch := 0.42          # radians; positive looks down
var dist := 11.0           # only for the title screen and the journal portrait
var dragging := false
var last_drag := -10.0
var look_off := 0.0        # in the tractor: how far you've turned your head from straight ahead
const FOLLOW_DIST := 3.7   # third person on foot: how far behind the farmer the camera trails
const FOLLOW_Y := 1.75     # the height it circles around
const FOLLOW_SIDE := 0.75  # and how far over the right shoulder, so the aiming dot is clear
var follow_side := 0.0
var face_hold := 0.0       # third person: time left facing what you just worked on
const EYE := 1.9           # eye height on foot
const DRIVE_DIST := 15.0   # third-person camera distance behind the tractor
const REACH := 3.2         # how far ahead tools reach
var fields: Array = []
var driving := false
var tool := 0
var tool_cd := 0.0
var started := false
var interactables: Array = []
var cur_inter: Dictionary = {}
var window_mat: StandardMaterial3D
var wall_mat: ShaderMaterial
var ground_mat: ShaderMaterial
var bush_mm: MultiMesh
var bush_mat: ShaderMaterial
var shrub_mat: ShaderMaterial
var bush_seeds: Array = []
var grass_mat: ShaderMaterial
var pen_grass: MultiMeshInstance3D
var fern_inst: MultiMeshInstance3D
var fern_mat: ShaderMaterial
var litter_inst: MultiMeshInstance3D
var grass_inst: MultiMeshInstance3D
var flower_inst: Node3D
var bed_flowers: Node3D
var box_blooms: Node3D
var box_sprigs: Node3D
var mail_flag: Node3D
const GRASS_LO := Color(0.17, 0.4, 0.08)    # tufts, chosen to melt into the lawn
const GRASS_HI := Color(0.29, 0.54, 0.12)
const MAILBOX := Vector3(4.5, 0, -20.2)
var canopy_mm: MultiMesh
var pine_mm: MultiMesh
var tree_seeds: Array = []
var pine_seeds: Array = []
var rain: GPUParticles3D
var snow: GPUParticles3D
var decor_nodes := {}
var garden: Garden
var grass_pts: Array = []      # where every tuft of grass grows
var flower_pts: Array = []     # the same for each kind of wild flower
var lanterns: Array = []
var barn_light: SpotLight3D
var barn_bulb: StandardMaterial3D
var hens: Array = []
var pigs: Array = []
var flock: Array = []
var cows: Array = []
var rosa: Dictionary
var driver: Dictionary
var highlight: Node3D
var fishing := {}
var bobber: Node3D
var rosa_hello := -1        # the day she last called out to you
var rosa_wave := 0.0
var rosa_bub := {}
var sparks: Sparks
var boat: Node3D            # bobs beside the dock
var toast_cd := {}
var unloading := false
var fueling := false
var noise := FastNoiseLite.new()
var path_noise: Texture2D
var swing_seat: Node3D
var title_t := 0.0
var day_f := 1.0
var sfx: Node
var woodwork: Node3D
var life: Node3D
var wild: Node3D
var fair: Node3D
var festive: Node3D
var horse: Node3D             # your riding horse (horse.gd)
var party: Node3D
var neighbours: Node3D
var visits: Node3D
var tour: Node3D               # Rosa's tour for a new farm
var pond: Node3D               # the boat, the fish and the shoals
var lean: Lean                # lighter drawing for phones and handhelds
var tree_kit := {}             # the meshes and materials trees are made from
var home: Room
var loft: Room                # the room upstairs
var stable: Room
var henhouse: Room
var room: Room                # the room you are in, or null outdoors
var indoors: bool:
	get:
		return room != null
var props: Node3D

func _ready() -> void:
	randomize()
	# Built-in controls (handhelds) or a plugged-in controller: start in controller mode.
	G.pad = Input.get_connected_joypads().size() > 0
	# Godot 4.3's menu actions don't include a controller's A and B: add them,
	# so A presses the selected button (B is handled in _pad_button).
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], jb):
			InputMap.action_add_event(pair[0], jb)
	Input.joy_connection_changed.connect(func(_dev: int, connected: bool):
		pad_axes.clear()
		pad_held.clear()
		if connected:
			_set_pad(true)
		elif Input.get_connected_joypads().is_empty():
			_set_pad(false))
	noise.seed = 7
	noise.frequency = 0.012
	woodwork = WoodworkScript.new()
	woodwork.m = self
	add_child(woodwork)
	woodwork.plan_trees()
	_build_env()
	_build_ground()
	_build_paths()
	_build_buildings()
	_build_decor()
	_build_fences()
	_build_pond()
	for d in G.FIELDS:
		var f := Node3D.new()
		f.set_script(FieldScript)
		add_child(f)
		f.setup(d)
		fields.append(f)
	_build_nature()
	woodwork.build_all()
	_build_people()
	life = LifeScript.new()
	life.m = self
	add_child(life)
	life.build()
	wild = WildScript.new()
	wild.m = self
	add_child(wild)
	wild.build()
	fair = FairScript.new()
	fair.m = self
	add_child(fair)
	fair.build()
	festive = FestiveScript.new()
	pond.build()
	festive.m = self
	add_child(festive)
	festive.build()
	neighbours = NeighboursScript.new()
	neighbours.m = self
	add_child(neighbours)
	neighbours.build()
	party = PartyScript.new()
	party.m = self
	add_child(party)
	party.build()
	visits = VisitsScript.new()
	visits.m = self
	add_child(visits)
	visits.build()
	home = HomeScript.new()
	loft = LoftScript.new()
	stable = StableScript.new()
	henhouse = HenhouseScript.new()
	for rm in [home, loft, stable, henhouse]:
		rm.m = self
		add_child(rm)
		rm.build()
	props = PropsScript.new()
	props.m = self
	add_child(props)
	props.build()
	_build_camera()
	_build_weather()
	_build_highlight()
	hud = HudScript.new()
	hud.main = self
	add_child(hud)
	G.world_changed.connect(_on_world_changed)
	G.look_changed.connect(_dress_farmer)
	sfx = SfxScript.new()
	add_child(sfx)
	tour = TourScript.new()
	tour.m = self
	add_child(tour)
	tour.build()
	garden = Garden.new(self)
	add_child(garden)
	horse = HorseScript.new()
	horse.m = self
	add_child(horse)
	horse.build()
	_register_interactables()
	woodwork.register(interactables)
	horse.register(interactables)
	life.register(interactables)
	fair.register(interactables)
	festive.register(interactables)
	neighbours.register(interactables)
	visits.register(interactables)
	party.register(interactables)
	pond.register(interactables)
	if Lean.wanted():
		for n in [grass_inst, pen_grass, fern_inst, litter_inst]:
			n.set_meta("patchy", true)
		lean = Lean.new()
		add_child(lean)
		lean.start()
	apply_gfx()
	var scripted := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots=") or a == "--autotest" or a.begins_with("--bots=") or a.begins_with("--film="):
			scripted = true
	if not scripted:
		apply_display()
	_apply_all()
	hud.show_title()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			var sh := Node.new()
			sh.set_script(load("res://scripts/shots.gd"))
			add_child(sh)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			var fm := Node.new()
			fm.set_script(load("res://scripts/film.gd"))
			add_child(fm)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bots="):
			var bt := Node.new()
			bt.set_script(load("res://scripts/bots.gd"))
			add_child(bt)
	if "--autotest" in OS.get_cmdline_user_args():
		var t := Node.new()
		t.set_script(load("res://scripts/autotest.gd"))
		add_child(t)

# =====================================================================
# Environment & lighting
# =====================================================================
func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var ssh := Shader.new()
	ssh.code = SKY_CODE
	sky_mat.shader = ssh
	var cn := NoiseTexture2D.new()
	cn.width = 512
	cn.height = 512
	cn.seamless = true
	cn.generate_mipmaps = true
	var cf := FastNoiseLite.new()
	cf.frequency = 0.006
	cf.fractal_octaves = 2
	cn.noise = cf
	sky_mat.set_shader_parameter("cloud_noise", cn)
	var bn := NoiseTexture2D.new()
	bn.width = 512
	bn.height = 512
	bn.seamless = true
	bn.generate_mipmaps = true
	bn.invert = true
	var bf := FastNoiseLite.new()
	bf.noise_type = FastNoiseLite.TYPE_CELLULAR
	bf.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED
	bf.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	bf.fractal_type = FastNoiseLite.FRACTAL_NONE
	bf.frequency = 0.02
	bn.noise = bf
	sky_mat.set_shader_parameter("billow_noise", bn)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	Look.grade(env)
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.92, 0.94, 1.0)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.3
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.ssil_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 2.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	add_child(sun)

func apply_gfx() -> void:
	var q: int = G.gfx
	env.ssao_enabled = q >= 1
	env.ssil_enabled = q >= 1
	env.ssr_enabled = q >= 2
	env.volumetric_fog_enabled = q >= 2
	env.glow_enabled = q >= 1
	# (a sun with a width gives speckled shadows; an even blur is smooth)
	sun.light_angular_distance = 0.0
	sun.directional_shadow_max_distance = [70.0, 120.0, 160.0, 200.0][q]
	# Ultra: stronger screen-space bounce light and sharper, longer-reaching shadows
	env.ssil_intensity = 1.2 if q >= 3 else 0.8
	env.ssao_intensity = 1.6 if q >= 3 else 1.4
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q < 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][q], true)
	var n := grass_inst.multimesh.instance_count
	Lean.show_share(grass_inst.multimesh, [n / 5, (n * 2) / 5, (n * 3) / 5, -1][q])
	cam_attr.dof_blur_far_enabled = q >= 2
	# Phones (Mobile renderer): 4x MSAA and 8K shadow maps cost a lot of memory there,
	# and 4x MSAA crashed some drivers in testing, so keep to 2x and 4K.
	# (--phone on the command line tests this on a computer.)
	if OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args():
		get_viewport().msaa_3d = Viewport.MSAA_2X   # next to nothing on a phone's chip, and smoother than a blur over the top
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		cam_attr.dof_blur_far_enabled = false
		RenderingServer.directional_shadow_atlas_set_size([1536, 2048, 4096, 4096][q], true)
		# two shadow maps rather than four: each one draws the farm again
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = 0.22
		sun.directional_shadow_max_distance = [40.0, 60.0, 85.0, 120.0][q]
		sun.directional_shadow_fade_start = 0.75
		RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
		env.sky.radiance_size = Sky.RADIANCE_SIZE_128
		if lean:
			lean.quality(q)
	Engine.max_fps = G.fps

func apply_display() -> void:
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != G.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if G.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if G.vsync else DisplayServer.VSYNC_DISABLED)

func cycle_gfx() -> void:
	G.gfx = (G.gfx + 3) % 4
	G.save_settings()
	apply_gfx()

## Now and then on a clear night a star streaks across the sky.
var _star_t := 12.0
var _star_from := Vector3.UP
var _star_to := Vector3.UP
func _shooting_star(clear: bool) -> void:
	_star_t -= get_process_delta_time()
	if _star_t <= 0.0:
		_star_t = randf_range(18.0, 45.0)
		var a := randf() * TAU
		_star_from = Vector3(cos(a), randf_range(0.55, 0.85), sin(a)).normalized()
		_star_to = (_star_from + Vector3(-sin(a), -0.35, cos(a)) * randf_range(0.35, 0.55) * (1.0 if randf() < 0.5 else -1.0) * Vector3(1, 0, 1) + Vector3(0, -0.18, 0)).normalized()
		_star_go = 1.0 if clear else 0.0
	_star_go = maxf(0.0, _star_go - get_process_delta_time() / 1.1)
	var k := 1.0 - _star_go
	sky_mat.set_shader_parameter("star_on", smoothstep(0.0, 0.15, _star_go) * smoothstep(0.0, 0.1, k) if _star_go > 0.0 else 0.0)
	sky_mat.set_shader_parameter("star_a", _star_from.lerp(_star_to, maxf(0.0, k - 0.3)).normalized())
	sky_mat.set_shader_parameter("star_b", _star_from.lerp(_star_to, k).normalized())
var _star_go := 0.0

func _update_sky() -> void:
	var t := fmod(G.time, 1440.0) / 1440.0
	var dp := (t - 0.21) / 0.58
	var elev := 0.0
	if dp >= 0.0 and dp <= 1.0:
		elev = sin(dp * PI)
	else:
		var np := t - 0.79
		if np < 0:
			np += 1.0
		elev = -sin(np / 0.42 * PI)
	day_f = clampf(elev * 2.6 + 0.25, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elev) * 2.3, 0.0, 1.0)
	# golden hour: the sun is low but up
	var golden := clampf(1.0 - absf(elev - 0.12) * 4.0, 0.0, 1.0) if elev > -0.03 else 0.0
	# low mist that pools over the fields around dawn and burns off by mid-morning
	var mist := 0.0
	if t > 0.14 and t < 0.42:
		mist = clampf(1.0 - maxf(elev, 0.0) * 2.4, 0.0, 1.0) * smoothstep(0.14, 0.2, t)
	var wet := 0.0
	match G.weather:
		"rain":
			wet = 1.0
		"snow":
			wet = 0.8
		"cloud":
			wet = 0.45
	var night := elev < -0.02
	var le := absf(elev) if not night else absf(elev) * 0.9
	le = maxf(asin(clampf(le, 0, 1)), 0.14)
	var az := (dp if not night else dp - 1.0) * PI * 0.95 - PI * 0.45
	sun.rotation = Vector3(-le, az, 0)
	var sun_col := Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.66, 0.42), dusk * 0.8).lerp(Color(1.0, 0.74, 0.48), golden * 0.7)
	if night:
		sun_col = Color(0.68, 0.76, 1.0)
	sun.light_color = sun_col
	sun.light_energy = (lerpf(0.14, 1.32, day_f) + golden * 0.5 if not night else 0.5) * (1.0 - (0.35 if G.weather == "snow" else 0.5) * wet)
	var top := Color("1d2a5c").lerp(Color("3c83cf"), day_f).lerp(Color("6b68b0"), dusk * 0.5).lerp(Color("8f8fd0"), golden * 0.55)
	var hor := Color("5a6aa0").lerp(Color("c6deed"), day_f).lerp(Color("f7a98c"), dusk * 0.65).lerp(Color("ffc79c"), golden * 0.6)
	# rainy days are a soft slate blue, snowy ones a pale lilac
	var grey := Color("6f7a84").lerp(Color("a9b8c6"), day_f)
	if G.weather == "rain":
		grey = Color("566a86").lerp(Color("9fbdd2"), day_f)
	elif G.weather == "snow":
		grey = Color("7480b0").lerp(Color("cfdcf4"), day_f)
	top = top.lerp(grey * Color(0.9, 0.92, 0.95), wet * 0.85)
	hor = hor.lerp(grey, wet * 0.8)
	sky_mat.set_shader_parameter("top_col", top)
	sky_mat.set_shader_parameter("hor_col", hor)
	sky_mat.set_shader_parameter("ground_col", hor.darkened(0.55))
	sky_mat.set_shader_parameter("sun_col", sun_col)
	sky_mat.set_shader_parameter("night", clampf(1.0 - day_f * 1.6, 0.0, 1.0))
	sky_mat.set_shader_parameter("cloud_cover", {"sun": 0.32, "cloud": 0.62, "rain": 0.85, "snow": 0.8}.get(G.weather, 0.35) - (0.1 * (1.0 - day_f) if G.weather == "sun" else 0.0))
	sky_mat.set_shader_parameter("cloud_dark", {"sun": 0.0, "cloud": 0.3, "rain": 0.45, "snow": 0.1}.get(G.weather, 0.0))
	sky_mat.set_shader_parameter("time_off", G.ticks() * 0.0000025)
	# the morning after rain a rainbow stands over the valley until it dries off towards noon
	var bow := 0.0
	if G.rained and G.weather in ["sun", "cloud"]:
		bow = smoothstep(390.0, 450.0, fmod(G.time, 1440.0)) * (1.0 - smoothstep(630.0, 720.0, fmod(G.time, 1440.0)))
	sky_mat.set_shader_parameter("rainbow", bow)
	_shooting_star(day_f < 0.15 and wet < 0.6 and not indoors)
	# denser light-catching haze at golden hour makes visible shafts of sunlight
	env.volumetric_fog_density = 0.0004 + wet * 0.006 + dusk * 0.0015 + golden * 0.002 + mist * 0.004
	env.volumetric_fog_albedo = Color(0.95, 0.95, 1.0).lerp(Color(1.0, 0.85, 0.7), dusk * 0.6)
	env.fog_light_color = hor.lerp(top, 0.2).lerp(Color(0.9, 0.9, 0.9), mist * 0.3)
	env.fog_density = 0.001 + wet * (0.0018 if G.weather == "snow" else 0.0028) + mist * 0.0012
	env.fog_height = 1.2
	env.fog_height_density = mist * 0.22
	env.ambient_light_energy = lerpf(1.0, 1.22, day_f) + wet * 0.12 + golden * 0.55
	var puddles := {"rain": 1.0, "snow": 0.3, "cloud": 0.15}.get(G.weather, 0.0) as float
	for pm in path_mats:
		pm.set_shader_parameter("wet", puddles)
	var glow := clampf(1.0 - day_f * 1.4, 0.0, 1.0)
	window_mat.emission_energy_multiplier = 0.05 + glow * 3.0
	for l in lanterns:
		l.visible = G.decor.get("lanterns", false) and glow > 0.15
		l.light_energy = glow * 2.2
	tractor.set_headlights(glow)
	if barn_light:
		barn_light.visible = glow > 0.15
		barn_light.light_energy = glow * 3.0
		barn_bulb.emission_energy_multiplier = 0.4 + glow * 3.0

# =====================================================================
# Ground, paths, nature
# =====================================================================
func _height(x: float, z: float) -> float:
	var r := maxf(absf(x), absf(z))
	if r < 112.0:
		return 0.0
	var k := (r - 112.0)
	var ease := 1.0
	for v in VALLEYS:
		ease *= smoothstep(47.0, 112.0, Vector2(x, z).distance_to(v))
	var h := 0.0
	if ease > 0.0:
		h = ease * (pow(k, 1.15) * 0.09 * (0.6 + noise.get_noise_2d(x, z) * 0.8) + noise.get_noise_2d(x * 3.0, z * 3.0) * minf(k * 0.08, 4.0))
	# beyond Shell Cove the land runs out into the sea
	var out := CoveScript.shore(x - VALLEYS[4].x) - (z - VALLEYS[4].y)
	if out > -16.0:
		h = lerpf(h, -7.0, smoothstep(-16.0, 34.0, out)) if absf(x - VALLEYS[4].x) > 50.0 else minf(h, -0.10 - maxf(0.0, out + 12.0) * 0.30)
	return h

func _build_ground() -> void:
	var n := 140
	var size := 760.0
	var step := size / n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(n + 1):
		for i in range(n + 1):
			var x := -size / 2.0 + i * step
			var z := -size / 2.0 + j * step
			var h := _height(x, z)
			var hx := _height(x + 1.0, z) - _height(x - 1.0, z)
			var hz := _height(x, z + 1.0) - _height(x, z - 1.0)
			st.set_normal(Vector3(-hx, 2.0, -hz).normalized())
			st.set_uv(Vector2(x, z) / 8.0)
			st.add_vertex(Vector3(x, h, z))
	for j in range(n):
		for i in range(n):
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + n + 1
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec4 grass_a : source_color = vec4(0.47, 0.65, 0.27, 1.0);
uniform vec4 grass_b : source_color = vec4(0.37, 0.58, 0.22, 1.0);
uniform vec4 dirt : source_color = vec4(0.55, 0.45, 0.3, 1.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float snow = 0.0;
uniform float flowers = 0.0;
uniform sampler2D detail_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n1 = texture(noise_tex, wp.xz * 0.006).r;
	float n2 = texture(noise_tex, wp.xz * 0.05).r;
	float n3 = texture(noise_tex, wp.xz * 0.45).r;
	float n4 = texture(noise_tex, wp.xz * 0.017 + vec2(0.31, 0.77)).r;
	float n5 = texture(noise_tex, wp.xz * 1.7 + vec2(0.5, 0.2)).r;
	vec3 c = mix(grass_a.rgb, grass_b.rgb, smoothstep(0.35, 0.65, n1));
	// sun-dried straw patches and lush damp hollows break up the lawn
	float dry = smoothstep(0.56, 0.72, n4) * (1.0 - snow);
	c = mix(c, c * vec3(1.1, 1.03, 0.76), dry * 0.35);
	float lush = smoothstep(0.4, 0.24, n4) * (1.0 - snow);
	c = mix(c, c * vec3(0.80, 0.93, 0.82), lush * 0.5);
	c *= 0.93 + 0.14 * n2;
	// bare trampled earth showing through, with a crisp, noisy edge
	float bare = smoothstep(0.6, 0.66, n2 * 0.55 + n3 * 0.3 + n5 * 0.15);
	vec3 earth = mix(c * 0.8, dirt.rgb * (0.5 + 0.3 * n5), 0.55);
	c = mix(c, earth, bare * 0.12 * (1.0 - snow));
	c *= 0.97 + 0.06 * n3;
	// darker clover drifts, then tiny wildflower specks scattered through them
	float clover = smoothstep(0.62, 0.7, texture(noise_tex, wp.xz * 0.11 + vec2(0.13, 0.58)).r) * (1.0 - snow) * (1.0 - bare);
	c = mix(c, c * vec3(0.78, 0.92, 0.8), clover * 0.45);
	vec2 cell = floor(wp.xz * 2.2);
	float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float h2 = fract(sin(dot(cell, vec2(269.5, 183.3))) * 43758.5453);
	vec2 fc = fract(wp.xz * 2.2) - vec2(0.3 + 0.4 * h2, 0.3 + 0.4 * h);
	// five rounded petals round a golden eye, rather than plain dots
	float fr = length(fc);
	float lobe = 0.05 + 0.032 * abs(cos(2.5 * atan(fc.y, fc.x) + h * 6.28));
	float speck = (1.0 - smoothstep(lobe * 0.78, lobe, fr)) * step(0.9 - 0.12 * clover, h) * flowers * (1.0 - bare) * (1.0 - snow);
	vec3 petal = h2 < 0.45 ? vec3(0.88, 0.86, 0.8) : (h2 < 0.75 ? vec3(0.92, 0.76, 0.26) : vec3(0.72, 0.56, 0.84));
	petal = mix(petal, vec3(0.86, 0.58, 0.12), 1.0 - smoothstep(0.012, 0.022, fr));
	float fade = 1.0 - smoothstep(20.0, 38.0, length(wp - CAMERA_POSITION_WORLD));
	// a touch less saturated than pure green: reads as real turf
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.9);
	vec3 gt = texture(grass_tex, wp.xz * 0.35).rgb * texture(grass_tex, wp.xz * 0.083 + 0.37).rgb;
	// neutral detail: the texture's own tint made the meadow lime
	float gd = dot(gt, vec3(0.3, 0.5, 0.2)) / 0.78;
	c *= mix(1.0, gd, 0.38 * (1.0 - snow));
	c *= mix(0.90, 1.0, snow);
	c = mix(c, vec3(0.92, 0.94, 0.97), snow * (0.82 + 0.18 * n3));
	c = mix(c, petal, speck * fade);
	ALBEDO = c;
	NORMAL_MAP = mix(texture(detail_n, wp.xz * 0.3).rgb, texture(grass_n, wp.xz * 0.35).rgb, 0.6 * (1.0 - snow));
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = mix(0.97, 0.92, lush);
	SPECULAR = 0.2;
}
"""
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = sh
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	nt.noise = fn
	ground_mat.set_shader_parameter("noise_tex", nt)
	ground_mat.set_shader_parameter("detail_n", load("res://textures/ground_n.png"))
	ground_mat.set_shader_parameter("grass_tex", load("res://textures/grassground_a.png"))
	ground_mat.set_shader_parameter("grass_n", load("res://textures/grassground_n.png"))
	path_noise = nt
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

var _path_shader: Shader
var path_mats: Array = []

var path_rects: Array[Rect2] = []

func on_path(p: Vector3) -> bool:
	for r in path_rects:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return false

func _path(rect: Rect2, col: String = "e6d6b8", kind: String = "soil") -> void:
	path_rects.append(rect)
	var grow := 1.2
	var r := rect.grow(grow)
	var pm := PlaneMesh.new()
	pm.size = r.size
	if _path_shader == null:
		_path_shader = Shader.new()
		_path_shader.code = PATH_CODE
	var m := ShaderMaterial.new()
	m.shader = _path_shader
	m.set_shader_parameter("col", Color(col))
	m.set_shader_parameter("tex_a", load("res://textures/%s_a.png" % kind))
	m.set_shader_parameter("tex_n", load("res://textures/%s_n.png" % kind))
	m.set_shader_parameter("noise_tex", path_noise)
	m.set_shader_parameter("size", r.size)
	m.set_shader_parameter("tex_scale", 0.4 if kind == "soil" else 0.6)
	m.set_shader_parameter("ruts", 1.0 if kind == "soil" else 0.0)
	path_mats.append(m)
	var mi := B.mesh_inst(self, pm, Vector3(r.position.x + r.size.x / 2.0, 0.015 + randf() * 0.004, r.position.y + r.size.y / 2.0), m, Vector3.ZERO, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_paths() -> void:
	_path(Rect2(-2.5, -26, 5, 56))
	_path(Rect2(-81.8, -40.5, 3.6, 25.5))
	_path(Rect2(-80, -18.6, 25, 3.6))
	_path(Rect2(-56, -19, 112, 4.5))
	_path(Rect2(-48, -32, 4, 13))
	_path(Rect2(-25.5, -37.5, 3, 18.5))
	_path(Rect2(26, -26, 4, 7))
	_path(Rect2(36, -38, 20, 19), "8e877a", "stone")

func _blocked(x: float, z: float, pad: float) -> bool:
	var rects := [
		Rect2(-62, -12, 36, 30), Rect2(26, -12, 36, 30), Rect2(-18, 30, 36, 24),
		Rect2(-14, -40, 28, 22), Rect2(-56, -46, 20, 30), Rect2(-30, -44, 14, 26),
		Rect2(-60, -22, 120, 10), Rect2(-4, -22, 8, 54), Rect2(22, -32, 40, 14),
		Rect2(36, -48, 30, 30), HorseScript.PADDOCK.grow(1.5), HorseScript.MEADOW, Rect2(-83, -29, 7, 16), COW_PEN, HEN_YARD, PIG_PEN.grow(2.0), SHEEP_PEN.grow(2.0), Rect2(POND.x - 19, POND.z - 19, 38, 38),
	]
	for r in rects:
		if x > r.position.x - pad and x < r.end.x + pad and z > r.position.y - pad and z < r.end.y + pad:
			return true
	return woodwork != null and woodwork.blocked(x, z, pad)

var graze_mesh: Mesh

## Short tufts of grass at these places, for pastures.
func graze(parent: Node3D, pts: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = graze_mesh
	mm.instance_count = pts.size()
	for i in range(pts.size()):
		var s := r.randf_range(0.4, 0.75)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(s, s * r.randf_range(0.6, 1.0), s)), pts[i]))
		mm.set_instance_color(i, GRASS_LO.lerp(GRASS_HI, r.randf()))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = grass_mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(n)

func _build_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# --- trees: detailed leaf-card canopies and branching trunks ---
	var tparts := [[B.cyl_mesh(0.26, 0.4, 3.4, 14), B.xf(Vector3(0, 1.7, 0)), Color("f2eadf")]]
	var lumps := [[Vector3(0, 4.4, 0), 2.0], [Vector3(1.3, 3.8, 0.5), 1.5], [Vector3(-1.2, 4.0, -0.6), 1.55], [Vector3(0.2, 5.7, 0.3), 1.45], [Vector3(-0.6, 4.7, 1.2), 1.3], [Vector3(0.9, 5.0, -1.1), 1.25]]
	for l in lumps:
		var tgt: Vector3 = l[0]
		var from := Vector3(0, 2.6, 0)
		var dv := tgt - from
		var ln := dv.length() * 0.85
		var bas := Basis(Quaternion(Vector3.UP, dv.normalized()))
		tparts.append([B.cyl_mesh(0.06, 0.15, ln, 8), Transform3D(bas, from + dv.normalized() * ln * 0.5), Color("f6eee4")])
	# the felled copy of a woodlot tree topples without its roots (they stay with the stump)
	var fell_mesh := B.merge(tparts, 0.0, 1.0, Vector2(-0.2, 2.6))
	# root flare: five roots spreading into the ground round the base
	tparts.append([B.cyl_mesh(0.355, 0.5, 0.7, 14), B.xf(Vector3(0, 0.3, 0)), Color("d8d8b8")])
	for k in range(6):
		var ra := k * TAU / 6.0 + 0.4 + sin(k * 2.3) * 0.25
		var reach := 0.8 + 0.25 * sin(k * 1.7)
		var outer := Vector3(cos(ra) * reach, -0.12, sin(ra) * reach)
		var inner := Vector3(cos(ra) * 0.2, 0.62, sin(ra) * 0.2)
		var rv := inner - outer
		var rb := Basis(Quaternion(Vector3.UP, rv.normalized()))
		tparts.append([B.cyl_mesh(0.17, 0.05, rv.length(), 7), Transform3D(rb, outer + rv * 0.5), Color("c4cf98")])
	var trunk_mesh := B.merge(tparts, 0.0, 1.0, Vector2(-0.2, 2.6))
	var canopy_mesh := Nature.tree_mesh()
	var pine_parts := [[B.cyl_mesh(0.08, 0.28, 8.6, 12), B.xf(Vector3(0, 4.3, 0)), Color("c9b2a0")]]
	var pine_trunk := B.merge(pine_parts, 0.0, 1.0, Vector2(-0.2, 3.0))
	var pine_mesh := Nature.pine()
	var round_pts := []
	var pine_pts := []
	var tries := 0
	while round_pts.size() + pine_pts.size() < 360 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-260, 260)
		var z := rng.randf_range(-260, 260)
		var r := maxf(absf(x), absf(z))
		var inside := r < BOUND
		if inside and (rng.randf() > 0.25 or _blocked(x, z, 4.0) or woodwork.reserved(x, z)):
			continue
		if r > 102 and r < 108:
			continue
		var s := rng.randf_range(0.8, 1.35)
		var p := [Vector3(x, _height(x, z) - 0.1, z), s, rng.randf() * TAU, rng.randf()]
		var is_pine := rng.randf() < 0.42 and not inside or rng.randf() < 0.15
		if VALLEYS.any(func(v): return Vector2(x, z).distance_to(v) < 78.0):
			continue   # the neighbours have their own
		if is_pine:
			pine_pts.append(p)
		else:
			round_pts.append(p)
	# the woodlot's trees go last, so they can be felled and regrown by index
	var wood_first := round_pts.size()
	for wp in woodwork.pts:
		round_pts.append(wp)
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.use_colors = true
	tmm.mesh = trunk_mesh
	tmm.instance_count = round_pts.size()
	canopy_mm = MultiMesh.new()
	canopy_mm.transform_format = MultiMesh.TRANSFORM_3D
	canopy_mm.use_colors = true
	canopy_mm.mesh = canopy_mesh
	canopy_mm.instance_count = round_pts.size()
	for i in range(round_pts.size()):
		var p: Array = round_pts[i]
		var t := Transform3D(Basis(Vector3.UP, p[2]).scaled(Vector3.ONE * float(p[1])), p[0])
		tmm.set_instance_transform(i, t)
		tmm.set_instance_color(i, Color.WHITE)
		canopy_mm.set_instance_transform(i, t)
		tree_seeds.append(p[3])
	pine_mm = MultiMesh.new()
	pine_mm.transform_format = MultiMesh.TRANSFORM_3D
	pine_mm.use_colors = true
	pine_mm.mesh = pine_mesh
	pine_mm.instance_count = pine_pts.size()
	var ptm := MultiMesh.new()
	ptm.transform_format = MultiMesh.TRANSFORM_3D
	ptm.mesh = pine_trunk
	ptm.instance_count = pine_pts.size()
	for i in range(pine_pts.size()):
		var p: Array = pine_pts[i]
		var t := Transform3D(Basis(Vector3.UP, p[2]).scaled(Vector3(1, 1.15, 1) * float(p[1])), p[0])
		pine_mm.set_instance_transform(i, t)
		ptm.set_instance_transform(i, t)
		pine_seeds.append(p[3])
	# bark tinted per vertex: darker, mossy toward the roots and lighter up the trunk
	var bark: StandardMaterial3D = B.tmat("barkv", "a08262", 0.9, 0.95, 0.0, 1.6).duplicate()
	bark.vertex_color_use_as_albedo = true
	bark.vertex_color_is_srgb = true
	bark.albedo_color = Color("c99f74")
	var leaves := Nature.puff_mat("puffleaf_a", 0.006, 7.4)
	var needles := Nature.puff_mat("puffneedle_a", 0.004, 9.0)
	tree_kit = {"trunk": trunk_mesh, "bark": bark, "canopy": canopy_mesh, "leaves": leaves, "pine_trunk": pine_trunk, "pine": pine_mesh, "needles": needles, "bush": Nature.bush_mesh()}
	woodwork.attach(tmm, canopy_mm, wood_first, bark, leaves, fell_mesh)
	for mm in [[tmm, bark], [ptm, bark], [canopy_mm, leaves], [pine_mm, needles]]:
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm[0]
		inst.set_meta("patchy", true)
		inst.material_override = mm[1]
		add_child(inst)
	_woodland_floor(woodwork.pts)
	# --- grass tufts: crossed cards of fine textured blades ---
	var gmesh := B.grass_tuft(0.66, 0.4)
	var gpts := []
	var gt := 0
	while gpts.size() < 110000 and gt < 320000:
		gt += 1
		var x := rng.randf_range(-115, 115)
		var z := rng.randf_range(-115, 115)
		if _blocked(x, z, 0.5):
			continue
		gpts.append(Vector3(x, 0, z))
	grass_pts = gpts
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.use_colors = true
	gmm.mesh = gmesh
	gmm.instance_count = gpts.size()
	for i in range(gpts.size()):
		var s := rng.randf_range(0.7, 1.5)
		if gpts[i].distance_squared_to(VisitsScript.TEA) < 8.0 or gpts[i].distance_squared_to(PartyScript.SPOT) < 10.0:
			s = 0.001   # kept short round the tea table and on the green
		gmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), gpts[i]))
		gmm.set_instance_color(i, GRASS_LO.lerp(GRASS_HI, rng.randf()))
	grass_inst = MultiMeshInstance3D.new()
	grass_inst.multimesh = gmm
	grass_mat = B.foliage_mat("grasstuft_a", 0.35, 0.01, 0.42, 0.06, 0.45)
	grass_mat.set_shader_parameter("fade_far", 60.0)
	grass_inst.set_meta("fades", 60.0)
	grass_inst.material_override = grass_mat
	grass_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(grass_inst)
	for f in fields:
		f.attach_grass(grass_mat)
	# grazed pasture: short, sparse tufts inside the cow and sheep pens
	var prng := RandomNumberGenerator.new()
	prng.seed = 515
	var ppts := []
	for pen in [COW_PEN, SHEEP_PEN]:
		var pr: Rect2 = pen
		var shed := Vector2(SHEEP_PEN.end.x - 6, SHEEP_PEN.position.y + 4.5)
		for k in range(int(pr.get_area() * 1.6)):
			var px := prng.randf_range(pr.position.x + 0.6, pr.end.x - 0.6)
			var pz := prng.randf_range(pr.position.y + 0.6, pr.end.y - 0.6)
			if pen == SHEEP_PEN and Vector2(px, pz).distance_to(shed) < 6.0:
				continue
			ppts.append(Vector3(px, 0, pz))
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.use_colors = true
	pmm.mesh = gmesh
	pmm.instance_count = ppts.size()
	for i in range(ppts.size()):
		var ps := prng.randf_range(0.4, 0.75)
		pmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, prng.randf() * TAU) * Basis.from_scale(Vector3(ps, ps * prng.randf_range(0.6, 1.0), ps)), ppts[i]))
		pmm.set_instance_color(i, GRASS_LO.lerp(GRASS_HI, prng.randf()))
	graze_mesh = gmesh
	pen_grass = MultiMeshInstance3D.new()
	pen_grass.multimesh = pmm
	pen_grass.set_meta("fades", 60.0)
	pen_grass.material_override = grass_mat
	pen_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pen_grass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(pen_grass)
	# --- wildflowers ---
	var fcols := [Color("ffd84f"), Color("fffaf0"), Color("ff8fa8"), Color("b08cf0"), Color("ff9d4a"), Color("7fb2ff")]
	var kinds := {"daisy": [], "round": [], "tulip": []}
	var fcount := 0
	var ft := 0
	while fcount < 2400 and ft < 20000:
		ft += 1
		var cx := rng.randf_range(-100, 100)
		var cz := rng.randf_range(-100, 100)
		var fk: String = ["daisy", "round", "daisy", "round", "tulip"][rng.randi() % 5]
		var col: Color = fcols[rng.randi() % fcols.size()]
		if fk == "daisy" and rng.randf() < 0.6:
			col = fcols[1]
		for k in range(8):
			var x := cx + rng.randf_range(-2.2, 2.2)
			var z := cz + rng.randf_range(-2.2, 2.2)
			if not _blocked(x, z, 0.5):
				kinds[fk].append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(x, 0, z)), col.srgb_to_linear()])
				fcount += 1
	flower_pts = []
	flower_inst = Node3D.new()
	add_child(flower_inst)
	for fk in kinds:
		flower_pts.append(kinds[fk].map(func(x): return x[0].origin))
		Nature.scatter(flower_inst, Nature.flower(fk, 0.4, 0.085 if fk != "tulip" else 0.075), kinds[fk], B.new_plant_mat(0.25, 0.3, 0.4))
	# --- rocks ---
	for i in range(40):
		var x := rng.randf_range(-100, 100)
		var z := rng.randf_range(-100, 100)
		if _blocked(x, z, 2.0):
			continue
		var rr := rng.randf_range(0.3, 0.9)
		var rm := Nature.pebble(i)
		var r := B.mesh_inst(self, rm, Vector3(x, 0.0, z), B.mat("a19c90", 0.95), Vector3(0, rng.randf() * TAU, 0))
		r.scale = Vector3(rr, rr * rng.randf_range(0.6, 0.9), rr * rng.randf_range(0.8, 1.4))
	# --- bushes: along fence lines, beside buildings and scattered in the meadows ---
	var bush_mesh: ArrayMesh = tree_kit["bush"]
	var bpts := []
	var bt := 0
	while bpts.size() < 260 and bt < 6000:
		bt += 1
		var x := rng.randf_range(-104, 104)
		var z := rng.randf_range(-104, 104)
		if _blocked(x, z, 1.2):
			continue
		# cluster bushes into little hedgerows
		for k in range(rng.randi_range(1, 4)):
			var bx := x + k * rng.randf_range(1.2, 1.8)
			var bz := z + rng.randf_range(-0.5, 0.5)
			if not _blocked(bx, bz, 1.2):
				bpts.append([Vector3(bx, -0.05, bz), rng.randf_range(0.7, 1.4), rng.randf() * TAU])
	bush_mm = MultiMesh.new()
	bush_mm.transform_format = MultiMesh.TRANSFORM_3D
	bush_mm.use_colors = true
	bush_mm.mesh = bush_mesh
	bush_mm.instance_count = bpts.size()
	for i in range(bpts.size()):
		var bp: Array = bpts[i]
		var bsc: float = bp[1]
		bush_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, bp[2]).scaled(Vector3(bsc, bsc * rng.randf_range(0.8, 1.1), bsc)), bp[0]))
		bush_seeds.append(rng.randf())
	var binst := MultiMeshInstance3D.new()
	binst.multimesh = bush_mm
	binst.set_meta("patchy", true)
	bush_mat = Nature.puff_mat("puffleaf_a", 0.01, 1.5)
	binst.material_override = bush_mat
	add_child(binst)

## Ferns and drifts of fallen leaves under the woodlot trees.
func _woodland_floor(trees: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var wl: Rect2 = woodwork.WOODLOT.grow(2.0)
	var near_tree := func(x: float, z: float, d: float) -> bool:
		for t in trees:
			var tp: Vector3 = t[0]
			if Vector2(tp.x - x, tp.z - z).length() < d:
				return true
		return false
	# ferns cluster in the shade near trunks
	var fern_pts := []
	var tries := 0
	while fern_pts.size() < 260 and tries < 4000:
		tries += 1
		var x := rng.randf_range(wl.position.x, wl.end.x)
		var z := rng.randf_range(wl.position.y, wl.end.y)
		if near_tree.call(x, z, 1.3) or not near_tree.call(x, z, 5.0):
			continue
		fern_pts.append(Vector3(x, _height(x, z) - 0.03, z))
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.mesh = B.fern_mesh(9, 0.95, 31)
	fmm.instance_count = fern_pts.size()
	for i in range(fern_pts.size()):
		var sc := rng.randf_range(0.65, 1.3)
		fmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc)), fern_pts[i]))
	fern_mat = B.new_plant_mat(0.025, 0.45, 0.7)
	fern_inst = MultiMeshInstance3D.new()
	fern_inst.multimesh = fmm
	fern_inst.material_override = fern_mat
	fern_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fern_inst)
	# leaf litter: little drifts of curled brown leaves lying flat
	var parts := []
	var browns := [Color("7a5a32").srgb_to_linear(), Color("8f6a3a").srgb_to_linear(), Color("6a4c2c").srgb_to_linear(), Color("9a7a44").srgb_to_linear(), Color("5e4a2e").srgb_to_linear()]
	for k in range(16):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.55
		var pos := Vector3(cos(a) * r, 0.02 + rng.randf() * 0.03, sin(a) * r)
		parts.append([B.leaf_mesh(rng.randf_range(0.1, 0.16), rng.randf_range(0.06, 0.09), 0.5), B.xf(pos, Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))), browns[k % 5]])
	var lmm := MultiMesh.new()
	lmm.transform_format = MultiMesh.TRANSFORM_3D
	lmm.mesh = B.merge(parts)
	var lit_pts := []
	tries = 0
	while lit_pts.size() < 700 and tries < 6000:
		tries += 1
		var x := rng.randf_range(wl.position.x, wl.end.x)
		var z := rng.randf_range(wl.position.y, wl.end.y)
		if not near_tree.call(x, z, 4.5):
			continue
		lit_pts.append(Vector3(x, _height(x, z), z))
	lmm.instance_count = lit_pts.size()
	for i in range(lit_pts.size()):
		var sc := rng.randf_range(0.8, 1.6)
		lmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), lit_pts[i]))
	litter_inst = MultiMeshInstance3D.new()
	litter_inst.multimesh = lmm
	litter_inst.material_override = B.plant_mat(0.0, 0.0, 1.0)
	litter_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(litter_inst)

## The colour of a "tree", "pine" or "bush" in season se; s (0 to 1) tells one from the next.
func leaf_colour(kind: String, se: int, s: float) -> Color:
	if kind == "bush":
		return [Color("5da83e").lerp(Color("7cbc48"), s), Color("4a9438").lerp(Color("68a83e"), s), Color("d08838").lerp(Color("b4a040"), s), Color("eef3f6")][se]
	if kind == "pine":
		var c := Color("3f8a58").lerp(Color("5a9e58"), s)
		return c.lerp(Color("eef4f7"), 0.6) if se == 3 else c
	match se:
		0:
			# a few trees in blossom
			return Color("f6b3c6").lerp(Color("fbd6df"), s) if fmod(s * 37.0, 1.0) < 0.14 else Color("5fae42").lerp(Color("8cc850"), s)
		1:
			return Color("46963a").lerp(Color("6cb244"), s)
		2:
			return [Color("ef9436"), Color("e06a3c"), Color("f2ba48"), Color("c8a83e"), Color("d97a3a")][int(s * 5) % 5]
	return Color("f4f8fb").lerp(Color("dfe9f0"), s)

func _apply_season() -> void:
	var se := G.season()
	if not rosa.is_empty():
		Folk.dress_for(rosa, false, se == 3)
	var ga: Color = [Color("6aa53c"), Color("639a38"), Color("a3a24a"), Color("a39a4a")][se]
	var gb: Color = [Color("538f38"), Color("779a3c"), Color("8f8a3e"), Color("8b7a3c")][se]
	ground_mat.set_shader_parameter("grass_a", ga)
	ground_mat.set_shader_parameter("grass_b", gb)
	ground_mat.set_shader_parameter("flowers", [1.0, 0.7, 0.15, 0.0][se])
	ground_mat.set_shader_parameter("snow", 1.0 if se == 3 else 0.0)
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("snowcap"):
			(n as Node3D).visible = se == 3
		for n in get_tree().get_nodes_in_group("autumn"):
			(n as Node3D).visible = se == 2
		for n in get_tree().get_nodes_in_group("bloom"):
			(n as Node3D).visible = se != 3
		snowman_body.collision_layer = B.LAYER_SOLID if se == 3 else 0
	for pm in path_mats:
		pm.set_shader_parameter("grass_col", ga.darkened(0.1) if se != 3 else Color("d8dde0"))
	if bush_mm:
		for i in range(bush_mm.instance_count):
			Lean.paint(bush_mm, i, leaf_colour("bush", se, bush_seeds[i]))
	bush_mat.set_shader_parameter("blossom", [0.16, 0.08, 0.0, 0.0][se])
	grass_inst.visible = se != 3
	if pen_grass:
		pen_grass.visible = se != 3
	if fern_inst:
		fern_inst.visible = se != 3
		litter_inst.visible = se != 3
		fern_mat.set_shader_parameter("tint", [Color(1, 1, 1), Color(0.9, 0.96, 0.85), Color(1.7, 1.0, 0.42), Color(1, 1, 1)][se])
	grass_mat.set_shader_parameter("tint", [Color(1, 1, 1), Color(1.08, 1.02, 0.82), Color(1.2, 0.86, 0.8), Color(1, 1, 1)][se])
	flower_inst.visible = se <= 1
	if shrub_mat:
		shrub_mat.set_shader_parameter("tint", [Color("5da23f"), Color("4f9a3c"), Color("7f9a3c"), Color("b9d3c4")][se])
	if bed_flowers:
		bed_flowers.visible = se <= 2
	if box_blooms:
		box_blooms.visible = se != 3
		box_sprigs.visible = se == 3
	var meadow: Color = [Color("6f9a45"), Color("7d9a42"), Color("9a8f4a"), Color("e6ebee")][se]
	for f in fields:
		f.set_season_meadow(meadow)
		f.set_winter(se == 3)
		f.set_grass_visible(se != 3)
	for i in range(canopy_mm.instance_count):
		Lean.paint(canopy_mm, i, leaf_colour("tree", se, tree_seeds[i]))
	for i in range(pine_mm.instance_count):
		Lean.paint(pine_mm, i, leaf_colour("pine", se, pine_seeds[i]))
	if neighbours:
		neighbours.season()
	rain.emitting = G.weather == "rain"
	snow.emitting = G.weather == "snow"

# =====================================================================
# Buildings
# =====================================================================
## Window glass: pale sky above, deeper blue below, crossed by two soft gleams.
func _pane_texture() -> ImageTexture:
	var im := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var c := Color("6fa9c4").lerp(Color("b4dbe6"), y / 63.0)
			var d := (x + y) / 126.0
			var g := smoothstep(0.05, 0.02, absf(d - 0.42)) * 0.5 + smoothstep(0.025, 0.01, absf(d - 0.53)) * 0.35
			im.set_pixel(x, y, c.lerp(Color.WHITE, g))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

## A louvred shutter with a rounded frame.
func _shutter(h: Node3D, p: Vector3) -> void:
	var leaf := B.mat("6f9a78", 0.7)
	B.mesh_inst(h, B.round_box(Vector3(0.52, 1.72, 0.1), 0.045), p, leaf)
	for k in range(6):
		B.box(h, Vector3(0.36, 0.14, 0.07), p + Vector3(0, -0.6 + k * 0.24, 0.045), B.mat("85b08d", 0.7), Vector3(-0.35, 0, 0))

## The house paint, a little richer than its swatch so the shady side doesn't look grey.
func _wall_col() -> Color:
	var c := Color(G.paint)
	return Color.from_hsv(c.h, minf(c.s * 1.7, 1.0), minf(c.v * 1.08, 1.0))

func _build_buildings() -> void:
	window_mat = StandardMaterial3D.new()
	# bright, sky-blue panes with a soft diagonal gleam
	window_mat.albedo_texture = _pane_texture()
	window_mat.roughness = 0.12
	window_mat.metallic_specular = 0.7
	window_mat.emission_enabled = true
	window_mat.emission = Color("ffcf7a")
	window_mat.emission_energy_multiplier = 0.1
	var white := B.mat("fbf6ea", 0.7)
	var wood := B.wmat("planks", "dcb083", 0.5, 0.85, 0.8, 0.2)
	var dark_wood := B.wmat("boards", "96694a", 1.0, 0.8, 1.0, 0.4)
	# ---- farmhouse ----
	var h := Node3D.new()
	h.position = HOUSE
	add_child(h)
	wall_mat = B.wmat("siding", G.paint, 0.5, 0.8, 0.8, 0.15).duplicate()
	wall_mat.set_shader_parameter("col", _wall_col())
	B.box(h, Vector3(12.4, 0.6, 9.4), Vector3(0, 0.3, 0), B.wmat("stone", "dccfb8", 0.6, 0.9, 1.1, 0.3, 0.0, 0.25))
	B.box(h, Vector3(12, 4.4, 9), Vector3(0, 2.8, 0), wall_mat)
	Roofs.gable(h, 12, 9, 3.6, 5.0, wall_mat, "5b93a0")
	# chimney: a stout brick stack with a stone collar and two clay pots
	B.box(h, Vector3(1.25, 3.2, 1.1), Vector3(3.0, 7.3, -1.5), B.wmat("stone", "cf8468", 1.0, 0.9, 1.2, 0.3))
	B.mesh_inst(h, B.round_box(Vector3(1.55, 0.3, 1.4), 0.12), Vector3(3.0, 8.95, -1.5), B.mat("e9dcc4", 0.85))
	for cx in [-0.3, 0.3]:
		B.cyl(h, 0.2, 0.25, 0.5, Vector3(3.0 + cx, 9.3, -1.5), B.mat("c76a4c", 0.8), Vector3.ZERO, 14)
	var door_m := B.paint_mat("d9705a")
	B.box(h, Vector3(1.7, 2.7, 0.15), Vector3(0, 1.95, 4.53), door_m)
	B.box(h, Vector3(2.0, 0.15, 0.2), Vector3(0, 3.35, 4.55), white)
	B.sphere(h, 0.06, Vector3(0.6, 1.9, 4.65), B.mat("d8b45a", 0.3, 0.8))
	# a pair of panelled door leaves: glazed lights up top, raised panels below
	var panel_m := B.paint_mat("e58670")
	for lx in [-0.43, 0.43]:
		B.box(h, Vector3(0.56, 0.5, 0.03), Vector3(lx, 2.9, 4.6), window_mat)
		B.box(h, Vector3(0.03, 0.5, 0.04), Vector3(lx, 2.9, 4.61), white)
		B.box(h, Vector3(0.56, 0.03, 0.04), Vector3(lx, 2.9, 4.61), white)
		B.box(h, Vector3(0.56, 0.75, 0.04), Vector3(lx, 2.12, 4.61), panel_m)
		B.box(h, Vector3(0.56, 0.68, 0.04), Vector3(lx, 1.2, 4.61), panel_m)
	B.box(h, Vector3(0.05, 2.7, 0.05), Vector3(0, 1.95, 4.615), B.mat("a84f3e", 0.6))
	B.box(h, Vector3(1.5, 0.12, 0.03), Vector3(0, 0.68, 4.615), B.mat("b8954a", 0.3, 0.8))
	# white casing round the opening, and a coir mat on the porch boards
	for sx in [-0.93, 0.93]:
		B.box(h, Vector3(0.16, 2.85, 0.1), Vector3(sx, 1.92, 4.56), white)
	B.box(h, Vector3(1.3, 0.025, 0.62), Vector3(0, 0.37, 5.05), B.tmat("fabric", "9a7446", 2.5, 0.95, 0.0, 1.5))
	for wx in [-3.6, 3.6]:
		B.box(h, Vector3(1.8, 1.6, 0.12), Vector3(wx, 2.6, 4.52), window_mat)
		B.box(h, Vector3(2.0, 0.14, 0.3), Vector3(wx, 1.75, 4.6), white)
		B.box(h, Vector3(2.0, 0.12, 0.16), Vector3(wx, 3.45, 4.56), white)
		B.box(h, Vector3(0.08, 1.6, 0.16), Vector3(wx, 2.6, 4.58), white)
		for sx in [-1.25, 1.25]:
			_shutter(h, Vector3(wx + sx, 2.6, 4.58))
		# window cross bar and gathered lace curtains just inside the glass
		B.box(h, Vector3(1.8, 0.07, 0.14), Vector3(wx, 2.6, 4.58), white)
		for cx in [-0.72, 0.72]:
			B.box(h, Vector3(0.32, 1.5, 0.03), Vector3(wx + cx, 2.62, 4.585), B.tmat("fabric", "f2ece0", 3.0, 0.95, 0.0, 0.6))
	for wz in [-2.0, 2.0]:
		for sx in [-6.06, 6.06]:
			B.box(h, Vector3(0.12, 1.5, 1.6), Vector3(sx, 2.6, wz), window_mat)
			# white casing, sill and glazing bars
			var o := signf(sx) * 0.05
			B.box(h, Vector3(0.1, 1.74, 1.84), Vector3(sx - o * 0.6, 2.6, wz), white)
			B.box(h, Vector3(0.1, 1.5, 1.6), Vector3(sx + o * 0.2, 2.6, wz), window_mat)
			B.box(h, Vector3(0.3, 0.12, 2.0), Vector3(sx + o * 1.5, 1.76, wz), white)
			B.box(h, Vector3(0.06, 0.07, 1.6), Vector3(sx + o * 1.4, 2.6, wz), white)
			B.box(h, Vector3(0.06, 1.5, 0.07), Vector3(sx + o * 1.4, 2.6, wz), white)
	# gable window: casing, cross bars and a small sill
	B.box(h, Vector3(1.64, 1.44, 0.1), Vector3(0, 6.2, 4.47), white)
	B.box(h, Vector3(1.4, 1.2, 0.12), Vector3(0, 6.2, 4.5), window_mat)
	B.box(h, Vector3(1.4, 0.07, 0.06), Vector3(0, 6.2, 4.58), white)
	B.box(h, Vector3(0.07, 1.2, 0.06), Vector3(0, 6.2, 4.58), white)
	B.box(h, Vector3(1.8, 0.1, 0.24), Vector3(0, 5.55, 4.6), white)
	# porch
	B.box(h, Vector3(12.6, 0.35, 3.2), Vector3(0, 0.18, 6.1), wood)
	for px in [-6.0, -2.0, 2.0, 6.0]:
		# turned posts with a chunky foot and collar
		B.cyl(h, 0.13, 0.17, 3.3, Vector3(px, 1.95, 7.5), white, Vector3.ZERO, 14)
		B.mesh_inst(h, B.round_box(Vector3(0.44, 0.34, 0.44), 0.08), Vector3(px, 0.5, 7.5), white)
		B.mesh_inst(h, B.round_box(Vector3(0.42, 0.18, 0.42), 0.07), Vector3(px, 3.4, 7.5), white)
	Roofs.slope(h, Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3(0, 0, 1), -0.16), Vector3(0, 4.0, 4.45)), 3.75, 13.2, "5b93a0", 0.5, true)
	B.box(h, Vector3(2.2, 0.18, 0.8), Vector3(0, 0.09, 8.0), wood)
	for px in [-6.0, 6.0]:
		B.box(h, Vector3(0.1, 0.8, 3.0), Vector3(px, 0.75, 6.1), white)
	# porch railing balusters and a top rail
	for side in [-1.0, 1.0]:
		var x0: float = side * 6.0
		for k in range(9):
			var bx: float = x0 - side * (0.45 + k * 0.42)
			if absf(bx) < 1.4:
				continue
			B.box(h, Vector3(0.07, 0.75, 0.07), Vector3(bx, 0.72, 7.5), white)
		B.box(h, Vector3(4.4, 0.1, 0.14), Vector3(side * 3.75, 1.12, 7.5), white)
	# scallops along the porch eave, a swag of bulbs behind them and two flower baskets
	for k in range(33):
		B.cyl(h, 0.2, 0.2, 0.05, Vector3(-6.4 + k * 0.4, 3.46, 8.12), white if k % 2 == 0 else B.mat("8fb9c2", 0.8), Vector3(PI / 2.0, 0, 0), 18)
	var fern_m := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
	fern_m.set_shader_parameter("tint", Color("7fb356"))
	for bx in [-3.9, 3.9]:
		B.cyl(h, 0.012, 0.012, 0.75, Vector3(bx, 3.05, 7.35), white, Vector3.ZERO, 6)
		B.sphere(h, 0.26, Vector3(bx, 2.55, 7.35), B.mat("c98f5c", 0.85), Vector3(1, 0.75, 1), 22)
		B.mesh_inst(h, Nature.shrub_mesh(), Vector3(bx, 2.5, 7.35), fern_m).scale = Vector3(0.75, 0.6, 0.75)
		Nature.roses(h, Vector3(bx, 2.72, 7.35), 0.31, 18, 0.065, ["ff9fc4", "fff6e8", "ffb48f"])
	# climbing roses up the two middle posts and over the steps
	for sx in [-2.0, 2.0]:
		for k in range(6):
			var ry := 0.75 + k * 0.5
			var ra: float = k * 1.9 + sx
			var rp := Vector3(sx + cos(ra) * 0.1, ry - 0.12, 7.5 + sin(ra) * 0.1)
			B.mesh_inst(h, Nature.shrub_mesh(), rp, fern_m, Vector3(0, ra, 0)).scale = Vector3.ONE * (0.5 - k * 0.025)
			Nature.roses(h, rp + Vector3(0, 0.13, 0), 0.2, 8, 0.055, ["ff8fa3", "ffc2cb", "fff6e8"])
	# gutters and downpipes
	var tin := B.mat("fdf6e6", 0.6)
	for gz in [-4.95, 4.95]:
		B.cyl(h, 0.09, 0.09, 13.0, Vector3(0, 4.95, gz), tin, Vector3(0, 0, PI / 2.0), 10)
	for dx in [-6.25, 6.25]:
		B.cyl(h, 0.06, 0.06, 4.9, Vector3(dx, 2.5, -4.95), tin, Vector3.ZERO, 8)
		B.box(h, Vector3(0.3, 0.08, 0.5), Vector3(dx, 0.04, -5.1), B.wmat("stone", "9a948a", 1.0, 0.9, 1.0, 0.5, 0.0, 0.6))
	B.solid(h, Vector3(12.2, 8, 9.2), Vector3(0, 4, 0))
	# mailbox: a round-topped tin box on a post; the red flag goes up when a letter comes
	var mb := Node3D.new()
	mb.position = MAILBOX
	add_child(mb)
	B.box(mb, Vector3(0.12, 1.1, 0.12), Vector3(0, 0.55, 0), wood)
	B.box(mb, Vector3(0.3, 0.05, 0.5), Vector3(0, 1.11, 0), wood)
	var tin_blue := B.mat("5b9cc6", 0.45)
	B.box(mb, Vector3(0.36, 0.2, 0.56), Vector3(0, 1.23, 0), tin_blue)
	B.cyl(mb, 0.18, 0.18, 0.56, Vector3(0, 1.33, 0), tin_blue, Vector3(PI / 2.0, 0, 0), 18)
	var lid_m := B.mat("4a86ae", 0.45)
	B.box(mb, Vector3(0.37, 0.21, 0.02), Vector3(0, 1.23, 0.285), lid_m)
	B.cyl(mb, 0.186, 0.186, 0.02, Vector3(0, 1.33, 0.285), lid_m, Vector3(PI / 2.0, 0, 0), 18)
	B.box(mb, Vector3(0.07, 0.025, 0.035), Vector3(0, 1.44, 0.305), B.mat("c9ced4", 0.3, 0.8))
	var flag_m := B.mat("c8342b", 0.6)
	mail_flag = Node3D.new()
	mail_flag.position = Vector3(0.2, 1.26, 0.12)
	mb.add_child(mail_flag)
	B.box(mail_flag, Vector3(0.02, 0.03, 0.3), Vector3(0, 0, -0.14), flag_m)
	B.box(mail_flag, Vector3(0.02, 0.12, 0.1), Vector3(0, 0.045, -0.26), flag_m)
	B.cyl(mail_flag, 0.02, 0.02, 0.03, Vector3(-0.01, 0, 0), B.mat("c9ced4", 0.3, 0.8), Vector3(0, 0, PI / 2.0), 8)
	# ---- barn ----
	var b := Node3D.new()
	b.position = BARN
	add_child(b)
	var red := B.wmat("boards", "db6b55", 0.4, 0.85, 0.8, 0.25)
	B.box(b, Vector3(14, 6.5, 12), Vector3(0, 3.25, 0), red)
	B.box(b, Vector3(14.3, 0.5, 12.3), Vector3(0, 0.25, 0), B.wmat("stone", "c4baa8", 0.5, 0.9, 1.4, 0.8, 0.0, 1.0))
	Roofs.gable(b, 14, 12, 4.8, 6.5, red, "7d6a72", 0.7, 0.85)
	B.box(b, Vector3(5.4, 5.0, 0.15), Vector3(0, 2.5, 6.03), B.wmat("boards", "c95a47", 0.6, 0.85, 0.8, 0.25))
	B.box(b, Vector3(5.8, 0.34, 0.26), Vector3(0, 5.1, 6.1), white)
	for sx in [-2.75, 0.0, 2.75]:
		B.box(b, Vector3(0.3, 5.0, 0.24), Vector3(sx, 2.5, 6.12), white)
	for sgn in [-1.0, 1.0]:
		for ox in [-1.37, 1.37]:
			B.box(b, Vector3(0.26, 5.6, 0.16), Vector3(ox, 2.5, 6.14), white, Vector3(0, 0, sgn * 0.5))
	B.box(b, Vector3(2.2, 1.8, 0.15), Vector3(0, 8.0, 6.03), B.wmat("boards", "c95a47", 0.6, 0.85, 0.8, 0.25))
	B.box(b, Vector3(2.4, 2.0, 0.1), Vector3(0, 8.0, 6.0), white)
	B.solid(b, Vector3(14, 10, 12), Vector3(0, 5, 0))
	_barn_details(b, red, white)
	var bale_m := ShaderMaterial.new()
	bale_m.shader = Shader.new()
	bale_m.shader.code = BALE_CODE
	bale_m.set_shader_parameter("noise_tex", path_noise)
	for k in range(4):
		var bale := B.cyl(b, 0.75, 0.75, 1.2, Vector3(8.2, 0.7, 3.0 - k * 1.7), bale_m, Vector3(0, 0, PI / 2.0), 20)
		bale.rotation.y = 0.1 * k
		# a round bale settles under its own weight
		bale.scale = Vector3(0.93, 1.0, 1.0)
	B.solid(b, Vector3(1.6, 2, 7), Vector3(8.2, 1, 0.5))
	# ---- coop ----
	var c := Node3D.new()
	c.position = COOP
	add_child(c)
	var cream := B.wmat("boards", "f9e2a4", 0.55, 0.85, 0.8, 0.25)
	B.box(c, Vector3(6, 0.5, 5), Vector3(0, 0.25, 0), B.mat("7a6a55"))
	B.box(c, Vector3(6, 2.6, 5), Vector3(0, 1.8, 0), cream)
	Roofs.gable(c, 6, 5, 1.8, 3.1, cream, "d9705a", 0.55, 0.5)
	B.box(c, Vector3(1.2, 1.6, 0.12), Vector3(-1.4, 1.3, 2.52), dark_wood)
	B.box(c, Vector3(1.0, 0.8, 0.12), Vector3(1.4, 2.0, 2.52), window_mat)
	B.box(c, Vector3(0.8, 0.08, 2.2), Vector3(1.8, 0.3, -3.3), wood, Vector3(-0.25, 0, 0))
	B.solid(c, Vector3(6, 5, 5), Vector3(0, 2.5, 0))
	_coop_details(c, white, dark_wood, wood)
	# ---- silo & grain bins ----
	_grain_tower(SILO, 3.8, 13.0, "fdf3dc", "f7e6c2", "e0705e")
	_grain_tower(SILO + Vector3(9, 0, -1), 3.0, 6.4, "b9dccf", "a5cfc0", "f0b45a")
	_silo_details()
	_build_winter()
	_build_autumn()
	B.solid_cyl(self, 3.9, 16, SILO + Vector3(0, 8, 0))
	B.solid_cyl(self, 3.1, 10, SILO + Vector3(9, 5, -1))
	# ---- fuel pump & tank ----
	var p := Node3D.new()
	p.position = PUMP
	add_child(p)
	# a plump butter-yellow tank on wooden cradles, with coral hoops and a big round badge
	var tank := B.mat("f7d27e", 0.5)
	var coral := B.mat("e0705e", 0.55)
	var ivy := B.mat("fdf6e6", 0.6)
	var teal := B.mat("8fbfb0", 0.65)
	var oak := B.mat("d9a875", 0.75)
	B.mesh_inst(p, B.round_cyl(1.02, 1.02, 3.3, 40), Vector3(-2.5, 1.65, 0), tank, Vector3(0, 0, PI / 2.0))
	for ex in [-4.1, -0.9]:
		B.sphere(p, 1.0, Vector3(ex, 1.65, 0), tank, Vector3(0.42, 1, 1), 36)
	for bx in [-3.55, -1.45]:
		B.mesh_inst(p, B.round_cyl(1.08, 1.08, 0.2, 40), Vector3(bx, 1.65, 0), coral, Vector3(0, 0, PI / 2.0))
		B.mesh_inst(p, B.round_box(Vector3(0.34, 0.95, 1.7), 0.1), Vector3(bx, 0.46, 0), oak)
		B.mesh_inst(p, B.round_box(Vector3(0.5, 0.18, 2.0), 0.07), Vector3(bx, 0.1, 0), oak)
	B.cyl(p, 0.2, 0.24, 0.2, Vector3(-2.5, 2.72, 0), ivy, Vector3.ZERO, 22)
	B.sphere(p, 0.22, Vector3(-2.5, 2.84, 0), coral, Vector3(1, 0.6, 1), 22)
	B.cyl(p, 0.62, 0.62, 0.1, Vector3(-2.5, 1.65, 1.02), ivy, Vector3(PI / 2.0, 0, 0), 40)
	B.cyl(p, 0.53, 0.53, 0.1, Vector3(-2.5, 1.65, 1.045), teal, Vector3(PI / 2.0, 0, 0), 40)
	# a fuel drop on the badge
	B.sphere(p, 0.19, Vector3(-2.5, 1.72, 1.09), ivy, Vector3(1, 1, 0.35), 24)
	B.cyl(p, 0.0, 0.165, 0.27, Vector3(-2.5, 1.94, 1.09), ivy, Vector3.ZERO, 24).scale.z = 0.35
	var dl := Label3D.new()
	dl.font = B.font("Fredoka", 700)
	dl.text = "FUEL"
	dl.font_size = 64
	dl.pixel_size = 0.0036
	dl.outline_size = 0
	dl.double_sided = false
	dl.modulate = Color("fdf6e6")
	dl.position = Vector3(-2.5, 1.36, 1.105)
	p.add_child(dl)
	# the pump: round-shouldered, with a glowing globe, a dial and a looped hose
	B.mesh_inst(p, B.round_box(Vector3(1.5, 0.16, 1.2), 0.07), Vector3(0, 0.07, 0.05), B.mat("d9cdb8", 0.9))
	B.mesh_inst(p, B.round_box(Vector3(0.95, 1.75, 0.68), 0.2), Vector3(0, 0.98, 0), coral)
	B.mesh_inst(p, B.round_box(Vector3(1.02, 0.2, 0.75), 0.09), Vector3(0, 0.3, 0), ivy)
	B.mesh_inst(p, B.round_box(Vector3(0.7, 0.5, 0.1), 0.05), Vector3(0, 0.78, 0.33), ivy)
	B.cyl(p, 0.31, 0.31, 0.08, Vector3(0, 1.4, 0.34), ivy, Vector3(PI / 2.0, 0, 0), 32)
	B.cyl(p, 0.25, 0.25, 0.08, Vector3(0, 1.4, 0.355), teal, Vector3(PI / 2.0, 0, 0), 32)
	B.mesh_inst(p, B.round_box(Vector3(0.04, 0.2, 0.03), 0.014), Vector3(0.05, 1.46, 0.405), ivy, Vector3(0, 0, -0.6))
	B.cyl(p, 0.13, 0.17, 0.12, Vector3(0, 1.9, 0), ivy, Vector3.ZERO, 22)
	var globe := StandardMaterial3D.new()
	globe.albedo_color = Color("fff1cf")
	globe.emission_enabled = true
	globe.emission = Color("ffd995")
	globe.emission_energy_multiplier = 0.55
	globe.roughness = 0.3
	B.sphere(p, 0.27, Vector3(0, 2.17, 0), globe, Vector3.ONE, 28)
	var hose := B.mat("5f7f86", 0.6)
	var hang: Array = [Vector3(0.46, 1.2, 0.05), Vector3(0.72, 0.95, 0.08), Vector3(0.84, 0.6, 0.12), Vector3(0.78, 0.36, 0.17), Vector3(0.64, 0.42, 0.22), Vector3(0.58, 0.8, 0.24), Vector3(0.56, 1.25, 0.22)]
	for k in range(hang.size() - 1):
		var h0: Vector3 = hang[k]
		var h1: Vector3 = hang[k + 1]
		var tube := B.cyl(p, 0.045, 0.045, h0.distance_to(h1), (h0 + h1) * 0.5, hose, Vector3.ZERO, 12)
		tube.basis = Basis(Quaternion(Vector3.UP, (h1 - h0).normalized()))
		B.sphere(p, 0.046, h1, hose, Vector3.ONE, 12)
	B.mesh_inst(p, B.round_box(Vector3(0.13, 0.32, 0.12), 0.04), Vector3(0.56, 1.38, 0.2), ivy)
	B.cyl(p, 0.06, 0.06, 0.62, Vector3(-0.6, 0.55, 0), hose, Vector3(0, 0, PI / 2.0), 12)
	# a flower tub to soften the corner
	B.cyl(p, 0.4, 0.31, 0.46, Vector3(-4.75, 0.23, 0.9), oak, Vector3.ZERO, 24)
	B.cyl(p, 0.42, 0.42, 0.07, Vector3(-4.75, 0.4, 0.9), ivy, Vector3.ZERO, 24)
	Nature.wild(p, Vector3(-4.75, 0.44, 0.9), 0.32, 11, 0.42)
	B.solid(p, Vector3(5, 3, 2.2), Vector3(-1.5, 1.5, 0))
	# ---- market stand ----
	var m := Node3D.new()
	m.position = MARKET
	add_child(m)
	var honey := B.mat("d9a875", 0.7)
	var ivory := B.mat("fdf6e6", 0.7)
	# counter: painted boards with a rounded top and a striped cloth skirt along it
	B.mesh_inst(m, B.round_box(Vector3(6, 1.1, 1.3), 0.08), Vector3(0, 0.55, 0), B.mat("8fbfb0", 0.75))
	for k in range(16):
		B.mesh_inst(m, B.round_box(Vector3(0.34, 0.86, 0.06), 0.028), Vector3(-2.775 + k * 0.37, 0.52, 0.66), B.mat("a5cfc0", 0.75))
	B.mesh_inst(m, B.round_box(Vector3(6.3, 0.14, 1.66), 0.06), Vector3(0, 1.14, 0), honey)
	for k in range(21):
		B.cyl(m, 0.16, 0.16, 0.03, Vector3(-3.0 + k * 0.3, 1.06, 0.84), B.mat("e0705e" if k % 2 == 0 else "fdf6e6", 0.95), Vector3(PI / 2.0, 0, 0), 18)
	for px in [-2.9, 2.9]:
		for pz in [[0.7, 3.4], [-1.7, 3.75]]:
			B.cyl(m, 0.09, 0.11, pz[1], Vector3(px, float(pz[1]) * 0.5, pz[0]), ivory, Vector3.ZERO, 16)
			B.mesh_inst(m, B.round_box(Vector3(0.34, 0.24, 0.34), 0.08), Vector3(px, 0.12, pz[0]), honey)
	# a plump striped awning, each stripe swelling between its seams, with round scallops
	for k in range(10):
		var col: StandardMaterial3D = B.mat("e0705e" if k % 2 == 0 else "fdf6e6", 0.92)
		var ax := -2.97 + k * 0.66
		B.mesh_inst(m, B.round_box(Vector3(0.67, 0.2, 3.3), 0.098), Vector3(ax, 3.52, -0.5), col, Vector3(0.2, 0, 0))
		B.cyl(m, 0.33, 0.33, 0.07, Vector3(ax, 3.12, 1.13), col, Vector3(PI / 2.0, 0, 0), 24)
	# little flags along the ridge, and bulbs under the scallops
	for k in range(5):
		var fx := -2.6 + k * 1.3
		B.cyl(m, 0.02, 0.025, 0.55, Vector3(fx, 4.05, -2.05), honey, Vector3.ZERO, 8)
		B.sphere(m, 0.05, Vector3(fx, 4.35, -2.05), B.mat("f3cf7c", 0.5), Vector3.ONE, 12)
		B.mesh_inst(m, B.round_box(Vector3(0.36, 0.2, 0.025), 0.012), Vector3(fx + 0.2, 4.2, -2.05), B.mat(["f3cf7c", "8fb8b4", "e79a8f", "a9c08a", "8fa7cf"][k], 0.9), Vector3(0, 0.15, 0.05))
	# crates of produce, each its own shape, tilted toward the customer
	var kinds := ["potato", "carrot", "corn", "tomato", "apple"]
	for k in range(kinds.size()):
		var x := -2.4 + k * 1.2
		var crate := Node3D.new()
		crate.position = Vector3(x, 1.2, 0.1)
		crate.rotation.x = 0.18
		m.add_child(crate)
		var slat := B.mat("e0b684", 0.8)
		B.box(crate, Vector3(1.0, 0.05, 0.8), Vector3(0, 0.03, 0), slat)
		for sz in [-0.38, 0.38]:
			B.box(crate, Vector3(1.0, 0.28, 0.04), Vector3(0, 0.15, sz), slat)
		for sx in [-0.48, 0.48]:
			B.box(crate, Vector3(0.04, 0.28, 0.8), Vector3(sx, 0.15, 0), slat)
		_produce(crate, kinds[k])
	# a sheaf of wheat tied with a ribbon at one end of the counter, a pumpkin at the other
	for j in range(9):
		var an := j * 2.4
		B.mesh_inst(m, Crops.mesh("wheat"), Vector3(-2.85 + cos(an) * 0.05, 1.18, 0.5 + sin(an) * 0.05), B.plant_mat(0.01), Vector3(sin(an) * 0.16, an, -cos(an) * 0.16)).scale = Vector3.ONE * 0.62
	B.cyl(m, 0.12, 0.12, 0.07, Vector3(-2.85, 1.45, 0.5), B.mat("e0705e", 0.7), Vector3.ZERO, 16)
	B.mesh_inst(m, Crops.mesh("pumpkin"), Vector3(2.85, 1.2, 0.5), B.plant_mat(0.0), Vector3(0, 0.8, 0)).scale = Vector3.ONE * 0.62
	# Rosa stands on a low platform behind the counter so you can see her over the crates
	B.box(m, Vector3(5.6, 0.5, 1.5), Vector3(0, 0.25, -1.55), B.tmat("planks", "8f6a48", 0.8, 0.85))
	# hanging baskets of flowers on the front posts
	for px in [-2.9, 2.9]:
		B.box(m, Vector3(0.35, 0.04, 0.04), Vector3(px + signf(px) * 0.16, 2.55, 0.7), B.mat("3a3a3a", 0.6, 0.5))
		B.cyl(m, 0.003, 0.003, 0.3, Vector3(px + signf(px) * 0.3, 2.4, 0.7), B.mat("3a3a3a", 0.6, 0.5), Vector3.ZERO, 3)
		var bx: float = px + signf(px) * 0.3
		B.sphere(m, 0.2, Vector3(bx, 2.17, 0.7), B.mat("c99c60", 0.9), Vector3(1, 0.7, 1), 18)
		var hm := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
		hm.set_shader_parameter("tint", Color("6fae4a"))
		B.mesh_inst(m, Nature.shrub_mesh(), Vector3(bx, 2.1, 0.7), hm).scale = Vector3(0.58, 0.45, 0.58)
		var blooms := []
		for f in range(9):
			var fa := f * 2.4
			var tilt := 0.35 + 0.09 * f
			blooms.append([Transform3D(Basis.from_euler(Vector3(sin(fa) * tilt, fa, -cos(fa) * tilt)), Vector3(bx, 2.13, 0.7)), Color(["ff9fc4", "ffd84f", "fff6e8"][f % 3]).srgb_to_linear()])
		Nature.scatter(m, Nature.flower("round", 0.3, 0.07), blooms, B.plant_mat(0.01), true)
	# a hanging scale and a chalkboard of today's prices on an easel
	B.box(m, Vector3(0.03, 0.4, 0.03), Vector3(1.5, 2.6, 0.2), B.mat("3a3a3a", 0.6, 0.5))
	B.cyl(m, 0.12, 0.12, 0.08, Vector3(1.5, 2.34, 0.2), B.mat("c9ced4", 0.3, 0.8), Vector3(PI / 2.0, 0, 0), 14)
	B.cyl(m, 0.17, 0.12, 0.05, Vector3(1.5, 2.12, 0.2), B.mat("c9ced4", 0.3, 0.8), Vector3.ZERO, 14)
	var easel := Node3D.new()
	easel.position = Vector3(-3.7, 0, 1.4)
	easel.rotation.y = 0.35
	m.add_child(easel)
	for lx in [-0.3, 0.3]:
		B.box(easel, Vector3(0.05, 1.3, 0.05), Vector3(lx, 0.62, 0), wood, Vector3(-0.12, 0, 0))
	B.box(easel, Vector3(0.05, 1.25, 0.05), Vector3(0, 0.6, -0.3), wood, Vector3(0.35, 0, 0))
	B.mesh_inst(easel, B.round_box(Vector3(1.02, 0.78, 0.06), 0.03), Vector3(0, 0.98, 0.05), B.mat("c98f5c", 0.8), Vector3(-0.12, 0, 0))
	B.mesh_inst(easel, B.round_box(Vector3(0.9, 0.66, 0.03), 0.014), Vector3(0, 0.98, 0.078), B.mat("3f5a50", 0.95), Vector3(-0.12, 0, 0))
	Nature.roses(easel, Vector3(-0.44, 1.35, 0.06), 0.05, 3, 0.06, ["ff9fb2", "fff0f4", "f3cf7c"])
	var chalk := Label3D.new()
	chalk.font = B.font("Fredoka", 600)
	chalk.text = "FRESH TODAY\npotatoes · carrots\ncorn · tomatoes\neggs & milk"
	chalk.font_size = 26
	chalk.pixel_size = 0.0035
	chalk.modulate = Color("eeeadf")
	chalk.outline_size = 0
	chalk.double_sided = false
	chalk.position = Vector3(0, 0.98, 0.102)
	chalk.rotation.x = -0.12
	easel.add_child(chalk)
	# Sign board hung from the front posts, under the awning (a floating label
	# used to cut through the awning's tilted front edge).
	B.mesh_inst(m, B.round_box(Vector3(4.7, 0.66, 0.1), 0.045), Vector3(0, 2.6, 0.95), B.mat("c98f5c", 0.7))
	B.mesh_inst(m, B.round_box(Vector3(4.54, 0.5, 0.1), 0.045), Vector3(0, 2.6, 0.965), B.mat("fdf3dc", 0.8))
	for bx in [-1.9, 1.9]:
		B.cyl(m, 0.02, 0.02, 0.35, Vector3(bx, 3.05, 0.95), B.mat("8a6a4a", 0.9), Vector3.ZERO, 8)
		# a painted tomato at each end
		B.sphere(m, 0.13, Vector3(bx * 1.07, 2.58, 1.015), B.mat("e0604e", 0.6), Vector3(1.1, 0.95, 0.25), 20)
		B.sphere(m, 0.06, Vector3(bx * 1.07, 2.7, 1.02), B.mat("7fa84e", 0.8), Vector3(1.3, 0.5, 0.3), 12)
	var sign := Label3D.new()
	sign.font = B.font("Fredoka", 600)
	sign.text = "Rosa's Fresh Market"
	sign.font_size = 72
	sign.pixel_size = 0.0052
	sign.modulate = Color("6b4429")
	sign.outline_size = 0
	sign.double_sided = false
	sign.position = Vector3(0, 2.6, 1.02)
	m.add_child(sign)
	B.solid(m, Vector3(6.2, 3, 1.5), Vector3(0, 1.5, 0))
	var glow := OmniLight3D.new()      # keeps Rosa and her crates bright under the awning
	glow.light_color = Color("ffe6c0")
	glow.light_energy = 0.9
	glow.light_specular = 0.0
	glow.omni_range = 4.2
	glow.position = Vector3(0, 2.5, 0.0)
	m.add_child(glow)
	_build_order_board(m)
	# barrels of fruit and a sack beside the stand
	for k in range(3):
		var bp := Vector3(3.8, 0, -0.5 + k * 1.0)
		B.cyl(m, 0.36, 0.42, 0.42, bp + Vector3(0, 0.55, 0), B.mat("c98f5c", 0.8), Vector3.ZERO, 24)
		B.cyl(m, 0.42, 0.36, 0.42, bp + Vector3(0, 0.2, 0), B.mat("c98f5c", 0.8), Vector3.ZERO, 24)
		for hy in [0.12, 0.38, 0.65]:
			B.cyl(m, 0.41 if hy != 0.38 else 0.435, 0.41 if hy != 0.38 else 0.435, 0.05, bp + Vector3(0, hy, 0), B.mat("8a7a68", 0.5, 0.3), Vector3.ZERO, 24)
		for q in range(12):
			var qa := q * 2.4
			var qr := 0.075 * sqrt(float(q))
			B.sphere(m, 0.095, bp + Vector3(cos(qa) * qr, 0.86 - qr * 0.35, sin(qa) * qr), B.mat([["d9483c", "e0604e"], ["a9c84e", "c4d860"], ["f0a03c", "f6b85a"]][k][q % 2], 0.4), Vector3(1, 0.92, 1), 12)

## Produce heaped in a market crate (local to the crate, its floor at y 0.05).
## Barn dressing: white corner boards, framed side windows, a louvred cupola
## with a weathervane on the ridge, and a gooseneck lamp over the big doors.
func _barn_details(b: Node3D, red: Material, white: Material) -> void:
	for sx in [-7.03, 7.03]:
		for sz in [-6.03, 6.03]:
			B.box(b, Vector3(0.42, 6.5, 0.42), Vector3(sx, 3.25, sz), white)
		for z in [-3.6, 0.0, 3.6]:
			var o := signf(sx) * 0.06
			B.box(b, Vector3(0.1, 1.3, 1.5), Vector3(sx + o * 0.5, 3.9, z), white)
			B.box(b, Vector3(0.1, 1.06, 1.26), Vector3(sx + o, 3.9, z), window_mat)
			B.box(b, Vector3(0.08, 0.08, 1.26), Vector3(sx + o * 1.8, 3.9, z), white)
			B.box(b, Vector3(0.08, 1.06, 0.08), Vector3(sx + o * 1.8, 3.9, z), white)
			B.box(b, Vector3(0.22, 0.1, 1.7), Vector3(sx + o * 2.0, 3.2, z), white)
	# cupola astride the ridge
	var cup := Node3D.new()
	cup.position = Vector3(0, 10.9, 0)
	b.add_child(cup)
	B.box(cup, Vector3(1.6, 1.5, 1.6), Vector3(0, 0.75, 0), red)
	for s in [Vector3(0, 0, 0.81), Vector3(0, 0, -0.81), Vector3(0.81, 0, 0), Vector3(-0.81, 0, 0)]:
		var along_x := absf(s.z) > 0.0
		for k in range(5):
			var sz := Vector3(1.1, 0.07, 0.06) if along_x else Vector3(0.06, 0.07, 1.1)
			B.box(cup, sz, s + Vector3(0, 0.45 + k * 0.16, 0), white, Vector3(0.35 if along_x else 0.0, 0, 0.0 if along_x else 0.35))
	Roofs.gable(cup, 1.6, 1.6, 0.75, 1.5, red, "7d6a72", 0.25, 0.34)
	# weathervane: rod, compass arms and an arrow
	var vane_m := B.mat("2e2b28", 0.5, 0.6)
	B.cyl(cup, 0.03, 0.03, 1.4, Vector3(0, 2.75, 0), vane_m, Vector3.ZERO, 6)
	B.box(cup, Vector3(0.9, 0.03, 0.03), Vector3(0, 2.75, 0), vane_m)
	B.box(cup, Vector3(0.03, 0.03, 0.9), Vector3(0, 2.75, 0), vane_m)
	var arrow := Node3D.new()
	arrow.position = Vector3(0, 3.25, 0)
	arrow.rotation.y = 0.6
	cup.add_child(arrow)
	B.box(arrow, Vector3(1.3, 0.04, 0.04), Vector3.ZERO, vane_m)
	B.box(arrow, Vector3(0.22, 0.22, 0.02), Vector3(0.62, 0, 0), vane_m, Vector3(0, 0, PI / 4.0))
	B.box(arrow, Vector3(0.3, 0.28, 0.02), Vector3(-0.55, 0.04, 0), vane_m)
	# gooseneck lamp over the doors
	var shade := B.mat("2f4a3a", 0.5, 0.4)
	B.cyl(b, 0.035, 0.035, 0.7, Vector3(0, 5.65, 6.45), shade, Vector3(PI / 2.0, 0, 0), 6)
	B.cyl(b, 0.05, 0.36, 0.22, Vector3(0, 5.5, 6.8), shade, Vector3.ZERO, 16)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color("fff0c8")
	bulb.emission_enabled = true
	bulb.emission = Color("ffd890")
	bulb.emission_energy_multiplier = 1.5
	B.sphere(b, 0.09, Vector3(0, 5.4, 6.8), bulb)
	barn_bulb = bulb
	# a warm pool of light on the barn doors after dark
	barn_light = SpotLight3D.new()
	barn_light.light_color = Color("ffcf88")
	barn_light.spot_range = 9.0
	barn_light.spot_angle = 50.0
	barn_light.spot_attenuation = 0.8
	barn_light.shadow_enabled = false
	barn_light.position = Vector3(0, 5.3, 6.8)
	barn_light.rotation = Vector3(-PI / 2.0 + 0.25, 0, 0)
	barn_light.visible = false
	b.add_child(barn_light)

## Coop dressing: white corner boards, a framed and braced door, a framed window with
## a sill, a pop-hole over the hen ramp, and a lidded nest box on the side.
func _coop_details(c: Node3D, white: Material, dark_wood: Material, wood: Material) -> void:
	for sx in [-3.02, 3.02]:
		for sz in [-2.52, 2.52]:
			B.box(c, Vector3(0.16, 2.6, 0.16), Vector3(sx, 1.8, sz), white)
	# door: frame, Z brace and a latch
	B.box(c, Vector3(1.44, 0.12, 0.08), Vector3(-1.4, 2.16, 2.58), white)
	for dx in [-0.66, 0.66]:
		B.box(c, Vector3(0.12, 1.66, 0.08), Vector3(-1.4 + dx, 1.33, 2.58), white)
	for dy in [0.8, 1.85]:
		B.box(c, Vector3(1.1, 0.1, 0.04), Vector3(-1.4, dy, 2.6), wood)
	B.box(c, Vector3(1.25, 0.1, 0.04), Vector3(-1.4, 1.32, 2.61), wood, Vector3(0, 0, 0.75))
	B.box(c, Vector3(0.05, 0.16, 0.05), Vector3(-0.95, 1.35, 2.64), B.mat("3a3a3a", 0.4, 0.6))
	# window frame, glazing bars and sill
	B.box(c, Vector3(1.2, 0.1, 0.08), Vector3(1.4, 2.45, 2.58), white)
	B.box(c, Vector3(1.2, 0.1, 0.08), Vector3(1.4, 1.55, 2.58), white)
	for dx in [-0.55, 0.0, 0.55]:
		B.box(c, Vector3(0.08 if dx != 0.0 else 0.05, 0.85, 0.08), Vector3(1.4 + dx, 2.0, 2.58), white)
	B.box(c, Vector3(0.05, 0.05, 0.06), Vector3(1.4, 2.0, 2.59), white)
	B.box(c, Vector3(1.0, 0.05, 0.06), Vector3(1.4, 2.0, 2.59), white)
	B.box(c, Vector3(1.4, 0.08, 0.22), Vector3(1.4, 1.48, 2.64), white)
	# pop-hole at the top of the hen ramp, with a little sliding door above it
	B.box(c, Vector3(0.5, 0.55, 0.04), Vector3(1.8, 0.85, -2.52), B.mat("1e1812", 0.95))
	B.box(c, Vector3(0.66, 0.08, 0.08), Vector3(1.8, 1.16, -2.55), white)
	B.box(c, Vector3(0.56, 0.5, 0.04), Vector3(1.8, 1.45, -2.56), dark_wood)
	# rungs on the ramp
	for k in range(5):
		var rz := -2.75 - k * 0.38
		B.box(c, Vector3(0.7, 0.04, 0.04), Vector3(1.8, 0.62 - k * 0.095, rz), wood)
	# nest box bumped out of the east wall
	B.box(c, Vector3(0.7, 0.8, 2.4), Vector3(3.35, 1.3, 0), wood)
	Roofs.slope(c, Transform3D(Basis(Vector3(0, 0, 1), -0.35), Vector3(2.98, 1.9, 0)), 0.95, 2.6, "d9705a", 0.32, true)
	for k in range(3):
		B.box(c, Vector3(0.04, 0.05, 0.35), Vector3(3.72, 1.55, -0.8 + k * 0.8), B.mat("3a3a3a", 0.4, 0.6))
	for k in range(2):
		B.box(c, Vector3(0.6, 0.06, 0.06), Vector3(3.35, 0.95, -0.4 + k * 0.8), white)
	# gable vent
	B.box(c, Vector3(0.6, 0.4, 0.06), Vector3(0, 3.7, 2.53), white)
	for k in range(3):
		B.box(c, Vector3(0.5, 0.05, 0.05), Vector3(0, 3.58 + k * 0.12, 2.57), B.mat("6a5a4a", 0.8), Vector3(0.5, 0, 0))

## Silo dressing: concrete footing, a caged ladder, roof railing and vent,
## and a yellow fill pipe running up the side from a ground hopper.
## A plump storybook grain tower: soft upright ribs, coloured hoops and a scalloped,
## domed cap with a golden knob.
func _grain_tower(at: Vector3, r: float, h: float, c1: String, c2: String, cap: String) -> void:
	var g := Node3D.new()
	g.position = at
	add_child(g)
	var cm := B.mat(cap, 0.7)
	B.cyl(g, r + 0.32, r + 0.45, 0.5, Vector3(0, 0.22, 0), B.wmat("stone", "d9cdb8", 0.6, 0.9), Vector3.ZERO, 48)
	B.cyl(g, r - 0.05, r - 0.05, h, Vector3(0, h * 0.5, 0), B.mat(c2, 0.8), Vector3.ZERO, 48)
	var n := int(r * 7.4)
	var w := TAU * r / n
	for k in range(n):
		var a := k * TAU / n
		B.mesh_inst(g, B.round_box(Vector3(w * 0.96, h - 0.3, 0.26), 0.12), Vector3(sin(a) * (r - 0.06), h * 0.5 + 0.2, cos(a) * (r - 0.06)), B.mat(c1 if k % 2 == 0 else c2, 0.8), Vector3(0, a, 0))
	for y in [1.0, h * 0.36, h * 0.68, h - 0.35]:
		B.mesh_inst(g, B.round_cyl(r + 0.16, r + 0.16, 0.34, 48), Vector3(0, y, 0), cm)
	# the cap: a dome with a skirt of round scallops
	B.sphere(g, r + 0.34, Vector3(0, h, 0), cm, Vector3(1, 0.62, 1), 48)
	var sn := int(TAU * r / 0.95)
	sn += sn % 2
	for k in range(sn):
		var a := k * TAU / sn
		B.cyl(g, 0.5, 0.5, 0.12, Vector3(sin(a) * (r + 0.32), h - 0.02, cos(a) * (r + 0.32)), cm if k % 2 == 0 else B.mat("fdf6e6", 0.75), Vector3(PI / 2.0, a, 0), 22)
	B.cyl(g, 0.3, 0.42, 0.4, Vector3(0, h + (r + 0.34) * 0.62, 0), B.mat("fdf6e6", 0.7), Vector3.ZERO, 22)
	_snow(g, B.sphere(g, r + 0.36, Vector3(0, h + 0.28, 0), B.mat("f7faff", 0.85), Vector3(0.95, 0.62, 0.95), 48))
	B.sphere(g, 0.42, Vector3(0, h + (r + 0.34) * 0.62 + 0.5, 0), B.mat("f3cf6a", 0.4, 0.2), Vector3.ONE, 24)

## Marks something as only there in winter.
func _snow(_g: Node3D, n: Node3D) -> void:
	n.visible = G.season() == 3
	n.add_to_group("snowcap")

var snowman_body: StaticBody3D

## Winter company in the front yard: a snowman in a straw hat and a scarf, a wreath on the
## door and drifts of snow along the fence.
func _build_winter() -> void:
	var w := Node3D.new()
	w.position = HOUSE + Vector3(-4.6, 0, 10.6)
	w.rotation.y = 0.35
	add_child(w)
	_snow(self, w)
	var sn := B.mat("f7faff", 0.9)
	B.sphere(w, 0.62, Vector3(0, 0.45, 0), sn, Vector3(1.05, 0.9, 1), 32)
	B.sphere(w, 0.46, Vector3(0, 1.18, 0), sn, Vector3(1, 0.93, 1), 32)
	B.sphere(w, 0.36, Vector3(0, 1.8, 0), sn, Vector3(1.05, 0.97, 1), 32)
	B.sphere(w, 1.1, Vector3(0, -0.02, 0), sn, Vector3(1.1, 0.12, 0.95), 28)
	var coal := B.mat("5a4a48", 0.7)
	for ex in [-0.13, 0.13]:
		B.sphere(w, 0.045, Vector3(ex, 1.87, 0.33), coal, Vector3(1, 1.2, 0.6), 14)
		B.sphere(w, 0.055, Vector3(ex * 1.65, 1.76, 0.29), B.mat("f7b3aa", 0.9), Vector3(1, 0.7, 0.4), 14)
	for k in range(6):
		var a := lerpf(-0.8, 0.8, k / 5.0)
		B.sphere(w, 0.02, Vector3(sin(a) * 0.15, 1.74 - cos(a) * 0.08, 0.345), coal, Vector3.ONE, 10)
	for k in range(3):
		B.sphere(w, 0.045, Vector3(0, 1.36 - k * 0.17, 0.42 + 0.03 * (1 - absi(k - 1))), B.mat("e0705e", 0.6), Vector3(1, 1, 0.6), 14)
	B.cyl(w, 0.0, 0.055, 0.32, Vector3(0, 1.79, 0.48), B.mat("f0953c", 0.75), Vector3(PI / 2.0 - 0.1, 0, 0), 16)
	# scarf: a fat ring and two tails
	var ring := TorusMesh.new()
	ring.inner_radius = 0.22
	ring.outer_radius = 0.4
	B.mesh_inst(w, ring, Vector3(0, 1.5, 0), B.mat("8fbfb0", 0.95))
	B.mesh_inst(w, B.round_box(Vector3(0.17, 0.5, 0.07), 0.03), Vector3(0.2, 1.24, 0.38), B.mat("8fbfb0", 0.95), Vector3(-0.1, 0, 0.12))
	B.mesh_inst(w, B.round_box(Vector3(0.17, 0.09, 0.075), 0.03), Vector3(0.225, 1.05, 0.4), B.mat("fdf6e6", 0.95), Vector3(-0.1, 0, 0.12))
	var hat := B.tmat("straw", "ecc264", 3.0, 0.95)
	B.mesh_inst(w, B.round_cyl(0.55, 0.58, 0.07, 30), Vector3(0, 2.07, -0.03), hat, Vector3(-0.12, 0, 0.1))
	B.mesh_inst(w, B.round_cyl(0.22, 0.32, 0.32, 26), Vector3(-0.02, 2.22, -0.05), hat, Vector3(-0.16, 0, 0.14))
	B.cyl(w, 0.32, 0.33, 0.09, Vector3(0, 2.14, -0.04), B.mat("e0705e", 0.85), Vector3(-0.12, 0, 0.1), 26)
	for sx in [-1.0, 1.0]:
		var arm_n := Node3D.new()
		arm_n.position = Vector3(sx * 0.4, 1.28, 0)
		arm_n.rotation.z = -sx * 1.05
		w.add_child(arm_n)
		B.cyl(arm_n, 0.02, 0.032, 0.7, Vector3(0, 0.35, 0), B.mat("8a6a4a", 0.9), Vector3.ZERO, 10)
		for tw_ in [-0.6, 0.5]:
			B.cyl(arm_n, 0.012, 0.018, 0.2, Vector3(tw_ * 0.12, 0.68, 0), B.mat("8a6a4a", 0.9), Vector3(0, 0, -tw_), 8)
	snowman_body = B.solid_cyl(self, 0.7, 2.0, w.position + Vector3(0, 1, 0))
	snowman_body.collision_layer = 0
	# wreath on the door
	var wr := Node3D.new()
	wr.position = HOUSE + Vector3(0, 2.5, 4.72)
	add_child(wr)
	_snow(self, wr)
	for k in range(14):
		var a := k * TAU / 14.0
		B.sphere(wr, 0.13, Vector3(cos(a) * 0.34, sin(a) * 0.34, 0), B.mat("6fa36a" if k % 2 else "86b87a", 0.95), Vector3(1, 1, 0.7), 14)
		if k % 3 == 0:
			B.sphere(wr, 0.05, Vector3(cos(a) * 0.35, sin(a) * 0.35, 0.09), B.mat("e0705e", 0.45), Vector3.ONE, 12)
	for sx in [-1.0, 1.0]:
		B.sphere(wr, 0.11, Vector3(sx * 0.1, -0.36, 0.09), B.mat("f3cf7c", 0.7), Vector3(1.1, 0.7, 0.5), 14).rotation.z = sx * 0.35
	# pillowy drifts by the porch and round the market
	var drifts := Node3D.new()
	add_child(drifts)
	_snow(self, drifts)
	for q in [[HOUSE + Vector3(-7.6, 0, 6.0), 1.3], [HOUSE + Vector3(7.7, 0, 5.2), 1.5], [MARKET + Vector3(-4.6, 0, -0.6), 1.2], [MARKET + Vector3(5.2, 0, -1.4), 1.1], [BARN + Vector3(7.8, 0, 5.2), 1.7], [BARN + Vector3(-7.8, 0, 4.0), 1.6], [COOP + Vector3(3.6, 0, 1.6), 1.2], [SILO + Vector3(-4.2, 0, 2.4), 1.5]]:
		for k in range(3):
			B.sphere(drifts, q[1], q[0] + Vector3(sin(k * 2.4) * 0.9, -0.05, cos(k * 2.4) * 0.9), sn, Vector3(1.0 - k * 0.15, 0.32 - k * 0.05, 0.85), 24)

## Autumn dressing: pumpkins on the porch steps and at the market, and raked leaf piles.
func _build_autumn() -> void:
	var g := Node3D.new()
	g.visible = G.season() == 2
	g.add_to_group("autumn")
	add_child(g)
	for p in [[HOUSE + Vector3(-1.45, 0.36, 7.0), 0.3, "f0953c"], [HOUSE + Vector3(-1.75, 0, 8.35), 0.38, "ee8a34"], [HOUSE + Vector3(-1.2, 0, 8.75), 0.22, "f3cf7c"], [HOUSE + Vector3(1.75, 0, 8.4), 0.33, "f3a24c"], [HOUSE + Vector3(1.4, 0.36, 7.0), 0.2, "fdf0d8"],
			[MARKET + Vector3(-3.6, 0, 2.6), 0.36, "ee8a34"], [MARKET + Vector3(-3.05, 0, 2.95), 0.22, "f3cf7c"], [MARKET + Vector3(3.7, 0, 2.7), 0.3, "f0953c"]]:
		_pumpkin(g, p[0], p[1], p[2])
	var leaf := B.box_mesh(Vector3(0.17, 0.012, 0.12))
	var list := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1031
	var cols := ["ef9436", "e06a3c", "f2ba48", "d97a3a", "c8553a"]
	for q in [HOUSE + Vector3(-9.6, 0, 9.4), HOUSE + Vector3(9.4, 0, 11.6), MARKET + Vector3(-7.6, 0, 2.4), BARN + Vector3(9.2, 0, 7.0)]:
		B.sphere(g, 0.95, q + Vector3(0, -0.05, 0), B.mat("d98238", 0.95), Vector3(1, 0.5, 1), 24)
		for k in range(230):
			var a := rng.randf() * TAU
			var far := rng.randf() < 0.2
			var u := rng.randf()
			var rr := rng.randf_range(1.0, 2.2) if far else 0.97 * sqrt(u)
			var y := 0.03 if far else 0.485 * sqrt(maxf(1.0 - rr * rr / 0.9, 0.0)) - 0.03
			var tilt := 0.15 if far else 0.7
			list.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))), q + Vector3(cos(a) * rr, maxf(y, 0.03), sin(a) * rr)), Color(cols[rng.randi() % 5])])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = leaf
	mm.instance_count = list.size()
	for i in range(list.size()):
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.vertex_color_is_srgb = true
	lm.roughness = 0.9
	mi.material_override = lm
	g.add_child(mi)

## A plump ribbed pumpkin with a curly stalk.
func _pumpkin(parent: Node3D, at: Vector3, r: float, hex: String) -> void:
	var p := Node3D.new()
	p.position = at
	p.rotation.y = at.x * 3.0
	parent.add_child(p)
	var c := B.mat(hex, 0.6)
	for k in range(9):
		var a := k * TAU / 9.0
		B.sphere(p, r * 0.62, Vector3(cos(a) * r * 0.55, r * 0.68, sin(a) * r * 0.55), c, Vector3(1, 1.15, 1), 20)
	B.cyl(p, r * 0.1, r * 0.17, r * 0.5, Vector3(r * 0.04, r * 1.5, 0), B.mat("86a55c", 0.85), Vector3(0, 0, -0.25), 12)

func _silo_details() -> void:
	var honey := B.mat("d9a875", 0.75)
	var white := B.mat("fdf8ec", 0.65)
	var paint := B.mat("f3c65a", 0.55)
	# a big round badge with a wheat sheaf, and the name below it
	var bd := Node3D.new()
	bd.position = SILO + Vector3(0, 7.0, 3.95)
	add_child(bd)
	B.cyl(bd, 1.55, 1.55, 0.16, Vector3.ZERO, B.mat("e0705e", 0.75), Vector3(PI / 2.0, 0, 0), 48)
	B.cyl(bd, 1.38, 1.38, 0.16, Vector3(0, 0, 0.04), B.mat("8fc4b8", 0.8), Vector3(PI / 2.0, 0, 0), 48)
	for k in range(5):
		var lean := (k - 2) * 0.24
		var stem := Node3D.new()
		stem.position = Vector3(0, -0.45, 0.16)
		stem.rotation.z = -lean
		bd.add_child(stem)
		B.cyl(stem, 0.035, 0.035, 1.5, Vector3(0, 0.25, 0), paint, Vector3.ZERO, 8)
		B.sphere(stem, 0.13, Vector3(0, 1.32, 0), paint, Vector3(0.8, 1.4, 0.5), 12)
		for q in range(3):
			for sx in [-1.0, 1.0]:
				B.sphere(stem, 0.13, Vector3(sx * 0.12, 0.72 + q * 0.2, 0), paint, Vector3(0.75, 1.35, 0.5), 12).rotation.z = -sx * 0.5
	B.mesh_inst(bd, B.round_box(Vector3(0.62, 0.2, 0.16), 0.07), Vector3(0, -0.42, 0.18), B.mat("e0705e", 0.7))
	B.mesh_inst(self, B.round_box(Vector3(3.0, 0.95, 0.2), 0.09), SILO + Vector3(0, 4.6, 4.05), honey)
	B.mesh_inst(self, B.round_box(Vector3(2.8, 0.76, 0.2), 0.08), SILO + Vector3(0, 4.6, 4.08), B.mat("fdf3dc", 0.8))
	var sl := Label3D.new()
	sl.font = B.font("Fredoka", 700)
	sl.text = "GRAIN"
	sl.font_size = 96
	sl.pixel_size = 0.0075
	sl.modulate = Color("b5523b")
	sl.outline_size = 0
	sl.double_sided = false
	sl.position = SILO + Vector3(0, 4.6, 4.2)
	add_child(sl)
	# a chunky wooden ladder up the side
	var lad := Node3D.new()
	lad.position = SILO
	lad.rotation.y = -1.0
	add_child(lad)
	for sx in [-0.34, 0.34]:
		B.cyl(lad, 0.07, 0.07, 12.6, Vector3(sx, 6.5, 4.2), honey, Vector3.ZERO, 12)
		B.sphere(lad, 0.12, Vector3(sx, 12.85, 4.2), white, Vector3.ONE, 14)
	for y in range(0, 21):
		B.cyl(lad, 0.05, 0.05, 0.72, Vector3(0, 0.5 + y * 0.6, 4.2), honey, Vector3(0, 0, PI / 2.0), 10)
	# a fat yellow grain pipe with a round elbow, down to its hopper
	var pa := 0.95
	var out := Vector3(sin(pa), 0, cos(pa))
	var pb := SILO + out * 4.4
	B.cyl(self, 0.24, 0.24, 13.2, pb + Vector3(0, 7.6, 0), paint, Vector3.ZERO, 20)
	for y in [2.6, 6.0, 9.6, 13.0]:
		B.cyl(self, 0.31, 0.31, 0.26, pb + Vector3(0, y, 0), white, Vector3.ZERO, 20)
	B.sphere(self, 0.31, pb + Vector3(0, 14.2, 0), paint, Vector3.ONE, 20)
	var a0 := pb + Vector3(0, 14.2, 0)
	var a1 := SILO + out * 1.2 + Vector3(0, 15.0, 0)
	var arm_ := B.mesh_inst(self, B.round_cyl(0.24, 0.24, a0.distance_to(a1), 20), (a0 + a1) * 0.5, paint)
	arm_.basis = Basis(Quaternion(Vector3.UP, (a1 - a0).normalized()))
	var hp := pb + out * 0.7
	B.cyl(self, 0.95, 0.3, 0.9, hp + Vector3(0, 1.05, 0), paint, Vector3.ZERO, 28)
	B.cyl(self, 1.02, 1.02, 0.14, hp + Vector3(0, 1.5, 0), white, Vector3.ZERO, 28)
	B.sphere(self, 0.88, hp + Vector3(0, 1.5, 0), B.tmat("straw", "ecc264", 2.0, 0.95), Vector3(1, 0.3, 1), 24)
	for k in range(4):
		var la := k * PI / 2.0 + PI / 4.0
		B.cyl(self, 0.06, 0.06, 1.0, hp + Vector3(cos(la) * 0.5, 0.45, sin(la) * 0.5), honey, Vector3.ZERO, 10)
	# a round-topped teal door with flower tubs either side
	var d := Node3D.new()
	d.position = SILO + Vector3(0, 0, 3.92)
	add_child(d)
	B.cyl(d, 0.82, 0.82, 0.16, Vector3(0, 2.0, 0), white, Vector3(PI / 2.0, 0, 0), 32)
	B.mesh_inst(d, B.round_box(Vector3(1.64, 1.8, 0.16), 0.05), Vector3(0, 1.15, 0), white)
	B.cyl(d, 0.66, 0.66, 0.2, Vector3(0, 2.0, 0.02), B.mat("6fa89e", 0.7), Vector3(PI / 2.0, 0, 0), 32)
	B.mesh_inst(d, B.round_box(Vector3(1.32, 1.7, 0.2), 0.04), Vector3(0, 1.17, 0.02), B.mat("6fa89e", 0.7))
	for sx in [-0.4, 0.0, 0.4]:
		B.mesh_inst(d, B.round_box(Vector3(0.36, 1.95, 0.05), 0.02), Vector3(sx, 1.35, 0.12), B.mat("83bab0", 0.7))
	B.sphere(d, 0.07, Vector3(0.48, 1.3, 0.17), paint, Vector3.ONE, 14)
	for sx in [-1.35, 1.35]:
		B.cyl(d, 0.4, 0.32, 0.5, Vector3(sx, 0.55, 0.4), honey, Vector3.ZERO, 22)
		B.cyl(d, 0.42, 0.42, 0.07, Vector3(sx, 0.7, 0.4), white, Vector3.ZERO, 22)
		var tubs := []
		for k in range(9):
			var a := k * 2.4
			var t := 0.05 * k
			tubs.append([Transform3D(Basis.from_euler(Vector3(sin(a) * t, a, -cos(a) * t)), Vector3(sx + cos(a) * 0.035 * k, 0.75, 0.4 + sin(a) * 0.035 * k)), Color(["ff8f7f", "ffd84f", "fff6e8"][k % 3]).srgb_to_linear()])
		Nature.scatter(d, Nature.flower("tulip" if sx < 0 else "round", 0.55, 0.11), tubs, B.plant_mat(0.02), true)

func _produce(c: Node3D, kind: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	# a burlap liner, then the produce heaped in two layers, mounded in the middle
	B.box(c, Vector3(0.9, 0.02, 0.7), Vector3(0, 0.065, 0), B.tmat("fabric", "a08660", 6.0, 0.95))
	var count := {"potato": 26, "carrot": 22, "corn": 12, "tomato": 24, "apple": 24}.get(kind, 14) as int
	for q in range(count):
		var px := rng.randf_range(-0.38, 0.38)
		var pz := rng.randf_range(-0.28, 0.28)
		var mound := (1.0 - absf(px) / 0.45) * (1.0 - absf(pz) / 0.35)
		var p := Vector3(px, 0.13 + (0.08 if q >= count / 2 else 0.0) + mound * 0.08 + rng.randf() * 0.03, pz)
		var r := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		match kind:
			"potato":
				B.sphere(c, 0.085, p, B.mat(["d9ac72", "cf9f62", "e3bc86"][q % 3], 0.85), Vector3(1.3, 0.85, 1.0), 12).rotation = r
			"carrot":
				var cr := Node3D.new()
				cr.position = p
				cr.rotation = Vector3(PI / 2.0 + rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0)
				c.add_child(cr)
				B.cyl(cr, 0.055, 0.014, 0.3, Vector3.ZERO, B.mat("f08a38", 0.6), Vector3.ZERO, 14)
				for fk in range(3):
					B.cyl(cr, 0.003, 0.008, 0.16, Vector3(0, 0.22, 0), B.mat("4f8a34", 0.8), Vector3(0.35, fk * 2.1, 0.25), 4)
			"corn":
				var co := Node3D.new()
				co.position = p
				co.rotation = Vector3(PI / 2.0, rng.randf_range(-0.5, 0.5), 0)
				c.add_child(co)
				B.capsule(co, 0.06, 0.32, Vector3.ZERO, B.mat("ffd24a", 0.5))
				B.cyl(co, 0.078, 0.035, 0.2, Vector3(0, -0.15, 0.0), B.mat("9cc45e", 0.8), Vector3.ZERO, 14)
			"tomato":
				B.sphere(c, 0.075, p, B.mat(["e0503e", "ea6248", "d9443a"][q % 3], 0.3), Vector3(1.0, 0.85, 1.0), 10)
				B.cyl(c, 0.03, 0.03, 0.012, p + Vector3(0, 0.064, 0), B.mat("4f7a34", 0.8), Vector3.ZERO, 5)
			"apple":
				B.sphere(c, 0.075, p, B.mat(["d9443a", "ee7a48", "b4cc56"][q % 3], 0.35), Vector3(1.0, 0.92, 1.0), 10)
				B.cyl(c, 0.006, 0.006, 0.05, p + Vector3(0, 0.08, 0), B.mat("5a4030"), Vector3.ZERO, 3)

## The order board: a little roofed notice board left of the stand. Paper notes
## pinned to it show how many orders are up (see _update_board).
const BOARD_LOCAL := Vector3(-5.6, 0, 1.2)
var board_notes: Node3D

func _build_order_board(m: Node3D) -> void:
	var b := Node3D.new()
	b.position = BOARD_LOCAL
	b.rotation.y = 0.25
	m.add_child(b)
	var wood := B.mat("d9a875", 0.75)
	var dark := B.mat("b98352", 0.75)
	for px in [-1.05, 1.05]:
		B.box(b, Vector3(0.14, 2.5, 0.14), Vector3(px, 1.25, 0), dark)
	B.box(b, Vector3(2.0, 1.25, 0.08), Vector3(0, 1.55, 0), B.tmat("fabric", "e3bf8c", 2.0, 0.95))
	# frame
	for y in [0.92, 2.18]:
		B.box(b, Vector3(2.16, 0.08, 0.12), Vector3(0, y, 0.02), wood)
	# little gable roof
	for turn in [-PI / 2.0, PI / 2.0]:
		Roofs.slope(b, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3(0, 0, 1), -0.5), Vector3(0, 2.86, 0)), 0.62, 2.6, "d9705a", 0.26, true)
	var sign := Label3D.new()
	sign.font = B.font("Fredoka", 600)
	sign.text = "ORDERS"
	sign.font_size = 48
	sign.pixel_size = 0.005
	sign.modulate = Color("f4efe2")
	sign.outline_size = 8
	sign.outline_modulate = Color("3a2a1a")
	sign.double_sided = false
	sign.position = Vector3(0, 0.82, 0.13)
	b.add_child(sign)
	B.mesh_inst(b, B.round_box(Vector3(1.5, 0.32, 0.09), 0.04), Vector3(0, 0.82, 0.075), B.mat("e0705e", 0.75))
	board_notes = Node3D.new()
	b.add_child(board_notes)
	B.solid(b, Vector3(2.3, 2.6, 0.4), Vector3(0, 1.3, 0))
	_update_board()

const NOTE_SPOTS := [Vector2(-0.6, 1.75), Vector2(0.05, 1.82), Vector2(0.65, 1.7), Vector2(-0.3, 1.25), Vector2(0.45, 1.25)]

func _update_board() -> void:
	if board_notes == null:
		return
	for c in board_notes.get_children():
		c.queue_free()
	var papers := ["f6f0dc", "efe3c2", "f3ead8", "e9e1cf", "f6eedd"]
	for i in range(mini(G.orders.size(), NOTE_SPOTS.size())):
		var sp: Vector2 = NOTE_SPOTS[i]
		var tilt := sin(i * 2.3) * 0.12
		B.box(board_notes, Vector3(0.42, 0.52, 0.012), Vector3(sp.x, sp.y, 0.05), B.mat(papers[i], 0.9), Vector3(0, 0, tilt))
		# a few scribbled lines and a red pin
		for k in range(3):
			B.box(board_notes, Vector3(0.28 - k * 0.05, 0.018, 0.004), Vector3(sp.x - k * 0.02, sp.y + 0.12 - k * 0.09, 0.058), B.mat("6b6256", 0.9), Vector3(0, 0, tilt))
		B.sphere(board_notes, 0.028, Vector3(sp.x, sp.y + 0.22, 0.065), B.mat("c8342b", 0.4), Vector3.ONE, 8)

# =====================================================================
# Decorations (bought from the home menu)
# =====================================================================
func _build_decor() -> void:
	var white := B.mat("f4f1ea", 0.7)
	var hpos := HOUSE
	# flower boxes
	var fl := Node3D.new()
	add_child(fl)
	box_blooms = Node3D.new()
	box_sprigs = Node3D.new()
	fl.add_child(box_blooms)
	fl.add_child(box_sprigs)
	box_sprigs.visible = false
	for wx in [-3.6, 3.6]:
		B.box(fl, Vector3(1.9, 0.35, 0.4), hpos + Vector3(wx, 1.55, 4.75), B.mat("7a5530"))
		B.box(fl, Vector3(1.8, 0.04, 0.32), hpos + Vector3(wx, 1.72, 4.75), B.mat("4a3626", 0.95))
		for k in range(7):
			var col: String = ["e84d6a", "f2d64b", "f4f1ea", "9a7cd8"][k % 4]
			B.sphere(box_blooms, 0.17, hpos + Vector3(wx - 0.8 + k * 0.27, 1.82, 4.75), B.mat(col, 0.7), Vector3.ONE, 8)
			B.sphere(box_blooms, 0.15, hpos + Vector3(wx - 0.7 + k * 0.25, 1.75, 4.9), B.mat("4f8a3c", 0.8), Vector3.ONE, 6)
			# trailing ivy spilling over the front edge
			if k % 2 == 0:
				B.sphere(box_blooms, 0.06, hpos + Vector3(wx - 0.75 + k * 0.25, 1.5 - (k % 3) * 0.06, 4.97), B.mat("3f7a32", 0.8), Vector3(0.8, 2.6, 0.6), 6)
			# winter: evergreen boughs, red berries and a dusting of snow
			B.sphere(box_sprigs, 0.16, hpos + Vector3(wx - 0.78 + k * 0.26, 1.8, 4.78), B.mat("2f5a36", 0.85), Vector3(1.4, 0.7, 1.0), 7)
			B.sphere(box_sprigs, 0.11, hpos + Vector3(wx - 0.78 + k * 0.26, 1.9, 4.74), B.mat("eef2f6", 0.75), Vector3(1.4, 0.45, 1.0), 7)
			B.sphere(box_sprigs, 0.035, hpos + Vector3(wx - 0.7 + k * 0.26, 1.86, 4.92), B.mat("b8282a", 0.4), Vector3.ONE, 6)
	decor_nodes["flowers"] = fl
	# lanterns
	var la := Node3D.new()
	add_child(la)
	for sx in [-1.35, 1.35]:
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("ffe2a0")
		lm.emission_enabled = true
		lm.emission = Color("ffc860")
		lm.emission_energy_multiplier = 2.5
		B.box(la, Vector3(0.3, 0.45, 0.3), hpos + Vector3(sx, 2.75, 4.75), lm)
		B.box(la, Vector3(0.36, 0.06, 0.36), hpos + Vector3(sx, 3.0, 4.75), B.mat("2a2a2a"))
		var ol := OmniLight3D.new()
		ol.light_color = Color("ffc070")
		ol.omni_range = 9.0
		ol.light_energy = 2.0
		ol.position = hpos + Vector3(sx, 2.7, 5.3)
		la.add_child(ol)
		lanterns.append(ol)
	decor_nodes["lanterns"] = la
	# picket fence
	var pf := Node3D.new()
	add_child(pf)
	for seg in [[Vector3(-12, 0, -20.3), Vector3(-3, 0, -20.3)], [Vector3(3, 0, -20.3), Vector3(12, 0, -20.3)], [Vector3(-12, 0, -20.3), Vector3(-12, 0, -27.5)], [Vector3(12, 0, -20.3), Vector3(12, 0, -27.5)]]:
		var a: Vector3 = seg[0]
		var e: Vector3 = seg[1]
		var n := int(a.distance_to(e) / 0.45)
		for k in range(n + 1):
			var p := a.lerp(e, float(k) / n)
			B.mesh_inst(pf, B.round_box(Vector3(0.17, 0.95, 0.09), 0.042), p + Vector3(0, 0.47, 0), white)
			B.cyl(pf, 0.085, 0.085, 0.09, p + Vector3(0, 0.93, 0), white, Vector3(PI / 2.0, 0 if absf(a.z - e.z) < 0.1 else PI / 2.0, 0), 8)
		var mid := (a + e) / 2.0
		var rot := atan2(e.x - a.x, e.z - a.z)
		for y in [0.35, 0.75]:
			B.box(pf, Vector3(0.05, 0.08, a.distance_to(e)), mid + Vector3(0, y, 0), white, Vector3(0, rot, 0))
	decor_nodes["fence"] = pf
	_flower_beds()
	# porch swing
	var sw := Node3D.new()
	sw.position = hpos + Vector3(-3.8, 3.6, 6.4)
	add_child(sw)
	swing_seat = Node3D.new()
	sw.add_child(swing_seat)
	for sx in [-0.9, 0.9]:
		B.box(swing_seat, Vector3(0.03, 2.4, 0.03), Vector3(sx, -1.2, 0), B.mat("3a3a3a", 0.5, 0.6))
	B.box(swing_seat, Vector3(2.0, 0.1, 0.6), Vector3(0, -2.45, 0), white)
	B.box(swing_seat, Vector3(2.0, 0.6, 0.08), Vector3(0, -2.15, -0.3), white)
	B.box(swing_seat, Vector3(0.5, 0.3, 0.3), Vector3(-0.5, -2.25, -0.1), B.mat("c8574a", 0.95))
	decor_nodes["swing"] = sw

## Front garden: two beds between the porch and the picket fence, edged with stones,
## with clipped shrubs at the ends and rows of tulips and daisies between.
func _flower_beds() -> void:
	var soil := B.tmat("soil", "5e4a38", 0.6, 1.0)
	var edge := B.mat("aca597", 0.95)
	var shrub_mesh := Nature.shrub_mesh()
	var shrub_m := Nature.puff_mat("puffleaf_a", 0.004, 0.8)
	shrub_mat = shrub_m
	var cols := [Color("ff6f8a"), Color("ffd84f"), Color("fffaf0"), Color("b08cf0"), Color("ff9d4a")]
	var blooms := {"daisy": [], "round": [], "tulip": []}
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for side in [-1.0, 1.0]:
		var c := HOUSE + Vector3(side * 4.7, 0, 8.25)
		var bed := B.box(self, Vector3(3.2, 0.12, 1.0), c + Vector3(0, 0.06, 0), soil)
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# edging stones round the front and ends
		var n := 0
		for k in range(15):
			var ex := -1.6 + k * (3.2 / 14.0)
			n += 1
			var st := B.mesh_inst(self, Nature.pebble(k + 2), c + Vector3(ex, 0.03, 0.52), edge, Vector3(0, rng.randf() * TAU, 0))
			st.scale = Vector3(0.13, 0.1, 0.11)
		for ez in [-0.25, 0.15]:
			for ex in [-1.62, 1.62]:
				var st2 := B.mesh_inst(self, Nature.pebble(n), c + Vector3(ex, 0.03, ez), edge, Vector3(0, rng.randf() * TAU, 0))
				st2.scale = Vector3(0.12, 0.1, 0.13)
				n += 1
		for ex in [-1.25, 1.25]:
			var sh := B.mesh_inst(self, shrub_mesh, c + Vector3(ex, 0.08, 0), shrub_m, Vector3(0, rng.randf() * TAU, 0))
			sh.scale = Vector3.ONE * rng.randf_range(0.9, 1.05)
		# three neat rows: short daisies in front, round blooms, tall tulips at the back
		for row in [["daisy", 0.3, 0.62], ["round", 0.05, 0.85], ["tulip", -0.24, 1.1]]:
			for k in range(9):
				var col: Color = cols[(k + int(side + 1.0) + int(row[2] * 10.0)) % cols.size()]
				if row[0] == "daisy" and k % 2 == 0:
					col = cols[2]
				var at := c + Vector3(-0.86 + k * 0.215 + rng.randf_range(-0.04, 0.04), 0.1, row[1] + rng.randf_range(-0.05, 0.05))
				var bs := Basis.from_euler(Vector3(rng.randf_range(0.05, 0.3), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.12, 0.12))).scaled(Vector3(1, row[2], 1) * rng.randf_range(0.92, 1.08))
				blooms[row[0]].append([Transform3D(bs, at), col.srgb_to_linear()])
	bed_flowers = Node3D.new()
	add_child(bed_flowers)
	for fk in blooms:
		Nature.scatter(bed_flowers, Nature.flower(fk, 0.46, 0.12 if fk != "tulip" else 0.1), blooms[fk], B.new_plant_mat(0.1, 0.3, 0.45), true)

func _apply_decor() -> void:
	for k in decor_nodes:
		decor_nodes[k].visible = G.decor.get(k, false)
	wall_mat.set_shader_parameter("col", _wall_col())

# =====================================================================
# Fences, pond
# =====================================================================
func _fence_line(a: Vector3, e: Vector3, gap_at: float = -1.0) -> void:
	var wood := B.mat("d9b083", 0.8)
	var len := a.distance_to(e)
	var n := int(len / 2.5)
	var rot := atan2(e.x - a.x, e.z - a.z)
	for k in range(n + 1):
		var t := float(k) / n
		if gap_at >= 0 and absf(t - gap_at) * len < 2.0:
			continue
		B.mesh_inst(self, B.round_cyl(0.13, 0.15, 1.42, 14), a.lerp(e, t) + Vector3(0, 0.71, 0), wood)
	for k in range(n):
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var tm := (t0 + t1) / 2.0
		if gap_at >= 0 and absf(tm - gap_at) * len < 2.5:
			continue
		var mid := a.lerp(e, tm)
		for y in [0.5, 1.0]:
			B.mesh_inst(self, B.round_box(Vector3(0.11, 0.19, len / n + 0.08), 0.05), mid + Vector3(0, y, 0), wood, Vector3(sin(k * 2.1 + y) * 0.012, rot, 0))

func _build_fences() -> void:
	var r := COW_PEN
	var p0 := Vector3(r.position.x, 0, r.position.y)
	var p1 := Vector3(r.end.x, 0, r.position.y)
	var p2 := Vector3(r.end.x, 0, r.end.y)
	var p3 := Vector3(r.position.x, 0, r.end.y)
	_fence_line(p0, p1)
	_fence_line(p1, p2)
	_fence_line(p2, p3, 0.5)
	_fence_line(p3, p0)
	var hr := HEN_YARD
	var q0 := Vector3(hr.position.x, 0, hr.position.y)
	var q1 := Vector3(hr.end.x, 0, hr.position.y)
	var q2 := Vector3(hr.end.x, 0, hr.end.y)
	var q3 := Vector3(hr.position.x, 0, hr.end.y)
	# a low picket fence with round-topped pales, a pastel one here and there
	for seg in [[q0, q1], [q1, q2], [q3, q0]]:
		var a: Vector3 = seg[0]
		var e: Vector3 = seg[1]
		var turn := atan2(e.x - a.x, e.z - a.z)
		var n := int(a.distance_to(e) / 0.27)
		for k in range(n + 1):
			var pc: String = ["fdf6e6", "fdf6e6", "a5cfc0", "fdf6e6", "f3cf7c", "fdf6e6", "f0b5a6"][k % 7]
			B.mesh_inst(self, B.round_box(Vector3(0.05, 0.8 + 0.05 * (k % 2), 0.17), 0.024), a.lerp(e, float(k) / n) + Vector3(0, 0.44, 0), B.mat(pc, 0.8), Vector3(0, turn, 0))
		for y in [0.28, 0.62]:
			B.mesh_inst(self, B.round_box(Vector3(0.06, 0.09, a.distance_to(e)), 0.028), (a + e) * 0.5 + Vector3(0, y, 0), B.mat("d9b083", 0.8), Vector3(0, turn, 0))
	# hen yard: hanging-style feeder, a fount waterer, a dust bath and scattered straw
	var galv := B.mat("8fb8b4", 0.45)
	var fd := Vector3(hr.end.x - 2.5, 0, hr.position.y + 4.5)
	B.cyl(self, 0.42, 0.45, 0.08, fd + Vector3(0, 0.12, 0), galv, Vector3.ZERO, 20)
	B.cyl(self, 0.16, 0.2, 0.55, fd + Vector3(0, 0.45, 0), galv, Vector3.ZERO, 16)
	B.cyl(self, 0.0, 0.24, 0.12, fd + Vector3(0, 0.78, 0), galv, Vector3.ZERO, 16)
	B.cyl(self, 0.38, 0.38, 0.03, fd + Vector3(0, 0.15, 0), B.mat("c9a35a", 0.95), Vector3.ZERO, 20)
	var wt := Vector3(hr.position.x + 2.5, 0, hr.position.y + 6.5)
	B.cyl(self, 0.3, 0.32, 0.06, wt + Vector3(0, 0.05, 0), B.mat("c74a3a", 0.5), Vector3.ZERO, 18)
	B.cyl(self, 0.18, 0.2, 0.4, wt + Vector3(0, 0.28, 0), B.mat("e8e4da", 0.35), Vector3.ZERO, 16)
	B.sphere(self, 0.18, wt + Vector3(0, 0.48, 0), B.mat("c74a3a", 0.5), Vector3(1, 0.5, 1), 12)
	B.cyl(self, 0.26, 0.26, 0.005, wt + Vector3(0, 0.085, 0), B.mat("6f9fb8", 0.05), Vector3.ZERO, 18)
	var dust := CylinderMesh.new()
	dust.top_radius = 1.0
	dust.bottom_radius = 1.0
	dust.height = 0.02
	dust.radial_segments = 20
	var dp := B.mesh_inst(self, dust, Vector3(hr.position.x + 4.0, 0.012, hr.position.y + 2.6), B.tmat("soil", "8c8068", 0.6, 1.0), Vector3.ZERO, false)
	dp.scale = Vector3(1.0, 1, 0.65)
	var srng := RandomNumberGenerator.new()
	srng.seed = 41
	var straw := []
	for k in range(140):
		var sp := Vector3(srng.randf_range(hr.position.x + 0.4, hr.end.x - 0.4), 0.015, srng.randf_range(hr.position.y + 0.4, hr.end.y - 0.4))
		straw.append([B.cyl_mesh(0.009, 0.009, srng.randf_range(0.08, 0.18), 3), B.xf(sp, Vector3(PI / 2.0, srng.randf() * TAU, 0)), Color(0.62, 0.48, 0.22).darkened(srng.randf() * 0.25)])
	var sm := MeshInstance3D.new()
	sm.mesh = B.merge(straw)
	var straw_m := StandardMaterial3D.new()
	straw_m.vertex_color_use_as_albedo = true
	straw_m.roughness = 0.9
	sm.material_override = straw_m
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sm)
	_pen_fence(PIG_PEN)
	_pen_fence(SHEEP_PEN)
	_build_sty()
	_build_sheep_shed()
	# water trough in the cow pen
	B.box(self, Vector3(3, 0.6, 0.9), Vector3(-40, 0.3, -60), B.mat("8fb8b4", 0.55))
	B.box(self, Vector3(2.8, 0.05, 0.7), Vector3(-40, 0.59, -60), B.mat("8fcbd8", 0.08))
	B.mesh_inst(self, B.round_box(Vector3(2.5, 1.2, 1.6), 0.28), Vector3(-66, 0.6, -56), B.tmat("straw", "ecc97e", 0.8, 0.95))

func _pen_fence(rc: Rect2) -> void:
	var p0 := Vector3(rc.position.x, 0, rc.position.y)
	var p1 := Vector3(rc.end.x, 0, rc.position.y)
	var p2 := Vector3(rc.end.x, 0, rc.end.y)
	var p3 := Vector3(rc.position.x, 0, rc.end.y)
	_fence_line(p0, p1)
	_fence_line(p1, p2)
	_fence_line(p2, p3, 0.5)
	_fence_line(p3, p0)

## Pig sty: little wooden hut, a mud wallow and a feed trough.
func _build_sty() -> void:
	var rc := PIG_PEN
	var hut := Node3D.new()
	hut.position = Vector3(rc.position.x + 4.5, 0, rc.position.y + 4.0)
	add_child(hut)
	var wood := B.mat("e8b9ae", 0.85)
	var white := B.mat("fdf6e6", 0.75)
	# rosy boards, a wide round-shouldered doorway and a heart over it
	for k in range(13):
		var bm := B.mat("eec3b8" if k % 2 == 0 else "e6b2a6", 0.85)
		B.mesh_inst(hut, B.round_box(Vector3(0.39, 2.05, 0.2), 0.06), Vector3(-2.31 + k * 0.385, 1.02, -2.0), bm)
		if absf(-2.31 + k * 0.385) > 0.95:
			B.mesh_inst(hut, B.round_box(Vector3(0.39, 2.05, 0.2), 0.06), Vector3(-2.31 + k * 0.385, 1.02, 2.0), bm)
	for k in range(10):
		for sx in [-2.4, 2.4]:
			B.mesh_inst(hut, B.round_box(Vector3(0.2, 2.05, 0.4), 0.06), Vector3(sx, 1.02, -1.78 + k * 0.395), B.mat("eec3b8" if k % 2 == 0 else "e6b2a6", 0.85))
	for sx in [-2.45, 2.45]:
		for sz in [-2.03, 2.03]:
			B.mesh_inst(hut, B.round_cyl(0.16, 0.18, 2.1, 16), Vector3(sx, 1.05, sz), white)
	for sx in [-0.9, 0.9]:
		B.mesh_inst(hut, B.round_box(Vector3(0.2, 1.75, 0.3), 0.07), Vector3(sx, 0.87, 2.02), white)
	B.mesh_inst(hut, B.round_box(Vector3(2.05, 0.36, 0.3), 0.12), Vector3(0, 1.83, 2.02), white)
	Roofs.gable(hut, 5.4, 4.4, 1.2, 2.0, wood, "8fbfa8", 0.42, 0.5)
	for sx in [-0.13, 0.13]:
		B.sphere(hut, 0.2, Vector3(sx, 2.58, 2.24), B.mat("e0705e", 0.7), Vector3(1, 1, 0.3), 20)
	B.mesh_inst(hut, B.round_box(Vector3(0.285, 0.285, 0.11), 0.03), Vector3(0, 2.46, 2.24), B.mat("e0705e", 0.7), Vector3(0, 0, PI / 4.0))
	for sx in [-1.7, 1.7]:
		B.mesh_inst(hut, B.round_box(Vector3(1.0, 0.24, 0.3), 0.07), Vector3(sx, 0.95, 2.24), B.mat("d9a875", 0.75))
		Nature.wild(hut, Vector3(sx - 0.22, 1.03, 2.24), 0.14, 5, 0.32, "tulip")
		Nature.wild(hut, Vector3(sx + 0.22, 1.03, 2.24), 0.14, 5, 0.32)
	B.solid(self, Vector3(5.0, 3.0, 4.2), hut.position + Vector3(0, 1.5, 0))
	# straw bedding inside the hut, spilling out of the doorway
	var srng2 := RandomNumberGenerator.new()
	srng2.seed = 57
	var bed := []
	for k in range(260):
		var bp := Vector3(srng2.randf_range(-2.2, 2.2), 0.03 + srng2.randf() * 0.05, srng2.randf_range(-1.8, 1.8))
		if k > 200:
			bp = Vector3(srng2.randf_range(-0.8, 0.8), 0.02, srng2.randf_range(2.0, 3.0))
		bed.append([B.cyl_mesh(0.011, 0.011, srng2.randf_range(0.1, 0.22), 3), B.xf(bp, Vector3(PI / 2.0 + srng2.randf_range(-0.3, 0.3), srng2.randf() * TAU, 0)), Color(0.66, 0.52, 0.26).darkened(srng2.randf() * 0.3)])
	bed.append([B.box_mesh(Vector3(4.5, 0.05, 3.7)), B.xf(Vector3(0, 0.025, 0)), Color(0.55, 0.43, 0.22)])
	var bed_m := StandardMaterial3D.new()
	bed_m.vertex_color_use_as_albedo = true
	bed_m.vertex_color_is_srgb = true
	bed_m.roughness = 0.95
	B.mesh_inst(hut, B.merge(bed), Vector3.ZERO, bed_m, Vector3.ZERO, false)
	# galvanised water trough by the fence
	var tp := Vector3(rc.position.x + 2.5, 0, rc.end.y - 3.0)
	var galv := B.mat("8fb8b4", 0.55)
	B.box(self, Vector3(1.6, 0.4, 0.06), tp + Vector3(0, 0.22, 0.32), galv)
	B.box(self, Vector3(1.6, 0.4, 0.06), tp + Vector3(0, 0.22, -0.32), galv)
	for ex in [-0.79, 0.79]:
		B.box(self, Vector3(0.06, 0.4, 0.7), tp + Vector3(ex, 0.22, 0), galv)
	B.box(self, Vector3(1.6, 0.04, 0.7), tp + Vector3(0, 0.04, 0), galv)
	var wtr := StandardMaterial3D.new()
	wtr.albedo_color = Color("7fc0d0")
	wtr.roughness = 0.05
	wtr.metallic_specular = 0.8
	B.box(self, Vector3(1.52, 0.02, 0.6), tp + Vector3(0, 0.34, 0), wtr)
	B.box(self, Vector3(1.66, 0.04, 0.04), tp + Vector3(0, 0.42, 0.33), galv)
	B.box(self, Vector3(1.66, 0.04, 0.04), tp + Vector3(0, 0.42, -0.33), galv)
	# mud wallow: a ragged-edged patch of wet earth with glossy puddles and hoof prints
	var mud := PlaneMesh.new()
	mud.size = Vector2(8.0, 8.0)
	var msh := Shader.new()
	msh.code = MUD_CODE
	var mm := ShaderMaterial.new()
	mm.shader = msh
	var mnz := NoiseTexture2D.new()
	mnz.seamless = true
	mnz.width = 256
	mnz.height = 256
	var mfn := FastNoiseLite.new()
	mfn.frequency = 0.012
	mfn.seed = 41
	mnz.noise = mfn
	mm.set_shader_parameter("noise", mnz)
	B.mesh_inst(self, mud, Vector3(rc.end.x - 6, 0.025, rc.end.y - 7), mm, Vector3.ZERO, false)
	# a few dried clods flung around the edge
	var crng := RandomNumberGenerator.new()
	crng.seed = 77
	var clods := []
	for i in range(26):
		var a := crng.randf() * TAU
		var r := crng.randf_range(3.0, 4.2)
		var s := crng.randf_range(0.05, 0.12)
		clods.append([B.sph_mesh(1.0, 1.0, 6), B.xf(Vector3(rc.end.x - 6 + cos(a) * r, s * 0.2, rc.end.y - 7 + sin(a) * r), Vector3(crng.randf(), crng.randf() * 3.0, 0), Vector3(s, s * 0.45, s * 1.2)), Color("5e4430").lerp(Color("7a6046"), crng.randf())])
	var clod_m := StandardMaterial3D.new()
	clod_m.vertex_color_use_as_albedo = true
	clod_m.roughness = 0.95
	clod_m.vertex_color_is_srgb = true
	B.mesh_inst(self, B.merge(clods), Vector3.ZERO, clod_m, Vector3.ZERO, false)
	B.box(self, Vector3(2.6, 0.45, 0.8), Vector3(rc.end.x - 3.5, 0.22, rc.position.y + 3), B.mat("d9a875", 0.8))
	B.box(self, Vector3(2.4, 0.06, 0.6), Vector3(rc.end.x - 3.5, 0.44, rc.position.y + 3), B.mat("8a7350", 0.9))

## Sheep shed: open-fronted shelter and a hay rack.
func _build_sheep_shed() -> void:
	var rc := SHEEP_PEN
	var shed := Node3D.new()
	shed.position = Vector3(rc.end.x - 6, 0, rc.position.y + 4.5)
	add_child(shed)
	var wood := B.mat("bcd8d8", 0.85)
	var white := B.mat("fdf6e6", 0.75)
	for k in range(20):
		B.mesh_inst(shed, B.round_box(Vector3(0.405, 2.65, 0.2), 0.06), Vector3(-3.8 + k * 0.4, 1.32, -2.6), B.mat("c6dfde" if k % 2 == 0 else "b2d0d1", 0.85))
	for k in range(13):
		for sx in [-3.9, 3.9]:
			B.mesh_inst(shed, B.round_box(Vector3(0.2, 2.65, 0.4), 0.06), Vector3(sx, 1.32, -2.42 + k * 0.4), B.mat("c6dfde" if k % 2 == 0 else "b2d0d1", 0.85))
	for sx in [-3.9, 0.0, 3.9]:
		B.mesh_inst(shed, B.round_cyl(0.15, 0.17, 2.65, 18), Vector3(sx, 1.32, 2.5), white)
	B.mesh_inst(shed, B.round_box(Vector3(8.2, 0.3, 0.26), 0.1), Vector3(0, 2.55, 2.5), white)
	for sx in [-3.45, -0.45, 0.45, 3.45]:
		B.mesh_inst(shed, B.round_box(Vector3(0.15, 1.0, 0.15), 0.05), Vector3(sx, 2.12, 2.5), white, Vector3(0, 0, 0.78 if sx in [-0.45, 3.45] else -0.78))
	Roofs.gable(shed, 8.4, 5.6, 1.5, 2.6, wood, "d9705a", 0.5, 0.6)
	# deep straw, and a woolly sheep on the gable
	B.sphere(shed, 3.4, Vector3(0, 0, -0.2), B.tmat("straw", "ecc97e", 0.7, 0.95), Vector3(1.08, 0.05, 0.68), 30)
	var cloud := B.mat("fffaf0", 0.95)
	for c in [Vector3(-0.28, 0, 0), Vector3(0, 0.1, 0), Vector3(0.28, 0, 0), Vector3(-0.14, -0.14, 0), Vector3(0.14, -0.14, 0)]:
		B.sphere(shed, 0.26, Vector3(0, 3.35, 2.85) + c, cloud, Vector3(1, 1, 0.35), 20)
	B.sphere(shed, 0.16, Vector3(0.5, 3.42, 2.9), B.mat("6a5650", 0.8), Vector3(1.15, 0.95, 0.5), 18)
	for lx in [-0.2, 0.16]:
		B.mesh_inst(shed, B.round_box(Vector3(0.08, 0.26, 0.07), 0.025), Vector3(lx, 3.02, 2.86), B.mat("6a5650", 0.8))
	B.solid(self, Vector3(8.0, 3.6, 0.6), shed.position + Vector3(0, 1.8, -2.6))
	_hay_rack(Vector3(rc.position.x + 5, 0, rc.position.y + 6))
	# galvanised water trough
	var tp := Vector3(rc.position.x + 9, 0, rc.end.y - 5)
	var galv := B.mat("8fb8b4", 0.55)
	for dz in [-0.37, 0.37]:
		B.box(self, Vector3(2.6, 0.5, 0.06), tp + Vector3(0, 0.27, dz), galv)
		B.box(self, Vector3(2.66, 0.04, 0.05), tp + Vector3(0, 0.52, dz), galv)
	for ex in [-1.28, 1.28]:
		B.box(self, Vector3(0.06, 0.5, 0.8), tp + Vector3(ex, 0.27, 0), galv)
	B.box(self, Vector3(2.6, 0.04, 0.8), tp + Vector3(0, 0.04, 0), galv)
	var wtr := StandardMaterial3D.new()
	wtr.albedo_color = Color("7fc0d0")
	wtr.roughness = 0.05
	B.box(self, Vector3(2.5, 0.02, 0.7), tp + Vector3(0, 0.44, 0), wtr)

## A slatted wooden hay rack on legs, heaped with loose hay.
func _hay_rack(p: Vector3) -> void:
	var post := B.mat("d9a875", 0.8)
	for sx in [-1.2, 1.2]:
		for sz in [-0.55, 0.55]:
			B.box(self, Vector3(0.12, 1.3, 0.12), p + Vector3(sx, 0.65, sz), post)
	B.box(self, Vector3(2.5, 0.08, 1.2), p + Vector3(0, 0.45, 0), post)
	for sz in [-1.0, 1.0]:
		B.box(self, Vector3(2.5, 0.08, 0.08), p + Vector3(0, 1.3, sz * 0.62), post)
		for k in range(9):
			var x := -1.1 + k * 0.275
			B.box(self, Vector3(0.05, 0.9, 0.05), p + Vector3(x, 0.92, sz * 0.48), post, Vector3(sz * 0.3, 0, 0))
	var hrng := RandomNumberGenerator.new()
	hrng.seed = 303
	var hay := []
	for k in range(5):
		hay.append([B.sph_mesh(1.0, 2.0, 10), B.xf(Vector3(-0.9 + k * 0.45, 0.85, 0), Vector3(0, hrng.randf() * 3.0, 0), Vector3(0.42, 0.42, 0.42)), Color(0.84, 0.72, 0.38)])
	for k in range(160):
		var hp := Vector3(hrng.randf_range(-1.2, 1.2), hrng.randf_range(0.6, 1.25), hrng.randf_range(-0.45, 0.45))
		if k > 130:
			hp = Vector3(hrng.randf_range(-1.4, 1.4), 0.02, hrng.randf_range(-1.0, 1.0))
		hay.append([B.cyl_mesh(0.01, 0.01, hrng.randf_range(0.15, 0.3), 3), B.xf(hp, Vector3(hrng.randf_range(0, TAU), hrng.randf() * TAU, 0)), Color(0.82, 0.7, 0.36).darkened(hrng.randf() * 0.25)])
	var hm := StandardMaterial3D.new()
	hm.vertex_color_use_as_albedo = true
	hm.vertex_color_is_srgb = true
	hm.roughness = 0.95
	B.mesh_inst(self, B.merge(hay, 0.05, 6.0), p, hm, Vector3.ZERO, true)

func _build_pond() -> void:
	var sand := CylinderMesh.new()
	sand.top_radius = POND_R + 1.6
	sand.bottom_radius = POND_R + 1.6
	sand.height = 0.04
	sand.radial_segments = 48
	B.mesh_inst(self, sand, POND + Vector3(0, 0.01, 0), B.mat("bda06c", 1.0), Vector3.ZERO, false)
	var wm := ShaderMaterial.new()
	var wsh := Shader.new()
	wsh.code = WATER_CODE
	wm.shader = wsh
	var wn := NoiseTexture2D.new()
	wn.width = 512
	wn.height = 512
	wn.seamless = true
	wn.as_normal_map = true
	wn.bump_strength = 6.0
	wn.generate_mipmaps = true
	var wf := FastNoiseLite.new()
	wf.frequency = 0.03
	wf.fractal_octaves = 3
	wn.noise = wf
	wm.set_shader_parameter("wave_n", wn)
	wm.set_shader_parameter("center", POND)
	wm.set_shader_parameter("radius", POND_R)
	var wmesh := CylinderMesh.new()
	wmesh.top_radius = POND_R
	wmesh.bottom_radius = POND_R
	wmesh.height = 0.04
	wmesh.radial_segments = 64
	B.mesh_inst(self, wmesh, POND + Vector3(0, 0.04, 0), wm, Vector3.ZERO, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_pond_plants(rng)
	# small dock on the west side
	var dock := Node3D.new()
	dock.position = POND + Vector3(-13.6, 0, -6.0)
	dock.rotation.y = -0.4
	add_child(dock)
	# plump honey boards on round, white-capped piles
	for k in range(17):
		var tone: String = ["e0b684", "d9a875", "e6c090"][k * 5 % 3]
		B.mesh_inst(dock, B.round_box(Vector3(0.235, 0.08, 1.66 + 0.04 * (k % 2)), 0.03), Vector3(-1.94 + k * 0.243, 0.4, 1.0), B.mat(tone, 0.8), Vector3(0, sin(k * 2.7) * 0.012, 0))
	var pile := B.mat("c98f5c", 0.85)
	var cap := B.mat("fdf6e6", 0.7)
	for sz in [0.35, 1.65]:
		B.mesh_inst(dock, B.round_box(Vector3(4.1, 0.13, 0.12), 0.04), Vector3(0, 0.3, sz), pile)
	for p in [Vector3(-1.95, 0, 0.12), Vector3(1.95, 0, 0.12), Vector3(-1.95, 0, 1.88), Vector3(1.95, 0, 1.88), Vector3(0.0, 0, 0.12), Vector3(0.0, 0, 1.88)]:
		var tall := 1.0 if p.x < 1.0 else 1.25
		B.mesh_inst(dock, B.round_cyl(0.1, 0.12, tall, 16), p + Vector3(0, tall * 0.5 - 0.25, 0), pile)
		B.sphere(dock, 0.12, p + Vector3(0, tall - 0.24, 0), cap, Vector3(1, 0.6, 1), 18)
	var rope := B.mat("e8cf9f", 0.95)
	for k in range(3):
		var tor := TorusMesh.new()
		tor.inner_radius = 0.13 - k * 0.025
		tor.outer_radius = 0.17 - k * 0.025
		tor.rings = 24
		tor.ring_segments = 10
		B.mesh_inst(dock, tor, Vector3(1.3, 0.46 + k * 0.03, 0.55), rope)
	# a bucket for the catch
	B.cyl(dock, 0.17, 0.13, 0.26, Vector3(-1.3, 0.57, 1.45), B.mat("8fbfb0", 0.55), Vector3.ZERO, 22)
	B.cyl(dock, 0.18, 0.18, 0.03, Vector3(-1.3, 0.69, 1.45), cap, Vector3.ZERO, 22)
	B.cyl(dock, 0.15, 0.15, 0.01, Vector3(-1.3, 0.695, 1.45), B.mat("7fc6d8", 0.08), Vector3.ZERO, 22)
	boat = _rowboat(dock, Vector3(2.5, 0.02, 3.1))
	pond = PondScript.new()
	pond.m = self
	pond.dock = dock
	pond.boat = boat
	add_child(pond)

## A little coral rowing boat, tied up beside the dock.
func _rowboat(parent: Node3D, at: Vector3, turn: float = 0.12, hex: String = "e0705e") -> Node3D:
	var b := Node3D.new()
	b.position = at
	b.rotation.y = turn
	parent.add_child(b)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ns := 18
	var nr := 10
	for i in range(ns + 1):
		var t := i / float(ns) * 2.0 - 1.0
		# half-width, keel depth and sheer along the length
		var wd := 0.62 * pow(maxf(1.0 - absf(t) * absf(t) * absf(t), 0.0), 0.6) * (1.0 if t < 0.0 else 1.0 - t * 0.1)
		var top := 0.42 + t * t * 0.2
		var dp := 0.5 * (1.0 - 0.55 * t * t)
		for k in range(nr + 1):
			var a := k / float(nr) * PI
			st.set_uv(Vector2(i, k))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(t * 1.45, top - sin(a) * dp - (0.0 if k in [0, nr] else 0.0), cos(a) * wd))
	for i in range(ns):
		for k in range(nr):
			var a := i * (nr + 1) + k
			for q in [a, a + 1, a + nr + 1, a + 1, a + nr + 2, a + nr + 1]:
				st.add_index(q)
	st.generate_normals()
	var hull := B.mat(hex, 0.6).duplicate() as StandardMaterial3D
	hull.cull_mode = BaseMaterial3D.CULL_DISABLED
	B.mesh_inst(b, st.commit(), Vector3.ZERO, hull)
	# cream gunwale following the rim
	var cream := B.mat("fdf6e6", 0.7)
	for sd in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in range(ns + 1):
			var t := i / float(ns) * 2.0 - 1.0
			var wd := 0.62 * pow(maxf(1.0 - absf(t) * absf(t) * absf(t), 0.0), 0.6) * (1.0 if t < 0.0 else 1.0 - t * 0.1)
			var p := Vector3(t * 1.45, 0.42 + t * t * 0.2, sd * wd)
			if i > 0:
				var bit := B.cyl(b, 0.04, 0.04, last.distance_to(p) + 0.03, (last + p) * 0.5, cream, Vector3.ZERO, 12)
				bit.basis = Basis(Quaternion(Vector3.UP, (p - last).normalized()))
			last = p
	var honey := B.mat("d9a875", 0.75)
	# floorboards, above the level of the water outside
	for k in range(9):
		var fz := (k - 4) * 0.098
		# each as long as the hull has room for at that height
		var reach := 0.0
		while reach < 1.0:
			var t := (reach + 0.02) / 1.45
			var down := (0.42 + t * t * 0.2 - 0.082) / (0.5 * (1.0 - 0.55 * t * t))
			var room := 0.62 * pow(1.0 - t * t * t, 0.6) * (1.0 - t * 0.1) * sqrt(maxf(1.0 - down * down, 0.0))
			if down >= 1.0 or room < absf(fz) + 0.05:
				break
			reach += 0.02
		if reach > 0.1:
			B.mesh_inst(b, B.round_box(Vector3(reach * 2.0, 0.03, 0.093), 0.012), Vector3(0, 0.097, fz), B.mat("c98f5c" if k % 2 else "d09a68", 0.85))
	for x in [-1.05, -0.42, 0.3, 0.95]:
		B.mesh_inst(b, B.round_box(Vector3(0.26, 0.06, 0.5 if absf(x) > 0.8 else 1.05), 0.025), Vector3(x, 0.34, 0), honey)
	B.mesh_inst(b, B.round_box(Vector3(0.42, 0.12, 0.42), 0.05), Vector3(-0.42, 0.42, 0), B.mat("f3cf7c", 0.95))
	return b

## Cattail clumps round the bank, notched lily pads with flowers, and stones at the waterline.
func _pond_plants(rng: RandomNumberGenerator) -> void:
	# --- one cattail clump: arching blades plus a few stems with brown seed heads ---
	var blade := Nature.petal(1.0, 0.11, 0.12)
	var cparts := []
	for k in range(9):
		var yaw := k * TAU / 9.0 + rng.randf_range(-0.3, 0.3)
		var lean := rng.randf_range(0.08, 0.38)
		var ln := rng.randf_range(0.9, 1.5)
		var g := Color(0.16, 0.42, 0.12).lerp(Color(0.3, 0.55, 0.16), rng.randf())
		cparts.append([blade, B.xf(Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08)), Vector3(0, yaw, PI / 2.0 - lean), Vector3(ln, 1, 1)), g])
	for k in range(3):
		var hgt := rng.randf_range(1.3, 1.8)
		var off := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		cparts.append([B.cyl_mesh(0.008, 0.014, hgt, 4), B.xf(off + Vector3(0, hgt / 2.0, 0)), Color(0.45, 0.55, 0.28)])
		cparts.append([B.sph_mesh(0.055, 0.3, 18), B.xf(off + Vector3(0, hgt - 0.18, 0)), Color(0.3, 0.13, 0.05)])
		cparts.append([B.cyl_mesh(0.0, 0.006, 0.12, 3), B.xf(off + Vector3(0, hgt - 0.01, 0)), Color(0.55, 0.5, 0.35)])
	var cmesh := B.merge(cparts)
	var cpts := []
	var a := 0.0
	while a < TAU:
		a += rng.randf_range(0.06, 0.14)
		# keep the dock and a few open spots clear so the water can be reached and seen
		if absf(wrapf(a - 3.6, -PI, PI)) < 0.4 or sin(a * 3.0 + 1.0) > 0.55:
			continue
		for n in range(rng.randi_range(1, 2)):
			var rr := POND_R + rng.randf_range(-0.7, 0.6)
			var aa := a + rng.randf_range(-0.05, 0.05)
			cpts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.2)), POND + Vector3(cos(aa) * rr, 0.02, sin(aa) * rr)))
	var cmm := MultiMesh.new()
	cmm.transform_format = MultiMesh.TRANSFORM_3D
	cmm.use_colors = true
	cmm.mesh = cmesh
	cmm.instance_count = cpts.size()
	for i in range(cpts.size()):
		cmm.set_instance_transform(i, cpts[i])
		cmm.set_instance_color(i, Color(1, 1, 1).darkened(rng.randf() * 0.15))
	var ci := MultiMeshInstance3D.new()
	ci.multimesh = cmm
	ci.material_override = B.new_plant_mat(0.035, 0.45, 1.5)
	add_child(ci)
	var dock_at := POND + Vector3(-13.6, 0, -6.0)
	# --- lily pads: a disc with a notch cut out, and some open flowers ---
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var segs := 16
	for s in range(segs):
		var a0 := 0.45 + (TAU - 0.5) * s / segs
		var a1 := 0.45 + (TAU - 0.5) * (s + 1) / segs
		st.set_color(Color(0.2, 0.5, 0.18))
		st.add_vertex(Vector3(0, 0.012, 0))
		st.set_color(Color(0.3, 0.62, 0.22))
		st.add_vertex(Vector3(cos(a1), 0, sin(a1)))
		st.add_vertex(Vector3(cos(a0), 0, sin(a0)))
	var pad_mesh := st.commit()
	var petal := Nature.petal(0.17, 0.11, 0.2)
	var lparts := []
	for k in range(8):
		lparts.append([petal, B.xf(Vector3(0, 0.03, 0), Vector3(0, k * TAU / 8.0, 0.35)), Color(0.98, 0.9, 0.93)])
	for k in range(6):
		lparts.append([petal, B.xf(Vector3(0, 0.04, 0), Vector3(0, k * TAU / 6.0 + 0.3, 0.85), Vector3(0.7, 1, 0.8)), Color(0.96, 0.72, 0.82)])
	lparts.append([B.cyl_mesh(0.03, 0.035, 0.04, 8), B.xf(Vector3(0, 0.05, 0)), Color(0.95, 0.78, 0.25)])
	var lily_mesh := B.merge(lparts)
	var pad_m := StandardMaterial3D.new()
	pad_m.vertex_color_use_as_albedo = true
	pad_m.albedo_color = Color(1.05, 1.1, 1.0)
	pad_m.roughness = 0.45
	pad_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in range(26):
		var pa := rng.randf() * TAU
		var pr := POND_R - 1.0 - 3.6 * pow(rng.randf(), 1.6)   # round the edge, so there's room to row
		var p := POND + Vector3(cos(pa) * pr, 0.075, sin(pa) * pr)
		if p.distance_to(dock_at) < 5.5:
			continue
		var sz := rng.randf_range(0.28, 0.55)
		var pm := B.mesh_inst(self, pad_mesh, p, pad_m, Vector3(0, rng.randf() * TAU, 0), false)
		pm.scale = Vector3(sz, 1, sz)
		# little satellite pads beside the bigger ones
		if rng.randf() < 0.6:
			var q := B.mesh_inst(self, pad_mesh, p + Vector3(rng.randf_range(-0.7, 0.7), 0.002, rng.randf_range(-0.7, 0.7)), pad_m, Vector3(0, rng.randf() * TAU, 0), false)
			q.scale = Vector3(sz * 0.55, 1, sz * 0.55)
		if k % 3 == 0:
			B.mesh_inst(self, lily_mesh, p + Vector3(sz * 0.3, 0.01, 0), B.plant_mat(0.0, 0.0, 1.0), Vector3(0, rng.randf() * TAU, 0), false)
	# --- stones half sunk along the waterline ---
	var stone_m := B.mat("a19c90", 0.95)
	for k in range(84):
		var sa := rng.randf() * TAU
		if absf(wrapf(sa - 3.6, -PI, PI)) < 0.3:
			continue
		var sr := POND_R + rng.randf_range(0.0, 1.3)
		var rr := rng.randf_range(0.16, 0.42)
		var r := B.mesh_inst(self, Nature.pebble(k + 3), POND + Vector3(cos(sa) * sr, -0.02, sin(sa) * sr), stone_m, Vector3(0, rng.randf() * TAU, 0))
		r.scale = Vector3(rr, rr * rng.randf_range(0.7, 1.0), rr * rng.randf_range(0.8, 1.3))

# =====================================================================
# Characters, camera, weather, highlight
# =====================================================================
func _build_people() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.global_position = G.player_pos
	tractor = CharacterBody3D.new()
	tractor.set_script(TractorScript)
	add_child(tractor)
	tractor.global_position = G.tractor_pos
	tractor.heading = G.tractor_heading
	tractor.rotation.y = G.tractor_heading
	player.tractor = tractor
	driver = Folk.make(tractor, "farmer")
	var dr: Node3D = driver["root"]
	dr.position = Vector3(0, 0.82, -1.0)
	driver["leg_l"].rotation.x = -1.45
	driver["leg_r"].rotation.x = -1.45
	for limb in ["leg_l", "leg_r"]:
		Folk.set_bend(driver, limb, 1.15)
	for limb in ["arm_l", "arm_r"]:
		driver[limb].rotation.x = -1.0
		Folk.set_bend(driver, limb, -0.45)
	Wardrobe.sit(driver)
	dr.visible = false
	var rn := Node3D.new()
	add_child(rn)
	rn.position = MARKET + Vector3(0, 0.68, -1.45)
	rosa = Folk.make(rn, "rosa")
	Folk.wrap_up(rosa)
	rosa_bub = Folk.bubble(rn, 2.2)
	rosa["node"] = rn
	_sync_animals()

func _sync_animals() -> void:
	while hens.size() < G.chickens:
		var a := Node3D.new()
		a.set_script(AnimalScript)
		add_child(a)
		a.setup("chicken", HEN_YARD.grow(-1.0), hens.size() * 17 + 5)
		hens.append(a)
	while cows.size() < G.cows:
		var a := Node3D.new()
		a.set_script(AnimalScript)
		add_child(a)
		a.setup("cow", COW_PEN.grow(-2.5), cows.size() * 31 + 9)
		cows.append(a)
	while pigs.size() < G.pigs:
		var a := Node3D.new()
		a.set_script(AnimalScript)
		add_child(a)
		a.setup("pig", Rect2(PIG_PEN.position + Vector2(2.0, 7.2), Vector2(16.0, 8.8)), pigs.size() * 23 + 7)
		pigs.append(a)
	while flock.size() < G.sheep:
		var a := Node3D.new()
		a.set_script(AnimalScript)
		add_child(a)
		a.setup("sheep", SHEEP_PEN.grow(-2.5), flock.size() * 29 + 13)
		flock.append(a)
	while pigs.size() > G.pigs:
		pigs.pop_back().queue_free()
	while flock.size() > G.sheep:
		flock.pop_back().queue_free()
	while hens.size() > G.chickens:
		hens.pop_back().queue_free()
	while cows.size() > G.cows:
		cows.pop_back().queue_free()
	# little ones: three chicks for a pair of hens, and a baby for every other grown-up
	_sync_babies("chicken", hens, HEN_YARD.grow(-1.0), 0 if hens.size() < 2 else mini(3 * (hens.size() / 4 + 1), 9))
	_sync_babies("cow", cows, COW_PEN.grow(-2.5), mini(cows.size() / 2, 4))
	_sync_babies("pig", pigs, Rect2(PIG_PEN.position + Vector2(2.0, 7.2), Vector2(16.0, 8.8)), mini(pigs.size(), 5) if pigs.size() > 1 else 0)
	_sync_babies("sheep", flock, SHEEP_PEN.grow(-2.5), mini(flock.size() / 2, 5))
	for list in [hens, cows, pigs, flock]:
		for a in list:
			a.watch = player

var babies := {"chicken": [], "cow": [], "pig": [], "sheep": []}

## Calves, piglets, lambs and chicks are company, not stock: they aren't counted, fed or sold.
func _sync_babies(kind: String, grown: Array, area: Rect2, want: int) -> void:
	var list: Array = babies[kind]
	while list.size() > want:
		list.pop_back().queue_free()
	while list.size() < want:
		var a := Node3D.new()
		a.set_script(AnimalScript)
		add_child(a)
		a.setup(kind, area, list.size() * 37 + 11, true)
		list.append(a)
	for k in range(list.size()):
		var per := 3 if kind == "chicken" else 1
		var who: Node3D = grown[(k / per) * (2 if kind in ["cow", "sheep"] else 1) % grown.size()]
		if list[k].mum != who:
			list[k].mum = who
			list[k].position = who.position + Vector3(0.8, 0, 0.5 * (k % 3))
		list[k].watch = player

func _build_camera() -> void:
	rig = Node3D.new()
	add_child(rig)
	pitch_node = Node3D.new()
	rig.add_child(pitch_node)
	arm = SpringArm3D.new()
	arm.collision_mask = B.LAYER_SOLID
	arm.margin = 0.4
	arm.spring_length = dist
	pitch_node.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 72.0
	cam.far = 1200.0
	cam.near = 0.1
	cam_attr = CameraAttributesPractical.new()
	cam_attr.dof_blur_far_distance = 110.0
	cam_attr.dof_blur_far_transition = 80.0
	cam_attr.dof_blur_amount = 0.05
	cam.attributes = cam_attr
	arm.add_child(cam)
	rig.global_position = G.player_pos + Vector3(0, EYE, 0)
	player.build_viewmodel(cam)
	player.set_first_person(true)

## On foot, look through the farmer's eyes or follow a few steps behind them (V, a click
## of the right stick, or Settings > Game).
func set_third_person(on: bool) -> void:
	if G.third_person == on:
		return
	G.third_person = on
	G.save_settings()
	if on:
		pitch = clampf(pitch, 0.22, 1.2)
		arm.spring_length = 0.6

## Where the farmer's face is: people you talk to look here, whichever view you use.
func face_pos() -> Vector3:
	return player.global_position + Vector3(0, EYE, 0) if G.third_person else cam.global_position

## Third person: turn the farmer towards what you're working on.
func _face_work() -> void:
	face_hold = 0.7

## On foot (first person) the head turns and looks up or down. In the tractor the
## camera orbits behind it (third person) and drifts back behind the tractor.
func _look(dyaw: float, dpitch: float) -> void:
	if driving:
		look_off = wrapf(look_off + dyaw, -PI, PI)
		pitch = clampf(pitch + dpitch, 0.05, 1.3)
	else:
		yaw += dyaw
		pitch = clampf(pitch + dpitch, -0.2 if G.third_person else -1.3, 1.2 if G.third_person else 1.4)
	last_drag = G.ticks() / 1000.0

## The ground point you're looking at, kept within arm's reach: tools work here.
func aim_point() -> Vector3:
	var pp := player.global_position
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0, fwd.z)
	if flat.length() < 0.05:
		flat = Vector3(-sin(yaw), 0, -cos(yaw))
	flat = flat.normalized()
	if fwd.y < -0.05:
		var h := rig.global_position.y / -fwd.y * Vector2(fwd.x, fwd.z).length()
		# where the dot meets the ground, seen from the farmer's feet
		var off := rig.global_position - pp
		var to := Vector3(off.x, 0, off.z) + flat * h
		if to.length() > 0.3:
			return pp + to.normalized() * clampf(to.length(), 0.9, REACH)
	return pp + flat * REACH

func _make_precip(is_snow: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 2500 if is_snow else 7000
	p.lifetime = 6.0 if is_snow else 1.1
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-50, -40, -50), Vector3(100, 60, 100))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(40, 1, 40)
	pm.direction = Vector3(0.05, -1, 0)
	pm.spread = 25.0 if is_snow else 2.0
	pm.initial_velocity_min = 1.2 if is_snow else 24.0
	pm.initial_velocity_max = 2.2 if is_snow else 28.0
	pm.gravity = Vector3(0.4, -0.5, 0.2) if is_snow else Vector3(0, -9.8, 0)
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12) if is_snow else Vector2(0.012, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.9) if is_snow else Color(0.8, 0.86, 0.94, 0.22)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if is_snow else BaseMaterial3D.BILLBOARD_FIXED_Y
	if is_snow:
		# round, feathery flakes
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 32
		gt.height = 32
		m.albedo_texture = gt
	q.material = m
	p.draw_pass_1 = q
	p.emitting = false
	add_child(p)
	return p

func _build_weather() -> void:
	sparks = Sparks.new()
	add_child(sparks)
	rain = _make_precip(false)
	snow = _make_precip(true)

func _build_highlight() -> void:
	highlight = Node3D.new()
	add_child(highlight)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("fff3c4")
	# four rounded corners round the plot, breathing gently in and out
	var c := G.CELL * 0.5 - 0.12
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.mesh_inst(highlight, B.round_box(Vector3(0.72, 0.09, 0.12), 0.045), Vector3(sx * (c - 0.3), 0.12, sz * c), m, Vector3.ZERO, false)
			B.mesh_inst(highlight, B.round_box(Vector3(0.12, 0.09, 0.72), 0.045), Vector3(sx * c, 0.12, sz * (c - 0.3)), m, Vector3.ZERO, false)
	highlight.visible = false
	bobber = Node3D.new()
	add_child(bobber)
	B.sphere(bobber, 0.12, Vector3.ZERO, B.mat("e8e4da", 0.4), Vector3.ONE, 10)
	B.sphere(bobber, 0.122, Vector3(0, 0.03, 0), B.mat("c8342b", 0.4), Vector3(1, 0.5, 1), 10)
	bobber.visible = false

# =====================================================================
# Interactions
# =====================================================================
func _register_interactables() -> void:
	interactables = [
		{"pos": HOUSE + Vector3(0, 0, 6.2), "r": 3.2, "label": "Go inside your home", "act": func(): enter_room(home)},
		{"pos": MARKET + Vector3(0, 0, 2.2), "r": 3.2, "label": "Rosa's market stand", "act": func():
			hud.rosa_line = ""
			hud.open("market")},
		{"pos": COOP + Vector3(-1.4, 0, 3.6), "r": 3.0, "label": "Chicken coop", "act": func(): enter_room(henhouse)},
		{"pos": BARN + Vector3(0, 0, 7.5), "r": 3.8, "label": "Dairy barn", "act": func(): enter_room(stable)},
		{"pos": SILO + Vector3(0, 0, 5.5), "r": 3.0, "label": "Silo storage", "act": func(): hud.open("silo")},
		{"pos": MARKET + BOARD_LOCAL + Vector3(0.4, 0, 1.6), "r": 2.4, "label": "Order board", "act": func(): hud.open("orders")},
		{"pos": MAILBOX + Vector3(0, 0, 0.6), "r": 2.0, "label": "Check the mailbox", "act": func(): hud.open("mail")},
		{"pos": Vector3(PIG_PEN.get_center().x, 0, PIG_PEN.end.y + 1.2), "r": 3.0, "label": "Pig sty", "act": func(): hud.open("sty")},
		{"pos": Vector3(SHEEP_PEN.get_center().x, 0, SHEEP_PEN.end.y + 1.2), "r": 3.2, "label": "Sheep meadow", "act": func(): hud.open("fold")},
	]

## The mouse is locked to the window for looking around while you play, and
## released whenever a menu, the wheel or the title screen is up.
func _mouse_capture(paused: bool) -> void:
	var want := started and not paused and DisplayServer.window_is_focused()
	if want and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not want and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## How far off where you're looking a point is (radians, ignoring height).
func _look_angle(p: Vector3) -> float:
	var to := Vector2(p.x - player.global_position.x, p.z - player.global_position.z)
	if to.length() < 0.01:
		return 0.0
	return absf(wrapf(atan2(-to.x, -to.y) - yaw, -PI, PI))

## What you can interact with: near you and roughly in front of you. Things
## right next to you count even when slightly to the side.
func _find_interact() -> Dictionary:
	if driving or fest_game():
		return {}
	if horse.ridden:
		return horse.choice()
	if pond.aboard:
		return pond.choice()
	if visits.seated:
		return visits.choice()
	var pp := player.global_position
	var cands := []
	for it in (room.spots if indoors else (neighbours.spots() if neighbours.here != "" else interactables)):
		if it.has("cond") and not it["cond"].call():
			continue
		cands.append([it["pos"], float(it["r"]), it])
	# the tractor is long: measure to the nearest part of it, so its nose and tail count too
	var tl := tractor.global_transform.affine_inverse() * pp
	var near := tractor.global_transform * Vector3(clampf(tl.x, -tractor.HALF.x, tractor.HALF.x), 0, clampf(tl.z - tractor.MID_Z, -tractor.HALF.y, tractor.HALF.y) + tractor.MID_Z)
	if not indoors and Vector2(pp.x - near.x, pp.z - near.z).length() < 2.6:
		var at: Vector3 = near if _look_angle(near) < _look_angle(tractor.global_position) else tractor.global_position
		cands.append([at, 99.0, {"label": "Drive the tractor", "act": _enter_tractor}])
	if not indoors:
		cands.append_array(horse.offers(pp))
	if not indoors:
		var pal := _nearest_animal(pp)
		if not pal.is_empty():
			cands.append([pal["node"].global_position, 2.3 if pal["kind"] == "cow" else 1.9, {"label": "Pet %s" % pal["name"], "act": func(): _pet_animal(pal)}])
	if not indoors and neighbours.here == "":
		cands.append_array(garden.offers(pp))
		cands.append_array(wild.offers(pp))
	if G.decor.get("swing", false) and not indoors:
		cands.append([HOUSE + Vector3(-3.8, 0, 6.4), 2.0, {"label": "Relax on the porch swing", "act": _use_swing}])
	var best := {}
	var bs := 1e9
	for c in cands:
		var d: float = Vector2(pp.x - c[0].x, pp.z - c[0].z).length()
		if d >= c[1]:
			continue
		var ang := _look_angle(c[0])
		if ang > 1.0 and d > 1.4:
			continue
		var score := d * (1.0 + ang)
		if String(c[2]["label"]).begins_with("Pet ") and ang > (0.12 if indoors else 0.3):
			score += 5.0   # they wander about: only first choice when you look right at them
		elif c[2].has("aim"):
			score = 0.5 + minf(d, 9.0) * 0.05 + ang * 7.0   # far off, so it goes by where you look
		elif c[2].has("keen"):
			score -= 0.8   # a bug on a tree trunk comes before chopping the tree
		elif c[2].has("soft") and ang > 0.2:
			score += 2.0   # your own furniture makes way for doors, stoves and the like
		if score < bs:
			bs = score
			best = c[2]
	var pd := Vector2(pp.x - POND.x, pp.z - POND.z).length()
	if not indoors and pd > POND_R - 3.6 and pd < POND_R + 2.6 and best.is_empty() and _look_angle(POND) < 1.2:
		best = {"label": "Fish in the pond", "act": _start_fishing}
	if at_sea() and best.is_empty() and neighbours.cove.can_fish(pp) and absf(wrapf(yaw, -PI, PI)) < 1.9:
		best = {"label": "Cast into the sea", "act": _start_fishing}
	return best

## The animal closest to you, grown-ups and little ones alike.
func _nearest_animal(pp: Vector3) -> Dictionary:
	var best := {}
	var bd := 2.4
	for set_ in [["cow", cows], ["pig", pigs], ["sheep", flock], ["chicken", hens]]:
		var kind: String = set_[0]
		for young in [false, true]:
			var list: Array = babies[kind] if young else set_[1]
			for k in range(list.size()):
				var d := pp.distance_to(list[k].global_position)
				if d < bd:
					bd = d
					var nm: String = {"cow": "the calf", "pig": "the piglet", "sheep": "the lamb", "chicken": "the chick"}[kind] if young else {"cow": "the cow", "pig": "the pig", "sheep": "the sheep", "chicken": "the hen"}[kind]
					if kind == "cow" and not young and k < stable.NAMES.size():
						nm = stable.NAMES[k]
					best = {"node": list[k], "kind": kind, "name": nm}
	return best

## A stroke for one of them. The first each day counts as time spent with them all.
func _pet_animal(pal: Dictionary) -> void:
	var a: Node3D = pal["node"]
	if not is_instance_valid(a):
		return
	player.pet()
	a.cheer()
	sfx.cry(pal["kind"], a.global_position + Vector3(0, 0.7, 0), a in babies[pal["kind"]])
	hearts(a.global_position + Vector3(0, {"cow": 1.6, "pig": 0.95, "sheep": 1.15, "chicken": 0.85}[pal["kind"]] * a.scale.y, 0))
	match pal["kind"]:
		"cow":
			if G.cows_day != G.day:
				G.brush_cows()
		"pig":
			if G.pigs_day != G.day:
				G.scratch_pigs()
		"sheep":
			if G.sheep_day != G.day:
				G.pet_sheep()
		"chicken":
			if G.hens_day != G.day:
				G.pet_hens()

static var _heart_tex: ImageTexture

## A few hearts drift up from a happy animal.
func hearts(at: Vector3, n: int = 5) -> void:
	sfx.play("hearts", -4.0, 0.02)
	if _heart_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			for x in range(64):
				var u := (x - 31.5) / 25.0
				var v := (35.0 - y) / 25.0
				var f := pow(u * u + v * v - 0.62, 3.0) - u * u * v * v * v
				var c := Color("ff8fa3").lerp(Color("ffc2cb"), clampf(v * 0.6 - u * 0.4, 0.0, 1.0))
				c.a = clampf(0.5 - f * 30.0, 0.0, 1.0)
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		_heart_tex = ImageTexture.create_from_image(img)
	for k in range(n):
		var sp := Sprite3D.new()
		sp.texture = _heart_tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = 0.0019 + 0.0005 * (k % 3)
		sp.modulate.a = 0.0
		add_child(sp)
		sp.global_position = at + Vector3(randf_range(-0.35, 0.35), randf_range(-0.1, 0.15), randf_range(-0.35, 0.35))
		var tw := create_tween()
		tw.tween_interval(k * 0.16)
		tw.tween_property(sp, "modulate:a", 1.0, 0.15)
		tw.parallel().tween_property(sp, "global_position", sp.global_position + Vector3(randf_range(-0.15, 0.15), 0.8, 0), 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(sp, "modulate:a", 0.0, 0.35)
		tw.tween_callback(sp.queue_free)

## The line from the tip of the rod to the bobber: a sagging run of thin cylinders.
var line_bits: Array = []

func _draw_line() -> void:
	var from: Node3D = player.hands.tip if player.hands.visible else player.rod_tip
	var on := not fishing.is_empty() and from != null and is_instance_valid(from)
	bobber.scale = Vector3.ONE * (1.7 if G.third_person else 1.0)
	if on and line_bits.is_empty():
		for k in range(8):
			var bit := B.cyl(self, 0.005, 0.005, 1.0, Vector3.ZERO, B.mat("fffaf0", 0.6), Vector3.ZERO, 5)
			bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			line_bits.append(bit)
	for bit in line_bits:
		bit.visible = on
	if not on:
		return
	var a := from.global_position
	var e := bobber.global_position + Vector3(0, 0.1, 0)
	var sag := 0.08 if fishing["state"] == "bite" else 0.45
	var last := a
	var thick := 2.4 if G.third_person else 1.0   # seen from further off
	for k in range(line_bits.size()):
		var t := float(k + 1) / line_bits.size()
		var p := a.lerp(e, t) - Vector3(0, sin(t * PI) * sag, 0)
		var d := p - last
		var ln := maxf(d.length(), 0.001)
		line_bits[k].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d / ln)) * Basis.from_scale(Vector3(thick, ln, thick)), (p + last) * 0.5)
		last = p

func _use_swing() -> void:
	G.pass_time(20)
	G.fun = minf(100, G.fun + 14)
	var tw := create_tween()
	tw.tween_property(swing_seat, "rotation:x", 0.35, 0.8)
	tw.tween_property(swing_seat, "rotation:x", -0.3, 1.2)
	tw.tween_property(swing_seat, "rotation:x", 0.0, 1.0)
	G.say("Creak, creak... the porch swing is bliss. Fun +14")

func _enter_tractor() -> void:
	driving = true
	tractor.running = true
	sfx.play("engine_start")
	player.visible = false
	player.collision_layer = 0
	player.collision_mask = 0
	driver["root"].visible = true
	last_drag = -10.0
	look_off = 0.0
	pitch = 0.38
	arm.spring_length = 2.0   # swing out from the farmer's head to behind the tractor
	if not G.imps.get(tractor.imp, false):
		tractor.set_imp("plow")

## Where to stand when you hop out: the left side if there's room, else the right,
## the back or the front, so you never end up inside a wall or behind a fence.
func _beside_tractor() -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	q.shape = sh
	q.collision_mask = B.LAYER_SOLID
	var mid := tractor.global_position + Vector3(0, 0.9, 0)
	for o in [Vector3(-2.3, 0, -0.8), Vector3(2.3, 0, -0.8), Vector3(-2.3, 0, 1.2), Vector3(2.3, 0, 1.2), Vector3(0, 0, -4.4), Vector3(0, 0, 4.6)]:
		var p: Vector3 = tractor.global_transform * o
		q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.z))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(mid, Vector3(p.x, 0.9, p.z), B.LAYER_SOLID)).is_empty():
			return Vector3(p.x, 0, p.z)
	var out := tractor.global_transform * Vector3(-2.3, 0, -0.8)
	return Vector3(out.x, 0, out.z)

func _exit_tractor() -> void:
	if absf(tractor.speed) > 1.5:
		G.say("Slow down before hopping out.")
		return
	driving = false
	sfx.play("lever", -4.0)
	tractor.running = false
	tractor.lowered = false
	tractor.imp_y = 0.55   # lift the implement clear of the ground
	for n in tractor.imp_nodes:
		tractor.imp_nodes[n].position.y = 0.55
	tractor.speed = 0.0
	player.global_position = _beside_tractor()
	yaw = tractor.heading + PI + look_off
	look_off = 0.0
	pitch = 0.12
	player.visible = true
	player.collision_layer = 1
	player.collision_mask = B.LAYER_SOLID | 4
	driver["root"].visible = false

func _stop_fishing() -> void:
	fishing = {}
	if bobber:
		bobber.visible = false

## Down at Shell Cove, out of doors.
func at_sea() -> bool:
	return neighbours.here == "cove"

var float_y := 0.08      # how high the float sits: the pond, or the sea

func _start_fishing() -> void:
	var from := player.global_position
	var to := Vector3(-sin(yaw), 0, -cos(yaw)) if pond.aboard or at_sea() else POND - from
	to.y = 0
	to = to.normalized()
	if not pond.aboard:
		player.face = atan2(to.x, to.z)
		player.rotation.y = player.face
		yaw = player.face + PI
	pond.speed = 0.0
	pitch = 0.32 if not pond.aboard else 0.26
	player.do_swing()
	var far := 7.0 if pond.aboard else 4.8   # out beyond the bow
	while not at_sea() and far > 1.5 and Vector2(from.x + to.x * far - POND.x, from.z + to.z * far - POND.z).length() > POND_R - 1.0:
		far -= 0.2   # not onto the bank
	var lands := Vector3(from.x + to.x * far, 0.08, from.z + to.z * far)
	if at_sea():
		lands = neighbours.cove.cast(from, to)
		player.face = atan2(lands.x - from.x, lands.z - from.z)
		player.rotation.y = player.face
		yaw = player.face + PI
	float_y = lands.y
	bobber.global_position = lands
	bobber.visible = true
	sparks.burst("water", bobber.global_position - Vector3(0, 0.8, 0))
	sfx.play("cast")
	get_tree().create_timer(0.45).timeout.connect(func(): sfx.play("splash", -5.0))
	var quick := 0.5 if G.has_skill("angler") else 1.0
	if G.has_skill("night_line") and (G.time > 1080 or G.time < 420):
		quick *= 0.5
	fishing = {"state": "wait", "t": randf_range(2.5, 7.0) * quick, "ripples": neighbours.cove.in_ripples(lands) if at_sea() else pond.in_ripples(lands)}
	if fishing["ripples"]:
		_toast_once("ripples", "Right among the ripples. Something good might be down there!", 25.0)

func _reel() -> void:
	hud.drop_toast("Something's biting")
	if fishing.get("state", "") == "bite":
		var at := bobber.global_position
		var c := G.land_fish(G.roll_fish(neighbours.cove.is_deep(at) if at_sea() else pond.is_deep(at), fishing.get("ripples", false), at_sea()))
		var k: String = c["k"]
		sfx.play("catch")
		sparks.burst("water", at - Vector3(0, 0.8, 0))
		pond.show_catch(k, c["cm"])
		if at_sea():
			neighbours.cove.scatter(at)
		else:
			pond.scatter(at)
		var nm := String(G.ITEMS[k]["name"]).to_lower()
		var tail := "  New in your fish book!" if c["new"] else ("  Your biggest yet!" if c["best"] else "")
		if k == "golden_carp":
			G.say("A golden carp! The rarest fish in the pond flashes in the sun.%s" % tail)
		elif k == "moonfish":
			G.say("A moonfish! It shines like a lantern. There's nothing rarer in the whole sea.%s" % tail)
		else:
			G.say("%s, %d cm!%s" % ["You caught two %s! The big one's" % nm if int(c["n"]) > 1 else "You caught %s %s" % ["an" if nm[0] in "aeiou" else "a", nm], int(c["cm"]), tail])
		if int(c["n"]) > 1:
			sfx.play("pickup")
	else:
		G.say("You reeled in too early.")
	_stop_fishing()
	G.pass_time(10)

func _update_fishing(delta: float) -> void:
	if fishing.is_empty():
		return
	fishing["t"] = float(fishing["t"]) - delta
	var t := G.ticks() / 1000.0
	if fishing["state"] == "wait":
		bobber.position.y = float_y + sin(t * 2.0) * 0.03
		if fishing["t"] <= 0:
			fishing["state"] = "bite"
			fishing["t"] = 2.4 if G.has_skill("steady_hands") else 1.2
			sfx.play("nibble", 3.0)
			G.say("Something's biting! Press %s or %s!" % [G.k("E"), G.k("Space")])
	else:
		bobber.position.y = float_y - 0.13 + sin(t * 25.0) * 0.06
		if fishing["t"] <= 0:
			hud.drop_toast("Something's biting")
			G.say("It got away...")
			sfx.play("splash", -4.0)
			_stop_fishing()

# =====================================================================
# Tools & field work
# =====================================================================
func _cell_at(p: Vector3) -> Dictionary:
	if indoors:
		return {}
	for f in fields:
		if not f.visible:
			continue
		var i: int = f.index_at(p)
		if i >= 0:
			return {"f": f, "i": i}
	return {}

## Warns (at most every 20 s) when sowing a crop that can't ripen before the autumn frost.
func _frost_check() -> void:
	var w := G.frost_warning(G.sel_seed)
	if w != "":
		_toast_once("frost", w, 20.0)

func _toast_once(key: String, msg: String, cd: float = 4.0) -> void:
	var now := G.ticks() / 1000.0
	if now < float(toast_cd.get(key, -100.0)):
		return
	toast_cd[key] = now + cd
	G.say(msg)

func _explain(code: String) -> void:
	match code:
		"unowned":
			_toast_once("unowned", "This field is for sale. Buy it at Rosa's stand.")
		"season":
			_toast_once("season", "%s can't be sown in %s. Press %s to pick another seed." % [G.CROPS[G.sel_seed]["name"], G.season_name(), G.k("Q")])
		"noseed":
			_toast_once("noseed", "Out of %s seeds. Buy more at Rosa's stand, or press %s." % [G.sel_seed, G.k("Q")])
		"nofert":
			_toast_once("nofert", "Out of %s. Rosa sells it, or press %s to switch." % [G.fert_name().to_lower(), G.k("Q")])
		"locked":
			_toast_once("locked", "%s seeds are locked. Press %s and learn them in Seeds & Soil." % [G.CROPS[G.sel_seed]["name"], G.k("K")])

func _use_tool() -> void:
	if tool_cd > 0:
		return
	tool_cd = 0.32
	player.do_swing()
	var hit := _cell_at(aim_point())
	if hit.is_empty():
		if tool != 0 and not indoors:
			_toast_once("nofield", "Look at a field plot to use this tool.", 3.0)
		return
	var f: Node3D = hit["f"]
	var i: int = hit["i"]
	var r := ""
	match tool:
		0:
			r = f.act(i, "harvest")
			if r == "ripe":
				var res: Array = f.take_harvest(i)
				G.inv[res[0]] = int(G.inv[res[0]]) + int(res[1])
				G.stats["harvested"] = int(G.stats["harvested"]) + int(res[1])
				G.gain_xp(int(res[1]) * 0.15)
				_toast_once("harv", "+%d %s" % [int(res[1]), G.ITEMS[res[0]]["name"].to_lower()], 0.8)
				r = "ok"
		1:
			r = f.act(i, "plow")
		2:
			r = f.act(i, "seed")
			if r == "ok":
				if not f.def.get("greenhouse", false):
					_frost_check()
		3:
			r = f.act(i, "water")
			if G.has_skill("wide_rose"):
				var way := Vector3(cos(yaw), 0, -sin(yaw))
				way = Vector3(signf(way.x), 0, 0) if absf(way.x) > absf(way.z) else Vector3(0, 0, signf(way.z))
				for sd in [-1.0, 1.0]:
					var j: int = f.index_at(f.cell_center(i) + way * sd * G.CELL)
					if j >= 0 and f.act(j, "water") == "ok":
						sparks.burst("water", f.cell_center(j))
						r = "ok"
		4:
			r = f.act(i, "fert")
	if r == "ok":
		G.did.emit(["harvest", "hoe", "sow", "water", "fert"][tool], 1)
		G.work(1)
		sfx.play(["harvest", "hoe", "seeds", "water", "fert"][tool])
		var at: Vector3 = f.cell_center(i)
		sparks.burst(["leaf", "soil", "seed", "water", "fert"][tool], at)
		if tool == 0:
			sparks.burst("gold", at)
	else:
		_explain(r)

func _tractor_work() -> void:
	if not tractor.lowered or absf(tractor.speed) < 0.3:
		return
	for p in tractor.work_points():
		var hit := _cell_at(p)
		if hit.is_empty():
			continue
		var f: Node3D = hit["f"]
		var i: int = hit["i"]
		var r := ""
		match tractor.imp:
			"plow":
				r = f.act(i, "plow")
			"seeder":
				r = f.act(i, "seed")
				if r == "ok":
					_frost_check()
			"sprayer":
				r = f.act(i, "water")
			"harvester":
				r = f.act(i, "harvest")
				if r == "ripe":
					var c: Dictionary = G.cells[f.fid][i]
					var n := int(round((int(G.CROPS[c["c"]]["yield"]) + G.fert_bonus(c)) * G.yield_mult()))
					if G.hopper_total() + n > G.hop_cap:
						_toast_once("full", "The hopper is full. Unload it next to the silo.")
						r = ""
					else:
						var res: Array = f.take_harvest(i)
						G.hopper[res[0]] = int(G.hopper.get(res[0], 0)) + int(res[1])
						G.stats["harvested"] = int(G.stats["harvested"]) + int(res[1])
						G.gain_xp(int(res[1]) * 0.15)
						r = "ok"
		if r == "ok":
			G.did.emit({"plow": "hoe", "seeder": "sow", "sprayer": "water", "harvester": "harvest"}[tractor.imp], 1)
			if tractor.imp == "plow":
				G.did.emit("plow", 1)
			sparks.burst({"plow": "soil", "seeder": "seed", "sprayer": "water", "harvester": "gold"}[tractor.imp], f.cell_center(i), 0.05)
			if tractor.imp == "harvester":
				sparks.burst("leaf", f.cell_center(i), 0.05)
		if r != "ok" and r != "":
			_explain(r)

func _tractor_services(delta: float) -> void:
	var tp := tractor.global_position
	var near_silo := Vector2(tp.x - SILO.x, tp.z - (SILO.z + 7)).length() < 8.0
	if near_silo and G.hopper_total() > 0:
		if not unloading:
			G.say("Unloading the hopper into the silo...")
		unloading = true
		var amt := 120.0 * delta
		for k in G.hopper.keys():
			var take := mini(int(ceil(amt)), int(G.hopper[k]))
			G.hopper[k] = int(G.hopper[k]) - take
			G.inv[k] = int(G.inv[k]) + take
			if int(G.hopper[k]) <= 0:
				G.hopper.erase(k)
			break
		if G.hopper_total() == 0:
			G.say("Hopper empty. Everything is in storage.")
	else:
		unloading = false
	var near_pump := Vector2(tp.x - PUMP.x, tp.z - (PUMP.z + 4)).length() < 6.0
	if near_pump and G.fuel < 99.5 and absf(tractor.speed) < 1.0:
		if not fueling:
			G.say("Refuelling at $1.50 per percent...")
		fueling = true
		G.refuel(30.0 * delta)
		if G.money < 1.0:
			_toast_once("broke", "Out of money for diesel.")
	else:
		if fueling and G.fuel >= 99.5:
			G.say("Tank full.")
		fueling = false
	if G.fuel <= 0.0:
		_toast_once("nofuel", "Out of fuel! Walk to the red pump by the silo... or get pushed there by a friend.", 6.0)
		if G.fuel <= 0.0 and G.money >= 15:
			_toast_once("rescue", "Rosa's nephew brings a can of diesel: 10% fuel for $15.", 30.0)
			G.money -= 15
			G.fuel = 10.0

# =====================================================================
# Day cycle
# =====================================================================
## The one place every save goes through: records where you and the tractor are, then saves.
## kind: "auto" shows a quiet corner badge, "manual" also says so in a message.
func save_now(kind: String = "manual") -> bool:
	if not started:
		return false
	arranger().stop()      # nothing gets lost while it's in your arms
	store_positions()
	var ok := G.save_game()
	autosave_t = 0.0
	if ok:
		hud.show_saved()
		if kind == "manual":
			G.say("Game saved.")
	else:
		G.say("Couldn't save the game. Check there's free disk space.")
	return ok

var autosave_t := 0.0

func store_positions() -> void:
	G.player_pos = player.global_position if not driving else _beside_tractor()
	if indoors:
		G.player_pos = _doorstep(room.outside)   # a saved game starts out on the porch path
	if pond.aboard:
		G.player_pos = pond.ashore()
	if visits.seated:
		G.player_pos = visits.beside()
	if neighbours.here != "":
		G.player_pos = _doorstep(neighbours.SIGN + Vector3(-0.8, 0, 2.2))
	G.player_pos.y = 0
	G.tractor_pos = tractor.global_position
	G.tractor_heading = tractor.heading

func sleep() -> void:
	hud.close_modal()
	_new_day(false)

## Where you stand after stepping out of a door. If the tractor was left right
## there, it's the spot beside the tractor instead.
func _doorstep(at: Vector3) -> Vector3:
	var tl := tractor.global_transform.affine_inverse() * at
	if absf(tl.x) < tractor.HALF.x + 0.5 and absf(tl.z - tractor.MID_Z) < tractor.HALF.y + 0.5:
		return _beside_tractor()
	return at

func enter_room(r: Room) -> void:
	if driving or indoors:
		return
	_stop_fishing()
	room = r
	sfx.play("door_open")
	room.visible = true
	room.arrive()
	player.global_position = room.door_pos()
	yaw = 0.0
	pitch = 0.12
	player.face = PI
	rig.global_position = player.global_position + Vector3(0, EYE, 0)
	room.blink()

## Up or down the stairs at home.
func change_room(r: Room) -> void:
	if not indoors or room == r:
		return
	var was := room
	was.visible = false
	was.depart()
	room = r
	sfx.play("stairs")
	room.visible = true
	room.arrive()
	player.global_position = room.stair_pos()
	yaw = room.stair_yaw()
	pitch = 0.12
	player.face = yaw + PI
	rig.global_position = player.global_position + Vector3(0, EYE, 0)
	room.blink()

func leave_room() -> void:
	if not indoors:
		return
	var was := room
	room = null
	if started:
		sfx.play("door_close")
	was.visible = false
	was.depart()
	player.global_position = _doorstep(was.outside)
	yaw = was.out_yaw
	pitch = 0.12
	player.face = yaw + PI
	rig.global_position = player.global_position + Vector3(0, EYE, 0)
	was.blink()

func _new_day(passed_out: bool) -> void:
	arranger().stop()
	horse.reset()
	if driving:
		tractor.speed = 0
		_exit_tractor()
	visits.reset()
	party.reset()
	pond.leave(true)
	if room == loft and not loft.has_piece("canopybed"):
		change_room(home)
	if indoors and room != home and room != loft:
		leave_room()   # nodded off in the barn or at the inn: you still wake up at home
	if neighbours.here != "":
		neighbours.leave(true)
	_stop_fishing()
	player.global_position = _doorstep(home.outside)
	player.face = 0.0
	yaw = PI
	if indoors:
		# went to bed: wake up beside it
		player.global_position = room.bed_pos()
		yaw = -PI * 0.6
		player.face = yaw + PI
		room.blink()
	pitch = 0.12
	store_positions()
	var rep: Array = G.new_day(passed_out)
	sfx.music.new_day()
	sfx.play("sleep", 0.0, 0.0)
	get_tree().create_timer(3.4).timeout.connect(func(): sfx.play("morning", 0.0, 0.0))
	_apply_all()
	hud.report_lines = rep
	hud.open("report")

func _apply_all() -> void:
	_update_board()
	horse.refresh()
	home.restyle()
	loft.restyle()
	woodwork.refresh_builds()
	life.refresh_forage()
	wild.refresh()
	_apply_season()
	_apply_decor()
	garden.furnish()
	_sync_animals()
	for f in fields:
		f.refresh_all()
	_update_sky()

func _on_world_changed() -> void:
	_update_board()
	horse.refresh()
	home.restyle()
	loft.restyle()
	woodwork.refresh_builds()
	life.refresh_forage()
	wild.refresh()
	_apply_decor()
	_sync_animals()
	for f in fields:
		f.refresh_all()

## The farmer, and the farmer in the tractor seat, put on whatever was picked.
func _dress_farmer() -> void:
	if player:
		player.redress()
	if not driver.is_empty():
		Wardrobe.wear(driver, Wardrobe.now)

func start_game(load_save: bool) -> void:
	if load_save:
		if not G.load_game():
			G.new_game()
	else:
		G.new_game()
	leave_room()
	neighbours.leave(true)
	visits.reset()
	party.reset()
	horse.refresh()
	horse.reset()
	pond.leave(true)
	# an old save may have left you where the pond is now
	if Vector2(G.player_pos.x - POND.x, G.player_pos.z - POND.z).length() < POND_R + 0.2:
		G.player_pos = pond.ashore()
	var tp := Vector3(G.tractor_pos.x - POND.x, 0, G.tractor_pos.z - POND.z)
	if tp.length() < POND_R + 3.0:
		G.tractor_pos = POND + (tp.normalized() if tp.length() > 0.1 else Vector3(0, 0, -1)) * (POND_R + 4.0)
	started = true
	hud.hide_title()
	cam.h_offset = 0.0
	hud.show_toast.call_deferred("%s: settings, controls and audio" % G.k("Esc"))
	player.global_position = G.player_pos
	tractor.global_position = G.tractor_pos
	tractor.heading = G.tractor_heading
	tractor.rotation.y = G.tractor_heading
	rig.global_position = G.player_pos + Vector3(0, EYE, 0)
	yaw = 0.0
	pitch = 0.12
	look_off = 0.0
	for h in hens:
		h.queue_free()
	for c in cows + pigs + flock:
		c.queue_free()
	hens = []
	cows = []
	pigs = []
	flock = []
	_apply_all()
	if load_save and G.tour.is_empty():
		hud.open.call_deferred("tour")   # a farm from before there was a tour: offer it once
	if not load_save:
		hud.report_lines = [
			"Welcome to Willowmere Acres! Your grandmother's farm is yours now.",
			"You have %s, 60 wheat seeds, 20 potato seeds, two hens and a trusty tractor." % G.money_text(),
			"Hop in the tractor (%s), plow the Home field west of the house, then switch to the seeder (%s) and sow." % [G.k("E"), "RB" if G.pad else "2"],
			"Visit Rosa's market stand east of the house to sell your harvest. Press %s any time for help." % G.k("H"),
		]
		hud.open("report")

# =====================================================================
# Input & main loop
# =====================================================================
# ---------------------------------------------------------------- controller
# Sticks and triggers are read from the events themselves (any controller), so a
# simulated controller in the tests behaves exactly like a real one.
var pad_axes := {}
var pad_held := {}
var pad_jog := false
var trig_down := {}
var nav_dir := Vector2.ZERO
var nav_t := 0.0
var last_b := -10.0

const STICK_DEAD := 0.2

## A stick's position with a dead zone, rescaled so it still reaches 1.0 (y down).
func _stick(ax: int, ay: int) -> Vector2:
	var v := Vector2(pad_axes.get(ax, 0.0), pad_axes.get(ay, 0.0))
	var l := v.length()
	if l < STICK_DEAD:
		return Vector2.ZERO
	return v / l * minf((l - STICK_DEAD) / (1.0 - STICK_DEAD), 1.0)

func _set_pad(on: bool) -> void:
	if G.pad == on:
		return
	G.pad = on
	if not on:
		pad_axes.clear()
		pad_held.clear()
	hud.pad_changed()

## Sees every input first (without using it up) to tell controller from keyboard/mouse.
func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton:
		pad_held[e.button_index] = e.pressed
		if e.pressed:
			_set_pad(true)
			if e.button_index == JOY_BUTTON_B:
				last_b = G.ticks() / 1000.0
	elif e is InputEventJoypadMotion:
		pad_axes[e.axis] = e.axis_value
		if absf(e.axis_value) > 0.5:
			_set_pad(true)
	elif e is InputEventKey and e.pressed:
		_set_pad(false)
	elif e is InputEventMouseButton and e.pressed:
		_set_pad(false)
	elif e is InputEventMouseMotion and not hud.wheel.visible and e.relative.length() > 6.0:
		_set_pad(false)

## Controller triggers: hold LT for the item wheel; in the journal LT/RT change branch.
func _pad_trigger(e: InputEventJoypadMotion) -> void:
	var ax: int = e.axis
	if ax != JOY_AXIS_TRIGGER_LEFT and ax != JOY_AXIS_TRIGGER_RIGHT:
		return
	var was: bool = trig_down.get(ax, false)
	var now_down: bool = e.axis_value > (0.3 if was else 0.6)
	if now_down == was:
		return
	trig_down[ax] = now_down
	if hud.journal.visible:
		if now_down:
			hud.journal.cycle_branch(-1 if ax == JOY_AXIS_TRIGGER_LEFT else 1)
		return
	if ax != JOY_AXIS_TRIGGER_LEFT:
		return
	if now_down and started and not hud.is_open():
		open_wheel()
	elif not now_down and hud.wheel.visible:
		_apply_wheel(hud.wheel.close_wheel())

## Controller buttons. In menus the d-pad and A are handled by Godot's focus system.
func _pad_button(e: InputEventJoypadButton) -> void:
	if not e.pressed:
		return
	var b: int = e.button_index
	if hud.wheel.visible:
		match b:
			JOY_BUTTON_B:
				hud.wheel.visible = false
			JOY_BUTTON_A:
				_apply_wheel(hud.wheel.close_wheel())
			JOY_BUTTON_DPAD_LEFT:
				hud.wheel.step(-1)
			JOY_BUTTON_DPAD_RIGHT:
				hud.wheel.step(1)
		return
	if hud.journal.visible:
		match b:
			JOY_BUTTON_B, JOY_BUTTON_BACK:
				toggle_journal()
			JOY_BUTTON_LEFT_SHOULDER:
				hud.journal.cycle_tab(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				hud.journal.cycle_tab(1)
			JOY_BUTTON_A:
				hud.journal.learn_selected()
			JOY_BUTTON_DPAD_UP:
				hud.journal.move_sel(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN:
				hud.journal.move_sel(Vector2.DOWN)
			JOY_BUTTON_DPAD_LEFT:
				hud.journal.move_sel(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT:
				hud.journal.move_sel(Vector2.RIGHT)
		return
	if hud.modal.visible:
		match b:
			JOY_BUTTON_B, JOY_BUTTON_START:
				hud.close_modal()
			JOY_BUTTON_LEFT_SHOULDER:
				hud.cycle_tab(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				hud.cycle_tab(1)
		return
	if hud.title_scr.visible:
		if b == JOY_BUTTON_START:
			hud.open("menu", "Controls")
		return
	if not started:
		return
	if fest_game():
		fest_game().button(b)
		return
	if arranging():
		var key: int = {JOY_BUTTON_A: KEY_E, JOY_BUTTON_X: KEY_E, JOY_BUTTON_Y: KEY_Q, JOY_BUTTON_DPAD_DOWN: KEY_R, JOY_BUTTON_LEFT_SHOULDER: KEY_R, JOY_BUTTON_RIGHT_SHOULDER: KEY_R, JOY_BUTTON_DPAD_UP: KEY_X, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_TAB}.get(b, 0)
		if key != 0:
			_arrange_key(key as Key)
			return
	match b:
		JOY_BUTTON_START:
			hud.open("menu", "Controls")
		JOY_BUTTON_BACK:
			toggle_journal()
		JOY_BUTTON_A:
			_primary()
		JOY_BUTTON_X:
			_interact()
		JOY_BUTTON_Y:
			_next_item()
		JOY_BUTTON_DPAD_UP:
			hud.open_help()
		JOY_BUTTON_DPAD_DOWN:
			horse.whistle()
		JOY_BUTTON_DPAD_LEFT:
			G.eat_lunch()
		JOY_BUTTON_DPAD_RIGHT:
			_garden_key()
		JOY_BUTTON_LEFT_SHOULDER:
			_cycle_slot(-1)
		JOY_BUTTON_RIGHT_SHOULDER:
			_cycle_slot(1)
		JOY_BUTTON_LEFT_STICK:
			pad_jog = not pad_jog
		JOY_BUTTON_RIGHT_STICK:
			if not driving:
				set_third_person(not G.third_person)

## Android Back (some handhelds send it with B): acts like B instead of quitting.
func _go_back() -> void:
	await get_tree().create_timer(0.15).timeout
	if G.ticks() / 1000.0 - last_b < 0.4:
		return  # the controller's B already handled this press
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_B
	ev.pressed = true
	_pad_button(ev)

## Per-frame controller work: looking around, wheel aiming, journal stick navigation.
func _pad_frame(delta: float, paused: bool) -> void:
	if not G.pad:
		return
	var rs := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var ls := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if hud.wheel.visible:
		hud.wheel.aim(rs if rs.length() >= ls.length() else ls)
		return
	if hud.journal.visible:
		# left stick steps through the skill tree like the d-pad, repeating while held
		var d := Vector2.ZERO
		if ls.length() > 0.6:
			d = Vector2(signf(ls.x), 0) if absf(ls.x) > absf(ls.y) else Vector2(0, signf(ls.y))
		if d != nav_dir:
			nav_dir = d
			nav_t = 0.35
			if d != Vector2.ZERO:
				hud.journal.move_sel(d)
		elif d != Vector2.ZERO:
			nav_t -= delta
			if nav_t <= 0.0:
				nav_t = 0.2
				hud.journal.move_sel(d)
		return
	if hud.modal.visible:
		hud.scroll.scroll_vertical += int(rs.y * 1100.0 * delta)
		return
	if fest_game():
		fest_game().stick(ls)
		return
	if paused or showcase:
		return
	if rs != Vector2.ZERO:
		_look(-rs.x * 2.6 * delta, rs.y * 1.8 * delta)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadButton:
		_pad_button(e)
		return
	if e is InputEventJoypadMotion:
		_pad_trigger(e)
		return
	if e is InputEventMouseButton:
		var mb: InputEventMouseButton = e
		var playing: bool = started and not hud.is_open()
		if mb.pressed and playing and arranging():
			match mb.button_index:
				MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
					arranger().use()
				MOUSE_BUTTON_WHEEL_UP:
					arranger().spin(-1)
				MOUSE_BUTTON_WHEEL_DOWN:
					arranger().spin(1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and playing:
			_interact()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP and playing:
			_cycle_slot(-1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and playing:
			_cycle_slot(1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and playing:
			_primary()
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and started and not hud.is_open():
		var mm: InputEventMouseMotion = e
		var sens := 0.0022 * G.look_sens
		_look(-mm.relative.x * sens, mm.relative.y * sens)
	elif e is InputEventKey and not e.pressed and e.physical_keycode == KEY_TAB:
		if hud.wheel.visible:
			_apply_wheel(hud.wheel.close_wheel())
	elif e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode
		if hud.wheel.visible:
			if k == KEY_ESCAPE:
				hud.wheel.visible = false
			elif k == KEY_A or k == KEY_LEFT or k == KEY_Q:
				hud.wheel.step(-1)
			elif k == KEY_D or k == KEY_RIGHT or k == KEY_E:
				hud.wheel.step(1)
			return
		if arranging() and not hud.is_open() and _arrange_key(k):
			return
		if fest_game() and not hud.is_open():
			fest_game().key(k)
			return
		if k == KEY_TAB and started and not hud.is_open():
			open_wheel()
			return
		if hud.journal.visible:
			match k:
				KEY_ESCAPE, KEY_K:
					toggle_journal()
				KEY_Q:
					hud.journal.cycle_tab(-1)
				KEY_E:
					hud.journal.cycle_tab(1)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					hud.journal.learn_selected()
			return
		if k == KEY_K and started and not hud.modal.visible:
			toggle_journal()
			return
		if k == KEY_ESCAPE:
			if hud.modal.visible:
				hud.close_modal()
			elif started or hud.title_scr.visible:
				hud.open("menu", "Controls")
			return
		if not started:
			return
		if hud.modal.visible:
			if k == KEY_E or k == KEY_H:
				hud.close_modal()
			return
		match k:
			KEY_V:
				if not driving:
					set_third_person(not G.third_person)
			KEY_F5:
				save_now("manual")
			KEY_H:
				hud.open_help()
			KEY_E:
				_interact()
			KEY_SPACE:
				_primary()
			KEY_Q:
				_next_item()
			KEY_R:
				horse.whistle()
			KEY_F:
				G.eat_lunch()
			KEY_G:
				_garden_key()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				_pick_slot(k - KEY_1)

## The game you're playing at the village festival, or null (see fest_games.gd).
func fest_game() -> Node3D:
	if neighbours == null or neighbours.here != "town" or neighbours.town.fest == null or not neighbours.town.fest.playing():
		return null
	return neighbours.town.fest.games

## Moving the furniture about at home (see arrange.gd).
func arranging() -> bool:
	return started and (home.arrange.on or loft.arrange.on or garden.plot.on)

## G: decorate the garden, from anywhere on your own land.
func _garden_key() -> void:
	if indoors or neighbours.here != "" or driving or pond.aboard or horse.ridden or visits.seated or not fishing.is_empty():
		G.say("You can decorate the garden when you're out and about on the farm.")
		return
	hud.open("garden")

func arranger() -> Arrange:
	return garden.plot if garden.plot.on else (loft.arrange if loft.arrange.on else home.arrange)

func _arrange_key(k: Key) -> bool:
	match k:
		KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			arranger().use()
		KEY_R:
			arranger().spin()
		KEY_Q:
			arranger().recolour()
		KEY_X:
			arranger().stow()
		KEY_ESCAPE:
			if arranger().held.is_empty():
				arranger().stop()
			else:
				arranger().cancel()
		KEY_TAB, KEY_K, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_H:
			pass
		_:
			return false
	return true

## E / controller X: reel in, get out of the tractor, or use whatever you're next to.
func _interact() -> void:
	if fest_game():
		fest_game().press()
		return
	if not fishing.is_empty():
		_reel()
	elif driving:
		_exit_tractor()
	elif not cur_inter.is_empty():
		cur_inter["act"].call()

## Q / controller Y: next seed, or next fertilizer when holding the fertilizer.
func _next_item() -> void:
	if tool == 4 and not driving:
		var fl := G.unlocked_ferts()
		G.sel_fert = fl[(fl.find(G.sel_fert) + 1) % fl.size()]
		var more := "" if fl.size() > 1 else "  (unlock more in Seeds & Soil, %s)" % G.k("K")
		G.say("Fertilizer: %s, %d bags%s" % [G.fert_name(), int(G.ferts[G.sel_fert]), more])
	else:
		var cl := G.unlocked_crops()
		G.sel_seed = cl[(cl.find(G.sel_seed) + 1) % cl.size()]
		var note := "" if G.in_season(G.sel_seed) else "  (out of season)"
		G.say("Seed: %s, %d left%s" % [G.CROPS[G.sel_seed]["name"], int(G.seeds[G.sel_seed]), note])

## Keys 1-5: a tool on foot, or an implement (1-4) in the tractor.
func _pick_slot(n: int) -> void:
	if driving:
		if n < 4:
			var imp: String = G.IMP_ORDER[n]
			if G.imps.get(imp, false):
				tractor.set_imp(imp)
			else:
				G.say("You don't own the %s yet. Rosa sells it." % G.IMPLEMENTS[imp]["name"].to_lower())
	else:
		tool = n
		player.set_tool_look(n)

## Controller LB/RB: previous or next tool on foot, or owned implement in the tractor.
func _cycle_slot(d: int) -> void:
	if driving:
		var owned := []
		for imp in G.IMP_ORDER.slice(0, 4):
			if G.imps.get(imp, false):
				owned.append(imp)
		if owned.size() > 0:
			tractor.set_imp(owned[(owned.find(tractor.imp) + d + owned.size()) % owned.size()])
			sfx.play_pop()
	else:
		_pick_slot((tool + d + 5) % 5)
		sfx.play_pop()

## Hold Tab: radial wheel of tools, unlocked seeds and fertilizers (or tractor implements).
func open_wheel() -> void:
	dragging = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var res: Array = hud.wheel_entries(driving, tool, tractor)
	hud.wheel.open_wheel(res[0], res[1], "Tractor" if driving else "In hand")

func _apply_wheel(e: Dictionary) -> void:
	if e.is_empty():
		return
	var parts: PackedStringArray = String(e["id"]).split(":")
	match parts[0]:
		"imp":
			tractor.set_imp(parts[1])
		"tool":
			tool = int(parts[1])
		"seed":
			tool = 2
			G.sel_seed = parts[1]
		"fert":
			tool = 4
			G.sel_fert = parts[1]
	if parts[0] != "imp":
		player.set_tool_look(tool)
	sfx.play_pop()

var showcase := false
var saved_cam := []

## Opens/closes the farmer journal, swinging the camera round to face the farmer.
func toggle_journal(start_tab: String = "") -> void:
	if hud.journal.visible:
		hud.journal.close_journal()
		if showcase:
			yaw = saved_cam[0]
			pitch = saved_cam[1]
			dist = saved_cam[2]
			player.set_first_person(not G.third_person)
		showcase = false
		return
	if not driving:
		saved_cam = [yaw, pitch, dist]
		showcase = true
		yaw = player.face
		pitch = 0.1
		dist = 3.6
		player.set_first_person(false)
		_stop_fishing()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dragging = false
	hud.journal.open_journal(start_tab)

func _primary() -> void:
	if fest_game():
		fest_game().press()
		return
	if not fishing.is_empty():
		_reel()
	elif driving:
		tractor.lowered = not tractor.lowered
		sfx.play("lever")
	elif horse.ridden:
		horse.jump()
	elif not visits.seated:
		_face_work()
		_use_tool()

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if mail_flag:
		var up := PI / 2.0 if started and G.unread_mail() > 0 else 0.0
		mail_flag.rotation.x = move_toward(mail_flag.rotation.x, up, delta * 4.0)
	if started and G.autosave_min > 0 and not hud.is_open() and not arranging():
		autosave_t += delta
		if autosave_t >= G.autosave_min * 60.0:
			save_now("auto")
	var now := G.ticks() / 1000.0
	if not started:
		title_t += delta
		G.time = 7.5 * 60 + 0.0
		var c := Vector3(0, 0, -20)
		rig.global_position = c + Vector3(0, 6, 0)
		yaw = 0.45 + sin(title_t * 0.05) * 0.7   # drifts to and fro past the front of the house
		pitch = 0.2
		dist = 30.0
		cam.h_offset = -7.0      # keeps the farm clear of the menu
		_cam_apply(delta)
		_update_sky()
		hud.update_hud(false, tool, tractor)
		hud.set_prompt("")
		sfx.update(delta, false, 0.0, day_f, G.weather, true)
		return
	var paused: bool = hud.is_open()
	_mouse_capture(paused)
	if not paused:
		G.time += delta * G.MIN_PER_SEC
		G.tick_needs(delta * G.MIN_PER_SEC)
		if G.time >= G.PASS_OUT:
			_new_day(true)
			return
	tool_cd = maxf(0.0, tool_cd - delta)
	# movement
	var inp := Vector2.ZERO
	if not paused:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			inp.y += 1
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			inp.y -= 1
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			inp.x -= 1
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			inp.x += 1
		var ls := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		if ls.length() > inp.length():
			inp = Vector2(ls.x, -ls.y)
		if ls == Vector2.ZERO:
			pad_jog = false
	_pad_frame(delta, paused)
	if driving:
		if paused:
			tractor.idle(delta)
		else:
			tractor.drive(inp.y, -inp.x, delta)
		var tp := tractor.global_position
		tractor.global_position = Vector3(clampf(tp.x, -BOUND, BOUND), 0, clampf(tp.z, -BOUND, BOUND))
		_tractor_work()
		_tractor_services(delta)
		if now - last_drag > 1.2:
			look_off = lerpf(look_off, 0.0, clampf(delta * 1.8, 0, 1))
		yaw = tractor.heading + PI + look_off
		highlight.visible = false
	else:
		var dir := Vector3.ZERO
		if fest_game():
			inp = Vector2.ZERO
		if inp.length() > 0:
			# full speed for keys; a stick walks slower when pushed gently
			inp = inp.limit_length(1.0) if G.pad else inp.normalized()
			var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
			var right := Vector3(cos(yaw), 0, -sin(yaw))
			dir = fwd * inp.y + right * inp.x
			if not fishing.is_empty():
				_stop_fishing()
		var run := Input.is_physical_key_pressed(KEY_SHIFT) or pad_jog
		if pond.aboard:
			dir = Vector3.ZERO
			player.afloat(delta)
			pond.row(inp, delta)
		elif visits.seated:
			dir = Vector3.ZERO
			player.afloat(delta)
			visits.sit_you()
		elif horse.ridden:
			# first person: back is back; from behind, the horse turns round and comes towards you
			horse.ride(dir, run, inp.y < -0.3 and not G.third_person, delta)
			dir = Vector3.ZERO
		else:
			player.walk(dir, run, delta)
			if not fishing.is_empty() and player.swing <= 0.0:
				# the rod held up over the water, dipping when something bites
				var arm_r: Node3D = player.parts["arm_r"]
				arm_r.rotation = Vector3(-0.85 + (0.14 * sin(now * 26.0) if fishing["state"] == "bite" else 0.03 * sin(now * 1.6)), 0.0, 0.05)
				Folk.set_bend(player.parts, "arm_r", -0.35)
		face_hold = maxf(0.0, face_hold - delta)
		if showcase or pond.aboard or visits.seated or horse.ridden or fest_game():
			pass
		elif not G.third_person:
			player.face = yaw + PI
		elif not fishing.is_empty():
			pass  # keeps watching the bobber
		elif face_hold > 0.0:
			player.face = lerp_angle(player.face, yaw + PI, clampf(delta * 18.0, 0, 1))
		player.rotation.y = player.face
		# what's in hand: the rod while fishing, a bare hand to pet, the axe while chopping
		var look: int = 0 if horse.ridden or arranging() or fest_game() else 6 if not fishing.is_empty() else (7 if player.hands.petting > 0.0 else (5 if woodwork.axe_t > 0.0 else (wild.held if wild.held > 0 else tool)))
		if player.vm_kind != look:
			player.set_tool_look(look)
		player.hands.bite = 1.0 if fishing.get("state", "") == "bite" else 0.0
		player.hands.pose(delta, player.walk_t, dir.length() > 0.05, player.swing, pitch)
		if int(player.walk_t / PI) != sfx.step_n:
			sfx.step_n = int(player.walk_t / PI)
			if dir.length() > 0.05:
				sfx.step(player.global_position, Input.is_key_pressed(KEY_SHIFT))
		var pp := player.global_position
		if not pond.aboard and not visits.seated:
			player.global_position = room.keep_in(pp) if indoors else (neighbours.keep_in(pp) if neighbours.here != "" else Vector3(clampf(pp.x, -BOUND, BOUND), pond.deck(pp), clampf(pp.z, -BOUND, BOUND)))
		if horse.ridden:
			horse._place(delta)
		var hit := _cell_at(aim_point())
		highlight.visible = not hit.is_empty() and not paused and not indoors and fishing.is_empty() and not horse.ridden
		if highlight.visible:
			highlight.global_position = hit["f"].cell_center(hit["i"])
			highlight.scale = Vector3.ONE * (0.97 + 0.03 * sin(now * 4.0))
	if not paused:
		_update_fishing(delta)   # the fish wait while a menu is open
	# Rosa idles
	Folk.animate(rosa, delta, 0.0, false)
	(rosa["root"] as Node3D).rotation.y = sin(now * 0.4) * 0.12
	var at_stand: bool = player.global_position.distance_to(rosa["node"].position) < 9.0 and not driving
	Folk.look_at(rosa, face_pos() if at_stand else null, delta)
	if at_stand and rosa_hello != G.day and not indoors:
		rosa_hello = G.day
		rosa_wave = 2.0
		rosa["joy"] = 1.6
		rosa["talk"] = 1.4
		sfx.speak("rosa", 1.1, rosa["node"].position + Vector3(0, 1.5, 0))
		Folk.say(rosa_bub, String(G.BDAYS["people"]["rosa"]["party"]) if G.party_on() and G.birthday() == "rosa" else ("Happy birthday to you!" if G.party_on() and G.birthday() == "you" else ["Fresh today!", "There you are!", "Hello, sunshine!", "Come and see!"][G.day % 4]), 3.2)
	Folk.update_bubble(rosa_bub, delta)
	rosa["busy_r"] = rosa_wave > 0.0
	if rosa_wave > 0.0:
		rosa_wave -= delta
		rosa["arm_r"].rotation = Vector3(lerp_angle(rosa["arm_r"].rotation.x, -2.5, clampf(delta * 10.0, 0.0, 1.0)), 0.0, 0.25 + sin(rosa_wave * 10.0) * 0.22)
		Folk.set_bend(rosa, "arm_r", -0.35)
	if driving:
		driver["clock"] = float(driver["clock"]) + delta
		Folk.face(driver, delta)
	cur_inter = {} if arranging() else _find_interact()
	if arranging():
		if not paused:
			arranger().step()
	elif not fishing.is_empty():
		hud.set_prompt(("Fishing...  %s to reel in" % G.k("E")) if fishing["state"] == "wait" else ("Bite!  Press %s or %s now!" % [G.k("E"), G.k("Space")]))
	elif not wild.drawing.is_empty():
		hud.set_prompt("Drawing...  stand quite still")
	elif driving:
		hud.set_prompt("")
	elif not cur_inter.is_empty():
		hud.set_prompt("%s   %s" % [G.k("E"), cur_inter["label"]])
	else:
		hud.set_prompt("")
	_cam_apply(delta)
	_draw_line()
	_update_sky()
	var cp := rig.global_position
	rain.global_position = cp + Vector3(0, 22, 0)
	snow.global_position = cp + Vector3(0, 18, 0)
	if indoors:
		_indoor_light(delta)
	elif not sun.visible:
		sun.visible = true
		rain.visible = true
		snow.visible = true
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	hud.update_hud(driving, tool, tractor)
	sfx.update(delta, driving, tractor.speed, day_f, G.weather, true)

## Indoors the sun and the mist stay outside; the room lights itself (see room.gd).
func _indoor_light(delta: float) -> void:
	sun.visible = false
	rain.visible = false
	snow.visible = false
	env.fog_density = 0.0
	env.fog_height_density = 0.0
	env.volumetric_fog_density = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a8a3c8").lerp(Color("fff0dc"), day_f)
	env.ambient_light_energy = lerpf(0.3, 0.62, day_f)
	room.light(delta, day_f, sun.light_color, sky_mat.get_shader_parameter("top_col"), sky_mat.get_shader_parameter("hor_col"))

func _cam_apply(delta: float) -> void:
	var follow: bool = started and G.third_person and not showcase and not driving
	var third := not started or showcase or driving or follow or fest_game() != null
	# up in the saddle everything is seen from higher, and from a little further back
	var saddle: float = 0.62 + horse.hop * 0.7 if started and horse.ridden else 0.0
	if started:
		if showcase:
			# the journal shows your farmer as a portrait behind the pages
			rig.global_position = rig.global_position.lerp(player.global_position + Vector3(0, 0.92 + saddle, 0), clampf(delta * 10.0, 0, 1))
		elif driving:
			rig.global_position = rig.global_position.lerp(tractor.global_position + Vector3(0, 2.4, 0), clampf(delta * 10.0, 0, 1))
		elif follow:
			var head := player.global_position + Vector3(0, FOLLOW_Y + saddle, 0)
			var side := Vector3(cos(yaw), 0, -sin(yaw))
			# tuck in behind the farmer when there's a wall beside them
			var q := PhysicsRayQueryParameters3D.create(head, head + side * (FOLLOW_SIDE + 0.3), B.LAYER_SOLID | 4)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			var room := FOLLOW_SIDE if hit.is_empty() else maxf(0.0, head.distance_to(hit["position"]) - 0.3)
			follow_side = lerpf(follow_side, room, clampf(delta * 10.0, 0, 1)) if room > follow_side else room
			rig.global_position = head + side * follow_side
		else:
			var bob := absf(sin(player.walk_t)) * 0.045
			rig.global_position = player.global_position + Vector3(0, EYE + bob + saddle + 0.1 * signf(saddle), 0)
	arm.collision_mask = B.LAYER_SOLID | (4 if follow else 0)   # keep the parked tractor out of the way too
	rig.rotation.y = yaw
	pitch_node.rotation.x = -pitch
	var want_len := DRIVE_DIST if driving and not showcase else (FOLLOW_DIST + (2.4 if horse.ridden else 0.0) if follow else dist)
	arm.spring_length = lerpf(arm.spring_length, want_len, clampf(delta * 6.0, 0, 1)) if third else 0.0
	# the body shows whenever the camera is outside it; squeezed up against a wall it hides
	var inside := not third or (follow and arm.get_hit_length() < 0.75)
	if player.first_person != inside:
		player.set_first_person(inside)
	player.hands.visible = started and not third and not horse.ridden and not arranging()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and started:
		save_now("auto")
	# Android sends no close request when you switch away or swipe the app closed,
	# so save whenever it goes into the background.
	elif what == NOTIFICATION_APPLICATION_PAUSED and started:
		save_now("auto")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
