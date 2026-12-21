extends "res://ui/canvas.gd"

const Fits = preload("res://world/loadouts.gd")
const Hull = preload("res://world/airframes.gd")
const PAGES = [Rect2(389,65,181,54),Rect2(581,65,183,54),Rect2(775,65,168,54),Rect2(954,65,155,54)]
var synergies = preload("res://ui/synergies.gd").new()
var planner = preload("res://ui/set_planner.gd").new()
var links = preload("res://ui/weapon_links.gd").new()
var computer = 0
const Rivals = preload("res://world/rivals.gd")
var hull = 0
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

func open(tab=0):
	synergies.shown = false
	planner.shown = false
	links.shown = false
	page = tab
	hull = game.gear.airframe
	computer = maxi(0,game.gear.core if game.gear.core>=0 else game.gear.cores.find(true))
	Textures.request([Rivals.ART])
	var pos = Fits.MOUNTS.find(game.selected)
	if pos<0 and game.gear.at(game.selected):
		pos = Fits.MOUNTS.find(game.fitting_port(game.gear.at(game.selected)))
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
	elif mode==3:
		preset = posmod(index,3)
	elif mode==5:
		computer = posmod(index,6)
	else:
		hull = posmod(index,4)
	game.sfx("tick")

func leave():
	if armed:
		reset()
	else:
		# Browsing sockets must not turn Equip into Unequip on return.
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
			elif game.flying and (gear.airframe!=builds.frames[preset] or gear.core!=builds.cores[preset]):
				report("Land to switch ships or cores",false)
			elif builds.recall(gear,preset):
				report("Loadout %d equipped"%(preset+1),true)
			else:
				report("Free a cargo slot for each empty mount",false)
		"clear":
			if not empty and twice("clear"):
				builds.slots[preset] = []
				builds.frames[preset] = 0
				builds.cores[preset] = -1
				report("Loadout cleared. All parts kept.",true)

func action():
	if page==3:
		if game.flying:
			report("Land to switch cores",false)
		elif not game.gear.cores[computer]:
			report("Defeat "+Rivals.PILOTS[computer]+" first",false)
		else:
			var remove = game.gear.core==computer
			game.gear.core = -1 if remove else computer
			report("Core removed" if remove else game.gear.Core.NAMES[computer]+" fitted",true)
	elif page==2:
		if game.flying:
			report("Land first to switch ships",false)
		elif not Hull.unlocked(game.gear,hull):
			report("Complete the listed flight first",false)
		elif game.gear.airframe!=hull:
			game.gear.airframe = hull
			report(Hull.NAMES[hull]+" ready to fly",true)
	elif page==0:
		socket(chip)
	else:
		manage("save" if game.gear.builds.slots[preset].is_empty() else "load")

