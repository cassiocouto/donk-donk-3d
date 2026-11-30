extends Node
## Headless test for the save file (SaveState).
##
## Works on its own file (never the player's real save): defaults, settings
## round-trip through GameConfig / Locale -> disk -> a fresh load, best-run
## records, Frost's stage unlock (persisted), and a corrupt file falling back
## to defaults. Run:
##   godot --headless res://tests/smoke_save.tscn
##
## Prints "SAVE PASS" / "SAVE FAIL" and sets the exit code.

const FILE := "user://smoke_save_test.cfg"
const OTHER := "user://smoke_save_other.cfg"

var _fails: Array[String] = []


func _ready() -> void:
	_run()


func _check(name: String, cond: bool) -> void:
	print(("  ok  " if cond else "  FAIL ") + name)
	if not cond:
		_fails.append(name)


func _run() -> void:
	SaveState.use_file(FILE)
	SaveState.delete_file()
	SaveState.use_file(FILE)

	# Defaults.
	_check("defaults: english, retro on, shake on", Locale.current() == "en"
		and GameConfig.retro_lowres and GameConfig.screen_shake)
	_check("defaults: frost locked", not SaveState.is_available(Roster.by_id("frost")))
	_check("no file written yet", not FileAccess.file_exists(FILE))

	# Change settings the way screens do: through GameConfig / Locale.
	Locale.set_locale("pt_BR")
	GameConfig.set_retro_lowres(false)
	GameConfig.set_screen_shake(false)
	GameConfig.set_volume("Music", 0.5)
	_check("settings change writes the file", FileAccess.file_exists(FILE))

	var cf := ConfigFile.new()
	_check("file holds the new values", cf.load(FILE) == OK
		and cf.get_value("settings", "locale") == "pt_BR"
		and cf.get_value("settings", "retro") == false)

	# Switch to another (empty) save — defaults go live — then back: the file wins.
	SaveState.use_file(OTHER)
	_check("another save starts from defaults", Locale.current() == "en"
		and GameConfig.retro_lowres)
	SaveState.use_file(FILE)
	_check("locale restored (%s)" % Locale.current(), Locale.current() == "pt_BR")
	_check("retro restored", not GameConfig.retro_lowres)
	_check("shake restored", not GameConfig.screen_shake)
	_check("music volume restored (%.2f)" % GameConfig.get_volume("Music"),
		absf(GameConfig.get_volume("Music") - 0.5) < 0.01)
	_check("music bus exists", AudioServer.get_bus_index("Music") != -1
		and AudioServer.get_bus_index("SFX") != -1)

	# Best run.
	var beat := SaveState.record_run(100.0, 5, 50, 2)
	_check("first run beats everything", beat.values().all(func(v): return v))
	beat = SaveState.record_run(80.0, 7, 40, 2)
	_check("second run beats level only", beat["level"] and not beat["time"]
		and not beat["kills"] and not beat["stage"])
	_check("bests kept (%.0f s, stage %d, lv %d, %d kills)" % [SaveState.best_time,
		SaveState.best_stage, SaveState.best_level, SaveState.best_kills],
		SaveState.best_time == 100.0 and SaveState.best_level == 7
		and SaveState.best_kills == 50 and SaveState.best_stage == 2)

	# Frost unlocks on reaching its stage, once, and it sticks.
	var frost := Roster.by_id("frost")
	_check("frost has a stage condition", frost.unlock_stage == Tuning.FROST_UNLOCK_STAGE)
	var got: Array[String] = []
	SaveState.unlocked.connect(func(id): got.append(id))
	_check("stage below the condition unlocks nothing",
		SaveState.note_stage_reached(Tuning.FROST_UNLOCK_STAGE - 1).is_empty())
	var fresh := SaveState.note_stage_reached(Tuning.FROST_UNLOCK_STAGE)
	_check("reaching the stage unlocks frost", fresh.size() == 1 and fresh[0].id == "frost"
		and got == ["frost"])
	_check("only once", SaveState.note_stage_reached(Tuning.FROST_UNLOCK_STAGE + 1).is_empty())
	SaveState.finish_tutorial()
	SaveState.use_file(FILE)
	_check("unlock persisted", SaveState.is_available(frost))
	_check("bests + runs persisted", SaveState.best_level == 7 and SaveState.runs == 2)
	_check("tutorial flag persisted", SaveState.tutorial_done)

	# A corrupt file falls back to defaults instead of crashing.
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string("this is [not a config\n=== file")
	f.close()
	SaveState.use_file(FILE)
	_check("corrupt file -> defaults", Locale.current() == "en"
		and not SaveState.is_available(frost) and SaveState.runs == 0)

	SaveState.delete_file()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OTHER))
	print("SAVE ", "PASS" if _fails.is_empty() else "FAIL " + str(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)
