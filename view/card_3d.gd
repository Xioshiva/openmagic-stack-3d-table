class_name Card3D
extends Area3D
## One card on the table. It glides to `goal`, wherever it is told to lie, or flies there in a bow.

## It came down at the end of a flight.
signal landed

const WIDTH := 0.1
const HEIGHT := 0.14
const THICKNESS := 0.0012

const GLOW := {
	"none": Color(0, 0, 0, 0), "usable": Color("ffd76b"), "attack": Color("ff5b3d"), "block": Color("5bb8ff"), "hover": Color("fff4d0"),
	"mana": Color("7fe3d2"), "picked": Color("fffbe8"), "pays": Color("35e6ff"),
}

## How far the glow reaches beyond the card.
const HALO := 0.03
## The color of a number that is less than what is printed, as much, or more.
const TONES := {-1: Color("ff7d62"), 0: Color.WHITE, 1: Color("8df29b")}

static var _mesh: ArrayMesh
static var _halo_mesh: ArrayMesh
static var _halo_paint: ShaderMaterial
static var _aura_paint: ShaderMaterial
static var _edge_paint: ShaderMaterial
static var _badge_font: Font
static var _tap_sign: ImageTexture
static var _tap_edition := 0
static var _plate_paint: ShaderMaterial
static var _shade_paint: ShaderMaterial

var id := -1
## What the engine says about it. Empty for a card that nobody may see.
var data := {}
## How many equal cards lie in its heap on the battlefield, 0 below the top, or -1 anywhere else.
var in_heap := -1
## Where it belongs, in the world. The scale is its size.
var goal := Transform3D.IDENTITY:
	set(place):
		if goal != place:
			goal = place
			set_process(true)
## The table that it lies on.
var shape: TableShape
## Glides quicker, for cards in the hand that follow the camera.
var quick := false
## Held a little over the table, for the card under the mouse.
var raised := 0.0:
	set(high):
		if raised != high:
			raised = high
			set_process(true)
## Whether the mouse is on it. Then it says in words what letters or colours only hint at.
var pointed_at := false:
	set(now):
		if pointed_at != now:
			pointed_at = now
			write_again()
			if signs:
				signs.point(now)
var glow := "none"
var faded := false
## In one's own hand, which lies on the screen: the camera of HandView sees it then, and not the one over the table.
var on_screen := false:
	set(now):
		if on_screen != now:
			on_screen = now
			for part: GeometryInstance3D in [_body, _glow, _badge, _badge_end, _notes, _badge_plate, _notes_plate]:
				part.layers = HandView.LAYER if now else 1
			# It is nowhere near the lamp that seems to shine on it.
			_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if now else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
## Keeps its light while Veil darkens the table.
var spared := false:
	set(now):
		if spared == now:
			return
		spared = now
		for part: MeshInstance3D in [_body, _badge_plate, _notes_plate]:
			Veil.spare(part, now)
		if now and not _aura:
			_aura = _new_halo(_aura_paint)
		_show_glow()

var _body: MeshInstance3D
var _glow: MeshInstance3D
## The same light once more, above the darkness.
var _aura: MeshInstance3D
## How far around the table we look from, in radians. All words on cards can be read from there, see `turn_words`.
static var facing := 0.0
## From where we look, and how many pixels of the screen something takes that is one metre high and one metre away.
## Words on cards that are far away get larger by this, up to MOST times, so that they stay readable.
static var eye := Vector3.ZERO
static var pixels := 0.0
## How high, in pixels, the letters of the strength should at least be, and how high they are on a card of size 1, in metres.
const READABLE := 12.0
const LETTERS := 0.0157
const MOST := 1.9
## How much wider a plate is than its words.
const MARGIN := 0.01

