class_name PixelLook
extends Node
## The pixel look (docs/pixel_look.md): everything painted is in big pixels, as in old games; the light on it, the shapes and how things move
## stay smooth. It is on only in places painted for it: those with a PaintedSet in their ModeInfo (so far the Blade's fight, and three of the Pit's). Everywhere else, and
## with the switch off, the game draws what it always did. It's a part of the autoload Look (Look.pixels); Run asks for it with use().
## Who does what:
##   the shaders             ask `pixel_look` themselves (assets/shaders/pixels.gdshaderinc)
##   PixelWorld              puts the painted materials on what has them, and pixels on plain materials, ribbons and decals; who burns red does it in his drawing
##   HideStrips              the long torn strips of hide on a body (its HideStrip markers)
##   Wounds                  who you hurt bleeds, and it stays: on them, your sword, your hands, the ground (Blood)
##   PixelHud, PixelMenus    the HUD, the menus

signal changed   ## it went on or off, or what's red in it

const HANDS := "res://resources/pixels/hands.tres"   ## your arms and what they hold: the same in every place

@export var pixel_look := true:   ## everything in big pixels, as in old games: walls, bodies, weapons, blood, explosions, the HUD and the menus. Light, shapes, movement and the crosshair stay smooth. So far in the Blade's fight, and in the Pit with Rawhide, the Headsman or the Family Reunion. Off: it looks as it did before
	set(v):
		pixel_look = v
		_sync()
@export var painted_red := true:   ## who burns red (you can only dodge that) turns red in his own drawing: his black lines, ribs and stitches stay. Off: a plain red light lies over all of him, as in the old look
	set(v):
		painted_red = v
		if is_inside_tree():
			changed.emit()
@export var strips_of_hide := true:   ## long torn strips of his own hide fly behind the Blade as he moves, and fall off him with his hide. Off: he has none
	set(v):
		strips_of_hide = v
		_show_strips()
@export var pixel_blood := true:   ## who you hurt bleeds, and it stays till the try ends: on them, your sword, your hands, the floor and the walls. Off: no blood out of them
	set(v):
		pixel_blood = v
		_show_blood()
@export_range(0.0, 3.0, 0.05) var blood_amount := 1.0   ## how much blood flies out of who you hurt (1 = normal, 2 = double, 0 = none). The cuts on them stay as they are

var lab_section := "Pixel look"   ## its section in the Lab (F1)
var lab_tab := "World"            ## the Lab tab that section sits in

static var on := false      ## it's what you see now
var stands_back := false:   ## the drawn comic is on (ComicLook): it draws the same things its own way
	set(v):
		stands_back = v
		_sync()
static var _the_one: PixelLook
static var _kept: Array[PaintedSet] = []   # the last ones used: closing the game frees this node before the pieces of a body that wear them, and Godot takes that for an error

var world := PixelWorld.new()
var wounds := Wounds.new()
var hud := PixelHud.new()
var menus := PixelMenus.new()
var _place: WeakRef         # the place you're in, if it's painted
var _set: PaintedSet        # ... and what is painted for it
var _shown: PaintedSet      # the one that's on now (null: none)


func _init() -> void:
	name = "Pixels"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 40   # (after every fighter: his red goes out in the same frame as FighterFeel says so. HideStrips come after it)
	_the_one = self
	LabKnobs.join(self)


func _ready() -> void:
	add_child(wounds)
	get_tree().root.size_changed.connect(func() -> void: menus.make_room(float(get_tree().root.content_scale_size.y)))
	set_process(false)
	_sync()


func lab_needs() -> Dictionary:
	var here := {"Comic look/comic_look": [false]}
	var out := {"pixel_look": here}
	for of: String in ["painted_red", "strips_of_hide", "pixel_blood"]:
		out[of] = here.merged({pixel_look = [true]})
	out["blood_amount"] = here.merged({pixel_look = [true], pixel_blood = [true]})
	return out


## This place is up: `painting`, the file of its PaintedSet ("" = it has none).
func use(place: Node, painting: String) -> void:
	_set = BackgroundReader.now(painting) as PaintedSet if painting != "" else null
	_place = weakref(place) if _set != null else null
	if _set != null:
		place.tree_exiting.connect(_left.bind(place.get_instance_id()), CONNECT_ONE_SHOT)
	for s: Node in get_tree().get_nodes_in_group(&"hide_strips"):   # (what fell off somebody in the try before; who's here now gets their own)
		s.queue_free()
	_sync()
	wounds.clean()
	Fx.blood.clear()   # (a hit can still land while the screen goes black)


# (A fight that starts over has a new place up in the same moment: then nothing changes.)
func _left(id: int) -> void:
	var p := _place.get_ref() as Node if _place != null else null
	if p != null and p.get_instance_id() == id:
		_place = null
		_set = null
		_sync.call_deferred()


