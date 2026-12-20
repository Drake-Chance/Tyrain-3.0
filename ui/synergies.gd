extends RefCounted

# Read only the fitted pieces. Trials always use separate blueprints and
# return to the same row without touching the pilot's loadouts or chip stock.
const Gear = preload("res://gear.gd")
const Bio = Gear.Bio
const Fits = Gear.Loadouts
const Powers = preload("res://world/set_powers.gd")
const Links = preload("res://world/reactions.gd")
const Hardware = preload("res://world/hardware.gd")
const ENTRY = Rect2(1237,23,153,43)
const TAB = Rect2(938,10,205,44)
const BACK = Rect2(62,786,221,61)
const TRY = Rect2(766,786,267,61)
const OPEN = Rect2(1050,786,328,61)
const SKILL = Rect2(535,857,372,39)
const PAGES = ["Equipment sets","Chip powers","Weapon links"]
const TITLES = [Bio.LINES,Fits.NAMES,Links.NAMES]
const TINTS = [Bio.COLORS,Fits.COLOR,Links.TINT]
enum { SET, CHIP, LINK }
var shown = false
var section = SET
var index = 0
var parts = []
var totals = []
var trained = []
var chips = []
var weapons = []
var elapsed = 0.0
var direct = false

func open(menu,from_hangar=false):
	menu.links.shown = false
	menu.planner.shown = false
	menu.reset()
	var gear = menu.game.gear
	parts = gear.equipped+gear.supports
	totals = Bio.counts(parts)
	trained = Powers.tally(parts)
	chips = Fits.counts(parts)
	weapons = Links.read(parts)
	shown = true
	direct = from_hangar
	section = SET
	index = totals.find(totals.max())
	menu.game.sfx("equip")

func page(n):
	section = posmod(n,3)
	index = 0
	for i in TITLES[section].size():
		if count(i)>count(index):
			index = i

func count(n):
	if section==SET:
		return totals[n]
	if section==CHIP:
		return chips[n]
	var pair = Links.PAIRS[n]
	return int(pair[0] in weapons)+int(pair[1] in weapons)

func member(i):
	var item = parts[i]
	if not item:
		return false
	match section:
		SET: return Bio.family(item)==index
		CHIP: return item.get("chip",-1)==index
		_: return i in Links.MOUNTS and item.get("chip",-1) in Links.PAIRS[index]

func target(menu):
	# Prefer an open socket. Never suggest replacing the other half of a link.
	var priority = -1
	var best = -1
	var desired = index
	var allowed = range(11)
	if section==LINK:
		allowed = Links.MOUNTS
		desired = Links.PAIRS[index][0]
		if desired in weapons:
			desired = Links.PAIRS[index][1]
	for i in allowed:
		var item = parts[i]
		if not item or member(i):
			continue
		var score = 30 if item.level>=4 and not item.has("chip") else 20 if item.level>=4 else item.level
		if score>priority:
			best = i
			priority = score
	menu.page = 0
	menu.mount = best if best>=0 else allowed[0]
	menu.chip = desired

func follow(menu):
	shown = false
	if section==SET:
		menu.planner.open(menu)
		menu.planner.choose(menu,index)
	elif section==LINK and count(index)==2:
		menu.page = 0
		menu.links.open(menu)
		menu.links.index = weapons.find(Links.PAIRS[index][0])
	else:
		target(menu)
		menu.game.sfx("equip")

func sample(g):
	var result = []
	for i in 11:
		var kind = g.gear.mount_type(Fits.MOUNTS[i])
		var model = index if section==SET else 0
		var item = g.yard.blueprint(kind,Gear.NAMES[kind].size() if model==3 else model)
		item.level = 7 if section==SET else 4
		if section==CHIP and i<6:
			item.chip = index
		if section==LINK and i in Links.MOUNTS:
			item.chip = Links.PAIRS[index][Links.MOUNTS.find(i)%2]
		result.append(item)
	return result

func trial(menu):
	var g = menu.game
	if g.flying:
		return
	g.drill.lab = self
	g.drill.begin(g,0,0,g.gear.airframe,sample(g))

func tab(i):
	return Rect2(491+i*297,50,287,60)

func row(i):
	var gap = 97 if section==LINK else 146
	return Rect2(62,172+gap*i,367,gap-11)

func input(menu,event):
	if event is InputEventMouseButton and event.pressed:
		var p = event.position
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			index = posmod(index+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),TITLES[section].size())
		elif event.button_index==MOUSE_BUTTON_LEFT:
			for i in 3:
				if tab(i).has_point(p):
					page(i)
			for i in TITLES[section].size():
				if row(i).has_point(p):
					index = i
			if TRY.has_point(p):
				trial(menu)
				return
			elif OPEN.has_point(p):
				follow(menu)
				return
			elif BACK.has_point(p):
				close(menu)
				return
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_S, KEY_K: close(menu)
			KEY_LEFT: page(section-1)
			KEY_RIGHT, KEY_TAB: page(section+1)
			KEY_1, KEY_2, KEY_3: page(event.keycode-KEY_1)
			KEY_UP, KEY_DOWN: index = posmod(index+(-1 if event.keycode==KEY_UP else 1),TITLES[section].size())
			KEY_R: trial(menu)
			KEY_ENTER, KEY_KP_ENTER: follow(menu)
			_: return
	else:
		return
	menu.game.sfx("tick")

