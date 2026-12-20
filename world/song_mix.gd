extends RefCounted

# Mixes belong to songs, never to pilots. Store milliseconds so the loop
# marker can move between an audio editor and Godot without sample rounding.
const TYPE = "tyrain-mix-v1"
const FLOOR_DB = -18
const CEILING_DB = 6
const MIN_TAIL = 1000
var states = {}
var message = ""

func settings(bank,id):
	return states.get([id,bank.source(id)],{})

func intro(bank,id):
	return settings(bank,id).get("loop_ms",0)

func trim(bank,id):
	return settings(bank,id).get("gain_db",0)

func location(folder,stem):
	return folder.path_join("Mix").path_join(stem+".json")

func read(path):
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>4096:
		return {}
	var payload = JSON.new()
	if payload.parse(file.get_as_text())!=OK or typeof(payload.data)!=TYPE_DICTIONARY:
		return {}
	return payload.data if payload.data.get("type")==TYPE else {}

func apply(stream,loop_ms):
	if stream is AudioStreamWAV:
		stream.loop_begin = roundi(stream.mix_rate*loop_ms*.001)
	else:
		stream.loop_offset = loop_ms*.001

func attach(bank,id,stream):
	var path = bank.source(id)
	var length = roundi(1000*stream.get_length())
	var state = settings(bank,id)
	if state.get("length_ms")!=length:
		state = {"type":TYPE,"length_ms":length,"loop_ms":0,"gain_db":0,"file":path.get_file()}
		if not bank.dropped.has(id):
			# A portable collection can carry its own mix. A saved personal
			# adjustment takes precedence and never writes beside the EXE.
			for folder in [bank.folder,bank.portable]:
				if folder=="":
					continue
				var data = read(location(folder,bank.stems[id]))
				if data.get("file")!=state.file or data.get("length_ms")!=length:
					continue
				if not data.get("loop_ms") is float or not data.get("gain_db") is float:
					continue
				if data.loop_ms<0 or data.loop_ms>length-MIN_TAIL or data.gain_db<FLOOR_DB or data.gain_db>CEILING_DB:
					continue
				state.loop_ms = roundi(data.loop_ms)
				state.gain_db = roundi(data.gain_db)
				break
		states[[id,path]] = state
	apply(stream,state.loop_ms)

func set_values(bank,id,stream,ms,db):
	var state = settings(bank,id)
	if state.is_empty() or not bank.enabled(id):
		return
	state.loop_ms = clampi(ms,0,state.length_ms-MIN_TAIL)
	state.gain_db = clampi(db,FLOOR_DB,CEILING_DB)
	apply(stream,state.loop_ms)

func kept(bank,id,path,stream):
	var state = states.get([id,path],{})
	if state.is_empty():
		attach(bank,id,stream)
		return
	var copy = state.duplicate()
	copy.file = bank.source(id).get_file()
	states[[id,bank.source(id)]] = copy
	apply(stream,copy.loop_ms)
	message = ""
	if copy.loop_ms or copy.gain_db:
		save(bank,id)

func save(bank,id):
	message = ""
	var state = settings(bank,id)
	if bank.dropped.has(id) or state.is_empty() or not bank.enabled(id):
		message = "Keep a copy before saving a permanent mix."
		return false
	var path = location(ProjectSettings.globalize_path(bank.folder),bank.stems[id])
	if FileAccess.file_exists(path) and read(path).is_empty():
		message = "Another file occupies this mix slot. Your settings still work for this session."
		return false
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK:
		var output = FileAccess.open(path,FileAccess.WRITE)
		if output:
			output.store_string(JSON.stringify(state,"  "))
			output.flush()
			if output.get_error()==OK:
				return true
	message = "Could not write your mix settings. Check disk space and permissions."
	return false
