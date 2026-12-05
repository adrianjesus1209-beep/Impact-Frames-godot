extends SceneTree

func _init():
	for name in ["lento", "normal", "rapido"]:
		var p = "res://assets/audio/vuelos/%s.mp3" % name
		var abs_p = ProjectSettings.globalize_path(p)
		var bytes = FileAccess.get_file_as_bytes(abs_p)
		print(name, " bytes: ", bytes.size())
		# Check if the bytes look like valid MP3 frames (first few bytes)
		var hex = ""
		for i in range(min(16, bytes.size())):
			hex += "%02X " % bytes[i]
		print("  header: ", hex)
	quit()
