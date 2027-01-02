class_name HandView
extends CanvasLayer
## One's own hand. It lies on the screen and not on the table, so it is as large in every view: half below the lower edge
## at rest, and whole and larger while the mouse is there. The cards are the same as everywhere else, so they can fly to
## the table and back. But a camera of their own sees them, so that nothing is ever before them, and so that they are as
## sharp as the window, however few dots the picture of the table has.

## What this camera sees and the one over the table does not, see Card3D.on_screen.
const LAYER := 1 << 19
## How high a card is, as a part of the height of the screen: at rest, while the hand is up, and under the mouse.
const REST := 0.26
const UP := 0.36
const POINTED := 0.47
## No card gets higher than this, however large the player wants them.
const MOST := 0.62
## How much of the screen's height the hand takes at rest, and the most that the table leaves free for it.
const SHOWS := 0.125
const MOST_SHOWS := 0.14
## Between the cards and the lower edge, in pixels.
const MARGIN := 6.0
## How large the player can have the hand.
const LEAST := 0.7
const LARGEST := 1.5
## How much of the screen the camera shows, from the lower edge up.
const PART := 0.66
## How far from the camera the cards are, and how much nearer each is than the one before, in metres.
const DISTANCE := 0.8
const STEP := 0.003
## How long the hand stays up after the mouse left it, in seconds.
const STAYS := 0.12

var view: TableView
## The hand that lies open, from the left to the right.
var cards: Array[Card3D] = []
## One's own cards, while the hand of somebody else is open. They wait below the edge.
var waiting: Array[Card3D] = []
var is_up := false
## The question is about cards in the hand, so it stays up.
var asked_for := false
## Keeps its light while Veil darkens the table, because something in it can be chosen.
var spared := true

var _fan: Fan
var _covered := 0.0
var _stays := 0.0
var _light := 1.0
var _picture := SubViewport.new()
var _camera := Camera3D.new()
var _sheet := TextureRect.new()
## Where the camera of the table was, and its angle, in the last picture.
var _from := Transform3D.IDENTITY
var _angle := 0.0


## How so many cards lie on a screen of this size. All lengths are in pixels. What shows of each card keeps its place when
## the hand goes up, so the card under the mouse stays the same one.
class Fan:
	const WIDE := Card3D.WIDTH / Card3D.HEIGHT
	var screen: Vector2
	var count: int
	var size: float
	## How high cards are, see above.
	var rest: float
	var up: float
	var pointed: float
	var shows: float
	## Where the hand may lie, where it begins, and how far it is from one card to the next.
	var left := TableLayout.PLATE
	var right: float
	var first: float
	var spacing: float

	## `covered` is how much the question hides at the right.
	func _init(on_screen: Vector2, how_many: int, how_large := 1.0, covered := TableLayout.QUESTION) -> void:
		screen = on_screen
		count = how_many
		size = clampf(how_large, LEAST, LARGEST)
		# As words and buttons: what is beside the hand is as wide on every screen that is not wider than usual.
		var high := minf(screen.y, screen.x / CameraRig.WIDE)
		rest = REST * size * high
		pointed = minf(POINTED * size, MOST) * high
		up = minf(UP * size * high, pointed)
		shows = minf(SHOWS * size, MOST_SHOWS) * high
		# A very narrow window has no room for both.
		right = maxf(screen.x - covered, left + up * WIDE * 2.5)
		spacing = minf(rest * WIDE * 0.94, (right - left - up * WIDE) / maxf(count - 1, 1))
		var reach := (spacing * (count - 1) + up * WIDE) / 2
		first = clampf(screen.x / 2, left + reach, maxf(left + reach, right - reach)) - reach

	## What belongs to the hand while it is up, or at rest.
	func area(while_up: bool) -> Rect2:
		var high := up + MARGIN if while_up else shows
		var wide := spacing * (count - 1) + (up if while_up else rest) * WIDE
		return Rect2(first, screen.y - high, wide, high + 1).grow_individual(8, 4, 8, 0)

	## The card of which something shows here.
	func at(x: float) -> int:
		return clampi(floori((x - first) / spacing), 0, count - 1)

	## Where a card is: its middle, how far it leans, and how high it is.
	func spot(index: int, while_up: bool, under_mouse := false) -> Transform2D:
		if under_mouse:
			var half := pointed * WIDE / 2
			var middle := first + index * spacing + minf(spacing if index < count - 1 else INF, up * WIDE) / 2
			return _spot(0, pointed, Vector2(clampf(middle, left + half, maxf(left + half, right - half)), screen.y - MARGIN - pointed / 2))
		var from_middle := index - (count - 1) / 2.0
		var lean := from_middle * minf(0.03, 0.25 / count) * (0.35 if while_up else 1.0)
		var high := up if while_up else rest
		var y := screen.y - MARGIN - up / 2 if while_up else screen.y - shows + rest / 2
		return _spot(lean, high, Vector2(first + index * spacing + high * WIDE / 2, y + absf(from_middle * lean) * spacing * 0.35))

	static func _spot(lean: float, high: float, at_point: Vector2) -> Transform2D:
		return Transform2D(lean, Vector2.ONE * high, 0, at_point)


