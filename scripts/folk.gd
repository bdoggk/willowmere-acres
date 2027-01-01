class_name Folk
extends RefCounted
## The people of the valley. Bodies are sculpted offline (tools/sculpt) and saved in
## models/; this dresses them in the colours of data/folk.json, paints their faces and
## moves them: walking with bending knees and elbows, breathing, blinking and looking about.

const HAND := Vector3(0.076, -0.385, 0.037)       # palm, measured from the shoulder
const ELBOW := -0.175
const KNEE := -0.26
const EYE_H := 0.27                                # face centre above the neck joint

static var _looks := {}
static var _shaders := {}
static var _mats := {}

# ------------------------------------------------------------------ shaders
const BEND := """
instance uniform float bend = 0.0;
instance uniform float joint = 9.0;
varying vec3 lp;
void bend_limb(inout vec3 v, inout vec3 n) {
	// everything below the joint swings round it, easing in over the width of the limb
	if (joint > 4.0 && joint < 6.0) {
		// a long skirt when its wearer sits: folded forward over the lap
		float k = bend * smoothstep(0.72, 0.56, v.y);
		float drop = 0.62 - v.y;
		v.yz = mix(v.yz, vec2(0.625 + v.z * 0.42 - max(drop, 0.0) * 0.10, 0.05 + drop * 0.98), k);
		n = normalize(mix(n, vec3(n.x, n.z, -n.y), k));
	}
	if (joint < 0.0) {
		float a = bend * smoothstep(joint + 0.055, joint - 0.055, v.y);
		float c = cos(a);
		float s = sin(a);
		v.y -= joint;
		v.yz = vec2(c * v.y - s * v.z, s * v.y + c * v.z);
		v.y += joint;
		n.yz = vec2(c * n.y - s * n.z, s * n.y + c * n.z);
	}
}
"""

## Cloth, hair, straw and leather: soft wrapped light, warm shading in the creases and a
## pattern drawn in the shader so it stays crisp up close.
const CLOTH := """
shader_type spatial;
render_mode diffuse_lambert_wrap;
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 col2 : source_color = vec4(1.0);
uniform int pattern = 0;
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float sheen = 0.3;
instance uniform vec2 tuck = vec2(9.0, 0.0);
""" + BEND + """
void vertex() {
	lp = VERTEX;
	if (tuck.x < 5.0) {
		// hair under a hat lies flat against the head
		vec3 q = VERTEX - vec3(0.0, 0.27, 0.01);
		float h = (q.y - tuck.x) * cos(tuck.y) + (q.z + 0.015) * sin(tuck.y);
		vec3 mid = vec3(0.0, 0.03, -0.018);
		float l = length((q - mid) / vec3(0.262, 0.255, 0.255));
		vec3 flat_q = mid + (q - mid) / max(l, 1.0);
		VERTEX = mix(VERTEX, flat_q + vec3(0.0, 0.27, 0.01), smoothstep(-0.012, 0.022, h));
	}
	bend_limb(VERTEX, NORMAL);
}
float line(float x, float w) {
	float f = abs(fract(x) - 0.5);
	float aa = fwidth(x);
	// too far away to resolve: settle on the average instead of shimmering
	return mix(smoothstep(w * 0.5 + aa, w * 0.5 - aa, f), w, smoothstep(0.3, 0.8, aa));
}
void fragment() {
	float ao = COLOR.r;
	float g = COLOR.g;
	float ang = atan(lp.x, lp.z);
	float u = ang * 0.16;
	vec3 c = col.rgb;
	float r = rough;
	if (pattern == 1) {            // plain weave
		c *= 0.97 + 0.05 * line(u * 190.0, 0.5) * line(lp.y * 190.0, 0.5);
	} else if (pattern == 2) {     // twill, with topstitching in the second colour
		c *= 0.95 + 0.08 * line((u + lp.y) * 130.0, 0.5);
		c = mix(c, col2.rgb, g * 0.35);
	} else if (pattern == 3) {     // straw, plaited in rings
		float rad = length(lp.xz);
		float ring = line((rad + abs(lp.y) * 0.9) * 62.0, 0.35);
		float str = line(ang * 34.0 + floor((rad + abs(lp.y) * 0.9) * 62.0) * 0.5, 0.45);
		c = mix(c, col2.rgb, ring * 0.45 + str * 0.18);
	} else if (pattern == 4) {     // knitted rib: little v stitches
		float k = abs(fract(u * 62.0) - 0.5);
		c = mix(c, col2.rgb, g * 0.8);
		c *= 0.86 + 0.2 * line(lp.y * 75.0 + k * 1.1, 0.62);
	} else if (pattern == 5) {     // polka dots
		vec2 q = vec2(u * 26.0, lp.y * 26.0);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float d = length(fract(q) - 0.5);
		float aa = fwidth(d);
		c = mix(c, col2.rgb, (1.0 - smoothstep(0.2 - aa, 0.2 + aa, d)) * step(0.5 - 0.5 * step(aa, 0.6), 0.25));
	} else if (pattern == 6) {     // gingham
		float a = line(u * 22.0, 0.5);
		float b = line(lp.y * 22.0, 0.5);
		c = mix(c, col2.rgb, (a + b) * 0.36);
	} else if (pattern == 7) {     // stripes
		c = mix(c, col2.rgb, line(lp.y * 24.0, 0.42));
	} else if (pattern == 8) {     // handwoven bands
		c *= 0.94 + 0.1 * line(lp.y * 95.0, 0.5);
		c = mix(c, col2.rgb, line(lp.y * 11.0, 0.2) * 0.65);
		c = mix(c, col2.rgb, g * 0.75);
	} else if (pattern == 9) {     // fine cook's check
		float a = line(u * 34.0, 0.5);
		float b = line(lp.y * 34.0, 0.5);
		c = mix(c, col2.rgb, abs(a - b) * 0.32);
	} else if (pattern == 13) {    // a poncho: bands and zigzags that hang with the cloth
		float h = lp.y - abs(lp.x) * 0.30 + 0.07;
		float aa = fwidth(h) + 0.0008;
		float zig = abs(fract(ang * 3.5) - 0.5) * 0.05;
		float b = smoothstep(aa, -aa, abs(h - 0.672) - 0.008);
		b = max(b, smoothstep(aa, -aa, abs(h - 0.700 - zig) - 0.0075));
		b = max(b, smoothstep(aa, -aa, abs(h - 0.755) - 0.008));
		b = max(b, smoothstep(aa, -aa, abs(h - 0.782) - 0.004));
		b = max(b, smoothstep(aa, -aa, abs(h - 0.930 - zig * 0.7) - 0.006));
		b = max(b, smoothstep(aa, -aa, abs(h - 0.905) - 0.005));
		b = max(b, g);
		c = mix(c, col2.rgb, b);
		c *= 0.88 + 0.16 * line(lp.y * 85.0, 0.6);
	} else if (pattern == 10) {    // hair: darker underneath, a satin band near the crown
		c = mix(col2.rgb, c, clamp(g * 1.25, 0.0, 1.0));
	} else if (pattern == 12) {    // animal coat: patches with soft, furry edges
		c = mix(c, col2.rgb, smoothstep(0.32, 0.68, g));
	} else if (pattern == 11) {    // hair with grey temples
		c = mix(col2.rgb, c, g);
	}
	ALBEDO = c * mix(vec3(0.60, 0.47, 0.50), vec3(1.0), smoothstep(0.0, 0.85, ao));
	ROUGHNESS = r;
	METALLIC = metal;
	SPECULAR = metal > 0.5 ? 0.6 : 0.25;
	RIM = sheen;
	RIM_TINT = 0.6;
	AO = mix(0.6, 1.0, ao);
	AO_LIGHT_AFFECT = 0.15;
}
"""

