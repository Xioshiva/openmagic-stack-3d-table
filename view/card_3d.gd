class_name Card3D
extends Area3D
## One card on the table. It glides to `goal`, wherever it is told to lie.

const WIDTH := 0.1
const HEIGHT := 0.14
const THICKNESS := 0.0012

const GLOW := {
	"none": Color(0, 0, 0, 0), "usable": Color("ffd76b"), "attack": Color("ff5b3d"), "block": Color("5bb8ff"), "hover": Color("fff4d0"),
}

static var _mesh: ArrayMesh
static var _rim: ArrayMesh
static var _rims := {}
static var _edge_material: StandardMaterial3D
static var _badge_font: SystemFont

var id := -1
## What the engine says about it. Empty for a card that nobody may see.
var data := {}
## Where it belongs, in the world. The scale is its size.
var goal := Transform3D.IDENTITY
## Glides quicker, for cards in the hand that follow the camera.
var quick := false
## How high it flies on the way, set when it changes places.
var lift := 0.0
var glow := "none"

var _body: MeshInstance3D
var _glow: MeshInstance3D
var _badge: Label3D
var _notes: Label3D
var _bump := 0.0


func _init() -> void:
	if not _mesh:
		_mesh = _rounded(WIDTH, HEIGHT, 0.005, true)
		_rim = _rounded(WIDTH + 0.007, HEIGHT + 0.007, 0.008, false)
		_edge_material = StandardMaterial3D.new()
		_edge_material.albedo_color = Color("a89f8f")
		_badge_font = SystemFont.new()
		_badge_font.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "serif"])
		_badge_font.font_weight = 700
		_badge_font.generate_mipmaps = true
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	_body = MeshInstance3D.new()
	_body.mesh = _mesh
	_body.set_surface_override_material(2, _edge_material)
	add_child(_body)
	_glow = MeshInstance3D.new()
	_glow.mesh = _rim
	_glow.position.y = -0.0004
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.hide()
	add_child(_glow)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, 0.003, HEIGHT)
	shape.shape = box
	add_child(shape)
	_badge = _label(Vector3(WIDTH / 2 - 0.016, THICKNESS + 0.0012, HEIGHT / 2 - 0.008), 66)
	_notes = _label(Vector3(0, THICKNESS + 0.0012, -0.012), 40)


func _label(at: Vector3, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.rotation.x = -PI / 2
	label.position = at
	label.pixel_size = 0.0004
	label.font = _badge_font
	label.font_size = font_size
	label.outline_size = 22
	label.outline_modulate = Color("15121a")
	label.render_priority = 2
	label.outline_render_priority = 1
	label.shaded = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.double_sided = false
	add_child(label)
	return label


## Shows this front, or only the back if there is none.
func dress(front: Material, back: Material) -> void:
	_body.set_surface_override_material(0, front if front else back)
	_body.set_surface_override_material(1, back)


## Writes on the card what is different now: size, damage and counters. `count` is for equal cards on
## a pile: 0 for one below the top.
func write(card: Dictionary, on_battlefield: bool, printed_strength: String, count := 1) -> void:
	data = card
	_badge.text = ""
	_notes.text = ""
	if card.is_empty() or not on_battlefield or count == 0:
		return
	var strength := Wording.strength(card)
	_badge.text = strength
	var hurt: int = card.damage
	_badge.modulate = Color("ff8a70") if hurt else Color.WHITE if strength == printed_strength else Color("9df0a8")
	var notes := PackedStringArray()
	if count > 1:
		notes.append("×%d" % count)
	if hurt:
		notes.append("%d damage" % hurt)
	for kind: String in card.counters:
		if kind != "loyalty":
			notes.append("%d × %s" % [card.counters[kind], kind])
	if card.sick and "creature" in card.now.types and "haste" not in card.now.keywords:
		notes.append("z z z")
	_notes.text = "\n".join(notes)


func shine(how: String) -> void:
	if glow == how:
		return
	glow = how
	_glow.visible = how != "none"
	if how != "none":
		if not _rims.has(how):
			var paint := StandardMaterial3D.new()
			paint.albedo_color = GLOW[how]
			paint.emission_enabled = true
			paint.emission = GLOW[how]
			paint.emission_energy_multiplier = 1.6
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_rims[how] = paint
		_glow.material_override = _rims[how]


## A small hop, when something happens to it.
func bump() -> void:
	_bump = 1.0


## Goes there at once.
func jump_to(place: Transform3D) -> void:
	goal = place
	global_transform = place


func _process(delta: float) -> void:
	var weight := 1 - exp(-(22.0 if quick else 9.0) * delta)
	lift = lerpf(lift, 0.0, 1 - exp(-5 * delta))
	_bump = move_toward(_bump, 0, delta * 3)
	var place := goal
	place.origin.y += lift + sin(_bump * PI) * 0.03
	if global_transform.is_equal_approx(place):
		return
	global_transform = global_transform.interpolate_with(place, weight)
	if (_badge.text or _notes.text) and global_basis.y.normalized().y > 0.95:
		# Numbers stay readable from our seat, however the card lies.
		var upright := Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * global_basis.x.length())
		_badge.global_basis = upright
		_notes.global_basis = upright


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
