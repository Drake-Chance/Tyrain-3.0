extends SceneTree

# Exercise the actual image paths from a checkout or an exported PCK.
# Displays support GPU readback. Headless builds still decode every file.
const Textures = preload("res://world/textures.gd")
const ART = ["res://assets/orbit.webp","res://assets/fault.webp","res://assets/city.webp","res://assets/flight_manual.webp"]
const ATLAS = "res://assets/crew.png"
var expected = {}
var checks = 0
var failures = 0

func check(ok,label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize():
	test.call_deferred()

func verify(key):
	var tex = Textures.fetch(key)
	check(tex is Texture2D,"Texture ready for "+key)
	if not tex:
		return
	check(tex==Textures.fetch(key),"Read uses the same cache entry")
	if DisplayServer.get_name()!="headless":
		var gpu = tex.get_image()
		gpu.convert(Image.FORMAT_RGB8)
		check(gpu.get_size()==expected[key].get_size() and gpu.get_data()==expected[key].get_data(),"Original pixels "+key)

func test():
	for path in ART:
		var decoded = Image.new()
		var bytes = FileAccess.get_file_as_bytes(path)
		if bytes.is_empty() or decoded.load_webp_from_buffer(bytes)!=OK:
			check(false,"Missing painting in project or export "+path)
			quit(1)
			return
		var size = Vector2i(1088,2048) if path.ends_with("manual.webp") else Vector2i(1080,1620)
		check(decoded.get_size()==size,"Original dimensions "+path)
		decoded.convert(Image.FORMAT_RGB8)
		expected[path] = decoded
		verify(path)
	Textures.finish()
	if DisplayServer.get_name()!="headless":
		var mixed = [ART[0],ATLAS]+ART.slice(1)
		for stage in 3:
			Textures.request(mixed+mixed)
			Textures.update()
			check(Textures.pending.size()==Textures.PARALLEL,"Bounded workers for mixed resources")
			check(Textures.pending.size()+Textures.queue.size()==mixed.size(),"No duplicate loads")
			if stage==1:
				for path in ART:
					verify(path)
				check(Textures.fetch(ATLAS) is Texture2D,"Immediate demand waits for an imported resource")
			elif stage==2:
				for frame in 360:
					if not Textures.pending and not Textures.queue:
						break
					await process_frame
					Textures.update()
				check(Textures.cache.size()==mixed.size(),"All asynchronous decoders completed")
				for path in ART:
					verify(path)
			Textures.finish()
			check(not Textures.cache and not Textures.pending and not Textures.queue,"Safe exit at stage %d"%stage)
	print("%d of %d painting checks passed"%[checks-failures,checks])
	quit(int(failures>0))
