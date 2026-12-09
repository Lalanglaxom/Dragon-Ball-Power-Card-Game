extends Control

const PORT = 6900
var server_ip = "127.0.0.1" # Default to localhost if IPBox is empty
const MAX_CONNECTIONS = 4

@onready var host_button: Button = $Host
@onready var ip_box: LineEdit = $IPBox
@onready var name_edit: LineEdit = $NameEdit
@onready var server_list: ItemList = $ServerList
@onready var join_button: Button = $Join

var known_servers := [
	{ "name": "Local Server (127.0.0.1)", "ip": "127.0.0.1", "port": PORT },
	{ "name": "Online Server (playit.gg)", "ip": "mcgraw-recall.tun.ply.gg", "port": 45409 },
]
var active_probes: Dictionary = {} # { server_index: ENetMultiplayerPeer }
var is_connecting: bool = false
var probe_queue: Array[int] = []
var current_probe_index: int = -1
var current_probe: ENetMultiplayerPeer = null

func _ready() -> void:
	multiplayer.peer_connected.connect(peer_connected)
	multiplayer.peer_disconnected.connect(peer_disconnected)
	multiplayer.connected_to_server.connect(connected_to_server)
	multiplayer.connection_failed.connect(connection_failed)
	
	refresh_server_list()

func refresh_server_list() -> void:
	server_list.clear()
	join_button.disabled = true
	_stop_probe()

	probe_queue.clear()
	for i in known_servers.size():
		probe_queue.append(i)

	_start_next_probe()


func _start_next_probe() -> void:
	if probe_queue.is_empty():
		current_probe_index = -1
		return

	current_probe_index = probe_queue.pop_front()
	var srv: Dictionary = known_servers[current_probe_index]

	current_probe = ENetMultiplayerPeer.new()
	var err := current_probe.create_client(srv["ip"].strip_edges(), int(srv["port"]))
	if err != OK:
		print("Failed to start probe for ", srv["name"], " error: ", err)
		current_probe = null
		_start_next_probe()


func _process(_delta: float) -> void:
	if ip_box.text != "":
		join_button.disabled = false
		return
		
	
	if current_probe == null:
		return

	current_probe.poll()

	match current_probe.get_connection_status():
		MultiplayerPeer.CONNECTION_CONNECTED:
			var srv: Dictionary = known_servers[current_probe_index]
			var idx := server_list.add_item(srv["name"] + " — Online")
			server_list.set_item_metadata(idx, srv)
			_stop_probe()
			_start_next_probe()

		MultiplayerPeer.CONNECTION_DISCONNECTED:
			_stop_probe()
			_start_next_probe()


func _stop_probe() -> void:
	if current_probe != null:
		current_probe.close()
		current_probe = null


# --- MULTIPLAYER SIGNALS ---

func peer_connected(id: int) -> void:
	print("Peer connected: ", id)
	# Don't send RPCs here yet; wait for the client's connected_to_server() signal!

func peer_disconnected(id: int) -> void:
	print("Peer disconnected: ", id)
	if multiplayer.is_server():
		Globals.Players.erase(id)
		sync_players.rpc(Globals.Players)

func connected_to_server() -> void:
	print("Connected to Server! Registering my ID...")
	# Tell the Host (ID 1) to add my unique ID to Globals.Players
	register_player.rpc_id(1, multiplayer.get_unique_id(), name_edit.text)

func connection_failed() -> void:
	print("Connection failed!")


# --- RPC SYNC FUNCTIONS ---

# 1. Client -> Host: Ask Host to add this ID to the list
@rpc("any_peer", "call_local", "reliable")
func register_player(id: int, player_name: String) -> void:
	if not multiplayer.is_server():
		return

	# Fallback name if the player left their name box blank
	var clean_name := player_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Player " + str(id)

	Globals.Players[id] = clean_name

	# Broadcast the updated Dictionary to Host and all Clients
	sync_players.rpc(Globals.Players)

	if Globals.Players.size() == 2:
		start_game.rpc()

# 2. Host -> Everyone: Overwrite local Globals.Players with the official list
@rpc("authority", "call_local", "reliable")
func sync_players(updated_players: Dictionary) -> void:
	Globals.Players = updated_players
	print("Current Players in Room: ", Globals.Players)


# --- UI BUTTONS ---
func _on_server_selected(_index: int) -> void:
	join_button.disabled = false


func _on_host_button_pressed() -> void:
	_stop_probe()
	
	#Clear any leftover peer so the first click always binds cleanly
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
		
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_CONNECTIONS, 4)
	if error != OK:
		push_error("Failed to host: " + str(error))
		return

	multiplayer.multiplayer_peer = peer
	Globals.Players.clear()
	register_player(1, name_edit.text) # Host is always ID 1
	print("Hosting on port ", PORT, " - Waiting for player...")


func _on_join_button_pressed() -> void:
	if is_connecting:
		return

	# Always kill any active background probe before opening the real client!
	_stop_probe()
	probe_queue.clear()
	
	if ip_box.text != "":
		var ip: String = server_ip
		var join_port: int = PORT
	
		var raw_input: String = ip_box.text.strip_edges()
		if not raw_input.is_empty():
			if ":" in raw_input:
				var parts := raw_input.split(":", false, 1)
				ip = parts[0]
				join_port = int(parts[1])
			else:
				ip = raw_input
				
		is_connecting = true
		var peer := ENetMultiplayerPeer.new()
		var error := peer.create_client(ip, join_port,4)
		if error != OK:
			push_error("Failed to join: " + str(error))
			return
		
		multiplayer.multiplayer_peer = peer
		print("Connecting to ", ip, "...")
		return
	
	var selected := server_list.get_selected_items()
	if selected.is_empty() or is_connecting:
		return

	is_connecting = true

	var srv: Dictionary = server_list.get_item_metadata(selected[0])
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(srv["ip"], srv["port"],4)
	if error != OK:
		is_connecting = false
		push_error("Failed to join: " + str(error))
		return

	multiplayer.multiplayer_peer = peer
	join_button.disabled = true
	host_button.disabled = true
	print("Connecting to ", srv["name"], " (", srv["ip"], ":", srv["port"], ")...")


@rpc("authority", "call_local", "reliable")
func start_game() -> void:
	_stop_probe()
	probe_queue.clear()
	set_process(false)
	get_tree().change_scene_to_file("res://environment/game.tscn")


func _on_screen_button_pressed() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
