extends RefCounted

# A local score is independent of pilot saves. Discover just the filenames
# at startup. Only decode a song when the game actually needs that slot.
const EXTENSIONS = ["ogg","mp3","wav"]
const MAX_BYTES = 64*1024*1024
const MIN_SECONDS = 2.0
const MAX_SECONDS = 900.0
var folder = "user://Music"
var portable = ""
var stems = []
var files = {}
var dropped = {}
var ignored = {}
var durations = {}
var errors = {}
var reason = ""
var mix = preload("res://world/song_mix.gd").new()

func setup(names):
	stems.clear()
	for title in names:
		stems.append(title.to_lower().replace(" ",""))
	if OS.has_feature("template"):
		portable = OS.get_executable_path().get_base_dir().path_join("Music")
	scan()

func scan():
	files.clear()
	errors.clear()
	durations.clear()
	# An intentionally named file in the pilot's music folder takes
	# precedence over a portable collection shipped beside the executable.
	for directory in [folder,portable]:
		if directory=="" or not DirAccess.dir_exists_absolute(directory):
			continue
		var entries = {}
		for file in DirAccess.get_files_at(directory):
			if file.get_extension().to_lower() in EXTENSIONS:
				entries[file.to_lower()] = directory.path_join(file)
		for id in stems.size():
			if files.has(id):
				continue
			for ext in EXTENSIONS:
				var key = stems[id]+"."+ext
				if entries.has(key):
					files[id] = entries[key]
					break

func source(id):
	return dropped.get(id,files.get(id,""))

func enabled(id):
	return source(id)!="" and not ignored.has(id) and not errors.has(id)

func fail(message):
	reason = message
	return null

func decode(path):
	reason = ""
	var ext = path.get_extension().to_lower()
	if ext not in EXTENSIONS:
		return fail("Choose an Ogg Vorbis, MP3 or WAV file.")
	var file = FileAccess.open(path,FileAccess.READ)
	if not file:
		return fail("Cannot read this track. Check the file and rescan.")
	var size = file.get_length()
	if size>MAX_BYTES:
		return fail("Track exceeds 64 MiB. Try Ogg Vorbis or MP3.")
	if size<64:
		return fail("This file is incomplete.")
	var header = file.get_buffer(64)
	file.close()
	var stream
	match ext:
		"ogg":
			if header.slice(0,4)!="OggS".to_ascii_buffer() or header.slice(29,35)!="vorbis".to_ascii_buffer():
				return fail("Use Ogg Vorbis audio for .ogg files.")
			stream = AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			if header.slice(0,3)!="ID3".to_ascii_buffer() and not (header[0]==255 and (header[1]&224)==224):
				return fail("This file has no MP3 header.")
			stream = AudioStreamMP3.load_from_file(path)
		"wav":
			if header.slice(0,4)!="RIFF".to_ascii_buffer() or header.slice(8,12)!="WAVE".to_ascii_buffer():
				return fail("Use a mono or stereo WAV file.")
			stream = AudioStreamWAV.load_from_file(path)
	if not stream:
		return fail("Could not decode the track. Try exporting it again.")
	var seconds = stream.get_length()
	if not is_finite(seconds) or seconds<MIN_SECONDS or seconds>MAX_SECONDS:
		return fail("Choose a track between 2 seconds and 15 minutes.")
	if stream is AudioStreamWAV:
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.mix_rate*seconds)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	else:
		stream.loop_offset = 0.0
		stream.loop = true
	return stream

func resolve(id):
	if not enabled(id):
		return null
	var stream = decode(source(id))
	if stream:
		durations[id] = stream.get_length()
		mix.attach(self,id,stream)
	else:
		errors[id] = reason
	return stream

func audition(id,path):
	var stream = decode(path)
	if stream:
		dropped[id] = path
		ignored.erase(id)
		errors.erase(id)
		durations[id] = stream.get_length()
		mix.attach(self,id,stream)
	return stream

# This is the one action that writes music. A kept track never replaces
# someone else's work, even when the extensions or letter case differ.
func keep(id):
	if not dropped.has(id):
		return fail("Drop one song here first.")
	var path = dropped[id]
	var stream = decode(path)
	if not stream:
		return null
	var location = ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(location)!=OK:
		return fail("Could not create your Music folder.")
	for entry in DirAccess.get_files_at(location):
		if entry.get_basename().to_lower()==stems[id] and entry.get_extension().to_lower() in EXTENSIONS:
			return fail("This slot already has a song. Move it out of your Music folder before keeping another.")
	var dest = location.path_join(stems[id]+"."+path.get_extension().to_lower())
	if DirAccess.copy_absolute(path,dest)!=OK:
		return fail("Could not save a copy. Check your free space and folder permissions.")
	dropped.erase(id)
	ignored.erase(id)
	scan()
	durations[id] = stream.get_length()
	mix.kept(self,id,path,stream)
	return stream

func open_folder():
	var location = ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(location)!=OK:
		return false
	return OS.shell_open(location)==OK
