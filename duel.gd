extends RefCounted
# Private friendly duel. Only equipment IDs and numbered coaching inputs
# cross the wire. Both players run the same fixed-step bout in corner order.
const Spec = preload("res://spec.gd")
const Finisher = preload("res://finisher.gd")
const Skins = preload("res://skin_book.gd")
const PORT = 38741
const VERSION = 112
const CALLS = ["Attack", "Defend", "Head"]
const MAX_TICK = 7200
const LEAD = 15
const HEADER = 22

var side := 0
var code := ""
var match_seed := 0
var entries := [[], []]
var server: TCPServer
var socket: StreamPeerTCP
var stream: PacketPeerStream
var error := ""
var ready := false
var held := false
var peer_ready := false
var peer_held := false
var peer_tick := 0
var tick := 0
var limit := 0
var sealed := 0
var logbook := [[], []]
var next_call := [0, 0]
var pending := -1
var next_allowed := 0
var local_result := -1
var remote_result := -1
var signatures := {}
var remote_signatures := {}
var last_check := 0
var idle := 0.
var age := 0.
var pulse := 0.
var blocked := 0.
var host_ip := ""
var refused := 0.
var version_mismatch := false
var again := false
var peer_again := false
var round_id := 0


static func profile(game):
	return game.parts + [game.bot_name, game.paint, game.skins.equipped, game.finisher]


static func valid(entry):
	if entry.size() != 10:
		return false
	for i in 6:
		if entry[i] not in (Spec.GLOVES if i == 4 else Spec.FACTORIES):
			return false
	return entry[6] >= 0 and entry[6] < Spec.names.size() and entry[7] >= 0 and entry[7] < Spec.paints.size() and entry[8] >= 0 and entry[8] <= Skins.COUNT and entry[9] >= 0 and entry[9] < Finisher.NAMES.size()


static func addresses():
	var found := []
	for nic in IP.get_local_interfaces():
		var name = nic.name.to_lower()
		if name.begins_with("rmnet") or name.begins_with("tun") or name.begins_with("pdp"):
			continue
		for ip in nic.addresses:
			if ":" in ip or !ip.is_valid_ip_address():
				continue
			var lan = ip.begins_with("192.168.") or ip.begins_with("10.")
			if !lan and !(ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32)):
				continue
			if name.begins_with("wlan") or name.begins_with("ap") or name == "en0":
				found.push_front(ip)
			else:
				found.append(ip)
	return found


func open(entry, invite = "", ip = ""):
	side = int(!invite.is_empty())
	entries[side] = entry.duplicate()
	if ip.is_empty():
		var ips = addresses()
		if ips.is_empty():
			fail("Connect to Wi-Fi or a hotspot first.")
			return
		ip = ips[0]
	var prefix = ip.left(ip.rfind(".") + 1)
	if side == 0:
		host_ip = ip
		var bytes = Crypto.new().generate_random_bytes(8)
		code = "%03d%05d" % [int(ip.get_slice(".",3)), bytes.decode_u32(0) % 100000]
		match_seed = 1 + bytes.decode_u32(4) % 2000000000
		server = TCPServer.new()
		if server.listen(PORT, ip) != OK:
			fail("Could not open a room. Try again.")
	else:
		code = invite
		var octet := int(code.left(3))
		if code.length() != 8 or !code.is_valid_int() or code.left(1) in ["+", "-"] or octet <= 0 or octet >= 255:
			fail("Check the eight digits and try again.")
			return
		host_ip = prefix + str(octet)
		var client = StreamPeerTCP.new()
		if client.connect_to_host(host_ip, PORT) != OK:
			fail("Room unavailable. Check your Wi-Fi.")
			return
		attach(client)


func attach(peer):
	socket = peer
	stream = PacketPeerStream.new()
	stream.input_buffer_max_size = 8192
	stream.output_buffer_max_size = 8192
	stream.stream_peer = peer
	idle = 0.
	pulse = 0.


func paired():
	return !entries[1-side].is_empty()


func close():
	if server:
		server.stop()
		server = null
	if socket:
		socket.disconnect_from_host()
		socket = null
	stream = null


func fail(message):
	error = message
	close()


func lost():
	if side == 0 and !paired():
		# A mistyped code or an idle connection cannot claim the room.
		socket.disconnect_from_host()
		socket = null
		stream = null
		refused = .5
	else:
		if paired():
			fail("Opponent disconnected.")
		elif version_mismatch:
			fail("Update both phones to the same version.")
		else:
			fail("Room unavailable. Check the code, Wi-Fi and game version.")


func poll(dt):
	if error:
		return
	age += dt
	if !paired() and age > 300.:
		fail("Room expired. Create another room.")
		return
	refused -= dt
	if !socket and refused <= 0. and server and server.is_connection_available():
		attach(server.take_connection())
	if !socket:
		return
	idle += dt
	socket.poll()
	var status = socket.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING and idle < 7.:
		return
	if status != StreamPeerTCP.STATUS_CONNECTED or idle > (18. if paired() else 6.):
		lost()
		return
	for n in 12:
		if stream.get_available_packet_count() <= 0:
			break
		var data = stream.get_packet()
		if data.size() % 4 or data.size() < HEADER * 4 or data.size() > 4096 or !receive(data.to_int32_array()):
			if socket:
				lost()
			return
		idle = 0.
	if !paired() and !side:
		return
	pulse -= dt
	if pulse <= 0.:
		pulse = .075 if ready else .24
		socket.set_no_delay(true)
		if stream.put_packet(packet().to_byte_array()) != OK:
			lost()