var _badge: Label3D
## The rest of the strength, if it has another color than its beginning. Both are in the middle then, each beside the other.
var _badge_end: Label3D
var _notes: Label3D
var _badge_plate: MeshInstance3D
var _notes_plate: MeshInstance3D
var _shade: MeshInstance3D
var _zzz: Zzz
## Says that it will be tapped for what the player is about to cast.
var _taps: Sprite3D
## How it was written the last time: whether on the battlefield, its printed strength, how many lie there and what it gained.
var _write_like := [false, "", 1, PackedStringArray()]
## The keywords that it has, or had when it was last on the battlefield, as the bits of CardPowers.
var powers := 0
## What is to be seen of them, once it had any.
var signs: KeywordSigns
## What is written on it now: strength, color, notes, whether it is sick, whether it is a wide card.
var _written := []
var _tag: StackTag
var _bump := 0.0
var _hop := 0.03
var _raise := 0.0
## Whether everybody waited for it, see `enter`. Then it comes down hard, whatever it weighs.
var _grand := false
## How hard it comes down, from 0 to 1, and how much it still trembles from that.
var _weight := 0.0
var _tremble := 0.0
var _axis := Vector3.RIGHT
## Where it is, without what shakes it for a moment.
var _place := Transform3D.IDENTITY
## The flight: from 0 to 1, where it began, how long it takes and how high it goes.
var _flight := 1.0
var _from := Transform3D.IDENTITY
var _seconds := 0.4
var _bow := 0.1
var _wait := 0.0
## The blow: from 0 to 1, and how far it goes.
var _blow := 1.0
var _blow_by := Vector3.ZERO
## How high it rises on the way there.
var _blow_high := 0.0


func _init() -> void:
	if not _mesh:
		_mesh = _rounded(WIDTH, HEIGHT, 0.005, true)
		_halo_mesh = _halo()
		_halo_paint = _paint_of(HALO_CODE)
		_aura_paint = _halo_paint.duplicate()
		_aura_paint.set_shader_parameter("beside", true)
		_aura_paint.render_priority = Veil.PRIORITY
		_edge_paint = _paint_of(EDGE_CODE)
		number_font()
		_plate_paint = _paint_of(PLATE_CODE)
		_shade_paint = _soft_shade()
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	_body = MeshInstance3D.new()
	_body.mesh = _mesh
	_body.set_surface_override_material(2, _edge_paint)
	add_child(_body)
	_glow = _new_halo(_halo_paint)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, 0.003, HEIGHT)
	shape.shape = box
	add_child(shape)
	_badge = _label(Vector3(WIDTH / 2 - 0.016, THICKNESS + 0.0016, HEIGHT / 2 - 0.008), 56)
	_badge_end = _label(Vector3.ZERO, 56)
	_badge_end.reparent(_badge, false)
	_badge_end.rotation = Vector3.ZERO
	_notes = _label(Vector3(0, THICKNESS + 0.0016, -0.012), 40)
	_badge_plate = _plate_under(_badge)
	_notes_plate = _plate_under(_notes)
	# Its shadow on the cloth. Real shadows are too coarse for something this thin.
	_shade = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(WIDTH, HEIGHT) * 1.4
	_shade.mesh = quad
	_shade.material_override = _shade_paint
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.top_level = true
	_shade.hide()
	add_child(_shade)


func _new_halo(paint: ShaderMaterial) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = _halo_mesh
	out.material_override = paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.hide()
	add_child(out)
	return out