## Skin, with the face painted on: eyes, lids, brows, cheeks and mouth are drawn as
## smooth curves, so they stay sharp at any distance and can blink, look and smile.
const SKIN := """
shader_type spatial;
render_mode diffuse_lambert_wrap, sss_mode_skin;
uniform vec4 skin : source_color = vec4(0.94, 0.76, 0.61, 1.0);
uniform vec4 iris : source_color = vec4(0.4, 0.25, 0.12, 1.0);
uniform vec4 brow : source_color = vec4(0.3, 0.2, 0.12, 1.0);
uniform vec4 lip : source_color = vec4(0.72, 0.36, 0.32, 1.0);
uniform float lip_amt = 0.0;
uniform float is_face = 0.0;
uniform float face_y = 0.27;
uniform float lash = 0.5;
uniform float brow_w = 1.0;
uniform float blush = 0.6;
uniform float freckles = 0.0;
uniform float age = 0.0;
uniform float smile = 1.0;
uniform float blink = 0.0;
uniform float talk = 0.0;
uniform float brow_up = 0.0;
uniform float joy = 0.0;        // eyes squeezed into happy arcs
uniform vec2 gaze = vec2(0.0);
""" + BEND + """
varying vec3 ln;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	bend_limb(VERTEX, NORMAL);
}
float fill(float d, float aa) { return 1.0 - smoothstep(-aa, aa, d); }
float ellipse(vec2 p, vec2 r) {
	float k = length(p / r);
	return k * (k - 1.0) / max(length(p / (r * r)), 0.0001);
}
void fragment() {
	float ao = COLOR.r;
	vec3 c = skin.rgb;
	float r = 0.62;
	float sp = 0.3;
	float sss = 0.35;
	// fingertips, ears and the tip of the nose run a little pinker
	vec3 warm = c * vec3(1.03, 0.80, 0.76);
	if (is_face > 0.5) {
		vec2 q = vec2(lp.x, lp.y - face_y);
		float aa = max(length(vec2(dFdx(q.x), dFdy(q.x))), length(vec2(dFdx(q.y), dFdy(q.y)))) * 0.75;
		float front = smoothstep(0.05, 0.12, lp.z);
		float ax = abs(q.x);
		// ears and nose
		c = mix(c, warm, smoothstep(0.24, 0.27, ax) * 0.8);
		c = mix(c, warm, front * 0.55 * (1.0 - smoothstep(0.012, 0.042, length(q - vec2(0.0, -0.058)))));
		// cheeks
		float ck = 1.0 + 0.5 * joy - smoothstep(0.1, 1.0, length((vec2(ax, q.y) - vec2(0.152, -0.092)) / vec2(0.062, 0.044)));
		c = mix(c, c * vec3(1.08, 0.66, 0.62), ck * blush * 0.62 * front);
		if (freckles > 0.0) {
			vec2 fq = vec2(ax, q.y);
			float fd = 1.0;
			fd = min(fd, length(fq - vec2(0.083, -0.083)) - 0.0040);
			fd = min(fd, length(fq - vec2(0.107, -0.098)) - 0.0046);
			fd = min(fd, length(fq - vec2(0.130, -0.082)) - 0.0038);
			fd = min(fd, length(fq - vec2(0.060, -0.074)) - 0.0034);
			fd = min(fd, length(fq - vec2(0.146, -0.105)) - 0.0034);
			c = mix(c, c * vec3(0.80, 0.58, 0.46), fill(fd, aa + 0.0012) * freckles * 0.7 * front);
		}
		// ---- eyes. e runs outwards on both sides; W and H are the half width and height
		const float W = 0.0470;
		const float H = 0.0545;
		vec2 e = vec2(ax - 0.099, q.y + 0.018);
		float t = clamp(e.x / W, -1.0, 1.0);
		float arc = sqrt(max(1.0 - t * t, 0.0));
		float cheek = 0.10 * max(smile - 0.9, 0.0);
		float top = H * mix(arc * 0.84 + 0.06 * t, -0.42 * arc + 0.02, blink);
		float bot = -H * arc * (0.92 - cheek);
		top = mix(top, H * (0.62 * arc - 0.18), joy);
		bot = mix(bot, H * (0.56 * arc - 0.20), joy);
		float slope = sqrt(1.0 + pow(H / W * t / (arc + 0.32), 2.0));
		float d_top = (e.y - top) / slope;
		float d_bot = (bot - e.y) / slope;
		float d_eye = max(max(d_top, d_bot), abs(e.x) - W);
		float eye = fill(d_eye, aa) * front;
		// soft socket shading and the fold of the lid above the eye
		float sock = 1.0 - smoothstep(0.0, 0.028, ellipse(e - vec2(0.004, 0.012), vec2(W * 1.02, H * 1.02)));
		c = mix(c, c * vec3(0.90, 0.72, 0.66), sock * 0.38 * front);
		float fold_y = H * (sqrt(max(1.0 - pow(e.x / (W * 1.2), 2.0), 0.0)) * 1.02 + 0.22);
		float fold = fill(abs(e.y - fold_y) - 0.0011, aa + 0.0014) * step(abs(e.x), W * 0.98);
		c = mix(c, c * vec3(0.72, 0.50, 0.44), fold * 0.45 * front * (1.0 - blink));
		// the ball: warm white, a big iris with a darker rim and a glow at the bottom
		vec2 gz = gaze * vec2(sign(q.x), 1.0);
		vec2 ic = e - vec2(-0.0035, -0.003) - gz * vec2(0.011, 0.009);
		float ir = length(ic / vec2(0.96, 1.08));
		const float IR = 0.0405;
		vec3 ball = vec3(0.98, 0.965, 0.94) * mix(1.0, 0.70, smoothstep(-0.016, 0.0, d_top));
		vec3 irc = mix(iris.rgb * 0.42, iris.rgb * 1.5 + 0.03, smoothstep(0.6, -1.0, ic.y / IR));
		irc *= 0.9 + 0.16 * sin(atan(ic.y, ic.x) * 22.0) * smoothstep(0.35, 0.8, ir / IR);
		irc = mix(irc, iris.rgb * 0.22, smoothstep(IR * 0.76, IR * 0.98, ir));
		ball = mix(ball, irc, fill(ir - IR, aa));
		ball = mix(ball, vec3(0.018, 0.012, 0.012), fill(ir - IR * 0.53, aa + 0.0008));
		// catchlights sit on the same side of both eyes
		vec2 hx = vec2(q.x - sign(q.x) * 0.095, q.y + 0.018);
		ball = mix(ball, vec3(1.0), fill(ellipse(hx - vec2(-0.0125, 0.0185), vec2(0.0105, 0.0125)), aa));
		ball = mix(ball, vec3(1.0), 0.75 * fill(length(hx - vec2(0.0145, -0.0175)) - 0.0048, aa));
		c = mix(c, ball, eye);
		r = mix(r, 0.12, eye);
		sp = mix(sp, 0.28, eye);
		sss = mix(sss, 0.0, eye);
		// lashes: a soft line along the lid that thickens and flicks out at the corner
		float lw = mix(0.0036, 0.0058, lash) * mix(0.55, 1.25, smoothstep(-1.0, 0.9, t)) * (1.0 + 0.9 * joy);
		float ls = fill(abs(d_top + 0.0005) - lw, aa) * step(abs(e.x), W);
		vec2 fl = e - vec2(W * 0.93, H * mix(0.30, -0.10, blink));
		float fk = fill(max(abs(fl.y - fl.x * 0.62 - 0.001) - 0.0036 * clamp(1.0 - fl.x / (0.017 * lash + 0.001), 0.0, 1.0), -fl.x - 0.003), aa);
		ls = max(ls, fk * step(0.3, lash));
		vec3 lc = mix(brow.rgb * 0.35, vec3(0.07, 0.035, 0.03), 0.6);
		c = mix(c, lc, ls * front);
		float low = fill(abs(d_bot) - 0.0010, aa + 0.0006) * smoothstep(-0.2, 0.7, t) * step(abs(e.x), W);
		c = mix(c, c * vec3(0.55, 0.36, 0.32), low * 0.6 * front);
		// brows: tapered strokes
		vec2 b = vec2(ax - 0.100, q.y - 0.069 - brow_up * 0.012 - 0.004 * smile);
		float bt = clamp(b.x / 0.050, -1.0, 1.0);
		float bd = abs(b.y - 0.012 * (1.0 - bt * bt) + 0.006 * bt) - 0.0066 * brow_w * mix(1.0, 0.30, smoothstep(-0.6, 1.0, bt));
		bd = max(bd, abs(b.x) - 0.050);
		c = mix(c, brow.rgb, fill(bd, aa + 0.0014) * 0.92 * front);
		// laughter lines
		if (age > 0.0) {
			float ca = 0.0;
			ca = max(ca, fill(abs(e.y + 0.004 - (e.x - 0.060) * 0.35) - 0.0008, aa + 0.001) * step(0.060, e.x) * step(e.x, 0.078));
			ca = max(ca, fill(abs(e.y + 0.018 + (e.x - 0.060) * 0.25) - 0.0008, aa + 0.001) * step(0.058, e.x) * step(e.x, 0.076));
			vec2 nq = vec2(ax, q.y) - vec2(0.060, -0.085);
			ca = max(ca, 0.8 * fill(abs(length(nq - vec2(-0.045, -0.045)) - 0.064) - 0.0010, aa + 0.0016) * smoothstep(0.0, 0.012, nq.x) * step(nq.y, 0.004) * step(-0.045, nq.y));
			c = mix(c, c * vec3(0.76, 0.56, 0.50), ca * 0.55 * age * front);
		}
		// ---- mouth: a smiling curve that opens to speak
		vec2 mq = vec2(q.x, q.y + 0.128);
		float mw = 0.040 + 0.006 * smile - 0.010 * talk;
		float mt = clamp(mq.x / mw, -1.0, 1.0);
		float curve = 0.0135 * smile * (mt * mt) - 0.004;
		float open = (0.004 + 0.026 * talk) * (1.0 - mt * mt);
		float in_x = abs(mq.x) - mw;
		float lipd = max(max(mq.y - curve - 0.0052 * (1.0 - mt * mt), curve - open - 0.0085 * (1.0 - mt * mt) - mq.y), in_x);
		c = mix(c, mix(c * vec3(0.93, 0.68, 0.64), lip.rgb, lip_amt), fill(lipd, aa + 0.001) * front * 0.9);
		float inside = fill(max(max(mq.y - curve, curve - open - mq.y), in_x), aa) * smoothstep(0.02, 0.2, talk);
		vec3 mouth = mix(vec3(0.30, 0.06, 0.06), vec3(0.80, 0.34, 0.32), smoothstep(-0.004, -0.012, mq.y - curve + open * 0.45));
		mouth = mix(mouth, vec3(0.97, 0.95, 0.92), fill(curve - mq.y - open * 0.24, aa));
		c = mix(c, mouth, inside * front);
		float ml = max(abs(mq.y - curve) - 0.0023 * (1.0 - 0.55 * mt * mt), in_x);
		float corner = length(vec2(abs(mq.x) - mw, mq.y - 0.0135 * smile + 0.004)) - 0.0027;
		c = mix(c, vec3(0.34, 0.13, 0.11) * mix(1.0, 0.75, 1.0 - skin.r), fill(min(ml, corner), aa) * front * 0.9);
	} else {
		// knuckles and fingertips
		c = mix(c, warm, smoothstep(-0.41, -0.47, lp.y) * 0.45);
	}
	ALBEDO = c * mix(vec3(0.62, 0.38, 0.36), vec3(1.0), smoothstep(0.0, 0.9, ao));
	ROUGHNESS = r;
	SPECULAR = sp;
	SSS_STRENGTH = sss;
	RIM = 0.22;
	RIM_TINT = 0.7;
	AO = mix(0.7, 1.0, ao);
	AO_LIGHT_AFFECT = 0.1;
}
"""
const PATTERNS := {"": 0, "plain": 0, "weave": 1, "twill": 2, "straw": 3, "knit": 4, "dots": 5, "gingham": 6, "stripes": 7, "weft": 8, "check": 9, "swap": 11, "coat": 12, "poncho": 13, "metal": 0, "leather": 0}

