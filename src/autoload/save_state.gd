extends Node
## The save file (autoloaded as `SaveState`): settings, best run, unlocks and
## first-run progress, persisted to `user://save.cfg` (a ConfigFile — plain
## text, easy to inspect or delete).
##
## Live settings belong to GameConfig and Locale; this node MIRRORS them: on
## start it loads the file and applies it to them, and afterwards it listens to
## their change signals and writes the file. So a screen just calls
## `GameConfig.set_fullscreen(...)` / `Locale.cycle()` and the choice sticks.
##
## Tests: call `use_file("user://<test>.cfg")` first so a test run never reads
## or overwrites the player's real save, then `delete_file()` at the end.

## A character just got unlocked (id from the roster).
signal unlocked(id: String)

const DEFAULT_PATH := "user://save.cfg"
const FORMAT := 1

var path: String = DEFAULT_PATH

# --- Settings (mirrored from GameConfig / Locale) ---
var locale: String = "en"
var fullscreen: bool = false
var retro: bool = true
var screen_shake: bool = true
var volumes: Dictionary = {"Master": 1.0, "Music": 1.0, "SFX": 1.0}

# --- Progress ---
var best_time: float = 0.0
var best_stage: int = 0
var best_level: int = 0
var best_kills: int = 0
var runs: int = 0
var unlocks: PackedStringArray = []
var tutorial_done: bool = false

var _applying: bool = false


func _ready() -> void:
	load_file()
	apply_settings()
	GameConfig.changed.connect(_on_setting_changed)
	Locale.locale_changed.connect(func(_l): _on_setting_changed("locale"))


## Point at another file (tests), reset to defaults and load it if it exists.
func use_file(p: String) -> void:
	path = p
	_reset()
	load_file()
	apply_settings()


func _reset() -> void:
	locale = "en"
	fullscreen = false
	retro = true
	screen_shake = true
	volumes = {"Master": 1.0, "Music": 1.0, "SFX": 1.0}
	best_time = 0.0
	best_stage = 0
	best_level = 0
	best_kills = 0
	runs = 0
	unlocks = []
	tutorial_done = false


## Read `path`. A missing or unreadable file just keeps the defaults.
func load_file() -> bool:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return false
	locale = str(cf.get_value("settings", "locale", locale))
	fullscreen = bool(cf.get_value("settings", "fullscreen", fullscreen))
	retro = bool(cf.get_value("settings", "retro", retro))
	screen_shake = bool(cf.get_value("settings", "screen_shake", screen_shake))
	for b in volumes.keys():
		volumes[b] = clampf(float(cf.get_value("volume", b, volumes[b])), 0.0, 1.0)
	best_time = float(cf.get_value("best", "time", best_time))
	best_stage = int(cf.get_value("best", "stage", best_stage))
	best_level = int(cf.get_value("best", "level", best_level))
	best_kills = int(cf.get_value("best", "kills", best_kills))
	runs = int(cf.get_value("progress", "runs", runs))
	unlocks = PackedStringArray(cf.get_value("progress", "unlocks", unlocks))
	tutorial_done = bool(cf.get_value("progress", "tutorial_done", tutorial_done))
	return true


func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("meta", "format", FORMAT)
	cf.set_value("meta", "version", GameConfig.GAME_VERSION)
	cf.set_value("settings", "locale", locale)
	cf.set_value("settings", "fullscreen", fullscreen)
	cf.set_value("settings", "retro", retro)
	cf.set_value("settings", "screen_shake", screen_shake)
	for b in volumes.keys():
		cf.set_value("volume", b, volumes[b])
	cf.set_value("best", "time", best_time)
	cf.set_value("best", "stage", best_stage)
	cf.set_value("best", "level", best_level)
	cf.set_value("best", "kills", best_kills)
	cf.set_value("progress", "runs", runs)
	cf.set_value("progress", "unlocks", unlocks)
	cf.set_value("progress", "tutorial_done", tutorial_done)
	cf.save(path)


func delete_file() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Push the saved settings into GameConfig / Locale (without re-saving).
func apply_settings() -> void:
	_applying = true
	Locale.set_locale(locale)
	if GameConfig.is_fullscreen() != fullscreen:
		GameConfig.set_fullscreen(fullscreen)
	GameConfig.set_retro_lowres(retro)
	GameConfig.set_screen_shake(screen_shake)
	for b in volumes.keys():
		GameConfig.set_volume(b, volumes[b])
	_applying = false


func _on_setting_changed(_what: String) -> void:
	if _applying:
		return
	locale = Locale.current()
	fullscreen = GameConfig.is_fullscreen()
	retro = GameConfig.retro_lowres
	screen_shake = GameConfig.screen_shake
	for b in volumes.keys():
		volumes[b] = GameConfig.get_volume(b)
	save()


# ---------------------------------------------------------------------------
# Progress
# ---------------------------------------------------------------------------

## Record a finished run. Returns which bests it beat: {time, stage, level,
## kills} -> bool.
func record_run(time: float, level: int, kills: int, stage: int) -> Dictionary:
	var beat := {
		"time": time > best_time,
		"stage": stage > best_stage,
		"level": level > best_level,
		"kills": kills > best_kills,
	}
	best_time = maxf(best_time, time)
	best_stage = maxi(best_stage, stage)
	best_level = maxi(best_level, level)
	best_kills = maxi(best_kills, kills)
	runs += 1
	save()
	return beat


## Is this fighter playable? Unlocked by default, or earned and saved.
func is_available(def: CharacterDef) -> bool:
	return def.unlocked or unlocks.has(def.id)


## The run reached `stage`: unlock every fighter whose condition it meets.
## Returns the newly unlocked defs (and emits `unlocked` for each).
func note_stage_reached(stage: int) -> Array[CharacterDef]:
	var fresh: Array[CharacterDef] = []
	for def in Roster.playable():
		if is_available(def) or def.unlock_stage <= 0 or stage < def.unlock_stage:
			continue
		unlocks.append(def.id)
		fresh.append(def)
	if not fresh.is_empty():
		save()
		for def in fresh:
			unlocked.emit(def.id)
	return fresh


func finish_tutorial() -> void:
	if not tutorial_done:
		tutorial_done = true
		save()
