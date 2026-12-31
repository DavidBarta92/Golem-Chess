extends SceneTree

# Headless check of the tutorial's match (Scripts/Tutorial/TutorialDirector.gd):
# plays it many times through the game's own host, with simulated players of
# several kinds, and reports whether every game ends in the girl's win, how
# long it takes, and where one got stuck. Exit code 1 if any game did not end
# in a win.
#   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/tutorial_check/check.gd -- --runs=80 --seed=1
# Optional: --style=follower|sensible|random|greedy|timid (default: all, in
# turn),
# --verbose (every turn of every game).
# The runner is loaded once the autoloads exist: a --script file must not name
# project classes or autoloads itself.

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var options: Dictionary = {"runs": 80, "seed": 1, "style": "", "verbose": false}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--runs="):
			options["runs"] = int(argument.get_slice("=", 1))
		elif argument.begins_with("--seed="):
			options["seed"] = int(argument.get_slice("=", 1))
		elif argument.begins_with("--style="):
			options["style"] = argument.get_slice("=", 1)
		elif argument == "--verbose":
			options["verbose"] = true
	var runner_script: GDScript = load("res://tools/tutorial_check/runner.gd")
	if runner_script == null or !runner_script.can_instantiate():
		print("Tutorial check: the runner does not compile.")
		quit(1)
		return
	var passed: bool = runner_script.new().run_all(options)
	quit(0 if passed else 1)