func packet():
	var list = logbook[side]
	# No later message may add or alter an input at or before this bound.
	var previous = sealed
	sealed = tick + LEAD
	if pending >= 0 and sealed > previous and tick >= next_allowed and local_result < 0:
		list.append(sealed * 3 + pending)
		pending = -1
		next_allowed = tick + 24
	var header = [VERSION, int(code), match_seed, round_id, int(ready), int(held), tick,
		sealed, local_result, last_check, signatures.get(last_check, 0), int(again)]
	return PackedInt32Array(header + entries[side] + list)


func receive(data):
	if data.size() < HEADER or data.size() > HEADER + 320 or data[1] != int(code):
		return false
	if data[0] != VERSION:
		version_mismatch = true
		return false
	if data[2] != match_seed and !(side and !paired() and data[2] > 0) and !(!side and data[2] == 0 and data[4] == 0):
		return false
	var other = Array(data.slice(12, HEADER))
	if !valid(other) or (paired() and other != entries[1-side]):
		return false
	if data[3] < round_id:
		return round_id > 0 and data[3] == round_id - 1
	if data[3] == round_id + 1 and again and confirmed():
		reset_round()
	if data[3] != round_id or data[4] not in [0,1] or data[5] not in [0,1] or data[11] not in [0,1]:
		return false
	if data[6] < peer_tick or data[6] > MAX_TICK or data[7] != data[6] + LEAD or data[8] not in [-1,0,1]:
		return false
	if data[6] > tick + LEAD or (remote_result >= 0 and remote_result != data[8]):
		return false
	if data[6] > 0 and !data[4]:
		return false
	if data[9] != (data[6] if data[8] >= 0 else data[6] - data[6] % 120):
		return false
	if data[8] >= 0 and !data[6]:
		return false
	if data[9] and remote_signatures.has(data[9]) and remote_signatures[data[9]] != data[10]:
		return false
	var actions = logbook[1-side]
	if data.size() < HEADER + actions.size():
		return false
	for n in data.size() - HEADER:
		var action = data[HEADER+n]
		if n < actions.size():
			if action != actions[n]:
				return false
		elif action < 0 or floori(action / 3.) <= limit or floori(action / 3.) > data[7] or (n and action - data[HEADER+n-1] < 70):
			return false
	if !paired():
		entries[1-side] = other
		if side:
			match_seed = data[2]
		if server:
			server.stop()
			server = null
		pulse = 0.
	peer_ready = data[4] != 0
	peer_held = data[5] != 0
	peer_tick = data[6]
	limit = data[7]
	remote_result = data[8]
	peer_again = data[11] != 0
	for i in range(HEADER + actions.size(), data.size()):
		actions.append(data[i])
	if data[9]:
		remote_signatures[data[9]] = data[10]
	check(data[9])
	return error.is_empty()


func confirmed():
	return local_result >= 0 and remote_result == local_result and peer_tick == tick and remote_signatures.get(last_check) == signatures.get(last_check)


func reset_round():
	round_id += 1
	ready = false
	peer_ready = false
	held = false
	peer_held = false
	again = false
	peer_again = false
	peer_tick = 0
	tick = 0
	limit = 0
	sealed = 0
	logbook = [[], []]
	next_call = [0, 0]
	pending = -1
	next_allowed = 0
	local_result = -1
	remote_result = -1
	last_check = 0
	signatures.clear()
	remote_signatures.clear()
	pulse = 0.
	blocked = 0.


func check(at):
	# A diverged fight can finish on only one device. Catch that as soon
	# as the other simulation reaches the same tick, before it stalls.
	var inconsistent = (local_result >= 0 and peer_tick >= tick) or (remote_result >= 0 and tick >= peer_tick)
	var mismatch = signatures.has(at) and remote_signatures.has(at) and signatures[at] != remote_signatures[at]
	if mismatch or (inconsistent and (local_result != remote_result or tick != peer_tick)):
		fail("Fight out of sync. Start a new room.")


func advance(sim):
	if local_result >= 0:
		return true
	if tick >= limit or !peer_ready or peer_held or error:
		return false
	tick += 1
	for i in 2:
		if next_call[i] < logbook[i].size():
			var call_id = logbook[i][next_call[i]]
			if floori(call_id / 3.) == tick:
				sim.call_coach(CALLS[call_id % 3], i)
				next_call[i] += 1
	return true


func observe(sim):
	if local_result >= 0:
		return
	local_result = sim.result
	if remote_result >= 0 and tick >= peer_tick:
		check(tick)
	if tick % 120 == 0 or local_result >= 0:
		var state = [tick, sim.result, sim.cause]
		for a in sim.fighters:
			state.append_array([a.hits, a.strikes, a.knocks, roundi(a.hp * 100.), roundi(a.score * 100.), a.broken])
		last_check = tick
		signatures[tick] = hash(state) & 0x7fffffff
		check(tick)
		pulse = 0.
