extends "res://ui/canvas.gd"

const Fits = preload("res://world/loadouts.gd")
const PAGES = [Rect2(489,65,209,54),Rect2(709,65,225,54)]
const BACK = Rect2(72,788,245,55)
const ACTION = Rect2(1039,781,329,68)
const SECOND = Rect2(808,781,216,68)
const CLEAR = Rect2(631,781,163,68)
var game
var mount = 0
var chip = 0
var preset = 0
var page = 0
var armed = ""
var note = ""
var time = 0.0

func _ready():
	game = get_parent()

func _process(dt):
	if visible:
		time = maxf(0,time-dt)
		queue_redraw()

func open():
	page = 0
	var pos = Fits.MOUNTS.find(game.selected)
	mount = pos if pos>=0 else 0
	var part = game.gear.at(Fits.MOUNTS[mount])
	chip = part.get("chip",0) if part else 0
	reset()
	show()

func reset():
	armed = ""
	time = 0
	queue_redraw()

func select(mode,index):
	reset()
	if mode==0:
		page = index
	elif mode==1:
		mount = posmod(index,11)
	elif mode==2:
		chip = posmod(index,4)
	else:
		preset = posmod(index,3)
	game.sfx("tick")

func leave():
	if armed:
		reset()
	else:
		game.selected = Fits.MOUNTS[mount]
		hide()
	game.sfx("tick")

func report(value,success):
	reset()
	note = value
	time = 3.0
	if success:
		game.update_gear()
		game.sfx("up")
	else:
		game.sfx("alarm")

func twice(action):
	if armed==action:
		return true
	armed = action
	time = 0
	game.sfx("tick")
	return false

func socket(kind):
	var id = Fits.MOUNTS[mount]
	var part = game.gear.at(id)
	var inventory = game.gear.builds
	if not part:
		report("Equip a part here first",false)
	elif part.level<4:
		report("Reach level 4 to open the socket",false)
	elif part.get("chip",-1)==kind:
		report("Already fitted" if kind>=0 else "Socket is empty",false)
	else:
		if kind>=0 and inventory.stock[kind]==0:
			if game.gear.scrap<Fits.PRICE:
				report("Need %d more scrap"%(Fits.PRICE-game.gear.scrap),false)
				return
			if not twice("buy"):
				return
		if inventory.install(game.gear,id,kind):
			report("Chip returned" if kind<0 else Fits.NAMES[kind]+" installed",true)

func manage(action):
	var gear = game.gear
	var builds = gear.builds
	var empty = builds.slots[preset].is_empty()
	match action:
		"save":
			if not empty and not twice("save"):
				return
			builds.assign(gear,preset)
			report("Loadout %d saved"%(preset+1),true)
		"load":
			if empty:
				report("Save a loadout here first",false)
			elif builds.recall(gear,preset):
				report("Loadout %d equipped"%(preset+1),true)
			else:
				report("Free a cargo slot for each empty mount",false)
		"clear":
			if not empty and twice("clear"):
				builds.slots[preset] = []
				report("Loadout cleared. All parts kept.",true)

func action():
	if page==0:
		socket(chip)
	else:
		manage("save" if game.gear.builds.slots[preset].is_empty() else "load")

func secondary():
	if page==0:
		socket(-1)
	else:
		manage("save")

func part_row(i):
	return Rect2(72,157+i*54,381,49)

func card(i):
	return Rect2(481+(i%2)*450,244+(i/2)*201,437,188)

func profile(i):
	return Rect2(72,164+i*178,1296,165)