func _label(at: Vector3, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.rotation.x = -PI / 2
	label.position = at
	label.pixel_size = 0.0004
	label.font = _badge_font
	label.font_size = font_size
	label.outline_size = 0
	label.outline_modulate = Color("15121a")
	label.render_priority = 2
	label.outline_render_priority = 1
	label.shaded = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.double_sided = false
	add_child(label)
	return label


## A dark plate with a light border behind words, which makes them readable on every picture.
func _plate_under(label: Label3D) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	out.mesh = quad
	out.material_override = _plate_paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.position = Vector3(0, 0, -0.0008)
	out.rotation.x = PI / 2
	out.hide()
	label.add_child(out)
	return out


## Makes the plate as big as the words. They are measured with their font, because the label itself
## only knows its size in the next picture. `more` stands beside the words, in another label.
func _fit_plate(plate: MeshInstance3D, label: Label3D, more := "") -> void:
	plate.visible = label.text != ""
	if plate.visible:
		var words := _badge_font.get_multiline_string_size(label.text + more, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size) * label.pixel_size
		var size := Vector2(maxf(words.x + MARGIN, words.y * 0.9), words.y * 0.86)
		(plate.mesh as PlaneMesh).size = size
		plate.set_instance_shader_parameter("size", size)
		plate.set_instance_shader_parameter("border", label.modulate)


## How much larger words have to be on a card of this size that lies so far away.
static func enlarged(size: float, far: float) -> float:
	return clampf(READABLE * far / maxf(LETTERS * size * pixels, 0.001), 1.0, MOST) if pixels else 1.0


## Turns the words to where we look from, however the card lies, and keeps their plates inside its corner.
func turn_words() -> void:
	if on_screen or not (_badge.text or _notes.text) or global_basis.y.normalized().y < 0.95:
		return
	var size := global_basis.x.length()
	var upright := (Basis(Vector3.UP, facing) * Basis(Vector3.RIGHT, -PI / 2)).scaled(Vector3.ONE * size)
	var larger := enlarged(size, global_position.distance_to(eye))
	_badge.global_basis = upright * larger
	# Not wider than the card.
	_notes.global_basis = upright * clampf(WIDTH / maxf((_notes_plate.mesh as PlaneMesh).size.x, 0.001), 1.0, larger)
	if _badge.text:
		var half := (_badge_plate.mesh as PlaneMesh).size / 2
		var along := (_badge.basis.x * half.x).abs() + (_badge.basis.y * half.y).abs()
		_badge.position.x = WIDTH / 2 - along.x + 0.002
		_badge.position.z = (HEIGHT / 2 - along.z + 0.002) * (-1 if TableLayout.is_wide(data) else 1)


static func _paint_of(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var out := ShaderMaterial.new()
	out.shader = shader
	return out


## Two sheets: one below the card that reaches beyond it, and one on its face, where other cards in a hand do not hide all
## of its edge.
static func _halo() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sheet: Array in [[-0.0004, HALO], [THICKNESS + 0.0004, 0.0]]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at: Vector2 = corner * (Vector2(WIDTH, HEIGHT) / 2 + Vector2.ONE * sheet[1])
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x, sheet[0], at.y))
	return tool.commit()


## A line around the card, half on its edge and half beside it, and light that fades away from it. It breathes slowly.
## Line and light are at least so many pixels wide, however far away the card is, or nobody could see them from above.
const HALO_CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float pace = 2.2;
// Only what is beside the card
uniform bool beside = false;
varying vec2 at;
varying float on_face;
void vertex() { at = VERTEX.xz; on_face = step(0.0, VERTEX.y); }
void fragment() {
	vec2 beyond = abs(at) - vec2(0.05, 0.07) + 0.006;
	float far = length(max(beyond, 0.0)) + min(max(beyond.x, beyond.y), 0.0) - 0.006;
	float soft = max(fwidth(far), 0.0002);
	float wide = clamp(soft * 3.0, 0.0024, 0.009);
	float line = smoothstep(wide + soft, wide - soft, far);
	float reach = clamp(soft * 16.0, 0.016, 0.03);
	float light = pow(clamp(1.0 - (far - wide) / (reach - wide), 0.0, 1.0), 1.7);
	float inner = clamp(soft * 2.0, 0.0028, 0.0055);
	float edge = smoothstep(-inner - soft, -inner + soft, far) * smoothstep(soft, -soft, far);
	float breath = 0.88 + 0.12 * sin(TIME * pace + dot(NODE_POSITION_WORLD.xz, vec2(3.0)));
	ALBEDO = color.rgb * mix(1.15, 1.7, max(line, on_face)) * breath;
	ALPHA = clamp(mix(max(line, light * 0.8 * breath), edge, on_face), 0.0, 1.0) * color.a;
	if (beside) ALPHA *= 1.0 - on_face;
}"

