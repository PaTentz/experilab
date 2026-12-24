class_name NetFrame
extends RefCounted
## Where a player is and what they're doing, as it goes over the wire about 30 times a second: of(player) packs yours into
## bytes, unpack() turns a friend's back into the frame NetTracks keeps and RemotePlayer.place() draws.

const SIZE := 33         ## bytes (and 12 more with a rope out)
const NO_WEAPON := 255   ## the weapon number while your hands are empty (a loadout with nothing in it)


## Your player now, as sent.
static func of(p: Player, mode: int) -> PackedByteArray:
	var fl := flags_of(p)
	var rope: Variant = p.grapple.rope_end() if p.grapple != null and p.grapple.is_busy() else null
	var look := ThirdPersonBody.look_of(p)
	return pack(mode, p.global_position, look.x, look.y, fl[0], fl[1],
		(NO_WEAPON if p.arsenal.bare() else p.arsenal.weapon) if p.gun != null else 0, rope, Items.number_of(p.items.busy()) if p.items != null else 0, p.health / maxf(p.max_health, 1.0),
		p.gun.reload_progress if p.gun != null and p.gun.reloading else -1.0)


## How your player moves now, as flags: [RemotePlayer's F_*, its G_*].
static func flags_of(p: Player) -> Array:
	var f := 0
	if p.is_low():
		f |= RemotePlayer.F_LOW
	if p.sliding:
		f |= RemotePlayer.F_SLIDE
	if p.is_on_floor():
		f |= RemotePlayer.F_FLOOR
	if p.abilities != null:   # (each move says what friends see of it: a wall run, a dash)
		for a: Ability in p.abilities.all():
			f |= a.net_flags()
	var held := p.held_handler()   # (what it's doing: aiming, charging, guarding)
	if held != null and held.aim_amount_now() > 0.5:
		f |= RemotePlayer.F_AIM
	var g := 0
	if held != null and held.charging_now():
		g |= RemotePlayer.G_CHARGE
	if held != null and held.guarding_now():
		g |= RemotePlayer.G_GUARD
	if p.sprinting:
		g |= RemotePlayer.G_SPRINT
	if p.mantle.active():
		g |= RemotePlayer.G_MANTLE
	if p.slam.active():
		g |= RemotePlayer.G_SLAM
	if p.grapple.carries_you():
		g |= RemotePlayer.G_PULLED
	if Net.death.dead:   # (online in the hub: dead, coming back soon; nobody can hit you)
		g |= RemotePlayer.G_DEAD
	elif p.health <= 0.0:
		g |= RemotePlayer.G_DOWN
	if Net.death.protected():
		g |= RemotePlayer.G_SAFE
	if p.stagger_left > 0.0:
		g |= RemotePlayer.G_STAGGER
	if p.conditions != null:   # (what friends see on you: burning, wet...)
		g |= p.conditions.net_bits() << RemotePlayer.G_COND_SHIFT
	return [f, g]


## Your clock, the mode you are in, where you are and look, how you move (flags_of), what you hold, where your grapple rope ends
## (or null), the item you're using (Items.number_of: 0 = none), your health (0..1: partners see it) and how far through a reload
## you are (0..1; -1: not reloading).
static func pack(mode: int, pos: Vector3, yaw: float, pitch: float, flags: int, flags2 := 0, weapon := 0, rope: Variant = null, item := 0, health := 1.0, reload := -1.0) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_double(NetTracks.now())
	out.put_u16(mode)
	out.put_float(pos.x)
	out.put_float(pos.y)
	out.put_float(pos.z)
	out.put_u16(int(wrapf(yaw, 0.0, TAU) / TAU * 65535.0))
	out.put_half(pitch)
	var has_rope := rope is Vector3
	out.put_u8((flags | RemotePlayer.F_ROPE) if has_rope else (flags & ~RemotePlayer.F_ROPE))
	out.put_u16(flags2)
	out.put_u8(weapon)
	out.put_u8(item)
	out.put_u8(clampi(int(round(health * 255.0)), 0, 255))
	out.put_u8(0 if reload < 0.0 else 1 + clampi(int(round(reload * 254.0)), 0, 254))   # (0: not reloading)
	if has_rope:
		out.put_float((rope as Vector3).x)
		out.put_float((rope as Vector3).y)
		out.put_float((rope as Vector3).z)
	return out.data_array


## Bytes -> [sender time, pos, yaw, pitch, mode, flags, flags2, weapon, rope or null, item, health 0..1, reload 0..1 or -1];
## [] if they don't read right.
static func unpack(bytes: PackedByteArray) -> Array:
	if bytes.size() != SIZE and bytes.size() != SIZE + 12:
		return []
	var input := StreamPeerBuffer.new()
	input.data_array = bytes
	var sent := input.get_double()
	var mode := input.get_u16()
	var pos := Vector3(input.get_float(), input.get_float(), input.get_float())
	var yaw := input.get_u16() / 65535.0 * TAU
	var pitch := input.get_half()
	var flags := input.get_u8()
	var flags2 := input.get_u16()
	var weapon := input.get_u8()
	var item := input.get_u8()
	var health := input.get_u8() / 255.0
	var rb := input.get_u8()
	var reload := -1.0 if rb == 0 else (rb - 1) / 254.0
	var rope: Variant = null
	if flags & RemotePlayer.F_ROPE:
		if bytes.size() != SIZE + 12:
			return []
		rope = Vector3(input.get_float(), input.get_float(), input.get_float())
		if not (rope as Vector3).is_finite():
			return []
	if not pos.is_finite() or not is_finite(pitch) or (weapon >= Weapons.count() and weapon != NO_WEAPON) or item > Items.KINDS.size():
		return []
	return [sent, pos, yaw, pitch, mode, flags, flags2, weapon, rope, item, health, reload]
