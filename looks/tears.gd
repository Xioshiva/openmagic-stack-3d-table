class_name Tears
extends Node3D
## Tears that well up below the eyes, hang there for a moment and fall on the table. A TableCharacter moves them on.

const MOST := 6
## How long a tear grows at the eye, and how fast it falls then, much slower than a real one, so that it can be seen.
const GROWS := 0.45
const FALLS := 2.4
## How long it lies flat where it fell.
const LIES := 0.3
const SIZE := 0.0125

static var _mesh: Mesh
static var _water: StandardMaterial3D

var _drops: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _eyes: Array[int] = []
var _next := 0.0
var _side := 0


func _init() -> void:
	# A tear falls straight down, however the head turns.
	top_level = true
	if not _mesh:
		_mesh = Shapes.turned([Vector2(0, -0.9), Vector2(0.45, -0.8), Vector2(0.82, -0.42), Vector2(0.88, 0), Vector2(0.68, 0.5), Vector2(0.34, 1.1), Vector2(0.1, 1.7), Vector2(0, 2)], 16)
		_water = StandardMaterial3D.new()
		_water.albedo_color = Color("8fd2ff")
		_water.roughness = 0.05
		_water.metallic_specular = 0.9
		_water.emission_enabled = true
		_water.emission = Color("4fa8e8")
		_water.emission_energy_multiplier = 0.35
	for i in MOST:
		var drop := MeshInstance3D.new()
		drop.mesh = _mesh
		drop.material_override = _water
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.layers = 2
		drop.visible = false
		add_child(drop)
		_drops.append(drop)
		_ages.append(INF)
		_eyes.append(0)


## Moves them on. `eyes` are the places below the eyes, in the world, and `pause` is how many seconds lie between two
## tears, or INF for no more of them.
func step(delta: float, eyes: Array[Vector3], pause: float) -> void:
	_next = minf(_next - delta, pause) if pause < INF else INF
	if _next <= 0 and eyes:
		_next = pause * randf_range(0.7, 1.3)
		_side = (_side + 1) % eyes.size()
		var free := _ages.find(INF)
		if free >= 0:
			_ages[free] = 0.0
			_eyes[free] = _side
	for i in MOST:
		if _ages[i] == INF:
			continue
		_ages[i] += delta
		var drop := _drops[i]
		if _ages[i] <= GROWS and eyes:
			drop.visible = true
			drop.position = eyes[_eyes[i] % eyes.size()]
			drop.scale = Vector3.ONE * SIZE * maxf(smoothstep(0, GROWS, _ages[i]), 0.01)
			drop.set_meta("from", drop.position.y)
			continue
		var fallen := FALLS * pow(_ages[i] - GROWS, 2) / 2
		var high := maxf(drop.get_meta("from", 0.0) - Look.TABLE_HEIGHT - 0.003, 0)
		if fallen < high:
			drop.position.y = Look.TABLE_HEIGHT + 0.003 + high - fallen
			continue
		var lies := (_ages[i] - GROWS - sqrt(2 * high / FALLS)) / LIES
		drop.position.y = Look.TABLE_HEIGHT + 0.003
		drop.scale = Vector3(1 + lies, 0.12, 1 + lies) * SIZE * maxf(1 - lies * 0.6, 0.01)
		if lies >= 1:
			drop.visible = false
			_ages[i] = INF


## Whether one is still on its way.
func are_falling() -> bool:
	return _ages.any(func(age: float) -> bool: return age != INF)