## Paper, in as many layers as there are cards on the pile.
const EDGE_CODE := "
shader_type spatial;
uniform vec4 paper : source_color = vec4(0.72, 0.68, 0.6, 1.0);
varying float up;
varying vec2 along;
float chance(float n) { return fract(sin(n * 91.7) * 4375.5); }
void vertex() {
	up = VERTEX.y * length(MODEL_MATRIX[1].xyz) / length(MODEL_MATRIX[0].xyz);
	along = VERTEX.xz;
}
void fragment() {
	float layer = up / 0.0009;
	float blur = clamp(fwidth(layer) * 1.4, 0.0, 1.0);
	float gap = smoothstep(0.25, 0.0, abs(fract(layer) - 0.5) * -1.0 + 0.5);
	float tone = mix(0.82 + 0.3 * chance(floor(layer)), 0.97, blur);
	// Some cards stick out a little further than others. This can still be seen from far away.
	tone *= 0.8 + 0.34 * chance(floor(layer / 5.0) + 3.0) * smoothstep(1.2, 0.4, fwidth(layer) / 5.0);
	ALBEDO = paper.rgb * tone * mix(1.0 - 0.55 * gap, 0.86, blur);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}"

## Dark enamel with a thin border in the colour of the words.
const PLATE_CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled;
instance uniform vec2 size = vec2(0.03, 0.015);
instance uniform vec4 border : source_color = vec4(1.0);
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	float round = min(min(size.x, size.y) * 0.5, 0.0055);
	vec2 beyond = abs(at) - size * 0.5 + round;
	float far = length(max(beyond, 0.0)) + min(max(beyond.x, beyond.y), 0.0) - round;
	float soft = max(fwidth(far), 0.00005);
	float line = smoothstep(soft, -soft, abs(far + 0.0011) - 0.00045);
	vec3 inside = mix(vec3(0.02, 0.014, 0.03), vec3(0.055, 0.04, 0.075), clamp(0.5 - at.y / size.y, 0.0, 1.0));
	ALBEDO = mix(inside, border.rgb * 0.6, line * 0.75 * clamp(1.6 - soft * 1400.0, 0.0, 1.0));
	ALPHA = smoothstep(soft, -soft, far);
}"


## A dark patch in the shape of a card, with soft edges.
static func _soft_shade() -> ShaderMaterial:
	const SIZE := Vector2i(56, 78)
	var image := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for y in SIZE.y:
		for x in SIZE.x:
			var from_middle := (Vector2(x + 0.5, y + 0.5) - Vector2(SIZE) / 2).abs() / Vector2(SIZE) * 1.4 * Vector2(WIDTH, HEIGHT)
			var outside := (from_middle - Vector2(WIDTH, HEIGHT) / 2 + Vector2.ONE * 0.012).max(Vector2.ZERO).length()
			image.set_pixel(x, y, Color(0, 0, 0, pow(1 - smoothstep(0.0, 0.03, outside), 1.4)))
	var shader := Shader.new()
	shader.code = "
		shader_type spatial;
		render_mode unshaded, shadows_disabled, depth_draw_never;
		uniform sampler2D shape;
		instance uniform float strength = 0.6;
		void fragment() {
			ALBEDO = vec3(0.01, 0.005, 0.015);
			ALPHA = texture(shape, UV).a * strength;
		}"
	var out := ShaderMaterial.new()
	out.shader = shader
	out.set_shader_parameter("shape", ImageTexture.create_from_image(image))
	out.render_priority = -1
	return out


## Shows this front, or only the back if there is none.
func dress(front: Material, back: Material) -> void:
	_body.set_surface_override_material(0, front if front else back)
	_body.set_surface_override_material(1, back)


