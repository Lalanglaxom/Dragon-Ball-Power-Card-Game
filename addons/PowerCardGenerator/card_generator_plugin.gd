@tool
extends EditorPlugin

const MENU_ITEM_NAME := "Generate Cards Data"
const MENU_DEL_BATTLER := "Cards: Delete All Battler Data"
const MENU_DEL_EFFECT := "Cards: Delete All Effect Data"
const MENU_DEL_ENV := "Cards: Delete All Env Data"
const MENU_DEL_FAUX := "Cards: Delete All Faux Data"
const MENU_DEL_ALL := "Cards: Delete ALL Card Data"

#const CARD_CSV_PATH := "res://system/sheets/cards_data.csv"
const CARD_CSV_PATH := "D:/baiGoku/cards_data.csv"

const BATTLE_OUTPUT_DIR := "res://cards/battle/data/"
const EFFECT_OUTPUT_DIR := "res://cards/effect/data/"
const ENV_OUTPUT_DIR := "res://cards/env/data/"
const FAUX_OUTPUT_DIR := "res://cards/faux/data/"

const CARDS_DATABASE := "res://cards/cards_database.json"

func _parse_power(raw: String) -> int:
	var s := raw.strip_edges().to_lower()
	if s == "∞":
		return 9999999
	return int(s)
	
func _parse_bool(raw: String) -> bool:
	var s := raw.strip_edges().to_lower()
	return s == "true" or s == "1" or s == "yes"


func _enter_tree() -> void:
	add_tool_menu_item(MENU_ITEM_NAME, _on_generate_cards_pressed)
	add_tool_menu_item(MENU_DEL_BATTLER, _delete_folder_tres.bind(BATTLE_OUTPUT_DIR, "Battler"))
	add_tool_menu_item(MENU_DEL_EFFECT, _delete_folder_tres.bind(EFFECT_OUTPUT_DIR, "Effect"))
	add_tool_menu_item(MENU_DEL_ENV, _delete_folder_tres.bind(ENV_OUTPUT_DIR, "Env"))
	add_tool_menu_item(MENU_DEL_FAUX, _delete_folder_tres.bind(FAUX_OUTPUT_DIR, "Faux"))
	add_tool_menu_item(MENU_DEL_ALL, _on_delete_all_pressed)

func _exit_tree() -> void:
	remove_tool_menu_item(MENU_ITEM_NAME)
	remove_tool_menu_item(MENU_DEL_BATTLER)
	remove_tool_menu_item(MENU_DEL_EFFECT)
	remove_tool_menu_item(MENU_DEL_ENV)
	remove_tool_menu_item(MENU_DEL_FAUX)
	remove_tool_menu_item(MENU_DEL_ALL)

# --- Delete Tools ---

func _on_delete_all_pressed() -> void:
	_delete_folder_tres(BATTLE_OUTPUT_DIR, "Battler", false)
	_delete_folder_tres(EFFECT_OUTPUT_DIR, "Effect", false)
	_delete_folder_tres(ENV_OUTPUT_DIR, "Env", false)
	_delete_folder_tres(FAUX_OUTPUT_DIR, "Faux", false)
	EditorInterface.get_resource_filesystem().scan()
	print("Deleted ALL card .tres data.")

func _delete_folder_tres(dir_path: String, label: String, rescan: bool = true) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		print("[%s] Folder does not exist: %s" % [label, dir_path])
		return
		
	_rewrite_csv_image_column()
	
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_error("Cannot open directory: " + dir_path)
		return

	var deleted_count := 0
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var err := dir.remove(file_name)
			if err == OK:
				deleted_count += 1
			else:
				push_error("Failed to delete %s: %s" % [file_name, error_string(err)])
		file_name = dir.get_next()
	dir.list_dir_end()

	if rescan:
		EditorInterface.get_resource_filesystem().scan()
	print("[%s] Deleted %d .tres files from %s" % [label, deleted_count, dir_path])

# --- Generate Tools ---

