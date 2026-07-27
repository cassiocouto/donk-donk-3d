extends Node
## Localization helper, autoloaded as `Locale`.
##
## Wraps Godot's `TranslationServer` with a small, safe API:
##  - `t(key, params)` translates a key and applies `{name}`-style params,
##    falling back to English and then to the raw key if the key is missing.
##  - `cycle()` rotates through the available locales (bound to the L key in
##    menus) and emits `locale_changed` so open screens can refresh.

signal locale_changed(locale: String)

## Locales we ship, in cycle order. English is the default / fallback.
const AVAILABLE: PackedStringArray = ["en", "pt_BR"]

var _index: int = 0


func _ready() -> void:
	set_locale(AVAILABLE[_index])


func set_locale(locale: String) -> void:
	var idx := AVAILABLE.find(locale)
	if idx == -1:
		idx = 0
	_index = idx
	TranslationServer.set_locale(AVAILABLE[_index])
	locale_changed.emit(AVAILABLE[_index])


func cycle() -> void:
	_index = (_index + 1) % AVAILABLE.size()
	set_locale(AVAILABLE[_index])


func current() -> String:
	return AVAILABLE[_index]


## A short label for the current locale, e.g. "EN" or "PT". Used by the menu
## language indicator.
func current_label() -> String:
	var loc := current()
	if loc.contains("_"):
		return loc.split("_")[0].to_upper()
	return loc.to_upper()


## Translate `key`, applying `{name}` placeholders from `params`. Falls back to
## the English translation, then to the key itself, so a missing string is
## always visible rather than blank.
func t(key: String, params: Dictionary = {}) -> String:
	var text := tr(key)
	if text == key:
		# Not found in the active locale; try English explicitly.
		var en := TranslationServer.translate(key, "en")
		if en != key and not String(en).is_empty():
			text = en
	if not params.is_empty():
		text = text.format(params)
	return text
