extends RefCounted

# Proposals borrow actual equipment identities. Creating a proposal never
# moves an item, consumes a roll or changes an existing saved loadout.
const Fits = preload("res://world/loadouts.gd")
const Powers = preload("res://world/set_powers.gd")
const Bio = preload("res://world/biology.gd")
const TAB = Rect2(1159,10,209,44)
const TEST = Rect2(772,786,232,62)
const KEEP = Rect2(291,786,261,62)
const APPLY = Rect2(1024,786,350,62)
const BACK = Rect2(65,786,206,62)
var shown = false
var family = 0
var index = 0
var fixed = []
var parts = []
var swaps = 0
var current = []
var after = []
var note = ""
var confirm = false
var elapsed = 0.0

func open(menu):
	menu.links.shown = false
	menu.reset()
	fixed.clear()
	index = menu.mount
	var gear = menu.game.gear
	family = maxi(0,Bio.family(gear.at(Fits.MOUNTS[index])) if gear.at(Fits.MOUNTS[index]) else 0)
	shown = true
	plan(gear)
	menu.game.sfx("equip")

func weight(gear,item):
	# Prioritize the power threshold, then primary strength, then rarity.
	return int(item.level>=Powers.LEVEL)*100000+gear.power(item)*10+item.tier

func plan(gear):
	confirm = false
	note = ""
	current = gear.equipped+gear.supports
	parts = current.duplicate()
	swaps = 0
	var claimed = []
	for i in fixed:
		if current[i]:
			claimed.append(Fits.MOUNTS[i])
	for i in parts.size():
		if i in fixed:
			continue
		var dock = Fits.MOUNTS[i]
		var slot = gear.mount_type(dock)
		if family!=3 and slot not in Bio.TUNING:
			continue
		var choice = dock
		var best = -1
		for address in [dock]+range(gear.END):
			if address in claimed:
				continue
			var item = gear.at(address)
			if not item or item.slot!=slot or Bio.family(item)!=family:
				continue
			# Keep both wings independent. Do not take a mounted partner
			# away to fill this side, even if it has a higher primary.
			if gear.mounted(address) and address!=dock:
				continue
			var rank = weight(gear,item)
			if rank>best:
				choice = address
				best = rank
		claimed.append(choice)
		parts[i] = gear.at(choice)
		swaps += int(choice!=dock)
	after = gear.stats_for(parts)

func fit(menu):
	var g = menu.game
	if not swaps:
		note = "No changes to fit."
		return
	if not confirm:
		confirm = true
		note = "Old parts go into storage. Saved ships keep their original parts."
		return
	var profile = Fits.new()
	profile.slots[0] = parts
	profile.frames[0] = g.gear.airframe
	profile.cores[0] = g.gear.core
	for i in parts.size():
		if parts[i] and g.gear.locate(parts[i])<0:
			plan(g.gear)
			note = "Inventory changed. Review the new proposal."
			return
	if profile.recall(g.gear,0):
		g.selected = Fits.MOUNTS[index]
		menu.mount = index
		g.update_gear()
		plan(g.gear)
		note = "Fitted. Use Saved ships to remember this combination."
	else:
		confirm = false
		note = "Free some storage space first."

func pin(menu,i):
	index = i
	if i in fixed:
		fixed.erase(i)
	else:
		fixed.append(i)
	plan(menu.game.gear)
	menu.game.sfx("tick")

func choose(menu,n):
	family = posmod(n,4)
	plan(menu.game.gear)
	menu.game.sfx("tick")

func trial(menu):
	var g = menu.game
	if g.flying:
		note = "Dock to test a build."
		return
	confirm = false
	note = ""
	g.drill.planning = true
	g.drill.begin(g,0,0,g.gear.airframe,parts)

func back(menu):
	if confirm:
		confirm = false
		note = ""
	else:
		shown = false
	menu.game.sfx("tick")

func card(i):
	return Rect2(65+i*331,106,316,78)

func row(i):
	return Rect2(65,214+i*49,408,45)