func secondary():
	if page==3:
		if game.flying:
			report("Land to train against a rival",false)
		else:
			game.drill.begin(game,0,0,game.gear.airframe,[],computer)
	elif page==2:
		if game.flying:
			report("Land first to take a test flight",false)
		else:
			game.drill.begin(game,0,1,hull)
	elif page==0:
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
	if synergies.shown:
		synergies.input(self,event)
		return
	if not planner.shown and not links.shown and ((event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_INSERT) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and synergies.TAB.has_point(event.position))):
		synergies.open(self)
		return
	if planner.shown:
		planner.input(self,event)
		return
	if links.shown:
		links.input(self,event)
		return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_Q) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and planner.TAB.has_point(event.position)):
		planner.open(self)
		return
	if page==0 and ((event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_L) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and links.TAB.has_point(event.position))):
		links.open(self)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_K,KEY_P:
				leave()
			KEY_TAB:
				select(0,(page+1)%4)
			KEY_UP,KEY_W:
				select([1,3,4,5][page],[mount,preset,hull,computer][page]-1)
			KEY_DOWN,KEY_S:
				select([1,3,4,5][page],[mount,preset,hull,computer][page]+1)
			KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D:
				var direction = -1 if event.keycode in [KEY_A,KEY_LEFT] else 1
				select([2,3,4,5][page],[chip,preset,hull,computer][page]+direction)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
				if event.keycode-KEY_1<[4,3,4,6][page]:
					select([2,3,4,5][page],event.keycode-KEY_1)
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
	if SECOND.has_point(p) and (page!=1 or not game.gear.builds.slots[preset].is_empty()):
		secondary()
		return
	if page==1 and CLEAR.has_point(p):
		manage("clear")
		return
	for i in 4:
		if PAGES[i].has_point(p):
			select(0,i)
			return
	if page==3:
		for i in 6:
			if core_row(i).has_point(p):
				select(5,i)
				return
	elif page==2:
		for i in 4:
			if model_rect(i).has_point(p):
				select(4,i)
				return
	elif page==0:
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
	if synergies.shown:
		synergies.draw(self,gear)
		return
	if planner.shown:
		planner.draw(self,gear)
		return
	if links.shown:
		links.draw(self,gear)
		return
	box(0,0,1440,900,INK)
	caption(73,48,"OUTFIT     /     "+Hull.NAMES[gear.airframe].to_upper(),17,ORANGE)
	label(70,108,"Builds",45,ICE,true)
	button(synergies.TAB,"Synergies   [RT]" if game.controls.pad else "Synergies   [Ins]")
	button(planner.TAB,"Set planner   [LT]" if game.controls.pad else "Set planner   [Q]")
	right(1368,101,"%d   SCRAP"%gear.scrap,22,ORANGE,true)
	for i in PAGES.size():
		var tab = PAGES[i]
		var hot = not game.controls.keyboard_focus and tab.has_point(get_local_mouse_position())
		var title = ["Chip sockets","Saved ships","Airframes","Rivals"][i]
		cut_panel(tab,Color("163449") if page==i else Color("182c41") if hot else PANEL,8)
		middle(tab.get_center().x,98,title,17,AQUA if page==i else ICE,true)
		if page==i:
			box(tab.position.x+8,tab.end.y-3,tab.size.x-16,3,AQUA)
	label(1121,98,"[Y]" if game.controls.pad else "[Tab]",15,SILVER)
	line(72,139,1368,139,STEEL)
	if page==3:
		rivals(gear)
	elif page==2:
		airframes(gear)
	elif page==0:
		sockets(gear)
	else:
		presets(gear)
	line(72,764,1368,764,STEEL)
	button(BACK,("Cancel" if armed else "‹    Outfit")+("    [B]" if game.controls.pad else "    [Esc]"))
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
		var hover = not game.controls.keyboard_focus and r.has_point(get_local_mouse_position())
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
	var prompt = "EMPTY MOUNT" if not selected else "SOCKET LOCKED" if selected.level<4 else "SELECT A CHIP"
	caption(483,178,kind.to_upper()+"    /    "+prompt,18,AQUA)
	links.preview(self,parts)
	for i in 4:
		var r = card(i)
		var x = r.position.x
		var y = r.position.y
		var over = not game.controls.keyboard_focus and r.has_point(get_local_mouse_position())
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
		var special_key = "Y" if game.controls.pad else game.keys.name(10)
		label(x+22,y+163,"6   /   "+Fits.SPECIALS[i]+"    •    Flight ["+special_key+"]",16,GREEN if tally[i]>=6 else SILVER,true)
		right(x+412,y+147,"%d fitted"%tally[i],16,tint,true)
	var color = Fits.COLOR[chip]
	label(482,681,Fits.SPECIALS[chip]+"   /   "+Fits.NOTES[chip],19,color,true)
	var help = "Match 3 chips for a stat bonus. Match 6 to unlock a special in flight."
	if not selected:
		help = "Equip a part on this mount in Outfit first."
	elif selected.level<4:
		help = "Level up "+gear.title(selected)+" to 4 in Outfit or earn XP with it fitted."
	label(482,721,help,17,SILVER)
	var attached = selected.get("chip",-1) if selected else -1
	var title = "Fit "+Fits.NAMES[chip]+("    [A]" if game.controls.pad else "    [Enter]")
	if not selected or selected.level<4:
		title = "Empty mount" if not selected else "Opens at level 4"
	elif attached==chip:
		title = "Fitted"
	elif stock[chip]==0:
		title = ("Confirm" if armed=="buy" else "Build and fit")+"  ·  %d scrap"%Fits.PRICE+("   [A]" if game.controls.pad else "   [Enter]")
	button(SECOND,"Remove    [X]" if game.controls.pad else "Remove    [R]",false,attached<0)
	var available = selected and selected.level>=4 and attached!=chip and (stock[chip]>0 or gear.scrap>=Fits.PRICE)
	button(ACTION,title,available,not available)
	if time<=0:
		middle(558,823,"Up / Down    Mount       Left / Right    Chip" if game.controls.pad else "Up / Down   Mount       1–4   Chip",16,SILVER)

