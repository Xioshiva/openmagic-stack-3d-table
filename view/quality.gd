class_name Quality
extends RefCounted
## How much work the graphics card gets: a level for weak, middle and strong computers, or the player's own choice
## for each part of the picture.

const LEVELS: Array[String] = ["low", "medium", "high"]
## The level of whoever chose the parts themselves.
const OWN := "own"
## The parts, and what their steps are called, from the lightest on.
const STEPS := {
	"size": ["1600 x 900", "1920 x 1080", "2560 x 1440", "As large as the window"],
	"smooth": ["Quick", "Good", "Best"],
	"fur": ["None", "Thin", "Thick"],
	"shadows": ["None", "Simple", "Soft"],
	"light": ["Simple", "More lamps, and glow", "Everything"],
	"scenery": ["Less", "All of it"],
	"keywords": ["Nothing", "Small signs", "Signs, mist and light"],
	"limit": ["30", "60", "120", "As many as possible"],
}
## The step of each part, by level.
const PRESETS := {
	"low": {"size": 0, "smooth": 0, "fur": 0, "shadows": 1, "light": 0, "scenery": 0, "keywords": 1, "limit": 1},
	"medium": {"size": 1, "smooth": 1, "fur": 1, "shadows": 1, "light": 1, "scenery": 1, "keywords": 2, "limit": 1},
	"high": {"size": 2, "smooth": 1, "fur": 2, "shadows": 2, "light": 2, "scenery": 1, "keywords": 2, "limit": 1},
}
## So many dots of the 3D picture are drawn, whatever the size of the window. It is then stretched to fill the
## window. Words and buttons always stay sharp.
const DOTS: Array[float] = [1600 * 900.0, 1920 * 1080.0, 2560 * 1440.0, INF]
## The step of the size that a plain board has at least, and the table of the essential view.
const SHARP := 2
const READABLE := 1
const SHADOW_SIZES: Array[int] = [0, 1024, 4096]
## Pictures a second. A card game needs no more than 60, and the graphics card stays cool.
const LIMITS: Array[int] = [30, 60, 120, 0]
## Pictures a second while the player uses another window.
const AWAY := 30

## An environment with this mark is sharp as far as one sees. Others get soft in the distance on the highest level.
const CRISP := &"crisp"
const _GROUP := "quality"

## The steps that are used now, see PRESETS.
static var now: Dictionary = PRESETS.low
## Whether only a plain board is to be seen, see Plain. It is so little work that it can be sharp on every level.
static var plain := false
## Whether the table of the essential view is to be seen. Words on its cards have to be easy to read on every level. It can have
## that, because nobody sits around it.
static var essential := false
static var _away := false


## The steps of a level, or the player's own.
static func steps(level: String, own := {}) -> Dictionary:
	if level != OWN:
		return PRESETS.get(level, PRESETS.low)
	var out: Dictionary = PRESETS.low.duplicate()
	for part: String in out:
		if own.get(part) is int:
			out[part] = clampi(own[part], 0, STEPS[part].size() - 1)
	return out


## Sets everything as `wanted` says. `environment` is a copy of the look's.
static func use(wanted: Dictionary, environment: Environment, light: WorldEnvironment, viewport: Viewport) -> void:
	now = wanted
	# Every one of these goes over the whole picture again.
	environment.ssao_enabled = now.light >= 1 and not plain
	environment.ssil_enabled = now.light >= 2 and not plain and not essential
	environment.glow_enabled = now.light >= 1
	light.environment = environment
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if now.light >= 2 else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50, 300)

	# Far walls get a little soft, as in a photograph, so that the table stands out.
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = now.light >= 2 and not plain and not environment.has_meta(CRISP)
	lens.dof_blur_far_distance = 4.0
	lens.dof_blur_far_transition = 2.5
	lens.dof_blur_amount = 0.05
	light.camera_attributes = lens

	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][now.smooth]
	# This one also smooths thin, very bright edges, which the first cannot.
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if now.smooth >= 1 else Viewport.SCREEN_SPACE_AA_FXAA
	viewport.use_debanding = true
	# From how many pixels on a simpler shape may differ from the full one.
	viewport.mesh_lod_threshold = [4.0, 1.5, 1.0][now.smooth]
	# One lamp casts shadows, so it may have a big part of the atlas.
	viewport.positional_shadow_atlas_size = SHADOW_SIZES[now.shadows]
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	RenderingServer.positional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][now.shadows])
	if not viewport.has_meta("fits"):
		viewport.set_meta("fits", true)
		viewport.size_changed.connect(_fit.bind(viewport))
	_fit(viewport)
	be_away(_away)
	for node in viewport.get_tree().get_nodes_in_group(_GROUP):
		_show(node)


## Fewer pictures are enough for whoever looks somewhere else.
static func be_away(yes: bool) -> void:
	_away = yes
	Engine.max_fps = AWAY if yes else LIMITS[now.limit]


## Shows this only from a step of a part on, now and after every change: `Quality.only(lamp, "light", 1)`.
static func only(node: Node, part: String, from := 1) -> void:
	node.set_meta(_GROUP, [part, from])
	node.add_to_group(_GROUP)
	_show(node)


## Lets this lamp throw shadows, if there are any.
static func shades(lamp: Light3D) -> void:
	only(lamp, "shadows", 1)


static func _show(node: Node) -> void:
	var needs: Array = node.get_meta(_GROUP)
	var there: bool = now[needs[0]] >= needs[1]
	if needs[0] == "shadows":
		(node as Light3D).shadow_enabled = there
	else:
		node.set("visible", there)


## How much smaller than the window the 3D picture is drawn.
static func scale_for(window: Vector2, step: int) -> float:
	return clampf(sqrt(DOTS[step] / maxf(window.x * window.y, 1.0)), 0.25, 1.0)


static func _fit(viewport: Viewport) -> void:
	var size: Vector2 = viewport.get_window().size if viewport is Window else viewport.get_visible_rect().size
	var part := scale_for(size, maxi(now.size, SHARP if plain else READABLE if essential else 0))
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if part < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = part