func close(menu):
	shown = false
	if direct:
		menu.hide()
	menu.game.sfx("tick")

func cards(c,mouse):
	for i in TITLES[section].size():
		var r = row(i)
		var y = r.position.y
		var tint = TINTS[section][i]
		var picked = i==index
		c.frame(r,c.PANEL.lerp(tint,.13 if picked else .0),c.ICE if r.has_point(mouse) else tint if picked else c.LINE)
		if picked:
			c.box(62,y,5,r.size.y,tint)
		var total = count(i)
		c.label(85,y+36,TITLES[section][i],23,tint,true)
		if section==LINK:
			for k in 2:
				var color = Links.PAIRS[i][k]
				var p = Vector2(344+k*43,y+43)
				Fits.icon(c,color,p,38)
				if color in weapons:
					c.ring(p.x,p.y,21,c.GREEN,2)
			c.label(85,y+66,"Linked" if total==2 else "%d / 2 colors"%total,17,c.GREEN if total==2 else c.SILVER,true)
		else:
			var power = Powers.NAMES[i] if section==SET else Fits.SPECIALS[i]
			var active = trained[i] if section==SET else total
			if section==SET:
				c.right(405,y+35,"%d fitted"%total,17,c.ICE)
			else:
				Fits.icon(c,i,Vector2(380,y+43),63)
			c.label(85,y+70,power,20,c.ICE,true)
			for k in 6:
				c.box(85+k*54,y+86,49,5,tint if k<active else c.STEEL)
			var status = "Power online" if active>=6 else ("%d / 6 at level 7"%active if section==SET else "%d / 6 chips fitted"%active)
			c.label(85,y+117,status,16,c.GREEN if active>=6 else c.SILVER,true)

func diagram(c,gear,tint):
	var id = gear.airframe
	var center = Vector2(722,362)
	var scale_factor = 1.05
	for i in 13:
		c.line(466+i*43,178,466+i*43,543,Color("102137"))
	for i in 9:
		c.line(463,186+i*43,983,186+i*43,Color("102137"))
	for r in [96,139,177]:
		c.ring(center.x,center.y,r,Color(tint,.25))
	var size = Vector2.ONE*336*scale_factor
	c.draw_texture_rect(c.Textures.fetch(c.Hull.LIVERY[id]),Rect2(center-size*.5,size),false,Hardware.skin(parts))
	Hardware.paint(c,parts,id,center,scale_factor,0,false,-1,elapsed,true)
	Hardware.core(c,gear.core,id,center,scale_factor,0)
	for i in parts.size():
		if not member(i):
			continue
		var color = tint if section!=LINK else Fits.COLOR[parts[i].chip]
		for side in [-1,1] if Hardware.paired(i) else [1]:
			var p = center+Hardware.port(id,i,side)*scale_factor
			var radius = clampf(Hardware.SIZES[i].length()*.37,19,34)
			for j in 4:
				var angle = j*PI*.5+elapsed*.62
				c.draw_arc(p,radius,angle-.49,angle+.49,14,c.INK,5,true)
				c.draw_arc(p,radius,angle-.49,angle+.49,14,color,2,true)

func mounts(c,gear,tint):
	for i in 11:
		var item = parts[i]
		var y = 172+i*53
		var active = member(i)
		var tone = Fits.COLOR[item.chip] if active and section==LINK else tint
		c.frame(Rect2(1012,y,366,49),c.PANEL.lerp(tone,.12 if active else .0),tone if active else c.LINE)
		if item:
			c.icon(item,Vector2(1044,y+25),47)
		c.caption(1077,y+19,c.game.yard.mount_title(i).to_upper(),13,c.SILVER)
		c.label(1077,y+39,gear.title(item) if item else "Empty",17,c.ICE if active else c.SILVER,true)
		if item:
			if section!=SET and item.has("chip"):
				Fits.icon(c,item.chip,Vector2(1342,y+25),42)
			else:
				var badge = "Lv. %d"%item.level
				if section!=SET and (section!=LINK or i in Links.MOUNTS):
					badge = "Open" if item.level>=4 else "Locked"
				c.right(1358,y+31,badge,16,c.GREEN if active and item.level>=7 else tone if active else c.DIM,true)