func stat(gear,id,value):
	return "+%d%s %s"%[value,gear.UNITS[id],gear.STATS[id].to_lower()]

func presets(gear):
	for i in 3:
		var row = gear.builds.slots[i]
		var r = profile(i)
		var y = r.position.y
		var over = not game.controls.keyboard_focus and r.has_point(get_local_mouse_position())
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
		var model = gear.builds.frames[i]
		caption(104,y+130,Hull.NAMES[model].to_upper()+("    /    EQUIPPED" if active else "    /    IN STORAGE"),16,GREEN if active else SILVER)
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
		var core = gear.builds.cores[i]
		if core>=0:
			caption(1024,y+131,gear.Core.NAMES[core].to_upper(),16,Rivals.COLORS[core])
		var stats = gear.stats_for(row,model,core)
		for j in 4:
			var k = [0,4,5,2][j]
			label(361+j*194,y+131,gear.STATS[k]+"   "+str(stats[k])+gear.UNITS[k],16,PEARL,true)
		var spec = Fits.special(row)
		if spec>=0:
			Fits.icon(self,spec,Vector2(1261,y+57),74)
			middle(1261,y+128,Fits.SPECIALS[spec],16,Fits.COLOR[spec],true)
	label(73,734,"Saves the airframe, flight core and all eleven mounts. Recall a different ship or core between flights.",17,SILVER)
	var empty = gear.builds.slots[preset].is_empty()
	var blocked = game.flying and not empty and (gear.airframe!=gear.builds.frames[preset] or gear.core!=gear.builds.cores[preset])
	if time<=0:
		middle(470,823,"D-pad    Select saved ship" if game.controls.pad else "1–3   Select saved ship",16,SILVER)
	if not empty:
		button(CLEAR,("Confirm?" if armed=="clear" else "Clear")+("  [RS]" if game.controls.pad else "  [Del]"))
		button(SECOND,"Confirm?" if armed=="save" else "Overwrite    [X]" if game.controls.pad else "Overwrite    [R]")
	button(ACTION,"Land to switch ships" if blocked else ("Save ship" if empty else "Equip ship")+("    [A]" if game.controls.pad else "    [Enter]"),true,blocked)

func model_rect(i):
	return Rect2(72,163+i*147,312,135)

