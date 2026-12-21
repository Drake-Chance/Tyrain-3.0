extends "res://tests/expedition.gd"

const Hardware = preload("res://world/hardware.gd")
const PORTS = Gear.Loadouts.MOUNTS
var bay
var model
var viewer

func hit_targets(frame):
	var three_d = viewer.active()
	var glass = model.Dock.GLASS
	for i in PORTS.size():
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var p = model.point(frame,i,side)
			var context = "%s / %s / %d"%[Gear.Hull.NAMES[frame],bay.NAMES[i],side]
			if three_d:
				var group = viewer.room.pieces[i]
				var part = group[1 if group.size()==2 and side>0 else 0]
				var at = viewer.room.camera.unproject_position(part.node.global_position)
				var expected = glass.position+glass.size*at/Vector2(viewer.room.size)
				check(expected.is_equal_approx(p),context+" follows the actual 3D mount")
			else:
				check(p==model.Dock.CENTER+Hardware.port(frame,i,side),context+" matches the flight socket")
			check(glass.grow(-18).has_point(p),context+" is inside the ship panel")
			for offset in [Vector2.ZERO,Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
				check(model.piece(frame,p+offset*7)==i,context+" handles clicks around the socket center")
	check(model.piece(frame,glass.position+Vector2.ONE*4)<0,"No phantom mount on the deck")
	check(model.piece(frame,model.tile(0).get_center())<0,"No hull hits in the equipment grid")

func layout():
	var buttons = []
	for i in PORTS.size()+2:
		var r = model.tile(i)
		check(model.PANEL.encloses(r) and not model.Dock.GLASS.intersects(r),"Cards stay below the model")
		for previous in buttons:
			check(not r.intersects(previous),"No overlapping cards")
		buttons.append(r)
	check(not model.click(bay,model.PANEL.end+Vector2.ONE),"The panel does not capture other tools")
	check(not model.click(bay,model.tile(0).position+Vector2(116,30)),"Gutter does not select neighbors")
	for frame in Gear.Hull.NAMES.size():
		hit_targets(frame)
	for i in PORTS.size():
		click(model.tile(i).get_center())
		check(bay.port==PORTS[i] and bay.page=="parts","One mount per equipment card")
	for core in [false,true]:
		click(model.build_link(core).get_center())
		check(bay.page=="builds" and bay.builds.group==(bay.builds.CORE if core else bay.builds.FRAME),
			"Frame and flight core links open the corresponding inline row")
	for i in bay.PAGES.size():
		click(bay.tab(i).get_center())
		var id = (i+2)%PORTS.size()
		click(model.point(bay.frame_id,id))
		check(bay.port==PORTS[id] and bay.page==bay.PAGES[i],"The ship stays clickable in "+bay.page)
	click(bay.tab(0).get_center())

func stock():
	var gear = Gear.new()
	gear.initial(false)
	for i in Gear.SLOTS.size():
		var item = gear.roll(i)
		gear.cargo[2*i+1] = item
		gear.reserve[i] = item.duplicate(true)
	var available = model.counts(gear)
	for port in PORTS:
		var slot = gear.mount_type(port)
		check(available[slot]==gear.alternatives(port).size(),"Count every matching spare in Cargo and Stash")
	check(available[8]==2,"Both wings share all spares, without counting each other")
	gear.cargo.fill(gear.supports[0])
	gear.reserve.fill(gear.supports[1])
	check(model.counts(gear)[8]==64,"Counts support two full bays")

func rare_hardware():
	var parts = (bay.gear.equipped+bay.gear.supports).duplicate(true)
	parts[0].level = 10
	parts[0].mastery = 1
	parts[2] = bay.gear.specimen(0,0)
	parts[3] = Gear.Freight.item(Gear.Freight.REACH)
	parts[6] = Gear.Freight.item(Gear.Freight.DRIFT)
	parts[8] = Gear.Foundry.reward(bay.gear)
	bay.project(parts,0,3)
	viewer.sync(bay)
	for i in [0,2,3,6,8]:
		check(viewer.room.pieces[i][0].node.get_child_count()>3,"Special hardware has its own physical detail")
	var shape = viewer.room.shape_cache[Hardware.tile(parts[8])]
	bay.project(parts,2,1)
	viewer.sync(bay)
	check(is_same(shape,viewer.room.shape_cache[Hardware.tile(parts[8])]),"Switching hulls reuses sampled equipment geometry")
	check(viewer.snapshot==parts and viewer.room.vines.get_child_count()>0,"Organic lines survive an airframe change")

func inspect_ship():
	var anchor = bay.port
	click(viewer.BUTTON.get_center())
	check(viewer.active() and bay.port==anchor and bay.visible,"Inspect on the same Ship screen")
	check(viewer.room.pieces.size()==11,"Separate meshes for eleven mounts")
	for frame in Gear.Hull.NAMES.size():
		bay.project(bay.gear.equipped+bay.gear.supports,frame,frame)
		viewer.sync(bay)
		check(viewer.room.variant==frame and viewer.room.core==frame,"Reflect inline airframe and computer previews")
		for angle in [-1,0,1]:
			check(viewer.index==angle,"Three manual inspection angles")
			hit_targets(frame)
			click(viewer.RIGHT.get_center())
	var displayed = viewer.room
	click(viewer.LEFT.get_center())
	check(viewer.index==1 and viewer.room==displayed,"Turning reuses the same ship geometry")
	rare_hardware()
	var installed = bay.gear.equipped+bay.gear.supports
	var empty = installed.duplicate()
	empty.fill(null)
	bay.project(empty)
	viewer.sync(bay)
	check(viewer.room.pieces[0][0].node.get_child_count()==0,"Empty mount stays clickable without a weapon")
	hit_targets(bay.frame_id)
	bay.reset_preview()
	viewer.sync(bay)
	for i in PORTS.size():
		click(model.point(bay.frame_id,i))
		check(bay.port==PORTS[i] and bay.page=="parts","Clicking a mounted 3D part focuses its card")
	var cargo = bay.gear.cargo[0]
	bay.inspect(0)
	bay.propose(cargo)
	viewer.sync(bay)
	check(viewer.snapshot[0]==cargo and not is_same(viewer.snapshot[0],cargo),"3D weapon follows the proposed part")
	var mesh = viewer.room.pieces[0][0].node
	viewer.sync(bay)
	check(mesh==viewer.room.pieces[0][0].node,"Idle drawing keeps the mesh")
	click(viewer.BACK.get_center())
	check(not viewer.active() and bay.visible and bay.source==0,"Top view preserves the current selection")
	click(viewer.BUTTON.get_center())
	tap(KEY_ESCAPE)
	check(not viewer.active() and not bay.visible,"One Back closes Ship and releases the inspection viewport")
	tap(KEY_I)
	check(not viewer.active() and bay.visible,"Every new visit starts in the portrait")

func duplicate_roll():
	var parts = bay.gear.equipped+bay.gear.supports
	parts[0] = parts[0].duplicate(true)
	bay.project(parts)
	check(model.proposed(bay,0) and not model.proposed(bay,1),"Identical roll on another item is still a swap")
	bay.switch("builds")
	bay.project(parts)
	check(model.proposed(bay,0),"A saved ship can refer to a second copy of a part")
	bay.switch("upgrade")
	bay.project(parts)
	check(not model.proposed(bay,0),"Upgrade forecasts ignore unchanged copies")
	bay.switch("parts")

func stick_view(value):
	var event = InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_RIGHT_X
	event.axis_value = value
	game._input(event)

func cycle_views():
	var port = bay.port
	for angle in [-1,0,1]:
		tap(KEY_V)
		check(viewer.active() and viewer.index==angle,"V cycles through the three inspection angles")
	tap(KEY_V)
	check(not viewer.active() and bay.port==port and bay.visible,"A fourth step restores portrait without changing selection")

	for angle in [-1,0,1]:
		stick_view(0.)
		stick_view(-1. if angle==0 else 1.)
		check(viewer.active() and viewer.index==angle and bay.pad,"One step per right-stick flick")
		stick_view(.87)
		check(viewer.index==angle,"Held stick cannot repeat the turn")
	stick_view(0.)
	stick_view(.9)
	stick_view(0.)
	check(not viewer.active() and bay.port==port and bay.visible,"Right stick also returns to portrait")

func refit():
	var latch = model.latch
	var motion = bay.options.values.reduced_motion
	bay.options.values.reduced_motion = false
	bay.inspect(0)
	bay.propose(bay.item())
	latch.sync(bay)
	check(not latch.mounts,"Previewing never starts the installation effect")
	var part = bay.item()
	bay.equip()
	latch.sync(bay)
	check(latch.mounts==[0] and is_same(latch.fitted[0],part),"Latch follows the committed main gun swap")
	bay.clock += 1.
	latch.sync(bay)
	check(not latch.mounts,"Worklights stop after the parts lock in")
	bay.pin_item()
	latch.sync(bay)
	check(not latch.mounts,"Applying a pin does not replay the installation")
	bay.options.values.reduced_motion = true
	bay.inspect(0)
	bay.equip()
	latch.sync(bay)
	check(not latch.mounts,"Reduced motion skips the latch animation")
	bay.options.values.reduced_motion = motion

func test():
	seed(77)
	path = "user://ship-model-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	tap(KEY_I)
	bay = game.ship_ui
	model = bay.model
	viewer = model.viewer
	check(bay.visible and not viewer.active(),"Start with the top view")
	var gear = bay.gear
	var before = (gear.equipped+gear.supports+gear.cargo+gear.reserve).duplicate(true)
	var fitted = [gear.airframe,gear.core,gear.scrap,gear.spores]
	layout()
	stock()
	inspect_ship()
	duplicate_roll()
	cycle_views()
	check(before==gear.equipped+gear.supports+gear.cargo+gear.reserve,"Inspecting does not edit equipment or inventory")
	check(fitted==[gear.airframe,gear.core,gear.scrap,gear.spores],"Inspecting does not change hull or spend resources")
	refit()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Ship model checks passed"%[checks-failures,checks])
	quit(int(failures>0))