## Writes on the card what is different now: size, damage and counters. `count` is for equal cards on
## a pile: 0 for one below the top. `gained` is what it has now beyond what is printed on it, see Gained.
func write(card: Dictionary, on_battlefield: bool, printed_strength: String, count := 1, gained := PackedStringArray()) -> void:
	data = card
	_write_like = [on_battlefield, printed_strength, count, gained]
	if card and on_battlefield:
		powers = CardPowers.of(card)
	_show_signs(powers if card and on_battlefield and count > 0 else 0)
	if card.is_empty() or not on_battlefield or count == 0:
		_show_words([], "", false)
		return
	# The red number says how much damage there is, and the green one that there are counters, so those come last.
	var notes := Gained.few(Gained.sorted(gained) + Wording.notes(card, false), Gained.POINTED if pointed_at else Gained.AT_REST)
	# They lie over the type of the card, so that its picture can be seen, and under the mouse, where there are more, in the middle.
	_notes.position.z = -0.012 if notes.is_empty() else -0.002 if pointed_at else HEIGHT * 0.07
	if count > 1:
		notes.insert(0, "×%d" % count)
	var sick := Wording.has_summoning_sickness(card)
	# The letters above it say so already, and words would cover the picture of every new creature.
	if sick and (pointed_at or not Zzz.are_shown):
		notes.append("Summoning\nsickness")
	_show_words(Wording.shown_strength(card, printed_strength), "\n".join(notes), sick)


## For when the same card has to say something else, because of the mouse or an option.
func write_again() -> void:
	if data:
		write.callv([data] + _write_like)


## Writes this on a card in the hand, or nothing any more.
## With `above` they can be read while only the upper half of the card shows.
func mark(words: String, above := false) -> void:
	_show_words([], words, false)
	_notes.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, THICKNESS + 0.0016, -HEIGHT * 0.25 if above else -0.012))


## Every step of the game comes here for every card, and letters are slow to build. So only what is new is written.
## `strength` is from Wording.shown_strength.
func _show_words(strength: Array, notes: String, sick: bool) -> void:
	var now := [strength, notes, sick, TableLayout.is_wide(data)]
	if now == _written:
		return
	_written = now
	if sick and not _zzz:
		_zzz = Zzz.new()
		add_child(_zzz)
	if _zzz:
		_zzz.visible = sick
	_badge.text = strength[0][0] if strength else ""
	_badge.modulate = Color(TONES[strength[0][1] if strength else 0], 0.45 if faded else 1.0)
	_badge_end.text = strength[1][0] if strength.size() > 1 else ""
	_badge.offset.x = 0
	if _badge_end.text:
		_badge_end.modulate = Color(TONES[strength[1][1]], _badge.modulate.a)
		var wide := func(words: String) -> float: return _badge_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _badge.font_size).x
		_badge.offset.x = -wide.call(_badge_end.text) / 2
		_badge_end.offset.x = wide.call(_badge.text) / 2
	_notes.text = notes
	# Words need more room than "×3".
	_notes.font_size = 40 if _notes.text.length() < 5 else 30
	_notes.line_spacing = -8
	_fit_plate(_badge_plate, _badge, _badge_end.text)
	_fit_plate(_notes_plate, _notes)
	# Long ones get smaller, so that they don't reach over the cards beside it.
	var wide: float = (_notes_plate.mesh as PlaneMesh).size.x
	if wide > WIDTH:
		_notes.font_size = floori(_notes.font_size * (WIDTH - MARGIN) / (wide - MARGIN))
		_fit_plate(_notes_plate, _notes)
	turn_words()


func _show_signs(of: int) -> void:
	if of and not signs:
		signs = KeywordSigns.new()
		signs.fade(faded)
		add_child(signs)
		signs.point(pointed_at)
	if signs:
		signs.show_for(of)


## What is to be known of it while it is on the stack, see StackTag.
func tag(order: int, who: String, color: Color, fate: int, seen: float) -> void:
	if not _tag:
		_tag = StackTag.new()
		add_child(_tag)
	_tag.show()
	_tag.write(order, who, color, fate, seen, TableLayout.is_wide(data))


func untag() -> void:
	if _tag:
		_tag.hide()


