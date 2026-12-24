extends Node3D
## Entry point. Command line (after --): see autotest.gd

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and a[0] == "autotest":
		add_child(load("res://src/autotest.gd").new())
