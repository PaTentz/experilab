class_name ComicLook
extends Node
## The drawn comic (docs/comic_look.md): the whole game as a comic. Flat paint, solid black shadows, thick ink lines. It's a part of the autoload Look (Look.comic); Run says
## which place is up (use()). Who does what:
##   ComicPieces     what is drawn by hand: enemies, your hands, body and weapons, what the Pit and the Blade's hall are made of (assets/materials/comic/, assets/models/comic/)
##   ComicWorld      everything else: its own material, in flat paint (assets/shaders/comic/world/, written from the game's shaders by tools/comic/writer)
##   ComicEffects    slashes, sparks, glints, health, blood on the ground, the HUD's bars
##   ComicWounds     the blood that stays: wounds on who you hurt, blood on your sword and on you
##   screen.gdshaderinc   the last pass over the whole picture: flat light, shadows, lines
## Enemies made for the comic from the start (docs/comic_enemies.md) wear their paint always: only the last pass is new for them.

signal changed   ## it went on or off

@export var comic_look := true:   ## the whole game drawn like a comic: thick black lines, flat colours, solid shadows; enemies, your hands and weapons, the Pit, the Blade's hall and VERTIGO. Off: it looks as it did before (then the pixel look is there again)
	set(v):
		comic_look = v
		_sync()
@export var drawn_arena := true:   ## the Blade's hall in the comic: arches, swords, the sewn ones on its walls and his face in the floor. Off: the same hall as bare black rock with long cracks
	set(v):
		if v == drawn_arena:   # (the Lab sets them all in every place)
			return
		drawn_arena = v
		pieces.drawn_arena = v
		if on and is_inside_tree():
			world.fit_all(get_tree().root)   # (what its walls are made of)
			_put_screen()
@export var comic_blood := true:   ## who you hurt bleeds in the comic, and it stays till the try ends: wounds where you hit them, blood on your sword, on you, on the floor and the walls. Off: no blood out of them
	set(v):
		if v == comic_blood:   # (the Lab sets them all in every place)
			return
		comic_blood = v
		_show_blood()
@export_range(0.0, 3.0, 0.05) var comic_blood_amount := 1.0   ## how much blood flies out of who you hurt in the comic (1 = normal, 2 = double, 0 = none). The wounds on them stay as they are
@export_range(0.0, 3.0, 0.05) var comic_punch_splash := 1.0   ## how big the drawn splash of blood is that bursts out round your fist when a punch lands (1 = normal, 2 = double, 0 = none). The drops that fly out stay as they are
@export_range(0.0, 3.0, 0.05) var comic_cut_spray := 1.0   ## how long the drawn spray of blood is that flies along your cut when your sword opens somebody (1 = normal, 2 = double, 0 = none). The drops that fly out stay as they are

@export_range(0.0, 3.0, 0.05) var comic_line_you := 1.0:   ## how thick the black line is round you, your weapons, your hook and your slash (1 = normal, 2 = double, 0 = none). It grows outwards; the strokes drawn inside them stay as they are
	set(v):
		if v == comic_line_you:   # (the Lab sets them all in every place)
			return
		comic_line_you = v
		_draw_lines()
@export_range(0.0, 3.0, 0.05) var comic_line_enemies := 1.0:   ## how thick the black line is round enemies, bosses, their bodies, their slashes and VERTIGO's people (1 = normal, 2 = double, 0 = none). It grows outwards; the strokes drawn inside them stay as they are
	set(v):
		if v == comic_line_enemies:   # (the Lab sets them all in every place)
			return
		comic_line_enemies = v
		_draw_lines()
@export_range(0.0, 3.0, 0.05) var comic_line_flying := 1.0:   ## how thick the black line is round what flies: shots, theirs and yours, the splash and the spray of blood, sparks, spent shells, the health that flies to you (1 = normal, 2 = double, 0 = none)
	set(v):
		if v == comic_line_flying:   # (the Lab sets them all in every place)
			return
		comic_line_flying = v
		_draw_lines()
