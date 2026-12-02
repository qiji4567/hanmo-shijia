extends SceneTree
## Run from a source checkout with the standard Godot editor executable.

const TEST_DIRECTORY = "res://tests"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not run_engine(["--import"]):
		quit(1)
		return

	var scripts := DirAccess.get_files_at(TEST_DIRECTORY)
	var total := 0
	var failures := 0
	for script_name in scripts:
		if script_name.get_extension() != "gd":
			continue
		total += 1
		print("\n--- ", script_name, " ---")
		# A broken deferred assertion can leave a SceneTree running indefinitely.
		# Require the success marker as well as a clean process exit.
		if not run_engine(["--quit-after", "600", "--script", TEST_DIRECTORY.path_join(script_name)], true):
			failures += 1
	if total == 0:
		printerr("No tests found in ", TEST_DIRECTORY)
		quit(1)
		return
	print("\n%d/%d tests passed." % [total - failures, total])
	quit(1 if failures > 0 else 0)

func run_engine(arguments: PackedStringArray, expect_pass := false) -> bool:
	var command := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://").simplify_path()])
	command.append_array(arguments)
	var output := []
	var status := OS.execute(OS.get_executable_path(), command, output, true)
	var log_text := "\n".join(output).strip_edges()
	print(log_text)
	return status == 0 and not log_text.contains("ERROR:") and (not expect_pass or log_text.contains("PASS "))
