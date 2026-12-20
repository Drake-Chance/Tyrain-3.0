extends "res://ui/canvas.gd"

const Gear = preload("res://gear.gd")
const M = Gear.Mastery
const BACK = Rect2(68,782,232,65)
const TRY = Rect2(318,782,239,65)
const APPLY = Rect2(994,782,373,65)
const CENTER = Vector2(376,417)
var game
var item = null
var address = -1
var mount = -1
var option = 0
var armed = false

func _ready():
	game = get_parent()

func _process(_dt):
	if visible:
		queue_redraw()

func open():
	address = game.selected
	item = game.gear.at(address)
	if not item or item.level!=10:
		return
	var target = address if game.gear.mounted(address) else game.gear.destination(item)
	mount = Gear.Loadouts.MOUNTS.find(target)
	if mount<0:
		return
	option = item.get("mastery",0)
	armed = false
	game.confirm = false
	game.held = -1
	game.bulk = false
	game.sfx("equip")
	show()

func preview(i):
	var parts = game.gear.equipped+game.gear.supports
	var candidate = item.duplicate(true)
	candidate.mastery = i
	parts[mount] = candidate
	return parts

func choose(i):
	armed = false
	option = i
	game.sfx("tick")

func back():
	if armed:
		armed = false
	else:
		hide()
	game.sfx("tick")

func cost():
	return M.PRICE if item.has("mastery") and item.mastery!=option else 0

func apply():
	var gear = game.gear
	var price = cost()
	if not is_same(gear.at(address),item) or item.level!=10 or item.get("mastery",-1)==option or gear.scrap<price:
		game.sfx("alarm")
		return
	if price and not armed:
		armed = true
		game.sfx("tick")
		return
	gear.scrap -= price
	item.mastery = option
	item.locked = true
	hide()
	game.update_gear()
	game.sfx("up")
	game.message(M.name(item)+"    /    "+gear.title(item)+" pinned")

func trial():
	if game.flying or armed:
		return
	hide()
	game.drill.mastering = true
	game.drill.begin(game,0,0,game.gear.airframe,preview(option))

func card(i):
	return Rect2(716,210+211*i,652,188)

func handle(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_I,KEY_U:
				back()
			KEY_1,KEY_2:
				choose(event.keycode-KEY_1)
			KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_A,KEY_D,KEY_W,KEY_S,KEY_TAB:
				choose(1-option)
			KEY_R:
				trial()
			KEY_ENTER,KEY_KP_ENTER:
				apply()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p = event.position
		if BACK.has_point(p):
			back()
		elif APPLY.has_point(p):
			apply()
		elif TRY.has_point(p):
			trial()
		else:
			for i in 2:
				if card(i).has_point(p):
					choose(i)

func draw_ship():
	var parts = preview(option)
	var shade = M.TINT[option]
	var model = game.gear.airframe
	var k = 1.25 if model!=1 else 1.31
	frame(Rect2(67,157,622,578),Color("0b1b2dec"),STEEL)
	for i in 17:
		line(76+i*37,164,76+i*37,676,Color("23446052"))
	for i in 14:
		line(76,176+i*37,677,176+i*37,Color("23446052"))
	for radius in [128,192,232]:
		ring(CENTER.x,CENTER.y,radius,Color(shade,.22))
	for i in 96:
		var dir = Vector2.from_angle(i*TAU/96)
		draw_line(CENTER+dir*(222 if i%6==0 else 228),CENTER+dir*232,Color(shade,.54),1.5,true)
	var size = Vector2.ONE*336*k
	draw_texture_rect(Textures.fetch(Gear.Hull.LIVERY[model]),Rect2(CENTER-size*.5,size),false,Hardware.skin(parts))
	Hardware.paint(self,parts,model,CENTER,k,0,false,mount,game.clock,true)
	Hardware.core(self,game.gear.core,model,CENTER,k,0)
	cut_panel(Rect2(84,662,585,59),INK,9)
	icon(parts[mount],Vector2(127,691),63)
	label(177,700,game.gear.title(item),21,ICE,true)
	right(648,700,M.NAMES[item.slot][option],19,shade,true)

func _draw():
	if not item:
		return
	var pad = game.controls.pad
	draw_texture_rect(Textures.fetch(game.SKY),Rect2(0,0,1440,900),false,Color(.25,.41,.6))
	box(0,0,1440,900,Color("010a19bf"))
	caption(70,51,"SHIP OUTFITTING    /    LEVEL 10",17,ORANGE)
	label(68,111,"Equipment mastery",45,ICE,true)
	right(1366,96,"%d    SCRAP"%game.gear.scrap,22,ORANGE,true)
	draw_ship()
	var installed = item.get("mastery",-1)
	var slot_name = game.gear.SUPPORT_LABELS[mount-8] if mount>=8 else game.gear.SLOTS[mount]
	caption(718,184,slot_name.to_upper()+"    /    CHOOSE ONE",19,SILVER)
	for i in 2:
		var r = card(i)
		var y = r.position.y
		var hue = M.TINT[i]
		var hot = r.has_point(get_local_mouse_position())
		frame(r,PANEL.lerp(hue,.125 if i==option else .06 if hot else 0.0),hue if i==option else STEEL)
		if i==option:
			box(715,y,5,188,hue)
		M.seal(self,Vector2(771,y+48),i,23)
		label(820,y+58,M.NAMES[item.slot][i],29,hue,true)
		right(1336,y+52,"FITTED" if installed==i else "SELECTED" if i==option else "OPTION "+str(i+1),16,GREEN if installed==i else hue if i==option else DIM,true)
		line(747,y+85,1336,y+85,Color(hue,.25))
		label(747,y+122,M.DESCRIPTION[item.slot][i],21,ICE,true)
		label(747,y+155,M.NOTES[item.slot][i],18,SILVER)
	label(718,660,"The first choice is free. Switching later costs %d scrap."%M.PRICE,18,ICE,true)
	label(718,694,"The effect and pin stay with this part in every saved build.",17,SILVER)
	label(718,724,"Finish the flight to test in the range." if game.flying else "Test both options in the firing range before committing.",17,SILVER)
	line(68,755,1367,755,STEEL)
	button(BACK,("Cancel" if armed else "‹   Outfitting")+("   [B]" if pad else "   [Esc]"))
	button(TRY,"Try both   [X]" if pad else "Try both   [R]",false,game.flying or armed)
	middle(774,821,"D-pad    /    Choose" if pad else "1–2    /    Choose",17,SILVER)
	var text = "Apply   /   Free" if not cost() else ("Confirm" if armed else "Switch")+"   /   %d scrap"%cost()
	if game.gear.scrap<cost():
		text = "Need %d more scrap"%(cost()-game.gear.scrap)
	button(APPLY,"Already fitted" if installed==option else text+("    [A]" if pad else "    [Enter]"),true,installed==option or game.gear.scrap<cost())