func _on_generate_cards_pressed() -> void:
	if not FileAccess.file_exists(CARD_CSV_PATH):
		push_error("CSV file not found: " + CARD_CSV_PATH)
		return

	_rewrite_csv_image_column()
	
	var file := FileAccess.open(CARD_CSV_PATH, FileAccess.READ)
	if file == null:
		push_error("Cannot open CSV (close Excel if open): %s" % error_string(FileAccess.get_open_error()))
		return
	
	
	# Auto-detect comma vs semicolon delimiter from header row
	var first_line := file.get_line()
	var delimiter := ";" if first_line.count(";") > first_line.count(",") else ","

	var count := 0
	var line_num := 1
	var used_paths: Dictionary = {}
	var database_entries: Array[Dictionary] = []
	
	while not file.eof_reached():
		line_num += 1
		var row := file.get_csv_line(delimiter)

		if row.is_empty() or (row.size() == 1 and row[0].strip_edges() == ""):
			continue

		# Pad trailing blank cells up to 10 columns so rows without ImagePath/Lore aren't skipped
		while row.size() < 12:
			row.append("")

		if row[0].strip_edges() == "" or row[1].strip_edges() == "":
			continue

		var card_type := row[0].strip_edges().to_lower()
		var card_name := row[1].strip_edges()
		var file_id := _englishify_vietnamese(card_name)

		var output_dir := _get_output_dir(card_type)
		if output_dir == "":
			push_warning("Line %d: Unknown card Type '%s' on '%s' — skipped." % [line_num, row[0], card_name])
			continue

		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
		var save_path := output_dir.path_join(file_id + ".tres")

		if used_paths.has(save_path):
			push_warning("Line %d: Duplicate filename '%s' (overwriting '%s')" % [line_num, save_path, used_paths[save_path]])
		used_paths[save_path] = card_name

		var card: Resource = null
		var normalized_type := card_type
		match card_type:
			"battle", "battler":
				normalized_type = "battler"
				card = _parse_battler(row, save_path)
			"effect":
				card = _parse_effect(row, save_path)
			"env":
				card = _parse_env(row, save_path)
			"faux":
				card = _parse_faux(row, save_path)

		if card == null:
			continue

		var err := ResourceSaver.save(card, save_path)
		if err == OK:
			count += 1
			database_entries.append({
				"type": normalized_type,
				"card_name": card_name,
				"power": _parse_power(row[2]),
				"race": row[5].strip_edges(),
				"ki": str(row[6]).strip_edges(),
				"moral": row[7].strip_edges(),
				"is_special": _parse_bool(row[11]),
				"path": save_path
			})
		else:
			print("FAILED to save '%s' | Error: %s" % [save_path, error_string(err)])
	
	const TYPE_ORDER := {
		"battler": 0,
		"effect": 1,
		"env": 2,
		"faux": 3
	}

	# Sort order: battler -> effect -> env -> faux
	# Battlers sort by power (then name A-Z); effect/env/faux sort by name A-Z
	database_entries.sort_custom(func(a, b):
		var rank_a: int = TYPE_ORDER.get(a["type"], 99)
		var rank_b: int = TYPE_ORDER.get(b["type"], 99)

		if rank_a != rank_b:
			return rank_a < rank_b

		if a["type"] == "battler":
			var p_a := int(a["power"])
			var p_b := int(b["power"])
			if p_a != p_b:
				return p_a < p_b

		return str(a["card_name"]).naturalnocasecmp_to(str(b["card_name"])) < 0
	)

	# Save cards_database.json
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARDS_DATABASE.get_base_dir()))
	var db_file := FileAccess.open(CARDS_DATABASE, FileAccess.WRITE)
	if db_file != null:
		db_file.store_string(JSON.stringify(database_entries, "\t"))
		db_file.close()
		print("Saved %d entries to %s" % [database_entries.size(), CARDS_DATABASE])
	else:
		push_error("Failed to write JSON database: " + error_string(FileAccess.get_open_error()))
	
	EditorInterface.get_resource_filesystem().scan()
	print("Generated/updated %d card resources from %s" % [count, CARD_CSV_PATH])

func _get_output_dir(card_type: String) -> String:
	match card_type:
		"battle", "battler": return BATTLE_OUTPUT_DIR
		"effect": return EFFECT_OUTPUT_DIR
		"env": return ENV_OUTPUT_DIR
		"faux": return FAUX_OUTPUT_DIR
		_: return ""