func airframes(gear):
	var tick = 0 if game.options.values.reduced_motion else game.clock
	for i in 4:
		var rect = model_rect(i)
		var y = rect.position.y
		var mounted = i==gear.airframe
		var open = Hull.unlocked(gear,i)
		var tint = Hull.COLORS[i]
		var over = not game.controls.keyboard_focus and rect.has_point(get_local_mouse_position())
		frame(rect,Color(tint,.16) if i==hull else PANEL,tint if i==hull else SILVER if over else STEEL)
		if i==hull:
			box(72,y,4,135,tint)
		draw_texture_rect(Textures.fetch(Hull.LIVERY[i]),Rect2(86,y+18,99,99),false,Color.WHITE if open else Color(.54,.58,.69))
		caption(202,y+37,"0%d    /    %s"%[i+1,"IN USE" if mounted else "READY" if open else "LOCKED"],16,GREEN if mounted else tint if open else SILVER)
		label(201,y+75,Hull.NAMES[i],26,ICE,true)
		label(201,y+103,Hull.TYPES[i],16,SILVER)
	var c = Hull.COLORS[hull]
	frame(Rect2(404,163,964,575),Color("0a1525"),STEEL)
	var center = Vector2(659,413)
	for i in 11:
		var a = i*42
		line(448+a,206,448+a,623,Color("112339"))
		line(448,206+a,868,206+a,Color("112339"))
	draw_texture_rect(game.glow,Rect2(429,183,460,460),false,Color(c,.31))
	ring(659,413,195,Color(c,.38),1)
	ring(659,413,147,Color(c,.3),1)
	for i in 72:
		var v = Vector2.from_angle(i*PI/36+tick*.025)
		draw_line(center+v*208,center+v*(196 if i%6==0 else 202),Color(c,.66),1.5,true)
	for i in 3:
		var a = tick*.39+i*TAU/3
		draw_arc(center,218,a,a+.52,21,c,2,true)
	var point = center+Vector2(0,4*sin(tick*1.5))
	var size = 358.0*Hull.SPAN[hull]
	draw_texture_rect(Textures.fetch(Hull.LIVERY[hull]),Rect2(point-Vector2.ONE*size*.5,Vector2.ONE*size),false,Hardware.skin(gear.equipped+gear.supports))
	Hardware.paint(self,gear.equipped+gear.supports,hull,point,size/336,0,false,-1,tick)
	Hardware.core(self,gear.core,hull,point,size/336,0)
	var mount_point = Hull.OUTLET[hull]
	for side in [-1,1]:
		var nozzle = point+Vector2(side*mount_point.x,mount_point.y)*(size/336)
		var bounds = Rect2(nozzle-Vector2(37,24),Vector2(74,88))
		draw_texture_rect(game.glow,bounds,false,Color(Hull.PLUME[hull],.76+.11*sin(tick*7)))
	line(910,194,910,648,STEEL)
	caption(944,214,"0%d    /    %s"%[hull+1,Hull.TYPES[hull].to_upper()],20,c)
	label(942,265,Hull.NAMES[hull],41,ICE,true)
	label(944,301,Hull.FEATS[hull][0],20,c,true)
	label(944,334,Hull.FEATS[hull][1],16,PEARL)
	label(944,357,Hull.FEATS[hull][2],16,PEARL)
	line(943,382,1334,382,STEEL)
	caption(944,412,"WITH CURRENT EQUIPMENT",18,SILVER)
	var stats = gear.stats_for(gear.equipped+gear.supports,hull)
	for j in 6:
		var id = [5,4,6,7,1,2][j]
		var margin = stats[id]-game.stats[id]
		var y = 448+j*37
		label(944,y,gear.STATS[id],18,SILVER)
		right(1244,y,str(stats[id])+gear.UNITS[id],19,ICE,true)
		if margin:
			right(1334,y,"%+d%s"%[margin,gear.UNITS[id]],17,GREEN if margin>0 else RED,true)
	line(433,667,1334,667,STEEL)
	var locked = not Hull.unlocked(gear,hull)
	var message = "Equipped    /    Ready to fly" if hull==gear.airframe else "Available    /    Keep all eleven mounts"
	if locked:
		message = [
			Hull.LOCK[0],
			"Clear The Rift in Picket Drift or finish the gate flight lesson.",
			"Clear Lifeboats in Picket Drift or win a secret gate flight.",
			"Clear Silent city in Blue Mercy or defeat Sundown."
		][hull]
	if game.flying:
		message = "Land to switch airframes or take a test flight"
	middle(887,711,message,20,ORANGE if locked else c,true)
	if time<=0:
		middle(548,823,"Use the D-pad to preview" if game.controls.pad else "1–4   /   Preview airframe",17,SILVER)
	button(SECOND,"Test flight    [X]" if game.controls.pad else "Test flight    [R]",false,game.flying)
	var action_text = "Select   [A]" if game.controls.pad else "Select    [Enter]"
	button(ACTION,"Locked" if locked else "In use" if hull==gear.airframe else action_text,true,locked or hull==gear.airframe or game.flying)

