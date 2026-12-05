extends Node

@onready var preview_image1: TextureRect = $HBoxContainer/CardPreview/PreviewImage
@onready var preview_image2: TextureRect = $HBoxContainer/CardPreview2/PreviewImage
@onready var preview_image3: TextureRect = $HBoxContainer/CardPreview3/PreviewImage
@onready var preview_image4: TextureRect = $HBoxContainer/CardPreview4/PreviewImage
@onready var preview_image5: TextureRect = $HBoxContainer/CardPreview5/PreviewImage

@onready var desc_text1: RichTextLabel = $HBoxContainer/CardPreview/Panel/DescText
@onready var desc_text2: RichTextLabel = $HBoxContainer/CardPreview2/Panel/DescText
@onready var desc_text3: RichTextLabel = $HBoxContainer/CardPreview3/Panel/DescText
@onready var desc_text4: RichTextLabel = $HBoxContainer/CardPreview4/Panel/DescText
@onready var desc_text5: RichTextLabel = $HBoxContainer/CardPreview5/Panel/DescText

@onready var race_text1: RichTextLabel = $HBoxContainer/CardPreview/Panel2/RaceText
@onready var race_text2: RichTextLabel = $HBoxContainer/CardPreview2/Panel2/RaceText
@onready var race_text3: RichTextLabel = $HBoxContainer/CardPreview3/Panel2/RaceText
@onready var race_text4: RichTextLabel = $HBoxContainer/CardPreview4/Panel2/RaceText
@onready var race_text5: RichTextLabel = $HBoxContainer/CardPreview5/Panel2/RaceText

@onready var next_button: Button = $NextButton
@onready var previous_button: Button = $PreviousButton

const CARDS_DATABASE := "res://cards/cards_database.json"
const CARDS_PER_PAGE := 5


var all_cards: Array = []
var filtered_cards: Array = []
var current_page: int = 0

var card_slots: Array[Dictionary] = []

func _ready() -> void:
	card_slots = [
		{ "root": $HBoxContainer/CardPreview,  "image": preview_image1, "desc": desc_text1, "race": race_text1 },
		{ "root": $HBoxContainer/CardPreview2, "image": preview_image2, "desc": desc_text2, "race": race_text2 },
		{ "root": $HBoxContainer/CardPreview3, "image": preview_image3, "desc": desc_text3, "race": race_text3 },
		{ "root": $HBoxContainer/CardPreview4, "image": preview_image4, "desc": desc_text4, "race": race_text4 },
		{ "root": $HBoxContainer/CardPreview5, "image": preview_image5, "desc": desc_text5, "race": race_text5 },
	]

	for slot in card_slots:
		slot["desc"].bbcode_enabled = true
		slot["race"].bbcode_enabled = true

	next_button.pressed.connect(_on_next_pressed)
	previous_button.pressed.connect(_on_previous_pressed)

	_load_database()
	filtered_cards = all_cards.duplicate()
	_refresh_page()

func _load_database() -> void:
	if not FileAccess.file_exists(CARDS_DATABASE):
		push_error("Database not found: " + CARDS_DATABASE)
		return

	var file := FileAccess.open(CARDS_DATABASE, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Array:
		all_cards = parsed

func _refresh_page() -> void:
	var start_idx := current_page * CARDS_PER_PAGE

	for i in CARDS_PER_PAGE:
		var slot := card_slots[i]
		var card_idx := start_idx + i

		if card_idx >= filtered_cards.size():
			slot["root"].visible = false
			continue

		slot["root"].visible = true
		var entry: Dictionary = filtered_cards[card_idx]
		var card_path: String = entry.get("path", "")

		if card_path != "" and ResourceLoader.exists(card_path):
			var data: Resource = load(card_path)
			slot["image"].texture = data.get("preview_texture")

			# FauxData uses 'lore' instead of 'desc', while Battler/Effect/Env use 'desc'
			var body_text: String = data.get("desc") if data.get("desc") != null else str(data.get("lore"))
			slot["desc"].text = format_rich_text(body_text)
		else:
			slot["image"].texture = null
			slot["desc"].text = ""

		var race_line := "%s - %s - %s" % [
			entry.get("race", ""),
			entry.get("ki", ""),
			entry.get("moral", "")
		]
		slot["race"].text = format_rich_text(race_line)

	previous_button.disabled = (current_page <= 0)
	next_button.disabled = (start_idx + CARDS_PER_PAGE >= filtered_cards.size())

func _on_next_pressed() -> void:
	if (current_page + 1) * CARDS_PER_PAGE < filtered_cards.size():
		current_page += 1
		_refresh_page()

func _on_previous_pressed() -> void:
	if current_page > 0:
		current_page -= 1
		_refresh_page()

# Optional helper you can hook up to filter buttons or dropdowns later:
func filter_cards(card_type: String = "", race: String = "", moral: String = "", search_name: String = "") -> void:
	filtered_cards = all_cards.filter(func(entry: Dictionary) -> bool:
		if card_type != "" and entry.get("type", "") != card_type.to_lower():
			return false
		if race != "" and entry.get("race", "") != race:
			return false
		if moral != "" and entry.get("moral", "") != moral:
			return false
		if search_name != "" and not entry.get("card_name", "").to_lower().contains(search_name.to_lower()):
			return false
		return true
	)
	current_page = 0
	_refresh_page()

func format_rich_text(raw_text: String) -> String:
	var result := raw_text
	var keys := HoeUtils.KEYWORD_COLORS.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())

	for phrase in keys:
		if result.contains(phrase):
			var hex: String = HoeUtils.KEYWORD_COLORS[phrase].to_html(false)
			result = result.replace(phrase, "[color=#%s]%s[/color]" % [hex, phrase])

	return result