static func _shader(code: String) -> Shader:
	var key := code.hash()
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]

static func looks() -> Dictionary:
	if _looks.is_empty():
		_looks = JSON.parse_string(FileAccess.get_file_as_string("res://data/folk.json"))
	return _looks

## A soft cloth-like material; also used for the animals' coats.
static func soft_mat(hex: String, hex2: String = "", pat: String = "", hair: bool = false) -> ShaderMaterial:
	var key := "%s|%s|%s|%s" % [hex, hex2, pat, hair]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = _shader(CLOTH)
	m.set_shader_parameter("col", Color(hex))
	m.set_shader_parameter("col2", Color(hex2 if hex2 != "" else hex))
	m.set_shader_parameter("pattern", 10 if hair and pat == "" else int(PATTERNS.get(pat, 0)))
	m.set_shader_parameter("rough", 0.32 if pat == "metal" else (0.42 if pat == "leather" else (0.5 if hair else 0.85)))
	m.set_shader_parameter("metal", 0.85 if pat == "metal" else 0.0)
	m.set_shader_parameter("sheen", 0.15 if pat in ["metal", "leather"] else 0.35)
	_mats[key] = m
	return m

static func _skin_mat(face: Dictionary, is_face: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(SKIN)
	m.set_shader_parameter("is_face", 1.0 if is_face else 0.0)
	for k in face:
		m.set_shader_parameter(k, Color(String(face[k])) if face[k] is String else float(face[k]))
	return m

# ------------------------------------------------------------------ building
## Adds a person to parent and returns their parts:
## root, upper, body, head, arm_l, arm_r, leg_l, leg_r, hand_l, hand_r and face (material).
static func make(parent: Node3D, id: String) -> Dictionary:
	var look: Dictionary = looks()[id]
	var root: Node3D = (load("res://models/%s.scn" % look.get("base", id)) as PackedScene).instantiate()
	parent.add_child(root)
	root.scale = Vector3.ONE * float(look["height"])
	var p := {"root": root, "id": id, "face": _skin_mat(look["face"], true), "amt": 0.0, "blink_t": randf_range(0.5, 4.0), "clock": randf() * 100.0, "talk": 0.0, "bend": {}, "stride": float(look.get("stride", 1.0))}
	var plain := _skin_mat(look["face"], false)
	p["skin"] = plain
	for nm in ["body", "head", "arm_l", "arm_r", "leg_l", "leg_r"]:
		var n: Node3D = root.get_node_or_null(nm)
		if n == null:   # the farmer's legs arrive with whatever they wear
			n = Node3D.new()
			n.name = nm
			n.position = Vector3(-0.085 if nm.ends_with("_l") else 0.085, 0.62, 0.0)
			root.add_child(n)
		p[nm] = n
		for mi in n.get_children():
			var slot := String(mi.name)
			if slot == "skin":
				mi.material_override = p["face"] if nm == "head" else plain
			else:
				if slot in ["frame", "brass"]:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # no spectacle lines across the face
				var d: Array = look["mats"][slot]
				mi.material_override = soft_mat(d[0], d[1], d[2] if d.size() > 2 else "", slot == "hair")
	# the upper body breathes and sways as one, over the legs
	var upper := Node3D.new()
	upper.name = "upper"
	root.add_child(upper)
	for nm in ["body", "head", "arm_l", "arm_r"]:
		p[nm].reparent(upper, false)
	for sfx in ["_l", "_r"]:
		var h := Node3D.new()
		h.name = "hand"
		p["arm" + sfx].add_child(h)
		p["hand" + sfx] = h
		for limb in [["arm", ELBOW], ["leg", KNEE]]:
			for mi in p[limb[0] + sfx].get_children():
				if mi is MeshInstance3D:
					mi.set_instance_shader_parameter("joint", limb[1])
		set_bend(p, "arm" + sfx, -0.18)
		set_bend(p, "leg" + sfx, 0.0)
	p["upper"] = upper
	B.no_gi(root)
	if id == "farmer":
		Wardrobe.wear(p, Wardrobe.now)
	elif id == "gus":
		_helmet(p)
	return p

## Folds a long skirt over the lap of whoever is sitting down, and lets it fall again.
static func lap(p: Dictionary, on: bool) -> void:
	if float(p["stride"]) >= 1.0:
		return
	for mi in p["body"].get_children():
		if mi is MeshInstance3D:
			mi.set_instance_shader_parameter("joint", 5.0 if on else 9.0)
			mi.set_instance_shader_parameter("bend", 1.0 if on else 0.0)

## Bends an elbow (negative: forearm comes forward) or a knee (positive: heel goes back).
static func set_bend(p: Dictionary, limb: String, a: float) -> void:
	if absf(float(p["bend"].get(limb, 99.0)) - a) < 0.0005:
		return
	p["bend"][limb] = a
	for mi in p[limb].get_children():
		if mi is MeshInstance3D:
			mi.set_instance_shader_parameter("bend", a)
	if limb.begins_with("arm"):
		var h: Node3D = p["hand" + limb.right(2)]
		var side := -1.0 if limb.ends_with("_l") else 1.0
		var v := Vector3(HAND.x * side, HAND.y - ELBOW, HAND.z).rotated(Vector3.RIGHT, a)
		h.position = v + Vector3(0, ELBOW, 0)
		h.rotation.x = a

# ------------------------------------------------------------------ things they carry and wear
const TRIM := {"bakery": ["e59aa2", "fff8ea"], "school": ["4f9a90", "f3cf7c"], "inn": ["8d62a8", "f6ead2"], "chef": ["d9584a", "fdf6e6"], "weaver": ["7fa86a", "8f7fc4"], "rosa": ["e8804a", "fdf6e6"], "linden": ["5f8f6c", "f6d98a"], "nell": ["4f93b8", "fff8ea"], "gus": ["e0a24a", "fdf6e6"]}

## Puts something fitting in their left hand: bread, books, flowers, vegetables or wool.
static func give(p: Dictionary) -> void:
	var g := Node3D.new()
	var wicker := B.mat("d9a86c", 0.85)
	var rim := B.mat("c08a4e", 0.85)
	var id: String = p["id"]
	if id in ["bakery", "chef", "weaver"]:
		B.mesh_inst(g, B.round_cyl(0.15, 0.115, 0.13, 28), Vector3(0, -0.13, 0.03), wicker)
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.135
		hoop.outer_radius = 0.17
		B.mesh_inst(g, hoop, Vector3(0, -0.07, 0.03), rim)
		var bow := TorusMesh.new()
		bow.inner_radius = 0.135
		bow.outer_radius = 0.158
		B.mesh_inst(g, bow, Vector3(0, -0.07, 0.03), rim, Vector3(0, 0, PI / 2.0)).scale = Vector3(1, 1, 0.5)
	match id:
		"bakery":
			for k in range(3):
				var y := 0.7 + k * 1.0
				B.capsule(g, 0.038, 0.24, Vector3(-0.06 + k * 0.06, -0.035, 0.03), B.mat("d9934a" if k != 1 else "e8b06a", 0.7), Vector3(PI / 2.0 - 0.25, y * 0.3, 0.15 * (k - 1)))
			B.sphere(g, 0.06, Vector3(0.05, -0.035, 0.1), B.mat("e8b06a", 0.7), Vector3(1, 0.7, 1), 16)
		"chef":
			for k in range(3):
				B.sphere(g, 0.052, Vector3(-0.07 + k * 0.07, -0.045, 0.09 - 0.05 * (k % 2)), B.mat(["e0503c", "f3b84c", "7fb356"][k], 0.45), Vector3(1, 0.9, 1), 16)
			for k in range(5):
				B.sphere(g, 0.045, Vector3(-0.08 + k * 0.04, 0.0 + 0.02 * (k % 2), -0.04), B.mat("8cc05c" if k % 2 else "6fa84a", 0.85), Vector3(0.8, 1.3, 0.7), 12)
		"weaver":
			for k in range(4):
				var bp: Vector3 = [Vector3(-0.065, -0.05, 0.06), Vector3(0.06, -0.05, 0.08), Vector3(0.0, -0.045, -0.04), Vector3(0.005, 0.02, 0.05)][k]
				var bc := B.mat(["e0705e", "8fbfb0", "f3cf7c", "b59ad8"][k], 0.95)
				B.sphere(g, 0.064, bp, bc, Vector3.ONE, 18)
				for j in range(3):
					var tw := TorusMesh.new()
					tw.inner_radius = 0.057
					tw.outer_radius = 0.071
					tw.ring_segments = 8
					tw.rings = 20
					B.mesh_inst(g, tw, bp, bc, Vector3(j * 1.0, j * 0.7, k))
		"school", "linden":
			for k in range(3):
				B.mesh_inst(g, B.round_box(Vector3(0.24 - k * 0.02, 0.05, 0.18), 0.014), Vector3(0.01 * k, 0.03 + k * 0.053, 0.05), B.mat(["8a5a9a", "4f9a90", "d9705a"][k], 0.7), Vector3(0, 0.12 * (k - 1), 0))
				B.mesh_inst(g, B.round_box(Vector3(0.225 - k * 0.02, 0.034, 0.18), 0.006), Vector3(0.01 * k, 0.03 + k * 0.053, 0.056), B.mat("fdf3dc", 0.9), Vector3(0, 0.12 * (k - 1), 0))
		_:
			# a bunch of flowers in paper
			B.mesh_inst(g, B.round_cyl(0.085, 0.022, 0.2, 20), Vector3(0, 0.02, 0.02), B.mat("fdf0d8", 0.9))
			for k in range(9):
				var a := k * 2.4
				var q := 0.03 * sqrt(float(k))
				var fp := Vector3(cos(a) * q, 0.16 - q * 0.35, 0.02 + sin(a) * q)
				B.sphere(g, 0.034, fp, B.mat(["ff9fc4", "ffd86a", "fff6e8", "c9a4e8"][k % 4], 0.8), Vector3(1, 0.85, 1), 14)
				B.sphere(g, 0.03, fp + Vector3(cos(a) * 0.03, -0.035, sin(a) * 0.03), B.mat("7fb356", 0.85), Vector3.ONE, 10)
	p["hand_l"].add_child(g)
	p["carry"] = g
	B.no_gi(g)

## An umbrella and a woolly scarf, shown when the weather asks for them.
static func wrap_up(p: Dictionary) -> void:
	var cols: Array = TRIM.get(p["id"], ["e0705e", "fdf6e6"])
	var u := Node3D.new()
	var tall := 1.12 if p["id"] != "chef" else 1.36
	B.cyl(u, 0.013, 0.013, tall + 0.1, Vector3(0, tall * 0.5 - 0.05, 0), B.mat("c98f5c", 0.6), Vector3.ZERO, 10)
	var top := Node3D.new()
	top.position = Vector3(-0.12, tall, -0.02)
	u.add_child(top)
	# eight panels, alternately coloured, sagging between the ribs
	for k in range(8):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(9):
			for i in range(7):
				var v := j / 8.0
				var w := i / 6.0
				var a := (k + w) * TAU / 8.0
				var sag := sin(w * PI) * v
				var r := 0.62 * sin(v * 1.35) / sin(1.35) * (1.0 - 0.07 * sag)
				st.add_vertex(Vector3(cos(a) * r, 0.24 * cos(v * 1.45) - 0.24 + 0.05 * sag * v, sin(a) * r))
		for j in range(8):
			for i in range(6):
				var q := j * 7 + i
				for z in [q, q + 1, q + 7, q + 1, q + 8, q + 7]:
					st.add_index(z)
		st.generate_normals()
		var mt := B.mat(cols[k % 2], 0.75).duplicate() as StandardMaterial3D
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		B.mesh_inst(top, st.commit(), Vector3.ZERO, mt)
	B.sphere(top, 0.03, Vector3(0, 0.02, 0), B.mat("c98f5c", 0.6), Vector3(1, 1.6, 1), 12)
	u.visible = false
	p["hand_r"].add_child(u)
	p["brolly"] = u
	B.no_gi(u)
	var s := Node3D.new()
	s.position = (p["head"] as Node3D).position
	var wool := soft_mat(cols[0], cols[1], "stripes")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.055
	ring.outer_radius = 0.165
	B.mesh_inst(s, ring, Vector3(0, 0.0, 0.005), B.mat(cols[0], 0.95)).scale = Vector3(1, 1.15, 1)
	B.mesh_inst(s, B.round_box(Vector3(0.1, 0.3, 0.045), 0.02), Vector3(0.07, -0.16, 0.15), wool, Vector3(-0.12, 0, 0.1))
	for k in range(4):
		B.capsule(s, 0.011, 0.06, Vector3(0.05 + k * 0.024, -0.33, 0.168), B.mat(cols[1], 0.95))
	s.visible = false
	p["upper"].add_child(s)
	p["scarf"] = s
	B.no_gi(s)

## Umbrella up in the rain, scarf on in autumn's end and winter.
static func dress_for(p: Dictionary, wet: bool, cold: bool) -> void:
	if p.has("brolly"):
		(p["brolly"] as Node3D).visible = wet
		(p["scarf"] as Node3D).visible = cold

## A cream speech bubble over someone's head. Returns {node, text, t}.
## A paper hat for a birthday party, perched on top of whatever they already wear.
const HAT_AT := {"chef": [Vector3(-0.02, 0.20, -0.03), "7fbfe0", "f9cf62"], "bakery": [Vector3(0, 0.05, 0), "8fc4b8", "ee8a7a"], "weaver": [Vector3(0, 0.0, 0), "f3cf7c", "a99be0"], "rosa": [Vector3.ZERO, "7fbfe0", "f9cf62"], "inn": [Vector3.ZERO, "97cc7e", "f59ab0"], "school": [Vector3.ZERO, "ee7a6a", "f9cf62"], "linden": [Vector3.ZERO, "97cc7e", "f9cf62"], "nell": [Vector3(0, 0.0, 0), "7fbfe0", "ee7a6a"], "gus": [Vector3(-0.02, 0.20, -0.03), "f9cf62", "7fbfe0"]}

## Gus wears a round helmet with a lamp on it, in place of the cook's cap their looks are borrowed from.
static func _helmet(p: Dictionary) -> void:
	var head: Node3D = p["head"]
	(head.get_node("cap") as Node3D).visible = false
	var hat := Node3D.new()
	hat.position = Vector3(0, 0.37, -0.02)
	hat.rotation.x = -0.10
	head.add_child(hat)
	var yel := B.mat("f6bf3c", 0.4)
	B.sphere(hat, 0.315, Vector3.ZERO, yel, Vector3(1.0, 0.86, 1.02), 32)
	B.cyl(hat, 0.365, 0.38, 0.035, Vector3(0, 0.0, 0.03), yel, Vector3.ZERO, 36)
	B.mesh_inst(hat, B.round_box(Vector3(0.07, 0.06, 0.56), 0.03), Vector3(0, 0.255, -0.02), yel)
	B.cyl(hat, 0.07, 0.08, 0.07, Vector3(0, 0.13, 0.30), B.mat("5b6a72", 0.4, 0.3), Vector3(PI / 2.0 - 0.25, 0, 0), 22)
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("fff6da")
	lit.emission_enabled = true
	lit.emission = Color("ffe2a0")
	B.sphere(hat, 0.058, Vector3(0, 0.137, 0.325), lit, Vector3(1, 1, 0.5), 18)
	B.no_gi(hat)

static func party_hat(p: Dictionary, on: bool) -> void:
	if not p.has("paper_hat"):
		if not on:
			return
		var g := Node3D.new()
		var at: Array = HAT_AT.get(p["id"], HAT_AT["rosa"])
		g.position = at[0]
		var from: Node3D = (load("res://models/hat_party.scn") as PackedScene).instantiate()
		for mi in from.get_child(0).get_children():
			from.get_child(0).remove_child(mi)
			mi.owner = null
			g.add_child(mi)
			match String(mi.name):
				"hatdot": mi.material_override = soft_mat(at[1], "fdf6e6", "dots")
				"petal": mi.material_override = soft_mat("fffaf0")
				_: mi.material_override = soft_mat(at[2])
		from.free()
		p["head"].add_child(g)
		B.no_gi(g)
		p["paper_hat"] = g
	p["paper_hat"].visible = on

static func bubble(parent: Node3D, y: float) -> Dictionary:
	var n := Node3D.new()
	n.position = Vector3(0, y, 0)
	n.visible = false
	parent.add_child(n)
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.albedo_color = Color(1.25, 1.17, 1.02)   # past white, so haze and grading leave it cream
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var box := MeshInstance3D.new()
	box.material_override = paper
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(box)
	for k in range(2):
		B.sphere(n, 0.05 - 0.02 * k, Vector3(-0.04 - 0.05 * k, -0.17 - 0.07 * k, 0), paper, Vector3(1, 1, 0.3), 16).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.font_size = 48
	l.pixel_size = 0.0027
	l.outline_size = 0
	l.modulate = Color("6a4a35")
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position.z = 0.02
	n.add_child(l)
	B.no_gi(n)
	return {"node": n, "box": box, "text": l, "t": 0.0}

static func say(b: Dictionary, words: String, secs: float = 3.0) -> void:
	var l: Label3D = b["text"]
	l.text = words
	var w: float = l.font.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	# a flat lozenge with fully round ends
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(Vector3.ZERO)
	var n := 40
	for k in range(n + 1):
		var a := k * TAU / n
		st.add_vertex(Vector3(cos(a) * 0.14 + (w * 0.5 if cos(a) > 0.0 else -w * 0.5), sin(a) * 0.14, 0))
	for k in range(n):
		for q in [0, k + 2, k + 1]:
			st.add_index(q)
	(b["box"] as MeshInstance3D).mesh = st.commit()
	b["t"] = secs
	b["full"] = secs

## Pops the bubble open, keeps it turned to the camera and closes it again.
static func update_bubble(b: Dictionary, delta: float) -> void:
	var t := maxf(0.0, float(b["t"]) - delta)
	b["t"] = t
	var n: Node3D = b["node"]
	n.visible = t > 0.0
	if t <= 0.0:
		return
	var cam := n.get_viewport().get_camera_3d()
	if cam:
		var age := float(b["full"]) - t
		var s := minf(smoothstep(0.0, 0.18, age) * (1.0 + 0.12 * maxf(0.0, 1.0 - absf(age - 0.2) * 8.0)), smoothstep(0.0, 0.15, t))
		n.global_basis = cam.global_basis.orthonormalized().scaled(Vector3.ONE * maxf(s, 0.01))

# ------------------------------------------------------------------ moving
## Call every frame. phase is the walk cycle in radians; moving fades the walk in and out.
static func animate(p: Dictionary, delta: float, phase: float, moving: bool) -> void:
	var k := move_toward(float(p["amt"]), 1.0 if moving else 0.0, delta * 5.0)
	p["amt"] = k
	p["clock"] = float(p["clock"]) + delta
	var t := float(p["clock"])
	var s := sin(phase)
	var c := cos(phase)
	var stride := float(p["stride"])        # long skirts take small steps
	var swing := 0.62 * k * stride
	p["leg_l"].rotation.x = s * swing
	p["leg_r"].rotation.x = -s * swing
	# the leg swinging forward lifts its heel
	set_bend(p, "leg_l", (0.08 + 0.95 * maxf(0.0, -c)) * k * stride)
	set_bend(p, "leg_r", (0.08 + 0.95 * maxf(0.0, c)) * k * stride)
	var breathe := sin(t * 1.7)
	p["arm_l"].rotation.x = -s * swing * 0.75 + breathe * 0.015
	p["arm_l"].rotation.z = -0.02 - breathe * 0.012
	if p.has("carry") and (p["carry"] as Node3D).visible:
		# something held in front, kept level whatever the arm does
		p["arm_l"].rotation = Vector3(-0.12 + s * 0.06 * k, 0.0, -0.05)
		set_bend(p, "arm_l", -1.25)
		(p["carry"] as Node3D).rotation.x = -(p["arm_l"].rotation.x - 1.25)
	else:
		set_bend(p, "arm_l", -0.18 - k * (0.35 + 0.22 * s))
	if p.has("brolly") and (p["brolly"] as Node3D).visible:
		p["arm_r"].rotation = Vector3(-0.35, 0.0, 0.1)
		set_bend(p, "arm_r", -1.55)
		(p["brolly"] as Node3D).rotation.x = -(p["arm_r"].rotation.x - 1.55)
	elif not p.get("busy_r", false):
		p["arm_r"].rotation.x = s * swing * 0.75 + breathe * 0.015
		p["arm_r"].rotation.z = 0.02 + breathe * 0.012
		set_bend(p, "arm_r", -0.18 - k * (0.35 - 0.22 * s))
	var up: Node3D = p["upper"]
	up.position.y = absf(c) * 0.022 * k + breathe * 0.0035 * (1.0 - k)
	up.rotation = Vector3(0.05 * k, s * 0.06 * k, sin(t * 0.6) * 0.012 * (1.0 - k) + c * 0.02 * k)
	up.position.x = 0.0
	p["head"].rotation.z = sin(t * 0.43 + 1.0) * 0.035 - up.rotation.z
	face(p, delta)

## Blinks, speaks and lets the eyes wander. Set p["talk"] to a number of seconds to speak.
static func face(p: Dictionary, delta: float) -> void:
	var m: ShaderMaterial = p["face"]
	var b := float(p["blink_t"]) - delta
	if b < -0.16:
		b = randf_range(1.6, 5.0) if randf() > 0.15 else 0.12
	p["blink_t"] = b
	m.set_shader_parameter("blink", sin(clampf(-b / 0.16, 0.0, 1.0) * PI))
	var t := float(p["clock"])
	var talk := maxf(0.0, float(p["talk"]) - delta)
	p["talk"] = talk
	m.set_shader_parameter("talk", clampf(talk * 3.0, 0.0, 1.0) * (0.35 + 0.35 * sin(t * 11.0) + 0.3 * sin(t * 17.3)) if talk > 0.0 else 0.0)
	m.set_shader_parameter("brow_up", clampf(talk * 2.0, 0.0, 1.0) * (0.5 + 0.5 * sin(t * 2.1)))
	var joy := maxf(0.0, float(p.get("joy", 0.0)) - delta)
	p["joy"] = joy
	m.set_shader_parameter("joy", smoothstep(0.0, 0.25, joy))
	if joy > 0.0:
		m.set_shader_parameter("blink", 0.0)
	if not p.has("look"):
		m.set_shader_parameter("gaze", Vector2(roundf(sin(t * 0.5) * 1.2) * 0.45, roundf(sin(t * 0.31 + 2.0)) * 0.2))

## Turns the head (and eyes) towards a point in the world, or back to rest.
static func look_at(p: Dictionary, target: Variant, delta: float) -> void:
	var h: Node3D = p["head"]
	var yaw := 0.0
	var tilt := 0.0
	if target is Vector3:
		var q: Vector3 = (h.get_parent() as Node3D).to_local(target) - h.position - Vector3(0, EYE_H, 0)
		yaw = atan2(q.x, q.z)
		tilt = -atan2(q.y, Vector2(q.x, q.z).length())
		if absf(yaw) > 1.9:
			yaw = 0.0
			tilt = 0.0
		p["look"] = true
		(p["face"] as ShaderMaterial).set_shader_parameter("gaze", Vector2(clampf(yaw - h.rotation.y, -0.8, 0.8), clampf(h.rotation.x - tilt, -0.5, 0.5)))
	else:
		p.erase("look")
	var w := clampf(delta * 5.0, 0.0, 1.0)
	h.rotation.y = lerpf(h.rotation.y, clampf(yaw, -0.95, 0.95), w)
	h.rotation.x = lerpf(h.rotation.x, clampf(tilt, -0.4, 0.35), w)

# ------------------------------------------------------------------ animals
const COATS := {
	"dog": [{"coat": ["d99a56", "fbeed6"], "ear": ["a8673a"], "band": ["dd4f43"]}],
	"chicken": [{"coat": ["fbf4e6", "f0dfc4"], "wing": ["f0e2ca"]}, {"coat": ["d98f55", "8a4c30"], "wing": ["b86f40"]},
		{"coat": ["a2694a", "5a3a34"], "wing": ["84513a"]}, {"coat": ["f3dfb6", "c99a62"], "wing": ["e2c48e"]}],
	"cow": [{"coat": ["fdf5e8", "5a4744"], "coat2": ["5a4744"], "band": ["d9584a"]}, {"coat": ["b0703f", "fbeed8"], "coat2": ["9a5c32"], "band": ["4f8a84"]},
		{"coat": ["8a5b42", "7a4d38"], "coat2": ["6e4430"], "band": ["e0a83c"]}, {"coat": ["fbecd2", "cf8a54"], "coat2": ["cf8a54"], "band": ["6a7fb0"]}],
	"pig": [{"coat": ["f6b9ae", "f6b9ae"], "coat2": ["ee9f97"]}, {"coat": ["f3ab9f", "f3ab9f"], "coat2": ["e8948a"]}, {"coat": ["f4c4ae", "8a6a62"], "coat2": ["e2a08e"]}],
	"sheep": [{"coat": ["fdf6e7"], "face": ["5a4a48"]}, {"coat": ["ecdcc4"], "face": ["4e403e"]}, {"coat": ["6d5c58"], "face": ["3f3433"]}],
	"duck": [{"coat": ["ddd5c6", "7d4a38"], "wing": ["b8ab98"], "headc": ["3f8a5c"]}, {"coat": ["b98a5e", "b98a5e"], "wing": ["96694a"], "headc": ["b98a5e"]}],
	# coat (and socks, blaze or patches), then mane and tail; the names are in data/horse.json
	"horse": [{"coat": ["c98a55", "fbf0dc"], "hide": ["c98a55"], "mane": ["fbeed2"], "feather": ["fbf0dc"]}, {"coat": ["9a5f42", "fbf0dc"], "hide": ["9a5f42"], "mane": ["4a3532"], "feather": ["fbf0dc"]},
		{"coat": ["e6cfae", "fdf6e8"], "hide": ["e6cfae"], "mane": ["fdf6e8"], "feather": ["fdf6e8"]}, {"coat": ["b9b6c4", "f7f4f2"], "hide": ["b9b6c4", "cfccd8"], "mane": ["8f8b9c"], "feather": ["f7f4f2"]},
		{"coat": ["584a50", "f7efe4"], "hide": ["584a50"], "mane": ["3b3138"], "feather": ["f7efe4"]}, {"coat": ["b0714a", "fbf0dc"], "hide": ["b0714a", "fbf0dc"], "mane": ["8f5a3e"], "feather": ["fbf0dc"]}],
	# the wild ones (wild.gd)
	"hedgehog": [{"coat": ["f3dcb8"], "coat2": ["8a6248", "f6e6c8"]}],
	"squirrel": [{"coat": ["cf7040", "fdf0dc"], "ear": ["b85c34"], "nut": ["d9a05a"], "nutcap": ["8a6040"]}],
	"hare": [{"coat": ["c29a6c", "fbf0dd"], "ear": ["c29a6c", "f0b9ac"], "tip": ["5a4238"]}, {"coat": ["f2f2f4", "ffffff"], "ear": ["f2f2f4", "f0c4bc"], "tip": ["6a5a58"]}],
	"fox": [{"coat": ["e2783c", "fdf3e2"], "ear": ["e2783c", "553a34"], "inner": ["fdeedd"], "sock": ["553a34", "e2783c"]}],
	"deer": [{"coat": ["c98d58", "fdf1dc"], "ear": ["c08350"], "inner": ["f6d8c4"], "tailc": ["fffaf0"]}],
	"badger": [{"coat": ["9a9498", "4a4044"], "face": ["fbf7f0", "453a3e"], "ear": ["453a3e", "fbf7f0"], "sock": ["453a3e"]}],
	"owl": [{"coat": ["dcae72", "fffaf0"], "wing": ["c48f54"], "fleck": ["c48f54"], "beak": ["f0c48a"]}],
	"otter": [{"coat": ["94664a", "ecd2ae"], "ear": ["7d543c"], "whisker": ["fdf3e2"]}],
	"heron": [{"coat": ["a9bccb", "fbfaf6"], "wing": ["93a9bb", "5c7086"], "headc": ["fbfaf6", "3f4c5c"], "dark": ["3f4c5c"], "beak": ["f0a848"]}],
	"mole": [{"coat": ["6a5c6c"], "pink": ["f4a99e"]}],
	"rabbit": [{"coat": ["b79c80", "f3e6d2"], "ear": ["b79c80", "f0b9ac"]}, {"coat": ["d0b08a", "fbf0dd"], "ear": ["d0b08a", "f0b9ac"]}, {"coat": ["a08c84", "efe5db"], "ear": ["a08c84", "eab4ac"]}],
}
const PARTS := {"nose": ["4a3230"], "pink": ["f2a79e"], "red": ["e2564a"], "beak": ["f2a83c"], "hoof": ["6a5048"], "horn": ["f0e2c4"], "tailc": ["fffaf0"], "brass": ["e8bd55"], "cloth": ["8fb8b4"], "hem": ["fdf6e6"], "saddle": ["a8673f"], "strap": ["7d4a30"], "bridle": ["7d4a30"]}
static var _eye: StandardMaterial3D
static var _glint: StandardMaterial3D

## Adds an animal. coat picks its colouring. Returns root plus the parts animal.gd moves.
static func beast(parent: Node3D, kind: String, coat: int = 0) -> Dictionary:
	if _eye == null:
		_eye = StandardMaterial3D.new()
		_eye.albedo_color = Color("2b1a16")
		_eye.roughness = 0.12
		_eye.metallic_specular = 0.6
		_glint = StandardMaterial3D.new()
		_glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glint.albedo_color = Color(1, 1, 1)
	var root: Node3D = (load("res://models/%s.scn" % kind) as PackedScene).instantiate()
	parent.add_child(root)
	var cols: Dictionary = COATS[kind][coat % COATS[kind].size()]
	var p := {"root": root, "legs": []}
	for n in root.get_children():
		if String(n.name).begins_with("leg"):
			p["legs"].append(n)
		else:
			p[String(n.name)] = n
		for mi in n.get_children():
			var slot := String(mi.name)
			if slot == "eye" or slot == "glint":
				mi.material_override = _eye if slot == "eye" else _glint
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			var d: Array = cols.get(slot, PARTS.get(slot, ["ffffff"]))
			mi.material_override = soft_mat(d[0], d[1] if d.size() > 1 else "", "metal" if slot == "brass" else ("leather" if slot in ["nose", "beak", "hoof", "horn", "saddle", "strap", "bridle"] else "coat"))
	B.no_gi(root)
	return p

## Closes (0) or opens (1) an animal's eyes; closed they make a dark, contented line.
static func beast_eyes(p: Dictionary, open: float) -> void:
	if float(p.get("open", 1.0)) == open:
		return
	p["open"] = open
	var eye: MeshInstance3D = p["head"].get_node_or_null("eye")
	if eye == null:
		return
	if not p.has("lids"):
		p["lids"] = _lids(p["head"], eye)
	eye.visible = open > 0.5
	(p["head"].get_node("glint") as Node3D).visible = open > 0.5
	(p["lids"] as Node3D).visible = open <= 0.5

static var _arches := {}

## Two happy little arches to swap in for the eyes, lying on the face where the eyes were.
static func _lids(head: Node3D, eye: MeshInstance3D) -> Node3D:
	# find the middle and the facing of the right eye from its own points
	var pts: PackedVector3Array = eye.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var mid := Vector3.ZERO
	var n := 0
	for v in pts:
		if v.x > 0.0:
			mid += v
			n += 1
	mid /= maxf(1.0, n)
	var up := 0.0
	var wide := 0.0
	for v in pts:
		if v.x > 0.0:
			up = maxf(up, absf(v.y - mid.y))
			wide = maxf(wide, Vector2(v.x - mid.x, v.z - mid.z).length())
	# the eye is a flat button: its thinnest direction (seen from above) is where it looks
	var best := 1e9
	var yaw := 0.0
	for k in range(32):
		var a := k * PI / 2.0 / 31.0
		var reach := 0.0
		for v in pts:
			if v.x > 0.0:
				reach = maxf(reach, absf((v.x - mid.x) * sin(a) + (v.z - mid.z) * cos(a)))
		if reach < best:
			best = reach
			yaw = a
	var arch: ArrayMesh = _arches.get(eye.mesh)
	if arch == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ball := B.sph_mesh(up * 0.16, up * 0.32, 10)
		for k in range(27):
			var t := (k / 26.0 - 0.5) * 2.0
			st.append_from(ball, 0, Transform3D(Basis(), Vector3(t * wide * 0.95, up * (0.45 - 0.75 * t * t), -absf(t) * best * 0.2)))
		arch = st.commit()
		_arches[eye.mesh] = arch
	var box := Node3D.new()
	head.add_child(box)
	for sx in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = mid * Vector3(sx, 1, 1) + Vector3(sin(yaw) * sx, 0, cos(yaw)) * best * 0.95
		e.rotation.y = yaw * sx
		box.add_child(e)
		B.mesh_inst(e, arch, Vector3.ZERO, _eye).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return box

## Big head, stubby everything; chicks lose the comb and turn buttercup yellow.
static func make_baby(p: Dictionary, kind: String) -> void:
	(p["head"] as Node3D).scale = Vector3.ONE * (1.32 if kind != "chicken" else 1.45)
	if kind == "cow":
		(p["body"].get_node("pink") as Node3D).visible = false
		(p["head"].get_node("horn") as Node3D).visible = false
	elif kind == "chicken":
		(p["head"].get_node("red") as Node3D).visible = false
		(p["body"] as Node3D).scale = Vector3(1.22, 0.82, 1.0)   # a squat little ball
		(p["head"] as Node3D).position.y = 0.56
		for n in ["body", "head"]:
			(p[n].get_node("coat") as MeshInstance3D).material_override = soft_mat("ffe27a", "ffd257", "coat")
		(p["body"].get_node("wing") as MeshInstance3D).material_override = soft_mat("ffd257", "", "coat")

## Rosy cheeks for everyone, and for some a flower, a daisy crown or a small straw hat.
static func pretty(p: Dictionary, kind: String, seed_v: int, baby: bool) -> void:
	var head: Node3D = p["head"]
	var pick := (seed_v * 7919 / 13) % 3
	if kind in ["pig", "sheep", "cow", "dog"]:
		var at: Vector3 = {"cow": Vector3(0.158, -0.115, 0.4), "pig": Vector3(0.175, 0.0, 0.255), "sheep": Vector3(0.1, -0.025, 0.235), "dog": Vector3(0.14, 0.1, 0.2)}[kind]
		var r: float = {"cow": 0.045, "pig": 0.036, "sheep": 0.026, "dog": 0.028}[kind]
		for sx in [-1.0, 1.0]:
			B.sphere(head, r, at * Vector3(sx, 1, 1), B.mat("f58f8a", 0.9), Vector3(0.55, 0.7, 0.55), 14).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match kind:
		"cow":
			if pick == 0 or baby:
				Nature.roses(head, Vector3(0.17, 0.2, 0.26), 0.05, 3, 0.075, ["ffb3c6", "fff6e8", "f6cf6a"])
			elif pick == 1:
				for k in range(9):
					var a := k * TAU / 9.0
					Nature.roses(head, Vector3(cos(a) * 0.17, 0.215 + 0.02 * sin(a), 0.21 + sin(a) * 0.1), 0.01, 1, 0.062, [["fff6e8", "f6cf6a", "ffb3c6"][k % 3]])
		"sheep":
			if pick != 2 or baby:
				Nature.roses(head, Vector3(0.12, 0.21, 0.16), 0.03, 2, 0.06, ["f58ea4", "fff2c4"] if pick == 0 else ["c9a4e8", "fff6e8"])
		"pig":
			if pick == 0 and not baby:
				var hat := Node3D.new()
				hat.position = Vector3(0.02, 0.255, 0.13)
				hat.rotation = Vector3(0.12, 0, -0.16)
				head.add_child(hat)
				var straw := B.mat("f0cd7c", 0.9)
				B.mesh_inst(hat, B.round_cyl(0.19, 0.2, 0.025, 28), Vector3.ZERO, straw)
				B.sphere(hat, 0.105, Vector3(0, 0.02, 0), straw, Vector3(1, 0.95, 1), 22)
				B.cyl(hat, 0.107, 0.109, 0.03, Vector3(0, 0.03, 0), B.mat("e0705e", 0.8), Vector3.ZERO, 26)
				Nature.roses(hat, Vector3(0.09, 0.04, 0.06), 0.01, 1, 0.045, ["fff6e8"])
			else:
				Nature.roses(head, Vector3(0.13, 0.25, 0.17), 0.02, 1, 0.075, [["fff6e8", "f6cf6a", "c9a4e8"][pick]])
