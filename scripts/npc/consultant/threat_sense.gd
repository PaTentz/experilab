class_name ThreatSense
extends Node
## An eye for your attacks, for someone who isn't a fighter: the Consultant flinches with it (a child
## node; add one with ThreatSense.attach). Enemies have Reflexes for this.
## It asks the player's ThreatReader what's pointed at its host, and when a threat it
## watches starts it rolls once (read_chance); if that roll passes, after read_time it
## emits `seen`, if the threat is still there. The host decides whether it can do
## something about it right now; if it did, it calls acted(), which starts read_cooldown.
## The knobs live on the host, as exports the Lab tunes:
##   reads_attacks (bool), read_time (s), read_chance (0..1), read_cooldown (s).

signal seen(kind: int, travel: Vector3)   ## a watched threat (ThreatReader bit) is on, travelling this way (flat, from you to it)

var kinds := 0          ## which ThreatReader bits it watches
var reacts := 0         ## times its host acted on a read (tests, recording)
var last_kind := 0      ## the threat it last acted on

var _host: Node3D
var _reader: ThreatReader
var _prev := 0
var _due := {}          ## bit -> seconds until it may react to that threat
var _cd := 0.0
var _tag: Label3D
var _tag_flash := 0.0


## Give `host` an eye for the `kinds` of threat; `on_seen(kind, travel)` handles them.
static func attach(host: Node3D, watch: int, on_seen: Callable) -> ThreatSense:
	var s := ThreatSense.new()
	s.name = "ThreatSense"
	s.kinds = watch
	s.seen.connect(on_seen)
	host.add_child(s)
	return s


func _ready() -> void:
	_host = get_parent() as Node3D


## The host did something about the threat: start the cooldown.
func acted() -> void:
	_cd = _knob("read_cooldown", 2.5)
	_due.clear()
	reacts += 1
	_tag_flash = 0.5
	Telemetry.log_event("attack_read", {"enemy": str(_host.get("kind") if _host.get("kind") != null else _host.name),
		"threat": ThreatReader.NAMES.get(last_kind, "?")})


func _physics_process(delta: float) -> void:
	_cd -= delta
	if not is_instance_valid(_reader):
		_reader = ThreatReader.find(get_tree())
	var on := _reader != null and _reader.enabled and bool(_knob("reads_attacks", true)) and Combat.is_alive(_host)
	var now := _reader.read(_host) & kinds if on else 0
	_show(on, now, delta)
	if not on:
		_prev = 0
		_due.clear()
		return
	var started := now & ~_prev
	_prev = now
	if started != 0:
		var chance := float(_knob("read_chance", 0.5))
		for b: int in ThreatReader.NAMES:
			if started & b and randf() < chance:
				_due[b] = float(_knob("read_time", 0.25))
	for b: int in _due.keys():
		if not now & b:   # gone before it could react
			_due.erase(b)
			continue
		_due[b] = float(_due[b]) - delta
		if _due[b] <= 0.0 and _cd <= 0.0:
			last_kind = b
			seen.emit(b, _reader.travel_dir(_host))
			if _cd > 0.0:   # its host acted
				break


func _knob(prop: String, fallback: Variant) -> Variant:
	var v: Variant = _host.get(prop)
	return fallback if v == null else v


## Lab > Threat reader > show_reads: a tag over the host with what it sees you doing.
func _show(on: bool, now: int, delta: float) -> void:
	var want := on and _reader.show_reads
	if not want:
		if _tag != null:
			_tag.queue_free()
			_tag = null
		return
	if _tag == null:
		_tag = Label3D.new()
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.no_depth_test = true
		_tag.fixed_size = true
		_tag.pixel_size = 0.004
		_tag.font_size = 22
		_tag.outline_size = 6
		_host.add_child(_tag)
	var c := Combat.hit_capsule(_host)
	_tag.global_position = (c[1] as Vector3) + Vector3.UP * (float(c[2]) + 0.5)
	_tag_flash = maxf(_tag_flash - delta, 0.0)
	var words := " ".join(ThreatReader.names_of(now))
	if _cd > 0.0:
		words += "  (%.1f)" % _cd
	_tag.text = words
	_tag.modulate = Color(1.0, 0.55, 0.2) if _tag_flash > 0.0 else Color(0.85, 0.95, 1.0)
