extends "res://flight.gd"

const LINE = Color("273b50")
const PANEL = Color("0d1929ee")
const GRID = Vector2(850,173)
const CELL = 68
var selected = 0
var held = -1
var click_pos = Vector2.ZERO
var confirm = false
var font: Font
var bold: Font

func _ready():
	init_art()
	sound_bank()
	font = ThemeDB.fallback_font
	bold = FontVariation.new()
	bold.base_font = font
	bold.variation_embolden = .72
	if not gear.restore(save_path):
		if FileAccess.file_exists(save_path):
			var backup = save_path + ".corrupt-" + str(int(Time.get_unix_time_from_system()))
			if DirAccess.rename_absolute(save_path, backup) != OK:
				save_path += ".recovery"
			message("Save unreadable   /   Original preserved")
		gear.initial()
		persist()
	refresh()
	selected = gear.cargo.find_custom(func(i): return i != null)
	if selected < 0:
		selected = 32

func _process(dt):
	clock += dt
	toast_time -= dt
	queue_redraw()

func _physics_process(dt):
	if flying and not dock:
		step(dt)

func label(x,y,value,size=16,tint=ICE,strong=false,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(bold if strong else font,Vector2(x,y),str(value),align,width,size,tint)

func middle(x,y,value,size=16,tint=ICE,strong=false):
	var face = bold if strong else font
	var width = face.get_string_size(str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	label(round(x-width/2),y,value,size,tint,strong)

func right(x,y,value,size=16,tint=ICE,strong=false):
	label(x-340,y,value,size,tint,strong,340,HORIZONTAL_ALIGNMENT_RIGHT)

func frame(rect,color,edge=LINE):
	draw_rect(rect,color)
	draw_rect(rect,edge,false,1)

func button(rect,value,accent=false,disabled=false):
	var over = rect.has_point(get_local_mouse_position()) and not disabled
	var bg = Color("14253a") if not accent else ORANGE
	if disabled:
		bg = Color("101926")
	elif over:
		bg = bg.lightened(.15)
	frame(rect,bg,bg if accent else AQUA if over else LINE.lightened(.1))
	middle(rect.get_center().x,rect.get_center().y+6,value,17,STEEL.lightened(.25) if disabled else INK if accent else ICE,true)

func meter(x,y,w,f,c,h=5):
	box(x,y,w,h,Color("29374a"))
	box(x,y,w*clampf(f,0,1),h,c)

func slot_rect(i):
	if i<32:
		return Rect2(GRID.x+(i%8)*CELL,GRID.y+floori(i/8.0)*CELL,62,62)
	var k = i-32
	return Rect2(46 if k<4 else 611,185+(k%4)*95,197,78)

func slot_at(p):
	for i in 40:
		if slot_rect(i).has_point(p):
			return i
	return -1

func update_gear():
	refresh()
	confirm = false
	sfx("equip")
	persist()

func swap(a,b):
	if gear.move_item(a,b):
		selected = b
		update_gear()
	else:
		message("Incompatible equipment slot")

func toggle_item(i):
	if i<0 or not gear.at(i):
		return
	var dest = 32+gear.at(i).slot if i<32 else gear.cargo.find(null)
	if dest < 0:
		message("Cargo full   /   Swap or salvage a part")
	else:
		swap(i,dest)

func change_view():
	held = -1
	confirm = false
	toast_time = 0
	if flying:
		dock = not dock
		persist()
	elif not dock:
		dock = true
		selected = gear.cargo.find_custom(func(i): return i != null)
		if selected < 0:
			selected = 32
	else:
		launch()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_I, KEY_ESCAPE:
				if flying or not dock:
					change_view()
				else:
					confirm = false
			KEY_ENTER,KEY_KP_ENTER:
				change_view()
			KEY_M:
				muted = not muted
			KEY_F:
				auto_fire = not auto_fire
			KEY_E:
				if dock:
					toggle_item(selected)
	if not event is InputEventMouseButton:
		return
	var p = event.position
	if not dock:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if (flying and Rect2(1227,18,172,44).has_point(p)) or (not flying and Rect2(565,519,310,56).has_point(p)):
				change_view()
		return
	var i = slot_at(p)
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		toggle_item(i)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if held>=0 and i>=0 and held!=i and p.distance_to(click_pos)>6:
			swap(held,i)
		held = -1
		return
	held = -1
	if i>=0:
		confirm = false
		if gear.at(i):
			selected = i
			if event.double_click:
				toggle_item(i)
			else:
				held = i
				click_pos = p
		return
	var part = gear.at(selected)
	if Rect2(1110,815,280,58).has_point(p):
		change_view()
	elif Rect2(1255,25,135,40).has_point(p):
		muted = not muted
	elif part and Rect2(870,706,155,48).has_point(p):
		toggle_item(selected)
	elif part and Rect2(1036,706,157,48).has_point(p):
		if gear.upgrade(part):
			update_gear()
			sfx("up")
			message("Level %d   /   %s" % [part.level,gear.title(part)])
		else:
			message("Maximum level" if part.level==gear.MAX_LEVEL else "Earn scrap from kills or salvage")
	elif part and selected<32 and Rect2(1204,706,167,48).has_point(p):
		if confirm:
			gear.salvage(selected)
			update_gear()
			selected = 32+part.slot
		else:
			confirm = true
	else:
		confirm = false

func draw_brand():
	box(0,0,1440,90,Color("07101df5"))
	line(0,89,1440,89,LINE)
	poly([46,28,92,28,85,37,70,37,58,62,51,62,59,37,46,37],ORANGE)
	poly([75,41,83,41,68,62,60,62],ORANGE)
	label(104,58,"TYRAIN",34,ICE,true)
	label(238,57,"3.0",22,ORANGE,true)
	line(296,25,296,65,LINE)
	label(324,52,"SHIP OUTFITTING",17,ICE,true)
	box(323,86,156,3,ORANGE)
	draw_set_transform(Vector2(990,44))
	for k in 3:
		poly([0,-10+k*5,12,-4+k*5,0,2+k*5,-12,-4+k*5],ORANGE)
		line(-12,-4+k*5,0,2+k*5,INK)
		line(12,-4+k*5,0,2+k*5,INK)
	draw_set_transform(Vector2.ZERO)
	label(1014,52,gear.scrap,20,ICE,true)
	label(1085,51,"SCRAP",15,DIM,true)
	line(1224,25,1224,65,LINE)
	label(1260,51,"SOUND   " + ("OFF" if muted else "ON"),15,DIM,true)
	for i in 4:
		box(1366+i*6,53-[9,17,12,21][i],3,[9,17,12,21][i],STEEL if muted else GREEN)

func draw_mount(i,hover):
	var r = slot_rect(i+32)
	var x = r.position.x
	var y = r.position.y
	var item = gear.equipped[i]
	var c = Color(gear.COLORS[item.tier]) if item else STEEL
	var focus = selected==i+32 or hover==i+32
	var compatible = held>=0 and gear.at(held).slot==i
	frame(r,Color("172638") if focus else PANEL,c if focus or compatible else LINE.lightened(.07))
	box(x,y,3,78,c)
	if item:
		halo(Vector2(x+33,y+39),32,Color(c,.24))
		icon(item,Vector2(x+33,y+39),42,c)
		label(x+62,y+23,gear.SLOTS[i].to_upper(),12,DIM,true)
		label(x+62,y+46,gear.title(item),16,ICE,true)
		label(x+62,y+66,"Lv. %d"%item.level,13,c,true)
		meter(x+104,y+59,78,1.0 if item.level==10 else float(item.xp)/gear.need(item),c,3)
	else:
		middle(x+33,y+48,"+",28,STEEL)
		label(x+62,y+36,gear.SLOTS[i],16,DIM,true)
		label(x+62,y+57,"Empty",14,DIM)

func draw_cargo(i,hover):
	var r = slot_rect(i)
	var part = gear.cargo[i]
	var c = Color(gear.COLORS[part.tier]) if part else LINE
	var bg = Color("0b1625ee")
	if part:
		bg = bg.lerp(c,.105)
	frame(r,bg,ICE if selected==i else SILVER if hover==i else c.darkened(.43) if part else LINE)
	if part:
		var p = r.get_center()
		halo(p,31,Color(c,.16))
		icon(part,p,43,c)
		box(p.x-15,p.y+28,30,2,c)
		if part.level>1:
			box(p.x+9,p.y-30,21,17,INK)
			middle(p.x+19,p.y-17,part.level,12,c,true)
		if selected==i:
			draw_rect(r.grow(1),ICE,false,2)
	elif hover!=i:
		draw_circle(r.get_center(),1.6,LINE)

func draw_details():
	var item = gear.at(selected)
	frame(Rect2(850,465,538,313),PANEL)
	if not item:
		middle(1119,617,"Select a part to inspect",19,DIM)
		return
	var c = Color(gear.COLORS[item.tier])
	box(850,465,538,2,c)
	halo(Vector2(906,515),50,Color(c,.26))
	icon(item,Vector2(906,516),62,c)
	label(955,510,gear.title(item),26,c,true)
	var category = gear.SLOTS[item.slot]
	if item.slot==0:
		category = ["Single shot","Twin shot","Spread shot"][item.model]
	label(956,537,gear.RARITY[item.tier]+"   /   "+category,16,DIM)
	right(1366,504,"LEVEL %d"%item.level,15,ICE,true)
	right(1366,529,("%d / %d XP" % [item.xp,gear.need(item)]) if item.level<10 else "MAX",13,DIM)
	meter(1248,539,118,1.0 if item.level==10 else float(item.xp)/gear.need(item),c,4)
	line(870,557,1368,557,LINE)
	var mounted = gear.equipped[item.slot]
	var values = gear.bonuses(item)
	var old = gear.bonuses(mounted)
	var row = 0
	label(872,581,"PART STATS",13,DIM,true)
	label(1121,581,"EQUIPPED" if selected>=32 else "CHANGE IF EQUIPPED",13,DIM,true)
	for i in [item.slot]+range(8):
		if values[i]==0:
			continue
		label(872,607+row*24,"+%d%s  %s"%[values[i],gear.UNITS[i],gear.STATS[i]],16,ICE if row==0 else c)
		values[i] = 0
		row += 1
	if item.tier==3:
		label(872,679,gear.PERKS[item.slot],15,ORANGE,true)
	if selected>=32:
		label(1121,607,"Gains XP on kills",16,GREEN)
		label(1121,631,"10 XP  /  60 for boss",15,DIM)
	else:
		row = 0
		values = gear.bonuses(item)
		for i in 8:
			var delta = values[i]-old[i]
			if delta!=0:
				var col = row/4
				label(1121+col*129,607+row%4*24,"%+d%s %s"%[delta,gear.UNITS[i],["DMG","Missile","Crit","Rate","Shield","Hull","Speed","Range"][i]],15,GREEN if delta>0 else RED)
				row += 1
		if row==0:
			label(1121,607,"Same stats",16,DIM)
	button(Rect2(870,706,155,48),"Unequip" if selected>=32 else "Equip  [E]",true)
	var cost = gear.upgrade_cost(item)
	button(Rect2(1036,706,157,48),"Max level" if item.level==10 else "Level up · %d"%cost,false,gear.scrap<cost or item.level==10)
	button(Rect2(1204,706,167,48),"Confirm?" if confirm else "Salvage +%d"%gear.price(item),confirm,selected>=32)

func hangar():
	draw_texture_rect(SKY,Rect2(0,0,1440,900),false)
	box(0,0,1440,900,Color("04091562"))
	draw_brand()
	label(46,146,"Kestrel",30,ICE,true)
	label(164,145,"/   MK I",19,DIM,true)
	right(808,143,"EQUIPMENT   %d / 8"%(8-gear.equipped.count(null)),14,DIM,true)
	label(850,146,"Cargo bay",28,ICE,true)
	right(1388,143,"%d / 32   SLOTS"%(32-gear.cargo.count(null)),15,DIM,true)
	var center = Vector2(427,365)
	halo(center,237,Color("1f7cbe38"))
	for radius in [135,173]:
		ring(center.x,center.y,radius,Color("5795c040"))
	for i in 72:
		var u = Vector2.from_angle(TAU*i/72)
		draw_line(center+u*168,center+u*(178 if i%6==0 else 173),Color("87caed75"),1,true)
	for i in 8:
		var p = slot_rect(32+i).get_center()
		var side = -1 if i<4 else 1
		var start = p.x-side*99
		var end = 427+side*[64,122,90,53][i%4]
		var y = p.y+[53,21,-14,-70][i%4]
		var c = Color("5481a7")
		line(start,p.y,end+side*24,p.y,c)
		line(end+side*24,p.y,end,y,c)
		draw_circle(Vector2(end,y),3,c)
	ship(center+Vector2(0,4*sin(clock*1.8)),1.01)
	var hover = slot_at(get_local_mouse_position())
	for i in 8:
		draw_mount(i,hover)
	frame(Rect2(46,589,762,189),Color("0b1626eb"))
	label(68,623,"SHIP STATS",15,DIM,true)
	right(785,623,["Single shot","Twin shot","Spread shot"][gear.equipped[0].model] if gear.equipped[0] else "Backup gun",15,AQUA,true)
	line(68,638,786,638,LINE)
	for i in 8:
		var x = 69+(i%4)*184
		var y = 663+floori(i/4.0)*58
		label(x,y,gear.STATS[i],15,DIM)
		label(x,y+26,str(stats[i])+gear.UNITS[i],22,ICE,true)
	for i in 32:
		draw_cargo(i,hover)
	draw_details()
	box(0,799,1440,101,Color("060e19fc"))
	line(0,799,1440,799,LINE)
	label(46,839,"Drag to move    /    Right-click to swap    /    Kills level equipped parts",16,ICE)
	label(46,865,"Full cargo converts new drops to scrap.   •   Progress saves automatically.",15,DIM)
	right(1081,839,"SECTOR  01",14,ORANGE,true)
	right(1081,864,"The Rift",19,ICE,true)
	button(Rect2(1110,815,280,58),"Resume flight   [I]" if flying else "Launch   [Enter]    ›",true)
	if held>=0 and click_pos.distance_to(get_local_mouse_position())>6:
		var item = gear.at(held)
		icon(item,get_local_mouse_position(),54,Color(gear.COLORS[item.tier]))

func hud():
	box(0,0,1440,80,Color("06101de3"))
	label(37,33,"HULL",14,ICE,true)
	meter(101,22,185,hull/stats[5],ORANGE,10)
	label(303,33,"%d / %d"%[maxi(0,ceili(hull)),stats[5]],14)
	label(37,58,"SHIELD",14,ICE,true)
	meter(101,47,185,shield/maxi(1,stats[4]),AQUA,10)
	label(303,58,"%d / %d"%[ceili(shield),stats[4]],14)
	middle(720,34,"THE RIFT     /     WAVE %d OF 4"%wave,18,ICE,true)
	middle(720,59,"%d kills      •      %d parts      •      %d scrap"%[kills,loot_count,gear.scrap],15,DIM)
	right(1196,47,"DASH READY" if dash<=0 else "DASH   %.1fs"%dash,15,GREEN if dash<=0 else DIM,true)
	button(Rect2(1227,18,172,44),"Inventory  [I]")
	box(0,854,1440,46,Color("06101de3"))
	middle(720,883,"WASD / arrows   Move        Shift   Dash        F   Auto-fire: %s        Space   Fire        I   Inventory        M   Sound"%("on" if auto_fire else "off"),16,DIM)
	if not flying:
		box(0,0,1440,900,Color("030917bc"))
		frame(Rect2(429,292,582,322),PANEL)
		middle(720,352,"SECTOR  01    /    THE RIFT",16,ORANGE,true)
		middle(720,411,outcome,40,ICE,true)
		middle(720,454,"%d kills    /    %d drops recovered    /    Best: %d"%[kills,loot_count,gear.record],18)
		middle(720,487,"Equipment, XP and scrap retained",16,GREEN)
		button(Rect2(565,519,310,56),"Return to ship   [Enter]",true)

func _draw():
	if dock:
		hangar()
	else:
		battlefield()
		hud()
	if toast_time>0:
		var y = 101 if not dock else 106
		frame(Rect2(492,y,456,44),INK,STEEL)
		middle(720,y+28,toast,16,ICE,true)
