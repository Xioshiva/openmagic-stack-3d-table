class_name Airship
extends Node3D
## A small wooden ship that hangs from a striped balloon. It looks along +Z.

const CLOTH := "
shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float around = atan(at.x, at.y) / 6.2831853 * 12.0;
	float stripe = smoothstep(-0.04, 0.04, abs(fract(around * 0.5) - 0.5) - 0.25);
	float seam = smoothstep(0.03, 0.0, abs(fract(around) - 0.5) - 0.46);
	vec3 color = mix(vec3(0.62, 0.05, 0.07), vec3(0.93, 0.80, 0.52), stripe);
	float band = smoothstep(0.004, 0.003, abs(abs(at.z) - 0.055));
	ALBEDO = mix(color * mix(0.7, 1.0, seam), vec3(0.75, 0.48, 0.16), band);
	// The burner lights it from below.
	EMISSION = ALBEDO * (0.10 + 0.55 * smoothstep(0.0, -0.05, at.y) * smoothstep(0.10, 0.0, abs(at.z)) * (0.8 + 0.2 * sin(TIME * 11.0)));
	ROUGHNESS = 0.75;
}"

var _screw := Node3D.new()


func _init() -> void:
	var wood := Realm._matte(Color("7a4a26"), 0.7)
	var dark := Realm._matte(Color("3d2415"), 0.8)
	var brass := Look._brass()
	var balloon := Node3D.new()
	balloon.position.y = 0.085
	add_child(balloon)
	_add(Shapes.loft([[-0.155, 0, 0.002, 0.002], [-0.14, 0, 0.020, 0.020], [-0.10, 0, 0.044, 0.044], [-0.04, 0, 0.060, 0.060], [0.03, 0, 0.062, 0.062], [0.09, 0, 0.050, 0.050], [0.13, 0, 0.028, 0.028], [0.15, 0, 0.002, 0.002]], 36), Calm.shader(CLOTH), balloon)
	for i in 3:
		var fin := _box(Vector3(0.0025, 0.046, 0.045), Realm._matte(Color("a51c22")), balloon)
		var turned := Basis(Vector3.BACK, i * PI / 2 - PI / 2)
		fin.transform = Transform3D(turned, turned * Vector3(0, 0.038, 0) + Vector3(0, 0, -0.125))
	# The hull, open at the top, with a deck
	_add(Shapes.loft([[-0.088, 0.010, 0.012, 0.012], [-0.08, 0.004, 0.022, 0.020], [-0.03, -0.002, 0.030, 0.026], [0.03, -0.002, 0.029, 0.025], [0.07, 0.004, 0.016, 0.018], [0.10, 0.013, 0.002, 0.006]], 24), wood, self, Vector3(0, -0.012, 0))
	_box(Vector3(0.050, 0.004, 0.125), dark, self).position = Vector3(0, 0.011, -0.008)
	_box(Vector3(0.036, 0.022, 0.032), wood, self).position = Vector3(0, 0.022, -0.055)
	_box(Vector3(0.042, 0.004, 0.038), dark, self).position = Vector3(0, 0.034, -0.055)
	for side: int in [-1, 1]:
		_box(Vector3(0.0025, 0.004, 0.13), brass, self).position = Vector3(side * 0.028, 0.017, -0.006)
		for z: float in [-0.06, -0.02, 0.02, 0.055]:
			var rope := _box(Vector3(0.0012, 0.052, 0.0012), dark, self)
			rope.position = Vector3(side * 0.031, 0.038, z)
			rope.rotation.z = side * 0.14
		var pane := _box(Vector3(0.001, 0.008, 0.012), Whale._light(Color("ffc86a")), self)
		pane.position = Vector3(side * 0.0185, 0.023, -0.055)
	_screw.position = Vector3(0, -0.004, -0.108)
	add_child(_screw)
	for i in 4:
		var turned := Basis(Vector3.BACK, i * PI / 2)
		_box(Vector3(0.010, 0.032, 0.0015), brass, _screw).transform = Transform3D(turned * Basis(Vector3.UP, 0.5), turned * Vector3(0, 0.018, 0))
	for z: float in [0.098, -0.078]:
		_add(Realm._ball(0.0052), Whale._light(Color("ffdc8a")), self, Vector3(0, 0.028 if z < 0 else 0.012, z + 0.006 * signf(z)))
	var light := OmniLight3D.new()
	light.light_color = Color("ffb050")
	light.omni_range = 0.5
	light.light_energy = 0.35
	light.position = Vector3(0, 0.04, 0.02)
	Quality.only(light, "light")
	Calm.lamp(light)
	add_child(light)


func _add(mesh: Mesh, paint: Material, to: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var out := Look._shape(to, mesh, paint, at)
	out.layers = 2
	return out


func _box(size: Vector3, paint: Material, to: Node3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, paint, to)


func _process(delta: float) -> void:
	_screw.rotate_z(delta * 9 * Calm.pace)
