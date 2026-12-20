extends "res://ui/canvas.gd"

const Gear = preload("res://gear.gd")
const GROUPS = [Rect2(391,75,235,48),Rect2(639,75,236,48)]
const BACK = Rect2(74,789,229,54)
const TEST = Rect2(664,775,244,68)
const BUILD = Rect2(926,775,441,68)
const QUALITY = Rect2(679,616,208,70)
var trophies = preload("res://ui/trophies.gd").new()
var pilot
var recipe = 3
var quality = 2
var armed = false

func _ready():
	pilot = get_parent()

func open():
	trophies.active = false
	armed = false
	show()
	queue_redraw()

func _process(_dt):
	if visible:
		queue_redraw()

func entries():
	return range(9) if recipe<9 else range(9,Gear.RECIPES.size())

func entry(i):
	return Rect2(75,167+(i%9)*65,461,58)

func tier(i):
	return Rect2(QUALITY.position+Vector2(226*(i-1),0),QUALITY.size)

func cancel():
	if armed:
		armed = false
	else:
		hide()
	pilot.sfx("equip")

func select(i):
	trophies.active = false
	armed = false
	if recipe!=i:
		pilot.sfx("tick")
	recipe = i

func choose_tier(i):
	armed = false
	if quality!=i:
		pilot.sfx("tick")
	quality = i

func can_build():
	return pilot.gear.scrap>=Gear.COST[quality] and pilot.gear.free_slot()>=0

func build():
	if not can_build():
		pilot.sfx("alarm")
	elif not armed:
		armed = true
		pilot.sfx("tick")
	else:
		var slot = pilot.gear.craft(recipe,quality)
		armed = false
		if slot<0:
			pilot.sfx("alarm")
			return
		pilot.bay = int(slot>=Gear.RESERVE)
		pilot.selected = slot
		pilot.update_gear()
		pilot.sfx("up")
		pilot.message("Built %s    /    E to equip"%pilot.gear.title(pilot.gear.at(slot)))
		hide()

func handle(event):
	if trophies.active:
		trophies.handle(self,event)
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and trophies.GROUP.has_point(event.position):
		trophies.enter(self,0)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_G:
				cancel()
			KEY_TAB:
				if recipe<9:
					select(9)
				else:
					trophies.enter(self,0)
			KEY_UP,KEY_W:
				select(posmod(recipe-1,Gear.RECIPES.size()))
			KEY_DOWN,KEY_S:
				select(posmod(recipe+1,Gear.RECIPES.size()))
			KEY_LEFT,KEY_A:
				choose_tier(1+posmod(quality-2,3))
			KEY_RIGHT,KEY_D:
				choose_tier(1+quality%3)
			KEY_ENTER,KEY_KP_ENTER:
				build()
			KEY_R:
				pilot.drill.begin(pilot,recipe,quality)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var p = event.position
		if BACK.has_point(p):
			cancel()
		elif BUILD.has_point(p):
			build()
		elif TEST.has_point(p):
			pilot.drill.begin(pilot,recipe,quality)
		else:
			armed = false
			for page in 2:
				if GROUPS[page].has_point(p):
					select(page*9)
					return
			for i in entries():
				if entry(i).has_point(p):
					select(i)
			for i in range(1,4):
				if tier(i).has_point(p):
					choose_tier(i)