## Only half there, for a card that phased out. It can still be read.
func fade(on: bool) -> void:
	if faded == on:
		return
	faded = on
	for part: GeometryInstance3D in [_body, _badge_plate, _notes_plate]:
		part.transparency = 0.68 if on else 0.0
	for words: Label3D in [_badge, _badge_end, _notes]:
		words.modulate.a = 0.45 if on else 1.0
	if signs:
		signs.fade(on)


func shine(how: String) -> void:
	if glow == how:
		return
	glow = how
	_show_glow()
	if how == "pays" and not _taps:
		_taps = _sign_for_tapping()
		add_child(_taps)
	if _taps:
		_taps.visible = how == "pays"


## At the corner where a pile of equal cards leaves something to be seen of each.
static func _sign_for_tapping() -> Sprite3D:
	if not _tap_sign or _tap_edition != Signs.edition:
		_tap_edition = Signs.edition
		var image := Signs.picture("T")
		image.generate_mipmaps()
		_tap_sign = ImageTexture.create_from_image(image)
	var out := Sprite3D.new()
	out.texture = _tap_sign
	out.axis = Vector3.AXIS_Y
	out.pixel_size = 0.026 / _tap_sign.get_width()
	out.position = Vector3(WIDTH / 2 - 0.012, THICKNESS + 0.0018, -HEIGHT / 2 + 0.012)
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.render_priority = 2
	out.double_sided = false
	return out


func _show_glow() -> void:
	for halo: MeshInstance3D in [_glow, _aura]:
		if not halo:
			continue
		halo.visible = glow != "none" and (halo == _glow or spared)
		if halo.visible:
			halo.set_instance_shader_parameter("color", GLOW[glow])
			halo.set_instance_shader_parameter("pace", 5.0 if glow in ["attack", "block", "picked", "pays"] else 2.2)


## A small hop, when something happens to it.
func bump(high := 0.03) -> void:
	if _bump > 0 and _hop > high:
		return
	_bump = 1.0
	_hop = high
	set_process(true)


## How heavy it is, from 0 to 1: a creature by its power, everything else is only paper. What flies comes down softly.
func weight() -> float:
	if _grand:
		return GRAND
	var power: Variant = data.now.power if data else null
	var out := clampf(0.12 + 0.88 * (power - 1) / 7.0, 0.12, 1.0) if power != null else 0.0
	return out * 0.35 if powers & CardPowers.FLYING else out


## The number font of this table: smooth from far away.
static func number_font() -> Font:
	if not _badge_font:
		var digits := Style.numbers()
		digits.base_font = digits.base_font.duplicate()
		digits.base_font.set("generate_mipmaps", true)
		_badge_font = digits
	return _badge_font


## Goes there at once.
func jump_to(place: Transform3D) -> void:
	goal = place
	_place = place
	_flight = 1.0
	global_transform = place
	_cast_shade()


## Flies to its goal in a bow and comes down with a little weight, instead of only gliding there.
func fly(wait := 0.0) -> void:
	set_process(true)
	var far := _place.origin.distance_to(goal.origin)
	_from = _place
	_flight = 0.0
	_wait = wait
	_grand = false
	_seconds = clampf(0.2 + far * 0.24, 0.24, 0.5)
	_bow = clampf(far * 0.16, 0.02, 0.13)
	# A creature hangs over its place for a moment, and then drops.
	_weight = weight() if _badge.text and lies() else 0.0
	if _weight > 0:
		_seconds = clampf(0.34 + far * 0.2, 0.36, 0.52) + 0.14 * _weight
		_bow = 0.07 + 0.09 * _weight


## A flight that it has just begun becomes an entrance, which takes so many seconds: it rises over its place, higher than
## anything else, and hangs there for a moment.
func enter(seconds: float) -> void:
	if not is_flying():
		_from = _place
		_flight = 0.0
		set_process(true)
	_grand = true
	_weight = GRAND
	_seconds = seconds
	_bow = 0.24


func is_flying() -> bool:
	return _flight < 1


## At the end of a flight, or not on one.
func arrives() -> bool:
	return _flight > 0.75