func _englishify_vietnamese(text: String) -> String:
	var s := text.strip_edges().to_lower()
	var vi_map := {
		"à": "a", "á": "a", "ạ": "a", "ả": "a", "ã": "a",
		"â": "a", "ầ": "a", "ấ": "a", "ậ": "a", "ẩ": "a", "ẫ": "a",
		"ă": "a", "ằ": "a", "ắ": "a", "ặ": "a", "ẳ": "a", "ẵ": "a",
		"è": "e", "é": "e", "ẹ": "e", "ẻ": "e", "ẽ": "e",
		"ê": "e", "ề": "e", "ế": "e", "ệ": "e", "ể": "e", "ễ": "e",
		"ì": "i", "í": "i", "ị": "i", "ỉ": "i", "ĩ": "i",
		"ò": "o", "ó": "o", "ọ": "o", "ỏ": "o", "õ": "o",
		"ô": "o", "ồ": "o", "ố": "o", "ộ": "o", "ổ": "o", "ỗ": "o",
		"ơ": "o", "ờ": "o", "ớ": "o", "ợ": "o", "ở": "o", "ỡ": "o",
		"ù": "u", "ú": "u", "ụ": "u", "ủ": "u", "ũ": "u",
		"ư": "u", "ừ": "u", "ứ": "u", "ự": "u", "ử": "u", "ữ": "u",
		"ỳ": "y", "ý": "y", "ỵ": "y", "ỷ": "y", "ỹ": "y",
		"đ": "d"
	}
	var out := ""
	for i in s.length():
		var ch := s[i]
		if vi_map.has(ch):
			out += vi_map[ch]
		elif (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif ch == " " or ch == "-" or ch == "_":
			out += "_"

	while out.contains("__"):
		out = out.replace("__", "_")
	out = out.trim_prefix("_").trim_suffix("_")
	return out if out != "" else "unnamed_card"

func _rewrite_csv_image_column() -> void:
	var read_file := FileAccess.open(CARD_CSV_PATH, FileAccess.READ)
	if read_file == null:
		push_error("Cannot open CSV: " + error_string(FileAccess.get_open_error()))
		return

	var first_line := read_file.get_line()
	var delimiter := ";" if first_line.count(";") > first_line.count(",") else ","
	read_file.seek(0)

	var rows: Array[PackedStringArray] = []
	while not read_file.eof_reached():
		var row := read_file.get_csv_line(delimiter)
		if row.is_empty() or (row.size() == 1 and row[0] == ""):
			continue
		if row.size() > 10:
			var raw_path: String = row[10].strip_edges().replace("\\", "/")
			if not raw_path.begins_with("res://"):
				row[10] = (raw_path
					.replacen("D:/baiGoku/cards_print_ready/", "res://cards/images/")
					.replacen("D:/baiGoku/cards/", "res://cards/images/"))
		rows.append(row)
	read_file.close()

	var write_file := FileAccess.open(CARD_CSV_PATH, FileAccess.WRITE)
	if write_file == null:
		push_error("Cannot write CSV: " + error_string(FileAccess.get_open_error()))
		return

	for row in rows:
		write_file.store_csv_line(row, delimiter)
	write_file.close()


# --- 4 Card Type Parsers ---
# Columns: [0]Type, [1]Name, [2]Power, [3]Desc, [4]Age, [5]Race, [6]Ki, [7]Moral, [8]Lore, [9]ImagePath

func _parse_battler(row: PackedStringArray, save_path: String) -> BattlerData:
	var card: BattlerData = load(save_path) if ResourceLoader.exists(save_path) else BattlerData.new()
	var card_name := row[1].strip_edges()
	var power := _parse_power(row[2])
	var desc := row[3]
	var age := int(row[4])
	var race := row[5].strip_edges()
	var ki := str(row[6])
	var moral := row[7].strip_edges()
	var lore := row[8]
	var image_path := row[10].strip_edges()
	var is_special := _parse_bool(row[11])
	
	# Assign whichever BattlerData properties you want here:
	card.card_name = card_name
	card.power = power
	card.desc = desc
	card.age = age
	card.race = race
	card.ki = ki
	card.moral = moral
	card.is_special = is_special
	
	if image_path != "" and ResourceLoader.exists(image_path):
		card.preview_texture = load(image_path)
		print(card.preview_texture)
	
	return card

func _parse_effect(row: PackedStringArray, save_path: String) -> EffectData:
	var card: EffectData = load(save_path) if ResourceLoader.exists(save_path) else EffectData.new()
	var card_name := row[1].strip_edges()
	var power := int(row[2])
	var desc := row[3]
	var age := int(row[4])
	var race := row[5].strip_edges()
	var ki := str(row[6])
	var moral := row[7].strip_edges()
	var lore := row[8]
	var image_path := row[10].strip_edges()
	var is_special := _parse_bool(row[11])
	
	# Assign whichever EffectData properties you want here:
	card.card_name = card_name
	card.desc = desc
	card.race = race
	card.ki = ki
	card.moral = moral
	card.is_special = is_special
	
	if image_path != "" and ResourceLoader.exists(image_path):
		card.preview_texture = load(image_path)

	return card

func _parse_env(row: PackedStringArray, save_path: String) -> EnvData:
	var card: EnvData = load(save_path) if ResourceLoader.exists(save_path) else EnvData.new()
	var card_name := row[1].strip_edges()
	var power := int(row[2])
	var desc := row[3]
	var age := int(row[4])
	var race := row[5].strip_edges()
	var ki := str(row[6])
	var moral := row[7].strip_edges()
	var lore := row[8]
	var image_path := row[10].strip_edges()

	# Assign whichever EnvData properties you want here:
	card.card_name = card_name
	card.desc = desc
	card.age = age
	card.race = race
	card.ki = ki
	card.moral = moral
	card.is_special = true
	if image_path != "" and ResourceLoader.exists(image_path):
		card.preview_texture = load(image_path)

	return card

func _parse_faux(row: PackedStringArray, save_path: String) -> FauxData:
	var card: FauxData = load(save_path) if ResourceLoader.exists(save_path) else FauxData.new()
	var card_name := row[1].strip_edges()
	var power := int(row[2])
	var desc := row[3]
	var age := int(row[4])
	var race := row[5].strip_edges()
	var ki := row[6]
	var moral := row[7].strip_edges()
	var lore := row[8]
	var image_path := row[10].strip_edges()

	# Assign whichever FauxData properties you want here:
	card.card_name = card_name
	card.race = race
	card.ki = ki
	card.moral = moral
	card.desc = lore
	if image_path != "" and ResourceLoader.exists(image_path):
		card.preview_texture = load(image_path)

	return card