func details(c,gear,tint):
	c.frame(Rect2(456,558,533,187),c.PANEL)
	var total = count(index)
	var x = 478
	if section==SET:
		c.label(x,594,Bio.LINES[index]+"    /    "+Powers.NAMES[index],23,tint,true)
		for j in 2:
			var need = 2+2*j if index==3 else 3+2*j
			var ready = total>=need
			c.label(x,626+27*j,"%d parts     %s"%[need,Bio.BONUSES[index][j]],17,c.GREEN if ready else c.SILVER)
			c.right(966,626+27*j,"Active" if ready else "%d more"%(need-total),16,c.GREEN if ready else c.SILVER,true)
		c.label(x,692,Powers.EFFECTS[index],17,c.ICE)
		c.label(x,721,"Tap fire with three cells to activate." if trained[index]>=6 else "Train six parts to level 7, then fire with three cells.",16,c.SILVER)
	elif section==CHIP:
		c.label(x,594,Fits.SPECIALS[index],23,tint,true)
		var stat = Fits.BOOST[index]
		c.label(x,630,"3 chips     +%d%s %s"%[Fits.EXTRA[index],gear.UNITS[stat],Gear.STATS[stat]],18,c.GREEN if total>=3 else c.SILVER)
		c.right(966,630,"%d in stock"%gear.builds.stock[index],16,c.ICE,true)
		c.label(x,664,"6 chips     "+Fits.NOTES[index],17,c.GREEN if total>=6 else c.ICE)
		c.label(x,708,"Sockets open at level 4. Activate with "+("Y" if c.game.controls.pad else c.game.keys.name(10))+".",17,c.SILVER)
	else:
		var pair = Links.PAIRS[index]
		c.label(x,594,Links.NAMES[index],23,tint,true)
		c.right(966,594,Fits.NAMES[pair[0]]+"   +   "+Fits.NAMES[pair[1]],18,c.ICE,true)
		c.label(x,634,Links.EFFECT[index],17,c.ICE)
		c.label(x,683,"Fit one color on each of two different weapons.",17,c.SILVER)
		c.label(x,713,"Hit the same target with both within 1.65 seconds.",17,c.SILVER)

func draw(c,gear):
	var g = c.game
	var pad = g.controls.pad
	if not g.options.values.reduced_motion:
		elapsed += minf(.05,c.get_process_delta_time())
	var mouse = c.get_local_mouse_position()
	c.box(0,0,1440,900,c.INK)
	c.caption(64,52,"SHIP OUTFITTING     /     "+Gear.Hull.NAMES[gear.airframe].to_upper(),18,c.ORANGE)
	c.label(61,106,"Synergies",46,c.ICE,true)
	for i in 3:
		c.button(tab(i),("" if pad else "%d    "%(i+1))+PAGES[i],section==i)
	c.caption(63,152,"CHOOSE A BONUS",16,c.SILVER)
	c.caption(455,152,"FITTED SHIP",16,c.SILVER)
	c.caption(1012,152,"FITTED EQUIPMENT",16,c.SILVER)
	var tint = TINTS[section][index]
	c.right(1378,152,"%d fitted"%count(index) if section!=LINK else "%d / 2 colors"%count(index),16,tint,true)
	cards(c,mouse)
	diagram(c,gear,tint)
	mounts(c,gear,tint)
	details(c,gear,tint)
	c.button(BACK,("Outfitting" if direct else "Builds")+("    [B]" if pad else "    [Esc]"))
	c.label(312,811,"Free trials use loaned equipment.",17,c.ICE,true)
	c.label(312,837,"Your ship and inventory stay the same.",16,c.SILVER)
	c.button(TRY,"Dock to test" if g.flying else "Try bonus"+("    [X]" if pad else "    [R]"),false,g.flying)
	var action = "Set planner" if section==SET else "Weapon links" if section==LINK and count(index)==2 else "Chip sockets"
	c.button(OPEN,action+("    [A]" if pad else "    [Enter]"),true)
	c.middle(720,881,"Left and right change tabs. Up and down select a bonus.",16,c.SILVER)

func incoming():
	return (section==SET and index==Powers.ICE) or (section==CHIP and index==1) or (section==LINK and index==Links.STASIS)

func trial_hud(g):
	var tint = TINTS[section][index]
	g.caption(40,884,"TRIAL     /     "+TITLES[section][index].to_upper(),19,tint)
	if section==SET:
		g.middle(720,884,"Tap fire with three cells for "+Powers.NAMES[index],18,g.ICE,true)
		var readout = "%d activations"%g.set_power.calls
		if index==Powers.ROOT:
			readout = "+%d hull repaired"%roundi(g.set_power.healed)
		elif index==Powers.ICE:
			readout = "%d rounds stopped"%g.set_power.stops
		g.right(1394,884,readout,18,tint,true)
	elif section==CHIP:
		var label = Fits.SPECIALS[index]+"    ["+("Y" if g.controls.pad else g.keys.name(10))+"]"
		g.button(SKILL,label if g.special.cooldown<=0 else "Recharging   %.1fs"%g.special.cooldown,g.special.cooldown<=0)
		g.right(1394,884,"Hull %d    /    Shield %d"%[ceili(g.hull),ceili(g.shield)],18,tint,true)
	else:
		g.middle(720,884,"Hit one target with two weapon colors within 1.65s",18,g.ICE,true)
		g.right(1394,884,"%d reactions"%g.reactions.counts[index],18,tint,true)