## What it paints here is in memory from now on.
func read_ahead() -> void:
	if _set != null and pixel_look:
		_kept = [_set, BackgroundReader.here(HANDS) as PaintedSet]


func _sync() -> void:
	var want: PaintedSet = _set if pixel_look and not stands_back else null
	if want == _shown or not is_inside_tree():
		return
	if _shown != null:
		_turn(false)
	_shown = want
	if want != null:
		_kept = [want, BackgroundReader.here(HANDS) as PaintedSet]
		world.learn(_kept)
		wounds.learn(_kept)
		_turn(true)
	changed.emit()


func _turn(want: bool) -> void:
	on = want
	RenderingServer.global_shader_parameter_set(&"pixel_look", want)
	RenderingServer.decals_set_filter(RenderingServer.DECAL_FILTER_NEAREST if want else ProjectSettings.get_setting("rendering/textures/decals/filter") as RenderingServer.DecalFilter)
	if want:
		get_tree().node_added.connect(_came)
	else:
		get_tree().node_added.disconnect(_came)
	world.show_all(get_tree().root, want)
	if not want:
		WeaponModel.set_in_front(WeaponModel.in_front, get_tree())   # (switched in the Lab meanwhile: the materials that just came back don't know)
	_show_blood()
	_show_strips()
	hud.show_on((_place.get_ref() as Node).get_parent() if want else null)
	menus.show_all(get_tree(), want)
	set_process(want)


func _show_blood() -> void:
	if wounds.is_inside_tree():
		wounds.show_them(bleeds())
		Fx.blood.show_whole_try(Bleeding.stays())


func _show_strips() -> void:
	if not is_inside_tree():
		return
	var want := on and strips_of_hide
	for s: Node in get_tree().get_nodes_in_group(&"hide_strips"):
		(s as HideStrips).show_them(want)
	if want:
		for f: Node in get_tree().root.find_children("*", "Fighter", true, false):
			_hang_strips(f)


# Its strips of hide, if it has any (HideStrip). They lie beside the place, not in it: a floor that breaks takes along what lies in it.
func _hang_strips(f: Variant) -> void:   # (Variant: it can be gone by then)
	if not (on and strips_of_hide) or not is_instance_valid(f) or not (f as Node).is_inside_tree():
		return
	for s: Node in get_tree().get_nodes_in_group(&"hide_strips"):
		if (s as HideStrips).who == f and not s.is_queued_for_deletion():
			return
	var strips := HideStrips.of(f as Fighter)
	if strips != null:
		(_place.get_ref() as Node).get_parent().add_child(strips)
		strips.show_them(true)


## Blood that stays is on now.
static func bleeds() -> bool:
	return on and _the_one.pixel_blood


## Does this turn red in its own drawing when it burns?
static func burns_painted(m: MeshInstance3D) -> bool:
	return on and _the_one.painted_red and _the_one.world.is_body(m)


func _process(_delta: float) -> void:
	world.each_frame(painted_red)
	hud.each_frame()


# Something new (sparks, a cut half, a page of a menu): it gets the look before it's first seen, once whoever made it is done with it.
func _came(n: Node) -> void:
	if n is GeometryInstance3D or n is Decal or n is Control:
		_fit.call_deferred(n)
	elif n is Fighter:
		wounds.meet(n as Fighter)
		_hang_strips.call_deferred(n)


func _fit(n: Variant) -> void:   # (Variant: it can be gone by then)
	if not on or not is_instance_valid(n) or not (n as Node).is_inside_tree():
		return
	if n is Control:
		hud.fit(n as Control)
		menus.fit(n as Control)
	else:
		world.fit(n as Node)


## Something in the world got another material: is there a painted one for it (or a drawn one)?
static func fit(n: Node) -> void:
	if on:
		_the_one.world.fit(n)
	else:
		ComicLook.fit(n)


## What this is made of without the look. (What makes a material of its own out of it asks: a body that burns away, a strip of hide.)
static func own(m: Material) -> Material:
	return _the_one.world.own_of(m) if on else ComicLook.own(m)


## This got another shape, and wears what it's made of: it's painted as `shape` is, now or when the look comes on.
static func paint_as(m: MeshInstance3D, shape: Mesh) -> void:
	ComicLook.undraw(m)
	if _the_one != null:
		_the_one.world.paint_as(m, shape)


## `m` was made like `from` or cut out of it, and wears the same: it stays painted as that one, its wounds too, also when the look is off by now and comes
## on again later. `of`: which surface of `from` each of its own was (none given: the same ones).
static func part_of(m: MeshInstance3D, from: MeshInstance3D, of := []) -> void:
	ComicLook.part_of(m, from)
	if _the_one != null and not on:   # (on: it wears the painted ones already)
		_the_one.world.part_of(m, from, of)


## `copy` was made out of `from`: it's painted as that one is.
static func copied(from: Material, copy: Material) -> void:
	if _the_one != null:
		_the_one.world.copies[copy] = from
