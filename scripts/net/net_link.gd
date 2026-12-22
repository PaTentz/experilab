class_name NetLink
extends Node
## The wire between games online: plain ENet with our own messages (the way SPLICE does it).
## Every message is an Array, decoded without objects, so nothing in it can run code.
## Events (hello, names, hits...) go reliable and in order; positions go unreliable, where a
## late one is simply dropped.
## It can add fake lag, jitter and loss to everything it receives (lag_ms, jitter_ms, loss),
## so the online tests play over a bad connection. Reliable messages, and someone joining or
## leaving, keep their order under it.
## Polled every drawn frame on the real clock, so a hit freeze or slow-mo never stalls it.

signal peer_joined(id: int)        ## host: someone connected
signal peer_left(id: int)          ## host: someone went away
signal connected                   ## joiner: reached the host
signal disconnected(reason: String)   ## joiner: lost the host, or never reached it
signal received(from: int, message: Array)

const HOST := 1
const ALL := 0
const _EVENTS := 0    # channel for reliable messages
const _STREAM := 1    # channel for positions
const _JOINED := "__joined"   # inbox markers for joins and leaves (kept in order with the messages)
const _LEFT := "__left"

var lag_ms := 0       ## fake one-way delay added to everything received
var jitter_ms := 0    ## +- this much on top, at random
var loss := 0.0       ## chance a received unreliable message is dropped
var connect_timeout := 8.0   ## joiner: seconds to reach the host before giving up

var _peer: ENetMultiplayerPeer
var _is_host := false
var _was_connected := false
var _give_up_at := 0
var _inbox: Array[Array] = []   # [release ms, from, message, arrival number]
var _last_release := 0
var _arrivals := 0
var _rng := RandomNumberGenerator.new()
var _live := {}   # peer ids ENet has connected right now (asking ENet about a gone one prints an error)
var _id := 0      # our id, kept for the moment after ENet closes


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()


## Tests: the fake jitter and loss drawn from this seed (the same luck every run).
func fake_seed(n: int) -> void:
	_rng.seed = n


## Opens your game for others. Returns an Error (a port already taken fails here).
func host(port: int, max_clients: int) -> Error:
	close()
	_peer = ENetMultiplayerPeer.new()
	var error := _peer.create_server(port, max_clients, 2)
	if error != OK:
		_peer = null
		return error
	_is_host = true
	_hook()
	return OK


## Starts joining the game at `address` (an IP or a name, like a playit tunnel's). The answer
## comes as `connected` or `disconnected`.
func join(address: String, port: int) -> Error:
	close()
	_peer = ENetMultiplayerPeer.new()
	var error := _peer.create_client(ipv4_first(address), port, 2)
	if error != OK:
		_peer = null
		return error
	_is_host = false
	_was_connected = false
	_give_up_at = Time.get_ticks_msec() + int(connect_timeout * 1000.0)
	_hook()
	return OK


## Does a message (the part after its kind) have this shape? `types`: a TYPE_* per entry, in
## order (NUMBER: an int or a finite float; ANY: anything). Extra entries are fine. Use it before
## reading a friend's message: junk from a broken or cheating game must never error here.
const NUMBER := -1
const ANY := -2

static func fits(a: Array, types: Array) -> bool:
	if a.size() < types.size():
		return false
	for i in types.size():
		var t: int = types[i]
		if t == ANY:
			continue
		if t == NUMBER:
			if not (a[i] is int or (a[i] is float and is_finite(a[i]))):
				return false
		elif typeof(a[i]) != t:
			return false
	return true


## A name becomes its IPv4 address when it has one. A playit name also has an IPv6 address,
## which a PC with IPv6 would pick; the IPv4 route through the tunnel is the one SPLICE tested.
static func ipv4_first(address: String) -> String:
	if address.is_valid_ip_address():
		return address
	var v4 := IP.resolve_hostname(address, IP.TYPE_IPV4)
	return v4 if v4 != "" else address


