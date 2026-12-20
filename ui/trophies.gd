extends RefCounted

const Relics = preload("res://world/relics.gd")
const GROUP = Rect2(887,75,225,48)
var active = false
var selection = 0
var addresses = []
var earned = []
var waiting = []

func enter(c,id):
	active = true
	selection = clampi(id,0,Relics.NAMES.size()-1)
	c.armed = false
	addresses.clear()
	earned.clear()
	waiting.clear()
	for i in Relics.NAMES.size():
		addresses.append(Relics.best(c.pilot.gear,i))
		earned.append(Relics.access(c.pilot.gear,i))
		waiting.append(Relics.awaiting(c.pilot.gear,i))
	c.pilot.sfx("equip")

func entry(i):
	return Rect2(75,167+i*58,461,53)

func select(c,i):
	selection = posmod(i,Relics.NAMES.size())
	c.armed = false
	c.pilot.sfx("tick")

func locate(c):
	var game = c.pilot
	var address = Relics.best(game.gear,selection)
	if address<0:
		game.sfx("alarm")
		return
	game.selected = address
	if not game.gear.mounted(address):
		game.bay = int(address>=game.Gear.RESERVE)
	c.hide()
	game.sfx("equip")

func construct(c):
	var game = c.pilot
	var gear = game.gear
	if not earned[selection] or gear.free_slot()<0 or gear.scrap<Relics.PRICE:
		game.sfx("alarm")
		return
	if not c.armed:
		c.armed = true
		game.sfx("tick")
		return
	var address = gear.reproduce(selection)
	c.armed = false
	if address<0:
		game.sfx("alarm")
		return
	game.selected = address
	game.bay = int(address>=game.Gear.RESERVE)
	game.update_gear()
	game.sfx("up")
	game.message(Relics.NAMES[selection]+" ready    /    Level 1")
	c.hide()

func handle(c,event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_G:
				c.cancel()
			KEY_TAB:
				c.select(0)
			KEY_UP,KEY_W,KEY_LEFT,KEY_A:
				select(c,selection-1)
			KEY_DOWN,KEY_S,KEY_RIGHT,KEY_D:
				select(c,selection+1)
			KEY_ENTER,KEY_KP_ENTER:
				construct(c)
			KEY_R:
				locate(c)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p = event.position
		if c.BACK.has_point(p):
			c.cancel()
		elif c.BUILD.has_point(p):
			construct(c)
		elif c.TEST.has_point(p):
			locate(c)
		else:
			c.armed = false
			for page in 2:
				if c.GROUPS[page].has_point(p):
					c.select(page*9)
					return
			for i in Relics.NAMES.size():
				if entry(i).has_point(p):
					select(c,i)
					return

func draw(c):
	var game = c.pilot
	var gear = game.gear
	var gold = Relics.HUE
	var pointer = c.get_local_mouse_position()
	var n = selection
	for i in Relics.NAMES.size():
		var r = entry(i)
		var y = r.get_center().y
		var hover = r.has_point(pointer)
		var active_row = i==n
		c.frame(r,Color("263346") if active_row or hover else c.PANEL,gold if active_row else c.STEEL if hover else c.LINE)
		var id = addresses[i]
		var status = "WON" if earned[i] else "LOCKED"
		if id>=0:
			status = "FITTED" if gear.mounted(id) else "LV. %d"%gear.at(id).level
		elif waiting[i]:
			status = "WAITING"
		c.icon({"slot":Relics.SLOTS[i],"model":Relics.MODELS[i],"relic":i},Vector2(113,y),47)
		c.label(157,y+7,Relics.NAMES[i],21,gold if active_row else c.ICE,true)
		c.right(515,y+6,status,14,c.GREEN if id>=0 else gold if earned[i] else c.DIM,true)
	var part = {"slot":Relics.SLOTS[n],"model":Relics.MODELS[n],"relic":n}
	var level = gear.at(addresses[n]).level if addresses[n]>=0 else 0
	c.frame(Rect2(572,167,795,574),Color("0b1c2df7"),c.STEEL)
	c.caption(611,211,"LEGENDARY     /     "+gear.SLOTS[part.slot].to_upper(),19,gold)
	c.right(1327,209,"%d  /  10   WON"%earned.count(true),16,c.SILVER,true)
	var p = Vector2(771,373)
	c.ring(p.x,p.y,138,Color(gold,.21),1.5)
	c.ring(p.x,p.y,121,Color(gold,.1),1.5)
	c.icon(part,p,253)
	if level>0 and gear.Bio.alien(gear.at(addresses[n])):
		c.label(960,485,"Living variant    /    "+gear.title(gear.at(addresses[n])),18,gear.Bio.BIO,true)
	c.label(958,288,Relics.NAMES[n],38,c.ICE,true)
	c.label(959,322,gear.NAMES[part.slot][part.model]+"    /    "+gear.PERKS[part.slot],16,c.SILVER)
	c.caption(960,377,Relics.HOOKS[n].to_upper(),21,gold)
	for i in 2:
		c.label(960,411+28*i,Relics.RULES[n][i],17,c.ICE)
	c.line(608,523,1334,523,c.STEEL)
	c.caption(610,559,"RECOVER FROM",18,c.AQUA)
	c.right(1327,559,Relics.SOURCES[n],21,c.ICE,true)
	for i in 4:
		var x = 697+i*181
		var live = level>0 and floori((level-1)/3.0)==i
		c.frame(Rect2(x-86,585,173,77),Color("213144") if live else c.PANEL,gold if live else c.LINE)
		c.middle(x,613,"LEVEL %d"%(1+3*i),14,gold if live else c.SILVER,true)
		c.middle(x,642,Relics.detail(n,i),15,gold if live else c.ICE,true)
	var message = "Each clear awards a relic. Win on any difficulty to unlock its blueprint."
	if earned[n]:
		message = "Rebuilds start at level 1 with two new bonuses. Your original stays intact."
		if gear.free_slot()<0:
			message = "Free a cargo or reserve slot before rebuilding."
		elif gear.scrap<Relics.PRICE:
			message = "Earn %d more scrap to rebuild. Clearing the route also awards a copy."%(Relics.PRICE-gear.scrap)
	c.label(612,706,message,17,c.SILVER)
	var pad = game.controls.pad
	c.button(c.BACK,("Cancel" if c.armed else "‹   Ship outfitting")+("    [B]" if pad else "    [Esc]"))
	c.caption(329,817,"D-PAD    Choose relic" if pad else "UP / DOWN     Choose relic",18,c.SILVER)
	c.button(c.TEST,"Locate    [X]" if pad else "Locate    [R]",false,level==0)
	var title = "Win to unlock"
	if earned[n]:
		title = ("Confirm" if c.armed else "Rebuild")+("    [A]" if pad else "    [Enter]")+"    /    %d scrap"%Relics.PRICE
	c.button(c.BUILD,title,true,not earned[n] or gear.scrap<Relics.PRICE or gear.free_slot()<0)