## Moves along with what it belongs to, which has moved and turned by this. `larger` is how much it grew.
func carry(by: Transform3D, turned: Basis, larger: float) -> void:
	if is_flying():
		return
	_place = Transform3D((turned * _place.basis).scaled(Vector3.ONE * larger), by * _place.origin)
	global_transform = _place


## Lies on the table or on a pile, not in a hand.
func lies() -> bool:
	return not on_screen and absf(goal.basis.y.normalized().y) > 0.95


## Strikes at something and comes back. A flight waits for it. What flies rises and comes down on it. Returns the
## time until it hits.
func strike(at: Vector3, wait := 0.0) -> float:
	set_process(true)
	_blow = -wait / BLOW
	_blow_high = 0.16 if powers & CardPowers.FLYING else 0.0
	var far := at - _place.origin
	_blow_by = far.limit_length(clampf(far.length() * 0.6, 0.04, 0.42)) + Vector3(0, 0.03, 0)
	if is_flying():
		_wait = maxf(_wait, wait + BLOW * 0.8)
	return wait + BLOW * HIT


## A flight that it is about to begin waits for so long, because something still happens to it here.
func hold(seconds: float) -> void:
	if is_flying():
		_wait = maxf(_wait, seconds)


## Which part of the flight of something heavy is over when it drops, and how heavy somebody is for whom all have waited.
const HANGS := 0.74
const GRAND := 0.85
## How long a blow takes, and which part of it is over when it hits.
const BLOW := 0.55
const HIT := 0.4


## Where the blow has taken it: always up, also while it draws back, because the cloth is right below.
func _blown() -> Vector3:
	var out := _blow_by * _reach(_blow)
	out.y = absf(out.y)
	if _blow_high > 0 and _blow > 0 and _blow < HIT:
		out.y += sin(_blow / HIT * PI) * _blow_high
	return out


## How far the blow has gone: back a little, forward quickly, and home again.
static func _reach(t: float) -> float:
	if t <= 0 or t >= 1:
		return 0.0
	if t < 0.24:
		return -0.14 * sin(t / 0.24 * PI / 2)
	if t < HIT:
		return lerpf(-0.14, 1.0, pow((t - 0.24) / (HIT - 0.24), 2))
	return pow(1 - (t - HIT) / (1 - HIT), 2.2)


## Most cards lie still, and then this is not called: whatever moves a card wakes it up.
func _process(delta: float) -> void:
	if not _move(delta):
		set_process(is_flying())
		return
	global_transform = _place.translated(Vector3(0, sin(_bump * PI) * _hop + _raise, 0) + _blown())
	if _tremble > 0:
		var how := _tremble * _tremble * sin((1 - _tremble) * 22) * 0.16 * _weight
		global_basis = Basis(_axis, how) * global_basis
		global_position.y += absf(how) * HEIGHT * 0.5 * _place.basis.x.length()
	_cast_shade()
	turn_words()


## Moves the card on. Returns whether anything changed.
func _move(delta: float) -> bool:
	var was_still := _bump == 0 and _blow >= 1 and _raise == raised and _tremble == 0
	_tremble = move_toward(_tremble, 0, delta * 1.9)
	_bump = move_toward(_bump, 0, delta * 3)
	_blow = move_toward(_blow, 1, delta / BLOW)
	_raise = lerpf(_raise, raised, 1 - exp(-16 * delta)) if absf(_raise - raised) > 0.0002 else raised
	if _wait > 0:
		_wait -= delta
		return not was_still
	if _flight < 1:
		_flight = minf(1, _flight + delta / _seconds)
		if _weight > 0:
			_drop()
		else:
			_place = _from.interpolate_with(goal, smoothstep(0, 1, _flight))
			# The highest point comes late, so that it falls faster than it rose.
			_place.origin.y += _bow * sin(PI * pow(_flight, 1.4))
		if _flight >= 1:
			_place = goal
			if _weight > 0:
				_thud()
			landed.emit()
		return true
	if _place.is_equal_approx(goal):
		return not was_still
	_place = _place.interpolate_with(goal, 1 - exp(-(22.0 if quick else 13.0) * delta))
	return true


