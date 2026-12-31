class_name Quality
extends RefCounted
## How fine the picture is, from weak to strong computers.

const LEVELS: Array[String] = ["low", "medium", "high"]
## Things that belong to these groups are only there from that level on.
const FROM_MEDIUM := "from_medium"
const FROM_HIGH := "from_high"
## With "low", the 3D picture has at most this many rows. The words on the screen stay sharp.
const LOW_ROWS := 800.0

static var level := "high"


## Sets everything for one of LEVELS. `light` gets a copy of the look's environment.
static func use(wanted: String, environment: Environment, light: WorldEnvironment, viewport: Viewport) -> void:
	level = wanted if wanted in LEVELS else "high"
	var medium := level != "low"
	var high := level == "high"

	environment.ssao_enabled = medium
	environment.ssil_enabled = high
	environment.glow_enabled = medium
	light.environment = environment
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if high else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50, 300)

	# Far walls get a little soft, as in a photograph, so that the table stands out.
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = high
	lens.dof_blur_far_distance = 4.0
	lens.dof_blur_far_transition = 2.5
	lens.dof_blur_amount = 0.05
	light.camera_attributes = lens

	viewport.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_2X if medium else Viewport.MSAA_DISABLED
	# This one also smooths thin, very bright edges, which the first cannot.
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if medium else Viewport.SCREEN_SPACE_AA_FXAA
	viewport.use_debanding = true
	# From how many pixels on a simpler shape may differ from the full one.
	viewport.mesh_lod_threshold = 1.0 if high else 1.5 if medium else 4.0
	# One lamp casts shadows, so it may have a big part of the atlas.
	viewport.positional_shadow_atlas_size = 4096 if high else 2048
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	RenderingServer.positional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if high else RenderingServer.SHADOW_QUALITY_SOFT_LOW if medium else RenderingServer.SHADOW_QUALITY_HARD)
	if not viewport.has_meta("fits"):
		viewport.set_meta("fits", true)
		viewport.size_changed.connect(_fit.bind(viewport))
	_fit(viewport)
	for name in [FROM_MEDIUM, FROM_HIGH]:
		for node in viewport.get_tree().get_nodes_in_group(name):
			_show(node, name)


## Shows this only from a level on, now and after every change.
static func only(node: Node, from: String) -> void:
	node.add_to_group(from)
	_show(node, from)


static func _show(node: Node, from: String) -> void:
	node.set("visible", level == "high" or (level == "medium" and from == FROM_MEDIUM))


static func _fit(viewport: Viewport) -> void:
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level == "low" else Viewport.SCALING_3D_MODE_BILINEAR
	var rows: float = viewport.get_window().size.y if viewport is Window else viewport.get_visible_rect().size.y
	viewport.scaling_3d_scale = clampf(LOW_ROWS / maxf(rows, 1), 0.4, 1.0) if level == "low" else 1.0