@export_range(0.0, 3.0, 0.05) var comic_line_places := 1.0:   ## how thick the black line is round the place itself: houses, walls, floors, pillars, trees (1 = normal, 2 = double, 0 = none). In VERTIGO also round what is painted on the walls: windows, signs. The cracks and strokes drawn on them stay as they are
	set(v):
		if v == comic_line_places:   # (the Lab sets them all in every place)
			return
		comic_line_places = v
		_draw_lines()

var lab_section := "Comic look"   ## its section in the Lab (F1)
var lab_tab := "World"            ## the Lab tab that section sits in

const SCREEN := "res://assets/materials/comic/screen.tres"               ## how dark a place is, its shadows, the lines: a place with one of its own says so (ModeInfo.comic_screen)
const SCREEN_ARENA := "res://assets/materials/comic/screen_arena.tres"   ## where the hall says itself what colour each spot is
const SCREEN_BARE := "res://assets/materials/comic/screen_bare.tres"     ## ...and his other hall, bare rock

static var on := false      ## it's what you see now
static var _the_one: ComicLook

var pieces := ComicPieces.new()
var effects := ComicEffects.new()
var world := ComicWorld.new()
var wounds := ComicWounds.new()
var _info: ModeInfo         # what is played now (null: the menu)
var _screen: MeshInstance3D # what draws the last pass


func _init() -> void:
	name = "Comic"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 40   # (after whatever changes its colour in this frame)
	_the_one = self
	world.pieces = pieces
	world.effects = effects
	pieces.world = world
	effects.world = world
	LabKnobs.join(self)


func _ready() -> void:
	add_child(wounds)
	set_process(false)
	_sync()


func lab_needs() -> Dictionary:
	return {"drawn_arena": {comic_look = [true]}, "comic_blood": {comic_look = [true]}, "comic_blood_amount": {comic_look = [true], comic_blood = [true]},
		"comic_punch_splash": {comic_look = [true], comic_blood = [true]}, "comic_cut_spray": {comic_look = [true], comic_blood = [true]},
		"comic_line_you": {comic_look = [true]}, "comic_line_enemies": {comic_look = [true]}, "comic_line_flying": {comic_look = [true]}, "comic_line_places": {comic_look = [true]}}


## This place is up.
func use(info: ModeInfo) -> void:
	var another := info != _info
	_info = info
	world.city = info != null and info.comic_city
	wounds.clean()
	if on:
		world.new_place(another)
		effects.warm()   # (who came by no door, by the Lab say)
		_put_screen()


func _sync() -> void:
	if comic_look == on or not is_inside_tree():
		return
	on = comic_look
	if on:
		Look.pixels.stands_back = true   # (the pixel look paints the same things)
		get_tree().node_added.connect(_came)
		RenderingServer.frame_pre_draw.connect(effects.before_picture)
		world.put_on(get_tree().root)
	else:
		get_tree().node_added.disconnect(_came)
		RenderingServer.frame_pre_draw.disconnect(effects.before_picture)
		Look.pixels.read_ahead()   # (before the shaders get their own words back: what's read right after that would clean them up on the wrong core)
		world.take_off(get_tree().root)
		for f in get_tree().get_nodes_in_group("fighters"):   # (they wear the game's own shapes again: ready to be cut)
			BodyCutter.warm(f)
		Look.pixels.stands_back = false   # (only now: it paints what the game has there)
	_put_screen()
	_show_blood()
	set_process(on)
	changed.emit()


func _show_blood() -> void:
	if wounds.is_inside_tree():
		wounds.show_them(bleeds())
		Fx.blood.show_whole_try(Bleeding.stays())


## Blood that stays is on now.
static func bleeds() -> bool:
	return on and _the_one.comic_blood


## What the last pass over the picture is told now: how dark this place is, how thick the lines are (null: the comic is off).
static func last_pass() -> ShaderMaterial:
	return _the_one._screen.material_override as ShaderMaterial if _the_one != null and _the_one._screen != null else null