func input(menu,event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4: choose(menu,event.keycode-KEY_1)
			KEY_RIGHT, KEY_D, KEY_TAB: choose(menu,family+1)
			KEY_LEFT, KEY_A: choose(menu,family-1)
			KEY_UP, KEY_DOWN, KEY_W, KEY_S:
				confirm = false
				note = ""
				index = posmod(index+(-1 if event.keycode in [KEY_UP,KEY_W] else 1),11)
				menu.game.sfx("tick")
			KEY_SPACE: pin(menu,index)
			KEY_ESCAPE, KEY_K, KEY_Q: back(menu)
			KEY_R: trial(menu)
			KEY_ENTER, KEY_KP_ENTER: fit(menu)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p = event.position
		for n in 4:
			if card(n).has_point(p):
				choose(menu,n)
				return
		for n in 11:
			if row(n).has_point(p):
				pin(menu,n)
				return
		if KEEP.has_point(p):
			pin(menu,index)
		elif APPLY.has_point(p):
			fit(menu)
		elif TEST.has_point(p):
			trial(menu)
		elif BACK.has_point(p):
			back(menu)

func draw(c,gear):
	var g = c.game
	var pad = g.controls.pad
	var color = Bio.COLORS[family]
	var mouse = c.get_local_mouse_position()
	if not g.options.values.reduced_motion:
		elapsed += minf(.05,c.get_process_delta_time())
	c.box(0,0,1440,900,c.INK)
	c.caption(66,38,"LOADOUTS     /     "+c.Hull.NAMES[gear.airframe].to_upper(),16,c.ORANGE)
	c.label(64,82,"Set planner",40,c.ICE,true)
	c.label(400,49,"Choose a family. Click a row to keep the part you already fly." if not pad else "Use left and right to choose a family. Press Y to keep a fitted part.",19,c.ICE,true)
	c.label(400,81,"Uses your own gear. Prefers level 7 or higher, then primary strength and rarity.",17,c.SILVER)
	var totals = Bio.counts(parts)
	var ready = Powers.tally(parts)
	for i in 4:
		var r = card(i)
		var x = r.position.x
		var tint = Bio.COLORS[i]
		c.frame(r,Color(tint,.13) if i==family else c.PANEL,c.ICE if r.has_point(mouse) else tint if i==family else c.LINE)
		c.label(x+17,139,("" if pad else "%d    "%(i+1))+Bio.LINES[i],23,tint,true)
		c.right(x+297,138,"%d fitted"%totals[i],16,c.ICE)
		c.label(x+17,168,Powers.NAMES[i],16,c.SILVER)
		c.right(x+297,168,"%d / 6  trained"%mini(6,ready[i]),16,c.GREEN if ready[i]>=6 else c.SILVER,true)
		if family==i:
			c.box(x,180,316,4,tint)
	for i in 11:
		var r = row(i)
		var item = parts[i]
		var y = r.get_center().y
		var changed = not is_same(item,current[i])
		var held = i in fixed
		c.frame(r,Color("142d40") if i==index else c.PANEL,c.ICE if r.has_point(mouse) else color if i==index else c.LINE)
		if changed:
			c.box(65,y-22,4,44,c.GREEN)
		if item:
			c.icon(item,Vector2(99,y),43)
		c.caption(130,y-2,g.yard.mount_title(i).to_upper(),12,c.SILVER)
		c.label(130,y+16,gear.title(item) if item else "Empty",16,Color(gear.COLORS[item.tier]) if item else c.DIM,true)
		if item:
			c.right(376,y+6,"Lv. %d"%item.level,15,c.ICE)
		c.right(455,y+6,"KEEP" if held else "SWAP" if changed else "ON SHIP" if item else "",14,c.ORANGE if held else c.GREEN if changed else c.DIM,true)
	var center = Vector2(734,409)
	for i in 11:
		c.line(504+i*46,218,504+i*46,600,Color("102137"))
	for i in 9:
		c.line(500,223+i*46,967,223+i*46,Color("102137"))
	for i in [93,148,181]:
		c.ring(center.x,center.y,i,Color(color,.27),1)
	var model = gear.airframe
	var k = .95
	c.draw_texture_rect(c.Textures.fetch(c.Hull.LIVERY[model]),Rect2(center-Vector2.ONE*168*k,Vector2.ONE*336*k),false,c.Hardware.skin(parts))
	c.Hardware.paint(c,parts,model,center,k,0,false,index,elapsed,true)
	c.Hardware.core(c,gear.core,model,center,k,0)
	c.middle(734,630,"%s     /     %d changes"%[Bio.LINES[family],swaps],21,color,true)
	c.middle(734,662,Powers.EFFECTS[family],16,c.ICE)
	var trained = mini(6,ready[family])
	for i in 6:
		c.box(533+i*68,679,62,5,color if i<trained else c.STEEL)
	var need = 6-trained
	var guide = "Six parts trained. Spend three cells to activate." if need==0 else "%d more at level 7 for %s."%[need,Powers.NAMES[family]]
	c.middle(734,714,guide,16,c.GREEN if not need else c.SILVER,true)
	c.middle(734,740,("Grow living parts in the Shipyard." if family==3 else "Mine wave 6 in "+g.Routes.NAMES[family]+".") if need else "The power fires with your charged shot.",16,c.SILVER)
	c.frame(Rect2(990,214,384,535),c.PANEL)
	c.caption(1012,249,"SHIP TOTALS",17,c.SILVER)
	c.right(1249,249,"AFTER",14,c.AQUA,true)
	c.right(1354,249,"CHANGE",14,c.SILVER,true)
	var baseline = gear.stats()
	for i in 10:
		var y = 289+i*32
		var value = after[i] if i<8 else g.yard.auxiliary(parts,i)
		var d = value-(baseline[i] if i<8 else g.yard.auxiliary(current,i))
		c.label(1012,y,gear.STATS[i],17,c.ICE)
		c.right(1249,y,str(value)+gear.UNITS[i],17,c.ICE,true)
		c.right(1354,y,"%+d"%d+gear.UNITS[i] if d else "–",17,c.GREEN if d>0 else c.RED if d<0 else c.DIM,true)
	c.line(1011,604,1352,604,c.LINE)
	c.caption(1012,638,g.yard.mount_title(index).to_upper(),15,c.SILVER)
	c.label(1012,675,gear.title(current[index]) if current[index] else "Empty",19,c.SILVER,true)
	c.right(1352,675,"NOW",14,c.SILVER)
	c.label(1012,716,gear.title(parts[index]) if parts[index] else "Empty",19,c.ICE,true)
	c.right(1352,716,"PLAN",14,color,true)
	c.button(BACK,("Cancel" if confirm else "Loadouts")+("    [B]" if pad else "    [Esc]"))
	c.button(KEEP,("Release part" if index in fixed else "Keep fitted")+("    [Y]" if pad else "    [Space]"))
	c.middle(659,824,"%d kept"%fixed.size(),16,c.SILVER,true)
	c.button(TEST,"Dock to test" if g.flying else "Test flight"+("    [X]" if pad else "    [R]"),false,g.flying)
	c.button(APPLY,("Confirm fitting" if confirm else "Fit %d changes"%swaps if swaps else "No changes")+("    [A]" if pad else "    [Enter]"),swaps>0,not swaps)
	c.middle(720,880,note if note else "Green marks a swap. Kept mounts stay fitted when you change families.",16,c.ORANGE if confirm else c.SILVER)
