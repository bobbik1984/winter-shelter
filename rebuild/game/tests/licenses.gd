extends SceneTree
# Produce notices for a local portable playtest with the Godot editor binary.
func _initialize():
	var out := FileAccess.open("res://../GODOT-NOTICES.txt",FileAccess.WRITE)
	if not out:
		quit(1)
		return
	out.store_line(Engine.get_license_text())
	out.store_line(JSON.stringify(Engine.get_copyright_info(),"  "))
	for license in Engine.get_license_info():
		out.store_line(license)
		out.store_line(Engine.get_license_info()[license])
	out.close()
	quit()