func _init(for_view: TableView) -> void:
	view = for_view
	# Below all words and buttons, and above the dark corners of the picture.
	layer = 0


func _ready() -> void:
	_picture.transparent_bg = true
	_picture.gui_disable_input = true
	_picture.positional_shadow_atlas_size = 0
	_camera.cull_mask = LAYER
	# The same light as over the table, without anything that goes over the whole picture again.
	var light := view.look.environment()
	light.background_mode = Environment.BG_CLEAR_COLOR
	for effect: String in ["glow_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "sdfgi_enabled", "fog_enabled", "volumetric_fog_enabled"]:
		light.set(effect, false)
	_camera.environment = light
	_picture.add_child(_camera)
	add_child(_picture)
	_sheet.texture = _picture.get_texture()
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The edges of the cards are mixed with black in there already.
	var paint := CanvasItemMaterial.new()
	paint.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_sheet.material = paint
	add_child(_sheet)
	view.rig.camera.cull_mask &= ~LAYER


## These cards are in the hand now.
func hold(open: Array[Card3D], others: Array[Card3D]) -> void:
	cards = open
	waiting = others


## The place of everything in the hand, as large as the player wants it.
func fan() -> Fan:
	var screen := view.get_viewport().get_visible_rect().size
	var size := clampf(view.game.settings.get("hand", 1.0), LEAST, LARGEST)
	var covered := view.hud.covered_at_right()
	if not _fan or _fan.screen != screen or _fan.count != cards.size() or _fan.size != size or _covered != covered:
		_covered = covered
		_fan = Fan.new(screen, cards.size(), size, covered)
	return _fan


## Whether this point of the screen belongs to the hand now.
func holds(point: Vector2) -> bool:
	return not cards.is_empty() and not view.filming and fan().area(is_up).has_point(point)


## Whether a card that is let go here leaves the hand.
func lets_go(point: Vector2) -> bool:
	return not holds(point) and point.y < fan().screen.y - fan().shows


## Where the mouse finds this card, whether the hand is up or not.
func point_of(card: Card3D) -> Vector2:
	return Vector2(fan().first + (cards.find(card) + 0.5) * fan().spacing, fan().screen.y - fan().shows / 2)


func card_at(point: Vector2) -> Card3D:
	return cards[fan().at(point.x)] if holds(point) else null


## Moves the hand along with the camera of the table, and up or down. Comes after that camera and before the cards.
func follow(delta: float) -> void:
	_decide(delta)
	# A hand that is up is read, also in the dark.
	_light = move_toward(_light, 1.0 if spared or is_up else 1.0 - view.darkness(), delta / Veil.FADES)
	_sheet.modulate = Color(_light, _light, _light)
	var table := view.rig.camera
	var now := table.global_transform
	var wider := tan(deg_to_rad(table.fov) / 2) / tan(deg_to_rad(_angle) / 2) if _angle else 1.0
	if _angle and (now != _from or wider != 1):
		# The view may widen as well, and then what is at the same distance looks smaller.
		var by := now * Transform3D(Basis.from_scale(Vector3(wider, wider, 1)), Vector3.ZERO) * _from.affine_inverse()
		var turned := now.basis * _from.basis.inverse()
		for card: Card3D in cards + waiting:
			card.carry(by, turned, wider)
	_from = now
	_angle = table.fov
	var window := Vector2(view.get_window().size)
	var dots := Vector2i(maxi(int(window.x), 1), maxi(ceili(window.y * PART), 1))
	if _picture.size != dots:
		_picture.size = dots
	var part := dots.y / maxf(window.y, 1)
	var high := 2 * table.near * tan(deg_to_rad(table.fov) / 2)
	_camera.set_frustum(high * part, Vector2(0, -high * (1 - part) / 2), table.near, DISTANCE * 2)
	_camera.global_transform = now
	var smooth := Viewport.MSAA_4X if Quality.now.smooth >= 1 else Viewport.MSAA_2X
	if _picture.msaa_3d != smooth:
		_picture.msaa_3d = smooth
	var screen := view.get_viewport().get_visible_rect().size
	_sheet.position = Vector2(0, screen.y * (1 - part))
	_sheet.size = Vector2(screen.x, screen.y * part)
	# Without cards there is nothing to draw.
	_sheet.visible = view.is_visible_in_tree() and not (cards.is_empty() and waiting.is_empty())


func _decide(delta: float) -> void:
	var input := view._input
	_stays -= delta
	if cards.is_empty() or view.filming or is_instance_valid(input.aiming):
		is_up = false
	elif view.dragged():
		is_up = holds(input.at)
	elif asked_for:
		is_up = true
	elif input.chosen_by_keys():
		is_up = is_instance_valid(input.hovered) and input.hovered in cards
	elif holds(input.at) and input.can_point():
		is_up = true
		_stays = STAYS
	elif _stays <= 0:
		is_up = false


## Where this card of the hand belongs now, in the world.
func place_of(card: Card3D, under_mouse: bool) -> Transform3D:
	var index := cards.find(card)
	if index >= 0:
		return _before_camera(fan().spot(index, is_up, under_mouse and is_up), DISTANCE - STEP * (cards.size() + 4 if under_mouse and is_up else index))
	return _before_camera(Transform2D(0, Vector2.ONE * fan().rest, 0, Vector2(fan().screen.x / 2, fan().screen.y + fan().rest)), DISTANCE)


## The same for a card that the mouse holds over the hand.
func place_under(point: Vector2) -> Transform3D:
	return _before_camera(Transform2D(0, Vector2.ONE * fan().up, 0, point), DISTANCE - STEP * (cards.size() + 4))


func _before_camera(spot: Transform2D, far: float) -> Transform3D:
	var camera := view.rig.camera
	return camera.global_transform * before(spot, far, fan().screen, camera.fov)


## A card that covers this spot of the screen, so far away from a camera with this angle, in the camera's own space.
static func before(spot: Transform2D, far: float, screen: Vector2, angle: float) -> Transform3D:
	var pixel := 2 * far * tan(deg_to_rad(angle) / 2) / screen.y
	var at := (spot.origin - screen / 2) * pixel
	var facing_us := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	return Transform3D((Basis(Vector3.BACK, -spot.get_rotation()) * facing_us).scaled(Vector3.ONE * spot.get_scale().y * pixel / Card3D.HEIGHT), Vector3(at.x, -at.y, -far))