func core_row(i):
	return Rect2(72,160+98*i,406,92)

func rival_gate(gear,pilot):
	var gates = gear.arcade.gates
	var site = gates.get_site(str(pilot/2))
	return "%s   /   %s     •     Wave %d"%[gates.Region.NAMES[site.area],site.title,2 if pilot%2==0 else 5]

func rivals(gear):
	var n = computer
	var family = gear.Core
	var c = Rivals.COLORS[n]
	for i in 6:
		var r = core_row(i)
		var y = r.get_center().y
		var shade = Rivals.COLORS[i]
		frame(r,Color("172b43") if i==n or r.has_point(get_local_mouse_position()) else PANEL,shade if i==n else LINE)
		if i==n:
			box(72,y-46,5,92,shade)
		Rivals.sprite(self,i,Vector2(133,y),84)
		label(203,y-4,Rivals.PILOTS[i],24,ICE,true)
		label(204,y+24,family.NAMES[i]+" core",17,shade)
		var status = "FITTED" if i==gear.core else "OWNED" if gear.cores[i] else "HUNT"
		right(453,y+5,status,15,GREEN if gear.cores[i] else SILVER,true)
	frame(Rect2(505,160,863,582),Color("091628"),STEEL)
	caption(537,203,rival_gate(gear,n).to_upper(),20,c)
	right(1337,202,"%d / 6   CAPTURED"%gear.cores.count(true),16,SILVER,true)
	var p = Vector2(716,432)
	draw_texture_rect(game.glow,Rect2(p-Vector2.ONE*203,Vector2.ONE*406),false,Color(c,.42))
	for r in [119,167,183]:
		ring(p.x,p.y,r,Color(c,.22),1)
	Rivals.sprite(self,n,p,323)
	label(941,285,Rivals.PILOTS[n],40,ICE,true)
	caption(943,332,family.NAMES[n].to_upper()+"   /   FLIGHT CORE",20,c)
	for i in 3:
		label(944,375+28*i,family.NOTES[n][i],18,ORANGE if i==2 else ICE,i==2)
	line(943,470,1334,470,STEEL)
	caption(944,507,"WITH YOUR EQUIPMENT",18,SILVER)
	var stats = gear.stats_for(gear.equipped+gear.supports,gear.airframe,n)
	for i in 2:
		var id = [[3,4],[4,6],[3,1],[0,3],[1,2],[5,4]][n][i]
		var y = 549+34*i
		label(945,y,gear.STATS[id],17,SILVER)
		right(1231,y,"%d%s"%[stats[id],gear.UNITS[id]],17,ICE,true)
		var delta = stats[id]-game.stats[id]
		right(1333,y,("%+d"%delta+gear.UNITS[id]) if delta else "–",17,GREEN if delta>0 else RED if delta<0 else STEEL,true)
	line(537,630,1336,630,STEEL)
	label(539,672,Rivals.ORDERS[n],20,c,true)
	var tip = "Captured. Fit one core per ship. Repeat victories pay 120 extra scrap." if gear.cores[n] else "Fly through this stargate and defeat "+Rivals.PILOTS[n]+" to capture the core. Training uses a copy of your ship."
	label(539,711,tip,16,SILVER,false,804)
	if time<=0:
		middle(554,823,"D-pad    Choose pilot" if game.controls.pad else "1–6    Choose pilot",16,DIM)
	var pad = game.controls.pad
	button(SECOND,"Train    [X]" if pad else "Train    [R]",false,game.flying)
	var title = "Remove core" if gear.core==n else "Fit core"
	if not gear.cores[n]:
		title = "Defeat "+Rivals.PILOTS[n]
	elif game.flying:
		title = "Land to switch"
	else:
		title += "    [A]" if pad else "    [Enter]"
	button(ACTION,title,gear.cores[n] and not game.flying,not gear.cores[n] or game.flying)
