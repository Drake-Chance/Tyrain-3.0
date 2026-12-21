extends RefCounted

# One selection across four rows. The model, comparison and common test-fire
# command all receive the same eleven parts, airframe and flight computer.
const Fits = preload("res://world/loadouts.gd")
const Hull = preload("res://world/airframes.gd")
const Core = preload("res://world/cores.gd")
const Bio = preload("res://world/biology.gd")
const Lab = preload("res://ui/synergies.gd")
const Rivals = preload("res://world/rivals.gd")
const Textures = preload("res://world/textures.gd")
const Plan = preload("res://ui/set_planner.gd")
const Plates = preload("res://ui/preset_plates.gd")
enum { SAVED, FRAME, CORE, SET }
const SIZES = [3,4,7,4]
const REMOVAL = 6
const CLEAR = Rect2(551,736,202,51)
const ALT = Rect2(765,736,270,51)
const APPLY = Rect2(1047,736,355,51)
var group = SAVED
var cursor = [0,0,0,0]
var plan = Plan.new()
var profile = -1
var plates = Plates.new()

func slot(row,i):
	var width = (755.0-7*(SIZES[row]-1))/SIZES[row]
	return Rect2(roundf(663+(width+7)*i),178+93*row,floorf(width),83)

func enter(h):
	Textures.request([Rivals.ART]+Hull.LIVERY)
	if profile!=h.gear.get_instance_id():
		profile = h.gear.get_instance_id()
		plan.fixed.clear()
		group = SAVED
		cursor = [0,h.gear.airframe,default_core(h.gear),0]
	refresh(h)

func default_core(gear):
	return gear.core if gear.core>=0 else maxi(0,gear.cores.find(true))

func airframe(h):
	select(h,FRAME,h.gear.airframe)

func computer(h):
	select(h,CORE,default_core(h.gear))

func select(h,row,i):
	h.cancel()
	if row!=group or posmod(i,SIZES[row])!=cursor[row]:
		h.g.sfx("tick")
	group = row
	cursor[row] = posmod(i,SIZES[row])
	refresh(h)

func refresh(h):
	if group==SET:
		plan.family = cursor[SET]
		plan.plan(h.gear)
	project(h)

func project(h):
	var gear = h.gear
	var parts = gear.equipped+gear.supports
	var frame = gear.airframe
	var core = gear.core
	var n = cursor[group]
	match group:
		SAVED:
			if gear.builds.slots[n]:
				parts = gear.builds.slots[n]
				frame = gear.builds.frames[n]
				core = gear.builds.cores[n]
		FRAME:
			frame = n
		CORE:
			core = n if n!=REMOVAL else -1
		SET:
			parts = plan.parts
	h.project(parts,frame,core)

func manage(h,op):
	var gear = h.gear
	var builds = gear.builds
	var i = cursor[SAVED]
	var empty = not builds.slots[i]
	var title = "Ship %d"%(i+1)
	if op=="save":
		if not empty and not h.ask("overwrite-%d"%i,"Overwrite %s with the current ship?"%title):
			return
		builds.assign(gear,i)
		h.changed(title+" saved")
	elif op=="clear":
		if empty or not h.ask("clear-%d"%i,"Clear %s? All parts will be kept."%title):
			return
		builds.slots[i] = []
		builds.frames[i] = 0
		builds.cores[i] = -1
		h.changed(title+" cleared. All parts kept.")
	elif not empty:
		if blocked(h,builds.frames[i],builds.cores[i]):
			h.notice("Finish this gate flight before switching airframes or cores",false)
			return
		if builds.current(gear,i):
			h.notice(title+" already equipped")
			return
		if not eligible(gear,builds.frames[i],builds.cores[i]):
			h.notice("Unlock this airframe and core first",false)
			return
		for part in builds.slots[i]:
			if part and gear.locate(part)<0:
				h.notice("Missing part. Save this ship again before fitting.",false)
				return
		if not builds.recall(gear,i):
			h.notice("Free storage space for the displaced parts",false)
			return
		h.source = -1
		h.changed(title+" equipped")
	refresh(h)

func eligible(gear,frame,core):
	return (gear.airframe==frame or Hull.unlocked(gear,frame)) and Core.valid(core,gear.cores)

func blocked(h,frame,core):
	return h.field() and (frame!=h.gear.airframe or core!=h.gear.core)

