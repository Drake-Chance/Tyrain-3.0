extends "res://tests/explore_mounts.gd"

# Exercise the real input path and the exact labels sent to the canvas.
# A recording surface checks text layout even with the headless renderer.
class Surface:
	const Bay = preload("res://ui/ship_bay.gd")
	const Fit = Bay.Fit
	const PORTS = Bay.PORTS
	const NAMES = Bay.NAMES
	const ICE = Bay.ICE
	const SILVER = Bay.SILVER
	const DIM = Bay.DIM
	const GREEN = Bay.GREEN
	const RED = Bay.RED
	const PEARL = Bay.PEARL
	const AQUA = Bay.AQUA
	const INK = Bay.INK
	const LINE = Bay.LINE
	const STEEL = Bay.STEEL
	var bay
	var gear
	var port
	var source
	var confirmation
	var mouse
	var pad
	var pin
	var bold
	var areas = []
	var strings = []
	var highlights = []
	var errors = []
	var cells = 0

	func _init(h):
		bay = h
		gear = h.gear
		port = h.port
		source = h.source
		confirmation = h.confirmation
		pad = h.pad
		mouse = h.mouse
		bold = h.bold
		h.parts.draw(self)

	func item(): return bay.item()
	func fitted(): return bay.fitted()
	func picked(): return bay.picked()
	func home(): return bay.home()
	func address(i): return bay.address(i)
	func index_of(addr): return bay.index_of(addr)
	func propose(part): bay.propose(part)
	func short(title,key,button): return bay.short(title,key,button)
	func draw_line(_p,_q,_color,_width): pass
	func box(_x,_y,_w,_h,_color): pass
	func ring(_x,_y,_r,_color,_width): pass
	func draw_circle(_p,_r,_color): pass
	func draw_arc(_p,_r,_a,_b,_n,_tint,_w,_aa): pass
	func halo(_p,_r,_color): pass
	func meter(_x,_y,_w,_f,_color,_h): pass
	func draw_texture_rect_region(_atlas,_dest,_src): pass
	func icon(_part,_p,_size): pass
	func corner(_r,_active=false): pass
	func cut_panel(_r,_tint,_bevel): pass
	func chevron(_p,_ink,_k=1.,_side=1): pass

	func draw_rect(r,ink,fill=true,_width=1):
		if ink==bay.parts.Grid.POCKET:
			cells += 1
		if ink==AQUA and not fill:
			var i = bay.parts.Grid.hit(r.get_center())
			if not i in highlights:
				highlights.append(i)

	func measure(x,y,copy,face,size,align=0.,width=0):
		var w = face.get_string_size(str(copy),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		while width and size>13 and w>width:
			size -= 1
			w = face.get_string_size(str(copy),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var rect = Rect2(x-align*w,y-size,w,size+2)
		if not bay.parts.BOUNDS.encloses(rect) or (width and w>width):
			errors.append("Clipped text '%s' at %s, available width %d"%[str(copy),rect,width])
		for i in areas.size():
			if rect.intersects(areas[i]):
				errors.append("Overlap '%s' and '%s'"%[str(copy),strings[i]])
		areas.append(rect)
		strings.append(str(copy))

	func label(x,y,text,size,_ink,strong=false):
		measure(x,y,text,bold if strong else bay.font,size)

	func caption(x,y,text,size,_ink):
		measure(x,y,text,bay.SECTION_FONT,size)

	func fit_text(x,y,text,width,size,_ink,strong=false):
		measure(x,y,text,bold if strong else bay.font,size,0,width)

	func right(x,y,text,size,_ink,strong=false):
		measure(x,y,text,bold if strong else bay.font,size,1.)

	func middle(x,y,text,size,_ink,strong=false):
		measure(x,y,text,bold if strong else bay.font,size,.5)

	func action(r,text,_primary=false,_enabled=true,_selected=false):
		var size = 18 if r.size.y>=48 else 16
		measure(r.get_center().x,r.get_center().y+size*.35,text,bold,size,.5,r.size.x-15)

func render():
	var before = bay.source
	var port = bay.port
	var screen = Surface.new(bay)
	check(screen.errors.is_empty()," / ".join(screen.errors))
	check(bay.source==before and bay.port==port,"Painting cannot move the selection")
	check(screen.cells==64,"Both holds are always visible")
	var choices = kit.alternatives(port).map(func(addr):return bay.index_of(addr))
	check(screen.highlights==choices,"All and only compatible items receive a rim")
	var proposed = bay.candidate
	check(proposed.size()==11 and is_same(proposed[bay.PORTS.find(port)],item()),"The hull shows the same part as the selected card")
	if bay.picked():
		var preview = bay.Fit.project(kit,item(),port)
		check(kit.stats_for(proposed)==preview.after,"The ship totals match the preview")
		check(kit.title(item()) in screen.strings and bay.short("Equip","Enter","A") in screen.strings,"Identified spare and equip action")
		for change in preview.changes:
			var value = "%+d%s"%[change[2]-change[1],Gear.UNITS[change[0]]]
			check(value in screen.strings,"Actual ship delta is visible for "+Gear.STATS[change[0]])
		var note = bay.Fit.breakpoint_note(preview)
		if note:
			check(note in screen.strings,"Chip and family breakpoint effects are visible")
	return screen

func mouse_only():
	tap(KEY_I)
	var spare = item()
	var current = bay.fitted()
	render()
	click(parts.TRANSFER.get_center())
	check(bay.source==Gear.RESERVE and is_same(item(),spare),"Transfer keeps the chosen item in view")
	click(parts.PIN.get_center())
	check(kit.protected_item(item()),"Pin the actual spare")
	click(parts.SELL.get_center())
	check(not bay.confirmation and is_same(item(),spare),"No sale prompt for a locked item")
	click(parts.PIN.get_center())
	click(parts.SELL.get_center())
	check(bay.confirmation.begins_with("sell"),"One click asks before selling")
	render()
	click(parts.FITTED.get_center())
	check(not bay.picked() and not bay.confirmation and is_same(item(),current),"The fitted card clears the sale")
	render()
	click(parts.option(0).get_center())
	check(is_same(item(),spare),"The spare row opens its own comparison")
	click(parts.EQUIP.get_center())
	check(is_same(item(),spare) and not bay.picked() and is_same(kit.reserve[0],current),"Fitted hull stays visible after equipping")
	click(parts.EQUIP.get_center())
	check(bay.picked() and is_same(item(),current) and is_same(bay.fitted(),spare),"Compare cannot undo the swap")
	click(parts.REMOVE.get_center())
	check(bay.confirmation.begins_with("remove") and is_same(bay.fitted(),spare),"Removal asks first")
	render()
	click(parts.REMOVE.get_center())
	check(not bay.fitted() and not bay.picked() and is_same(kit.cargo[0],spare),"Removal really leaves a visible empty socket")
	render()
	click(parts.option(1).get_center())
	check(bay.source==Gear.RESERVE and is_same(item(),current),"A second suggestion keeps its stash address")
	click(parts.EQUIP.get_center())
	check(is_same(item(),current) and not bay.picked(),"Empty mount filled")
	mount(4)
	var shield = bay.fitted()
	click(parts.EQUIP.get_center())
	check(bay.confirmation.begins_with("remove") and is_same(bay.fitted(),shield),"No-spare action requires confirmation")
	render()
	select_cell(0)
	check(not bay.confirmation and is_same(item(),spare),"Selecting a stored item cancels the removal")
	click(parts.TRANSFER.get_center())
	click(parts.TRANSFER.get_center())
	check(bay.source==0 and is_same(item(),spare),"Moving both directions preserves the exact part")
	click(bay.BACK.get_center())
	check(not bay.visible and mode.visible,"A single Back returns to Explore")

func focus_grid():
	tap(KEY_O)
	for i in 64:
		var part = kit.roll(i%10,i%4)
		part.level = 1+i%10
		part.xp = maxi(0,kit.need(part)-1)
		if part.level>=4 and i%3==0:
			part.chip = i%4
		if i%7==0:
			part.locked = true
		kit.put(bay.address(i),part)
		check(parts.Grid.hit(parts.cell(i).get_center())==i,"Exact grid target "+str(i))
		check(parts.pocket(parts.shelf(i))==i,"Visual row and physical addresses agree")
	kit.put(bay.address(14),Gear.Foundry.reward(kit))
	for i in 10:
		kit.put(bay.address(i+16),kit.graft(i))
		kit.put(bay.address(i+32),kit.relic(i))
	for i in 64:
		select_cell(i)
		check(slot()==i and is_same(item(),kit.at(bay.address(i))),"Click any spare, including dimmed ones")
		render()
	select_cell(7)
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(slot()==32,"D-pad crosses the central gutter")
	pad(JOY_BUTTON_DPAD_UP)
	check(slot()==56,"D-pad wraps the four rows in Stash")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_LEFT)
	check(slot()==7,"Return to the right edge of Cargo")
	var fixed = item()
	var motion = InputEventMouseMotion.new()
	motion.position = parts.cell(0).get_center()
	motion.relative = Vector2.ONE
	game._input(motion)
	var frame = render()
	check(is_same(item(),fixed) and frame.pin==32 and kit.title(fixed) in frame.strings,"Hover indicates a mount without retargeting Equip")
	tap(KEY_RIGHT)
	check(bay.mouse.x<0 and slot()==32,"Keyboard navigation retires the pointer")
	for i in 11:
		mount(i)
		render()
		mount(i)
		render()
	tap(KEY_ESCAPE)

func thresholds():
	for i in 64:
		kit.put(bay.address(i),null)
	for i in 8:
		var part = kit.roll(i,3,0 if i<5 else 1)
		part.level = 5
		part.chip = 0 if i<5 else 1
		kit.put(32+i,part)
	var next = kit.roll(5,3,0)
	next.level = 9
	next.xp = kit.need(next)-1
	next.chip = 0
	kit.put(0,next)
	tap(KEY_I)
	select_cell(0)
	var preview = bay.Fit.project(kit,next,37)
	check(preview.chips.size()==2 and preview.families!=preview.was,"Simultaneous chip gain and loss with a family transition")
	render()
	pad(JOY_BUTTON_A)
	check(run.stats==preview.after and is_same(kit.at(37),next),"Flight totals match all advertised effects")
	render()
	pad(JOY_BUTTON_A)
	check(bay.picked() and is_same(kit.at(37),next),"A compares, without re-equipping, after the swap")
	render()
	pad(JOY_BUTTON_B)

func review_new():
	var a = kit.graft(6)
	a.level = 10
	a.chip = 1
	a.mastery = 1
	var b = kit.relic(0)
	b.level = 10
	b.mastery = 0
	b.chip = 0
	b.locked = true
	kit.put(0,b)
	kit.put(kit.RESERVE+1,a)
	kit.recent = [a,b]
	tap(KEY_I)
	var screen = render()
	check(is_same(item(),a) and parts.fresh(bay) and parts.remaining(bay)==1,"Recent entries use the exact stash address")
	check("NEW" in screen.strings and Gear.Mastery.name(a) in screen.strings,"Identify fresh, mastered organic hardware")
	click(parts.FIND.get_center())
	screen = render()
	check(is_same(item(),b) and parts.remaining(bay)==0 and kit.recent.size()==1,"Review next keeps only the current find")
	check(bay.short("Next spare","PgDn","RB") in screen.strings,"No review button loops to an already selected part")
	click(parts.FIND.get_center())
	check(is_same(item(),a) and not parts.fresh(bay) and kit.recent.is_empty(),"Next spare cycles even when every find is read")
	axis(JOY_AXIS_LEFT_Y,-1)
	axis(JOY_AXIS_LEFT_Y,0)
	var installed = bay.item()
	pad(JOY_BUTTON_BACK)
	check(is_same(installed,bay.fitted()) and bay.confirmation.begins_with("remove"),"View confirms before removing while a spare is available")
	render()
	pad(JOY_BUTTON_BACK)
	check(not bay.fitted() and not bay.picked() and kit.locate(installed)>=0,"The controller can reach a fitted socket without sacrificing its part")
	pad(JOY_BUTTON_B)

func crowded_comparison():
	# A wing may change both chip trios, four rolls and the wing's own power.
	# Start with identical copies and grow the comparison one row at a time.
	for i in 8:
		var part = kit.roll(i,1,0)
		part.level = 4
		if i<4:
			part.chip = i/2
		kit.put(Gear.CAPACITY+i,part)
	var old = kit.roll(8,2,0)
	old.level = 7
	old.mods = {"2":3,"3":5}
	var spare = old.duplicate(true)
	kit.put(Gear.SUPPORT,old)
	kit.put(1,spare)
	tap(KEY_I)
	select_cell(1)
	if bay.port!=Gear.SUPPORT:
		tap(KEY_Q)
	check("No change to ship stats" in render().strings,"Equal rolls never invent a stat advantage")
	spare.base += 1
	render()
	spare.mods["2"] = 1
	render()
	spare.mods = {"6":14,"7":28}
	render()
	old.chip = 0
	spare.chip = 1
	var preview = bay.Fit.project(kit,spare,bay.port)
	check(preview.changes.size()==9 and preview.chips.size()==2,"Eight changed totals and wing power")
	render()
	kit.put(Gear.RESERVE+5,spare.duplicate(true))
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	var screen = render()
	check(bay.source==Gear.RESERVE+5 and "LB" in screen.strings and "RB" in screen.strings,"Controller labels track matching spare navigation")
	tap(KEY_ESCAPE)

func empty_sockets():
	for i in 64:
		kit.put(bay.address(i),null)
	kit.scrap = 5000
	tap(KEY_I)
	for port in bay.PORTS:
		var installed = kit.at(port)
		kit.put(port,null)
		bay.select_port(port)
		var screen = render()
		var craftable = kit.mount_type(port) in [0,1,8,9]
		check((bay.short("View recipes","Enter","A") in screen.strings)==craftable,"Show only weapon or support recipes")
		tap(KEY_ENTER)
		tap(KEY_ENTER)
		check(kit.scrap==5000 and kit.free_slot()==0 and not kit.at(port),"Double activation cannot spend scrap or fit a part")
		if craftable:
			check(bay.page=="craft" and bay.craft.mount==port and not bay.confirmation.is_empty(),"Enter previews the selected socket and requests explicit purchase confirmation")
			click(bay.tab(0).get_center())
			click(parts.EQUIP.get_center())
			check(bay.page=="craft" and bay.craft.mount==port and not bay.confirmation,"Clicking View recipes leaves the new preview unarmed")
			click(bay.tab(0).get_center())
		else:
			check(bay.page=="parts" and not bay.confirmation,"An empty systems mount cannot jump to a locked relic")
		kit.put(port,installed)
	tap(KEY_ESCAPE)

func test():
	seed(733)
	path = "user://parts-%d.json"%Time.get_ticks_usec()
	boot()
	bay = game.ship_ui
	parts = bay.parts
	kit = game.gear
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	mouse_only()
	focus_grid()
	thresholds()
	crowded_comparison()
	review_new()
	empty_sockets()
	game.stop_audio()
	game.free()
	for file in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("%d of %d Ship parts checks passed"%[checks-failures,checks])
	quit(int(failures>0))
