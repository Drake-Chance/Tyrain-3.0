extends RefCounted

# The three calls are a lifetime part of the pilot's story. Warrant resets
# clear the Ministry patrols and evidence separately in rogue.gd.
const Sector = preload("res://world/rogue_map.gd")
const AREAS = [Sector.DRIFT,Sector.CINDER,Sector.MERCY]
const ALL = 7
var calls = 0
# Drift pods can be collected in any order. The tug and ambulance save one
# checkpoint per completed stretch in order. All three bits mean safe in port.
var steps = [0,0,0]

func encode():
	return {"calls":calls,"steps":steps.duplicate()}

func _valid(mask):
	return typeof(mask) in [TYPE_INT,TYPE_FLOAT] and int(mask)==mask and mask>=0 and mask<=ALL

func decode(data):
	if data is not Dictionary or not _valid(data.get("calls",0)):
		return false
	var flags = int(data.get("calls",0))
	var marks = data.get("steps",[0,0,0])
	if marks is not Array or marks.size()!=AREAS.size():
		return false
	var restored = []
	for i in marks.size():
		if not _valid(marks[i]) or (marks[i]!=0 and not (flags & (1<<i))):
			return false
		if i>0 and int(marks[i]) not in [0,1,3,ALL]:
			return false
		restored.append(int(marks[i]))
	calls = flags
	steps = restored
	return true

func called(area):
	return area in AREAS and (calls & (1<<(area-1)))!=0

func saved(area):
	return area in AREAS and steps[area-1]==ALL

func active(area):
	return called(area) and not saved(area)

func open(area):
	if area not in AREAS or called(area):
		return false
	calls |= 1<<(area-1)
	return true

func marked(area,index):
	return area in AREAS and index in range(3) and (steps[area-1] & (1<<index))!=0

func progress(area):
	var total = 0
	for i in 3:
		total += int(marked(area,i))
	return total

func mark(area,index):
	if not active(area) or index not in range(3) or marked(area,index):
		return false
	if area!=Sector.DRIFT and index!=progress(area):
		return false
	steps[area-1] |= 1<<index
	return true

func count():
	var total = 0
	for area in AREAS:
		total += int(saved(area))
	return total
