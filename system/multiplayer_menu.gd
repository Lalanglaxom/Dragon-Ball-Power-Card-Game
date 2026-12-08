extends Control

const PORT = 6900
var server_ip = "127.0.0.1" # Default to localhost if IPBox is empty
const MAX_CONNECTIONS = 2

@onready var host_button: Button = $Host
@onready var ip_box: LineEdit = $IPBox
#@onready var server_name_edit: LineEdit = $ServerNameEdit
@onready var name_edit: LineEdit = $NameEdit

func _ready() -> void:
	multiplayer.peer_connected.connect(peer_connected)
	multiplayer.peer_disconnected.connect(peer_disconnected)
	multiplayer.connected_to_server.connect(connected_to_server)
	multiplayer.connection_failed.connect(connection_failed)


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

	if Globals.Players.size() == MAX_CONNECTIONS:
		start_game.rpc()

# 2. Host -> Everyone: Overwrite local Globals.Players with the official list
@rpc("authority", "call_local", "reliable")
func sync_players(updated_players: Dictionary) -> void:
	Globals.Players = updated_players
	print("Current Players in Room: ", Globals.Players)


# --- UI BUTTONS ---

func _on_host_button_pressed() -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_CONNECTIONS)
	if error != OK:
		push_error("Failed to host: " + str(error))
		return

	multiplayer.multiplayer_peer = peer
	Globals.Players.clear()
	register_player(1, name_edit.text) # Host is always ID 1
	print("Hosting on port ", PORT, " - Waiting for player...")


func _on_join_button_pressed() -> void:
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

	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(ip, join_port)
	if error != OK:
		push_error("Failed to join: " + str(error))
		return
	multiplayer.multiplayer_peer = peer
	print("Connecting to ", ip, "...")


@rpc("authority", "call_local", "reliable")
func start_game() -> void:
	get_tree().change_scene_to_file("res://environment/game.tscn")
	hide()


func _on_screen_button_pressed() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