## The flight of something heavy: up over its place, where it seems bigger, and down with speed.
func _drop() -> void:
	var over := minf(_flight / HANGS, 1)
	_place = _from.interpolate_with(goal, smoothstep(0, 1, over))
	var up := 1 - pow(1 - over, 3)
	if _flight > HANGS:
		up = 1 - pow((_flight - HANGS) / (1 - HANGS), 2.5)
	_place.origin.y = lerpf(_place.origin.y, goal.origin.y, over) + _bow * up
	_place.basis = Basis(_axis, -0.22 * up * over) * _place.basis.scaled_local(Vector3.ONE * (1 + 0.16 * up * over))


## It hit the table: it trembles, and the cards around it jump.
func _thud() -> void:
	_tremble = 1.0
	_axis = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	for other in get_parent().get_children():
		if other is Card3D and other != self and other.lies() and not other.is_flying():
			var far: float = other.goal.origin.distance_to(goal.origin)
			var reach := 0.2 + 0.5 * _weight
			if far < reach:
				other.bump(0.028 * _weight * (1 - far / reach) + 0.002)


## The higher the card, the wider and weaker its shadow.
func _cast_shade() -> void:
	var up := global_position.y - Look.TABLE_HEIGHT
	var over := Vector2(global_position.x, global_position.z)
	_shade.visible = visible and up < 0.35 and up > 0 and over.length() < (shape.edge(over.angle()) if shape else Look.HALF) - 0.05 and absf(global_basis.y.normalized().y) > 0.6
	if not _shade.visible:
		return
	var size := global_basis.x.length()
	var flat := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
	# What hovers shows it by how far its shadow is away.
	var beside := up * (0.55 if powers & CardPowers.FLYING and lies() else 0.12)
	_shade.global_transform = Transform3D(Basis(Vector3.UP.cross(flat), Vector3.UP, flat).scaled(Vector3.ONE * size * (1 + up * 1.6)), Vector3(global_position.x + beside, Look.TABLE_HEIGHT + 0.0006, global_position.z + beside))
	_shade.set_instance_shader_parameter("strength", (0.2 if faded else 0.62) * exp(-up * 9))


## A flat card with round corners. Surfaces: front, back and edge, or only a front.
static func _rounded(width: float, height: float, radius: float, solid: bool) -> ArrayMesh:
	var outline := PackedVector2Array()
	for corner in 4:
		var towards: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][corner]
		var center := Vector2(width / 2 - radius, height / 2 - radius) * towards
		for i in 6:
			outline.append(center + Vector2.from_angle(corner * PI / 2 + i * PI / 10) * radius)
	var out := ArrayMesh.new()
	var count := outline.size()
	for face in (2 if solid else 1):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var y := THICKNESS if face == 0 else 0.0
		for i in range(1, count - 1):
			# Godot draws the side from which the corners run clockwise.
			var corners := [0, i, i + 1] if face == 0 else [0, i + 1, i]
			for c: int in corners:
				var p := outline[c]
				var u := p.x / width + 0.5
				tool.set_normal(Vector3.UP if face == 0 else Vector3.DOWN)
				tool.set_tangent(Plane(1, 0, 0, 1))
				tool.set_uv(Vector2(u if face == 0 else 1 - u, p.y / height + 0.5))
				tool.add_vertex(Vector3(p.x, y, p.y))
		tool.commit(out)
	if solid:
		var edge := SurfaceTool.new()
		edge.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in count:
			var a := outline[i]
			var b := outline[(i + 1) % count]
			var normal := Vector3((a.y - b.y), 0, (b.x - a.x)).normalized() * -1
			for v: Vector3 in [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, THICKNESS, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, THICKNESS, b.y), Vector3(a.x, THICKNESS, a.y)]:
				edge.set_normal(normal)
				edge.add_vertex(v)
		edge.commit(out)
	return out
