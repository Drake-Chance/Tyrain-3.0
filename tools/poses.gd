extends SceneTree

# Bake the real orthographic 3D cameras ahead of time. Keep one viewport
# alive at a time so artists can regenerate poses on integrated graphics.
const Model = preload("res://world/kestrel.gd")

func _initialize():
	bake.call_deferred()

func bake():
	if DisplayServer.get_name()=="headless":
		push_error("Use a display to bake airframe poses")
		quit(1)
		return
	for index in Model.Hull.NAMES.size():
		var viewport = Model.new()
		viewport.model = index
		root.add_child(viewport)
		await process_frame
		await RenderingServer.frame_post_draw
		var pixels = viewport.get_texture().get_image()
		var path = "res://assets/poses/"+Model.Hull.NAMES[index].to_lower()+".png"
		if pixels.is_empty() or pixels.get_used_rect().size.x<Model.SIDE*(Model.COUNT-1) or pixels.save_png(path)!=OK:
			push_error("Failed to write "+path)
			quit(1)
			return
		print("Baked ",path,"  ",pixels.get_size())
		viewport.queue_free()
		await process_frame
	quit()