func fit(h):
	var gear = h.gear
	match group:
		SAVED:
			manage(h,"load" if gear.builds.slots[cursor[SAVED]] else "save")
		FRAME:
			var frame = cursor[FRAME]
			if frame==gear.airframe:
				h.notice(Hull.NAMES[frame]+" already equipped")
			elif not Hull.unlocked(gear,frame):
				h.notice(Hull.LOCK[frame],false)
			elif blocked(h,frame,gear.core):
				h.notice("Finish this gate flight before switching airframes",false)
			else:
				gear.airframe = frame
				h.changed(Hull.NAMES[frame]+" equipped")
		CORE:
			var core = -1 if cursor[CORE]==REMOVAL else cursor[CORE]
			if core==gear.core:
				h.notice("No change to the flight core")
			elif not Core.valid(core,gear.cores):
				h.notice("Defeat "+Rivals.PILOTS[core]+" first",false)
			elif blocked(h,gear.airframe,core):
				h.notice("Finish this gate flight before switching cores",false)
			else:
				gear.core = core
				h.changed("Flight core removed" if core<0 else Core.NAMES[core]+" fitted")
		SET:
			fit_set(h)

func fit_set(h):
	if not plan.swaps:
		h.notice("No matching changes in storage",false)
		return
	if not h.ask("set-%d"%plan.family,"Fit %d changes? Replaced parts go to storage."%plan.swaps):
		return
	# Recall through a transient profile, never through a player's saved slot.
	var gear = h.gear
	for item in plan.parts:
		if item and gear.locate(item)<0:
			refresh(h)
			h.notice("Storage changed. Review the revised set.",false)
			return
	var proposed = Fits.new()
	proposed.slots[0] = plan.parts
	proposed.frames[0] = gear.airframe
	proposed.cores[0] = gear.core
	if not proposed.recall(gear,0):
		h.notice("Free storage space before fitting this set",false)
		return
	h.source = -1
	h.changed("%s    /    %d changes fitted"%[Bio.LINES[plan.family],plan.swaps])
	refresh(h)

# Keep applies only to an actual swap. If the current mount won't change,
# point the pilot to a mount they can review or release.
func review(h):
	var index = Fits.MOUNTS.find(h.port)
	if index in plan.fixed or not is_same(plan.parts[index],plan.current[index]):
		return index
	for i in plan.parts.size():
		if not is_same(plan.parts[i],plan.current[i]):
			return i
	return plan.fixed.front() if plan.fixed else -1

func secondary(h):
	match group:
		SAVED:
			manage(h,"save")
		CORE:
			if cursor[CORE]!=REMOVAL:
				h.trial(h.gear.equipped+h.gear.supports,-1,-2,cursor[CORE])
		SET:
			h.cancel()
			var i = review(h)
			if i<0:
				return
			if Fits.MOUNTS[i]!=h.port:
				h.select_port(Fits.MOUNTS[i])
				return
			if i in plan.fixed:
				plan.fixed.erase(i)
			else:
				plan.fixed.append(i)
			h.g.sfx("tick")
			refresh(h)

func try_set(h):
	if not h.home():
		h.notice("Use the firing range at Breakwater.",false)
		return
	var lab = Lab.new()
	lab.section = Lab.SET
	lab.index = plan.family
	h.trial(lab.sample(h.g),-1,-2,-1,lab)

func click(h,p):
	for row in SIZES.size():
		for n in SIZES[row]:
			if slot(row,n).has_point(p):
				select(h,row,n)
				return true
	if APPLY.has_point(p):
		fit(h)
	elif ALT.has_point(p) and plates.has_alt(self,h):
		secondary(h)
	elif group==SAVED and CLEAR.has_point(p):
		manage(h,"clear")
	elif group==SET and CLEAR.has_point(p):
		try_set(h)
	else:
		return false
	return true

func key(h,code):
	match code:
		KEY_LEFT,KEY_RIGHT:
			select(h,group,cursor[group]+(1 if code==KEY_RIGHT else -1))
		KEY_UP,KEY_DOWN:
			var row = posmod(group+(1 if code==KEY_DOWN else -1),SIZES.size())
			select(h,row,cursor[row])
		KEY_PAGEUP,KEY_PAGEDOWN:
			var step = 1 if code==KEY_PAGEDOWN else -1
			h.select_port(Fits.MOUNTS[posmod(Fits.MOUNTS.find(h.port)+step,Fits.MOUNTS.size())])
		KEY_1,KEY_2,KEY_3:
			select(h,SAVED,code-KEY_1)
		KEY_ENTER,KEY_KP_ENTER:
			fit(h)
		KEY_DELETE,KEY_U:
			# The controller's stick click shares the Upgrade shortcut code.
			# Typing U must never arm a destructive preset action.
			if code==KEY_U and not h.pad:
				return false
			if group==SAVED:
				manage(h,"clear")
		KEY_Q,KEY_R:
			if plates.has_alt(self,h):
				secondary(h)
		KEY_Y:
			if group==SET:
				try_set(h)
		_:
			return false
	return true

func draw(h):
	project(h)
	plates.draw(self,h)