func _draw():
	draw_texture_rect(Textures.fetch(pilot.SKY),Rect2(0,0,1440,900),false,Color(.41,.52,.64))
	box(0,0,1440,900,Color("020b19a7"))
	caption(74,58,pilot.Hull.NAMES[pilot.gear.airframe].to_upper()+"    /    OUTFITTING",19,ORANGE)
	label(72,117,"Foundry",46,ICE,true)
	right(1367,109,"%d   SCRAP"%pilot.gear.scrap,22,ORANGE,true)
	line(75,140,1367,140,STEEL)
	for page in 2:
		button(GROUPS[page],["Weapons","Support gear"][page],not trophies.active and (recipe>=9)==(page==1))
	button(trophies.GROUP,"Relics",trophies.active)
	if trophies.active:
		trophies.draw(self)
		return
	if recipe>=9:
		caption(76,606,"FLIGHT COMMANDS",18,ORANGE)
		label(75,649,pilot.keys.name(7)+"  /  "+pilot.keys.name(8)+"     Discharge left or right wing",18,ICE,true)
		label(75,680,pilot.keys.name(9)+"             Switch rear gun mode",18,ICE,true)
		label(75,727,"Drag any sidekick to either wing in outfitting.",16,SILVER)
	for i in entries():
		var r = entry(i)
		var row = Gear.RECIPES[i]
		var item = {"slot":row[0],"model":row[1]}
		var hot = i==recipe
		var hover = r.has_point(get_local_mouse_position())
		frame(r,Color("203950") if hot or hover else PANEL,AQUA if hot else STEEL if hover else LINE)
		if hot:
			box(75,r.position.y,4,r.size.y,AQUA)
		var y = r.get_center().y
		icon(item,Vector2(118,y),49)
		label(167,y+7,Gear.NAMES[item.slot][item.model],21,ICE,true)
		right(510,y+5,Gear.SLOTS[item.slot].to_upper() if item.slot>=8 else "PRIMARY" if item.slot==0 else "MISSILES",14,AQUA if hot else DIM,true)
	var spec = Gear.RECIPES[recipe]
	var part = {"slot":spec[0],"model":spec[1]}
	var nameplate = Gear.NAMES[part.slot][part.model]
	var c = Color(Gear.COLORS[quality])
	var p = Vector2(763,344)
	frame(Rect2(574,167,793,361),Color("0b1c2ded"),STEEL)
	for i in 21:
		line(592+i*16,183,592+i*16,510,Color("42608026"))
		line(592,184+i*16,918,184+i*16,Color("42608026"))
	ring(p.x,p.y,142,Color(c,.32))
	ring(p.x,p.y,125,Color(c,.19))
	icon(part,p,273)
	caption(950,224,spec[2].to_upper(),21,c)
	label(948,278,nameplate,39,ICE,true)
	label(950,333,spec[3],18,SILVER)
	label(950,363,spec[4],18,SILVER)
	line(950,395,1338,395,STEEL)
	caption(950,435,"BASE VOLLEY",18,DIM)
	caption(1183,435,"INTERVAL",18,DIM)
	label(950,477,spec[5],25,ICE,true)
	label(1183,477,spec[6],25,ICE,true)
	label(679,585,"Select rarity",22,ICE,true)
	right(1366,585,["","One random bonus","Two random bonuses","Two bonuses and a mount perk"][quality],16,c,true)
	for i in range(1,4):
		var r = tier(i)
		var tint = Color(Gear.COLORS[i])
		var hot = quality==i
		var hover = r.has_point(get_local_mouse_position())
		frame(r,PANEL.lightened(.14) if hover else PANEL,tint if hot else STEEL)
		if hot:
			box(r.position.x,r.end.y-4,r.size.x,4,tint)
		middle(r.get_center().x,647,Gear.RARITY[i],19,tint,true)
		middle(r.get_center().x,670,"%d scrap"%Gear.COST[i],15,ICE)
	var summary = "Built parts arrive at level 1. Select the part in the hangar to equip it."
	if pilot.gear.free_slot()<0:
		summary = "Both bays are full. Move a part to a mount or salvage one to make room."
	elif pilot.gear.scrap<Gear.COST[quality]:
		summary = "Earn %d more scrap in flight or salvage unwanted parts."%(Gear.COST[quality]-pilot.gear.scrap)
	right(1366,728,summary,17,SILVER if can_build() else ORANGE)
	button(BACK,("Cancel" if armed else "‹   Ship outfitting")+("    [B]" if pilot.controls.pad else "    [Esc]"),false)
	caption(329,805,"UP / DOWN    Weapon",17,SILVER)
	caption(329,829,"LEFT / RIGHT    Rarity",17,SILVER)
	button(TEST,"Dock to test" if pilot.flying else "Firing range    [X]" if pilot.controls.pad else "Firing range    [R]",false,pilot.flying)
	button(BUILD,("Confirm    /    %d scrap"%Gear.COST[quality]) if armed else ("Build %s    [A]" if pilot.controls.pad else "Build %s    [Enter]")%nameplate,true,not can_build())