# The last pass, over everything the camera sees.
func _put_screen() -> void:
	if not on:
		if _screen != null:
			remove_child(_screen)   # (at once: switched on again in the same frame, there's one, with its name)
			_screen.queue_free()
			_screen = null
		return
	if _screen == null:
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		_screen = MeshInstance3D.new()
		_screen.name = "LastPass"
		_screen.mesh = q
		_screen.custom_aabb = AABB(Vector3.ONE * -50000.0, Vector3.ONE * 100000.0)   # (it's never out of sight)
		_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_screen.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_screen)
	var path := SCREEN
	if _info != null and _info.comic_dark:
		path = SCREEN_ARENA if drawn_arena else SCREEN_BARE
	elif _info != null and _info.comic_screen != "":
		path = _info.comic_screen
	_screen.material_override = BackgroundReader.here(path) as ShaderMaterial
	_draw_lines()


# The black line round everything: each group has its own (assets/shaders/comic/kind.gdshaderinc says who is in which).
func _draw_lines() -> void:
	if _screen == null:
		return
	_say(&"lines", Vector4(comic_line_you, comic_line_enemies, comic_line_flying, comic_line_places))
	var at := rings([comic_line_you, comic_line_enemies, comic_line_flying, comic_line_places])
	_say(&"rings", Vector4(at[0], at[1], at[2], at[3]))
	_say(&"more_rings", Vector2(at[4], at[5]))
	effects.draw_lines([comic_line_places, comic_line_you, comic_line_enemies, comic_line_flying])


# How far from something the last pass has to look for a line this thick (and this, and this): the fewer, the faster.
static func rings(thick: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for t in thick:
		for at: float in [t, minf(t, 1.0)]:
			if at > 0.0 and not out.has(at):
				out.append(at)
	out.sort()
	for i in range(out.size() - 1, 0, -1):
		if out[i - 1] >= 1.0 and out[i] - out[i - 1] > 1.0:
			out.insert(i, (out[i] + out[i - 1]) * 0.5)
	out.append_array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	return out.slice(0, 6)


func _say(what: StringName, v: Variant) -> void:
	(_screen.material_override as ShaderMaterial).set_shader_parameter(what, v)


func _process(_delta: float) -> void:
	world.each_frame()
	_say(&"burning", world.burning())
	if _info != null and _info.comic_dark and drawn_arena:
		_say(&"wall_there", pieces.hall_wall_there())


# Something new (sparks, a cut half, an enemy): it's dressed before it's first seen, once whoever made it is done with it.
func _came(n: Node) -> void:
	if ComicWorld.is_ours(n):
		_fit.call_deferred(n)
	elif n is Fighter:
		wounds.meet(n as Fighter)


func _fit(n: Variant) -> void:   # (Variant: it can be gone by then)
	if on and is_instance_valid(n) and (n as Node).is_inside_tree():
		world.fit(n as Node)


## Something in the world got another material or another shape: is there a drawn one for it?
static func fit(n: Node) -> void:
	if on:
		_the_one.world.fit(n, true)


## This got a shape that isn't drawn (a torn-open body): it wears what the game put on it.
static func undraw(m: MeshInstance3D) -> void:
	if _the_one != null:
		_the_one.pieces.undraw(m)


## `m` was made like `from` or cut out of it: its wounds are on it too, and it's still whose it was (PixelLook.part_of says so).
static func part_of(m: MeshInstance3D, from: MeshInstance3D) -> void:
	if _the_one != null:
		m.set_meta(ComicWorld.WHOSE, ComicWorld.whose_is(from))
		_the_one.wounds.part_of(m, from)


## What this is made of without the comic. (What makes a material of its own out of it asks: a body that burns away, a strip of hide.)
static func own(m: Material) -> Material:
	return _the_one.pieces.own_of(m) if _the_one != null else m


## What the drawings of this place's fight need from the disk: read ahead, while you're at its door.
static func warm(info: ModeInfo) -> void:
	if _the_one != null and _the_one.comic_look:
		_the_one.pieces.warm(info)
		if info.comic_city:
			_the_one.world.expect_city()
		_the_one.effects.warm()


## One of these comes into the fight later: its drawings are read ahead. (It has none, or the comic is off: nothing happens.)
static func expect(who: PackedScene) -> void:
	if on and who != null:
		_the_one.pieces.expect(who)


## Is this shape of the game never seen now, because the comic has its own for it?
static func redraws(mesh: Mesh) -> bool:
	return on and ComicPieces.redraws(mesh)
