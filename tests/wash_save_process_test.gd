extends SceneTree
const Store = preload("res://scripts/utilities/save_store.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var store := Store.new()
	store.path = "res://build/verifica/wash-save-fixture.json"
	if "--write-fixture" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://build/verifica")
		# Un vecchio documento senza il nuovo premio resta leggibile.
		store.apply_document({"achievements": ["wallet"]})
		if store.achievements != ["wallet"]:
			quit(1)
			return
		store.achievements.append("apollo_splendente")
		var saved := store.save()
		print("Scrittura premio: ", saved)
		quit(0 if saved else 1)
		return
	store.restore()
	var valid: bool = "wallet" in store.achievements and "apollo_splendente" in store.achievements
	print("Premio recuperato dopo riavvio: ", valid)
	for suffix in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(store.path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path + suffix))
	quit(0 if valid else 1)