func handle(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_K:
				leave()
			KEY_TAB:
				select(0,1-page)
			KEY_UP,KEY_W:
				select(1 if page==0 else 3,(mount if page==0 else preset)-1)
			KEY_DOWN,KEY_S:
				select(1 if page==0 else 3,(mount if page==0 else preset)+1)
			KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
				var direction = -1 if event.keycode in [KEY_A,KEY_LEFT] else 1
				select(2 if page==0 else 3,(chip if page==0 else preset)+direction)
			KEY_1,KEY_2,KEY_3,KEY_4:
				if page==0 or event.keycode!=KEY_4:
					select(2 if page==0 else 3,event.keycode-KEY_1)
			KEY_R:
				secondary()
			KEY_DELETE:
				if page==1:
					manage("clear")
			KEY_ENTER,KEY_KP_ENTER:
				action()
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var p = event.position
	if BACK.has_point(p):
		leave()
		return
	if ACTION.has_point(p):
		action()
		return
	if SECOND.has_point(p) and (page==0 or not game.gear.builds.slots[preset].is_empty()):
		secondary()
		return
	if page==1 and CLEAR.has_point(p):
		manage("clear")
		return
	for i in 2:
		if PAGES[i].has_point(p):
			select(0,i)
			return
	if page==0:
		for i in 11:
			if part_row(i).has_point(p):
				select(1,i)
				return
		for i in 4:
			if card(i).has_point(p):
				select(2,i)
				return
	else:
		for i in 3:
			if profile(i).has_point(p):
				select(3,i)
				return

func _draw():
	var gear = game.gear
	box(0,0,1440,900,INK)
	caption(73,48,"KESTREL     /     SHIP OUTFITTING",17,ORANGE)
	label(70,108,"Loadouts",45,ICE,true)
	right(1368,101,"%d   SCRAP"%gear.scrap,22,ORANGE,true)
	for i in 2:
		button(PAGES[i],["Chip sockets","Saved ships"][i],page==i)
	label(957,99,"Y to switch" if game.controls.pad else "Tab to switch",15,SILVER)
	line(72,139,1368,139,STEEL)
	if page==0:
		sockets(gear)
	else:
		presets(gear)
	line(72,764,1368,764,STEEL)
	button(BACK,("Cancel" if armed else "‹    Outfitting")+("    [B]" if game.controls.pad else "    [Esc]"))
	if time>0:
		middle(480 if page==1 else 558,823,note,15,GREEN,true)

func sockets(gear):
	var parts = gear.equipped+gear.supports
	var tally = Fits.counts(parts)
	var stock = gear.builds.stock
	for i in 11:
		var r = part_row(i)
		var pos = r.get_center()
		var part = parts[i]
		var hover = r.has_point(get_local_mouse_position())
		frame(r,Color("1a304a") if mount==i or hover else PANEL,AQUA if mount==i else STEEL if hover else LINE)
		if mount==i:
			box(72,r.position.y,4,r.size.y,AQUA)
		if part:
			icon(part,Vector2(109,pos.y),42)
			label(147,pos.y+6,gear.title(part),18,Color(gear.COLORS[part.tier]),true)
			right(378,pos.y+6,"Lv. %d"%part.level,15,SILVER)
			if part.has("chip"):
				Fits.icon(self,part.chip,Vector2(418,pos.y),42)
			elif part.level>=4:
				middle(418,pos.y+7,"+",22,AQUA,true)
			else:
				right(438,pos.y+5,"Lv. 4",13,DIM)
		else:
			label(147,pos.y+6,"Empty mount",17,DIM)
	var selected = parts[mount]
	var kind = gear.SLOTS[mount] if mount<8 else gear.SUPPORT_LABELS[mount-8]
	caption(483,178,kind.to_upper()+"    /    SELECT A CHIP",18,AQUA)
	label(482,213,"Level 4 opens one socket per part. Removing a chip returns it to storage.",18,SILVER)
	for i in 4:
		var r = card(i)
		var x = r.position.x
		var y = r.position.y
		var over = r.has_point(get_local_mouse_position())
		var tint = Fits.COLOR[i]
		frame(r,PANEL.lerp(tint,.13 if chip==i or over else .03),tint if chip==i else STEEL if over else LINE)
		if chip==i:
			box(x,y,5,r.size.y,tint)
		Fits.icon(self,i,Vector2(x+59,y+54),87)
		label(x+114,y+47,Fits.NAMES[i],24,tint,true)
		right(x+413,y+43,"%d in stock"%stock[i],15,SILVER,true)
		label(x+115,y+76,stat(gear,Fits.BASIC[i],Fits.AMOUNT[i])+" per chip",16,ICE)
		line(x+20,y+101,x+414,y+101,Color(tint,.32))
		label(x+22,y+135,"3   /   "+stat(gear,Fits.BOOST[i],Fits.EXTRA[i]),16,GREEN if tally[i]>=3 else SILVER,true)
		label(x+22,y+163,"6   /   "+Fits.SPECIALS[i]+"    [E]",16,GREEN if tally[i]>=6 else SILVER,true)
		right(x+412,y+147,"%d fitted"%tally[i],16,tint,true)
	var color = Fits.COLOR[chip]
	label(482,681,Fits.SPECIALS[chip]+"   /   "+Fits.NOTES[chip],19,color,true)
	label(482,721,"Match 3 chips for a stat bonus. Match 6 to unlock a special in flight.",17,SILVER)
	var attached = selected.get("chip",-1) if selected else -1
	var title = "Fit "+Fits.NAMES[chip]+("    [A]" if game.controls.pad else "    [Enter]")
	if not selected or selected.level<4:
		title = "Opens at level 4"
	elif attached==chip:
		title = "Fitted"
	elif stock[chip]==0:
		title = ("Confirm" if armed=="buy" else "Build and fit")+"    ·    %d scrap"%Fits.PRICE
	button(SECOND,"Remove    [X]" if game.controls.pad else "Remove    [R]",false,attached<0)
	var available = selected and selected.level>=4 and attached!=chip and (stock[chip]>0 or gear.scrap>=Fits.PRICE)
	button(ACTION,title,available,not available)
	if time<=0:
		middle(558,823,"↑ ↓   Mount       1–4   Chip",16,DIM)

func stat(gear,id,value):
	return "+%d%s %s"%[value,gear.UNITS[id],gear.STATS[id].to_lower()]

func presets(gear):
	for i in 3:
		var row = gear.builds.slots[i]
		var r = profile(i)
		var y = r.position.y
		var over = r.has_point(get_local_mouse_position())
		frame(r,Color("172b43") if preset==i or over else PANEL,AQUA if preset==i else STEEL if over else LINE)
		if preset==i:
			box(72,y,5,r.size.y,AQUA)
		caption(103,y+44,"LOADOUT   0%d"%(i+1),21,AQUA)
		if not row:
			label(102,y+100,"Empty",27,DIM,true)
			label(373,y+91,"Save the current eleven mounts here.",20,DIM)
			continue
		label(102,y+90,gear.title(row[0]) if row[0] else "Backup gun",24,ICE,true)
		var active = gear.builds.current(gear,i)
		caption(104,y+130,"EQUIPPED" if active else "IN STORAGE",16,GREEN if active else SILVER)
		for j in 11:
			var part = row[j]
			var x = 360+j*74
			var tint = Color(gear.COLORS[part.tier]) if part else STEEL
			frame(Rect2(x,y+29,64,64),INK,Color(tint,.45))
			if part:
				icon(part,Vector2(x+32,y+32+29),51)
				if part.has("chip"):
					Fits.icon(self,part.chip,Vector2(x+55,y+83),27)
				box(x+15,y+91,34,2,tint)
		var stats = gear.stats_for(row)
		for j in 4:
			var k = [0,4,5,2][j]
			label(361+j*194,y+131,gear.STATS[k]+"   "+str(stats[k])+gear.UNITS[k],16,PEARL,true)
		var spec = Fits.special(row)
		if spec>=0:
			Fits.icon(self,spec,Vector2(1261,y+57),74)
			middle(1261,y+128,Fits.SPECIALS[spec],16,Fits.COLOR[spec],true)
	label(73,734,"Saved ships use your actual parts. Level gains and chip changes follow the part. Saved parts are protected from salvage.",17,SILVER)
	var empty = gear.builds.slots[preset].is_empty()
	if time<=0:
		middle(470,823,"1–3   Select loadout",16,DIM)
	if not empty:
		button(CLEAR,"Confirm?" if armed=="clear" else "Clear   [Del]")
		button(SECOND,"Confirm?" if armed=="save" else "Overwrite    [X]" if game.controls.pad else "Overwrite    [R]")
	button(ACTION,("Save ship" if empty else "Equip ship")+("    [A]" if game.controls.pad else "    [Enter]"),true)