## Ends it now (a host closing tells everyone at once).
func close() -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	_inbox.clear()
	_id = 0
	_live.clear()
	_last_release = 0
	_was_connected = false


func is_open() -> bool:
	return _peer != null


func is_host() -> bool:
	return _peer != null and _is_host


## Your id in the session (the host is 1; 0 = not connected).
func my_id() -> int:
	if _peer == null or _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return _id
	_id = _peer.get_unique_id()
	return _id


## `to`: a peer id, or ALL. Reliable messages arrive once and in order; others may not arrive.
func send(to: int, message: Array, reliable := true) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	# Someone who just left may still have messages in the (fake-lagged) inbox: ENet has
	# forgotten them already, so don't name them.
	if to > 0 and _is_host and not _live.has(to):
		return
	if to < 0 and not _live.has(-to):
		to = ALL
	_peer.transfer_channel = _EVENTS if reliable else _STREAM
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable \
			else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	_peer.set_target_peer(to)
	_peer.put_packet(var_to_bytes(message))


## Host: drop one player (after telling them why).
func kick(id: int) -> void:
	if _peer != null and _is_host and _live.has(id):
		_peer.disconnect_peer(id)


## The measured round trip to a peer, in milliseconds (0 if unknown). Fake lag not included.
func round_trip_ms(id: int) -> int:
	if _peer == null or not _live.has(id):
		return 0
	var other := _peer.get_peer(id)
	return int(other.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if other != null else 0


# ENet reports joins and leaves from inside poll(); they go into the inbox and are acted on
# after it returns (closing the peer from inside its own poll crashes the engine, SPLICE found).
func _hook() -> void:
	_live.clear()
	_peer.peer_connected.connect(func(id: int) -> void:
		_live[id] = true
		_queue(id, [_JOINED], true))
	_peer.peer_disconnected.connect(func(id: int) -> void:
		_live.erase(id)
		_queue(id, [_LEFT], true))


func _queue(from: int, message: Array, reliable: bool) -> void:
	var now := Time.get_ticks_msec()
	var release := now + lag_ms + (_rng.randi_range(-jitter_ms, jitter_ms) if jitter_ms > 0 else 0)
	if reliable:
		release = maxi(release, _last_release)
		_last_release = release
	_arrivals += 1
	_inbox.append([release, from, message, _arrivals])


func _lost(reason: String) -> void:
	close()
	disconnected.emit(reason)


func _process(_delta: float) -> void:
	if _peer == null:
		return
	var gone := _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED and _was_connected
	if not gone:   # (gone: ENet is closed; the "left" notice is still in the fake-lagged inbox)
		_peer.poll()
	if _peer == null:
		return
	while not gone and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var reliable := _peer.get_packet_mode() == MultiplayerPeer.TRANSFER_MODE_RELIABLE
		var message: Variant = bytes_to_var(_peer.get_packet())
		if not message is Array or (message as Array).is_empty():
			continue
		if not reliable and loss > 0.0 and _rng.randf() < loss:
			continue
		_queue(from, message, reliable)
	var now := Time.get_ticks_msec()
	if not _is_host and not _was_connected and (now >= _give_up_at \
			or _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED):
		_lost("timeout")
		return
	if _inbox.is_empty():
		return
	_inbox.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and int(a[3]) < int(b[3])))
	while not _inbox.is_empty() and int(_inbox[0][0]) <= now:
		var entry: Array = _inbox.pop_front()
		var from := int(entry[1])
		var message: Array = entry[2]
		var marker: Variant = message[0]
		if marker is String and marker == _JOINED:
			if _is_host:
				peer_joined.emit(from)
			elif from == HOST:
				_was_connected = true
				connected.emit()
		elif marker is String and marker == _LEFT:
			if _is_host:
				peer_left.emit(from)
			elif from == HOST:
				_lost("host_left" if _was_connected else "timeout")
		else:
			received.emit(from, message)
		if _peer == null:
			return
