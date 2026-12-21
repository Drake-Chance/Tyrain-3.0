extends RefCounted

const WingArt = preload("res://ui/wing_art.gd")
const Roster = preload("res://ui/crew_roster.gd")
const WING_BAY = Rect2(100,-31,210,78)
const RESCUE_BAY = Rect2(-277,-29,194,78)
const BASE = Color("0a1521")
const BOLT = Color("938671")
const VIGIL = Color("ffc680")

static func frame(c,r,ink,hot=false):
	var x = r.position.x
	var y = r.position.y
	c.cut_panel(Rect2(r.position+Vector2(6,10),r.size),Color("010918ca"),9)
	c.cut_panel(r.grow(5),Color("070d13"),9)
	c.cut_panel(r.grow(3),ink if hot else Color("594f48"),8)
	c.cut_panel(r,ink if hot else Color("324353"),8)
	c.cut_panel(r.grow(-2),BASE,7)
	var atlas = c.Textures.fetch(c.View.ATLAS)
	var k = atlas.get_width()/1254.
	var crop = Rect2(Vector2(109,235)*k,Vector2(381,121)*k)
	c.draw_texture_rect_region(atlas,r.grow(-5),crop,Color("9ab6db47"))
	for side in [-1,1]:
		var q = y+(.5+side*.5)*r.size.y
		for i in 4:
			var u = x+16+i*(r.size.x-32)/3.
			c.box(u-10,q-2,20,5,BASE)
			c.box(u-9,q-1,18,2,BOLT)
			c.box(u-3,q-1,6,2,ink)
		if hot:
			c.line(x+17,q,r.end.x-17,q,ink,2)

static func launch_rails(c,p,ink):
	for side in [-1,1]:
		var x = p.x+side*22
		c.box(x-1,p.y-25,2,50,Color(ink,.34))
		for sign_y in [-1,1]:
			var y = p.y+sign_y*26
			c.box(x-4,y-2,8,4,BASE)
			c.box(x-4,y-1,8,2,Color(ink,.84))

static func rescue(c,t):
	# The rescue team draws the actual three boats and their grants at
	# these sockets. A powered gantry comes on as each boat comes home.
	var logbook = c.run.record.lantern
	var r = Rect2(c.CENTER+RESCUE_BAY.position,RESCUE_BAY.size)
	var warm = c.GREEN if logbook.count() else BOLT
	frame(c,r,warm)
	for area in logbook.AREAS:
		var p = r.get_center()+Vector2(62*(area-2),0)
		var saved = logbook.saved(area)
		var tint = c.GREEN if saved else Color("b8ada0")
		launch_rails(c,p,tint)
		if not saved:
			c.middle(p.x,p.y+6,"0"+str(area),16,Color(tint,.62),true)
		else:
			c.halo(p,39,Color(tint,.34+.09*cos(t*2+area)))

static func plaque(record,index):
	if not record.lost(index):
		return Rect2()
	var offset = 0
	for i in record.ROSTER.size():
		if record.lost(i):
			offset += signi(index-i)*37
	var p = Vector2(WING_BAY.get_center().x+offset,WING_BAY.end.y+21)
	return Rect2(p-Vector2(35,12),Vector2(70,24))

static func memorial(c,record,t,selected):
	# An amber lamp remains lit for every lost pilot, including pilots
	# who fell in an earlier warrant and have no recorded sector.
	for i in record.ROSTER.size():
		var plate = plaque(record,i)
		if not plate.has_area():
			continue
		plate.position += c.CENTER
		var p = plate.get_center()
		var name = record.ROSTER[i][0].get_slice(" ",0)
		c.cut_panel(plate.grow(1),VIGIL if selected==i else Color("422e22"),4)
		c.cut_panel(plate,Color("523729") if selected==i else Color("120f16"),4)
		var lamp = p+Vector2(-23,0)
		c.halo(lamp,18,Color(VIGIL,.56+.15*cos(t*2.1+i)))
		c.draw_circle(lamp-Vector2(0,1),3,VIGIL,true,-1,true)
		c.draw_line(lamp+Vector2(0,-1),lamp+Vector2(1,-6),Color("fff2be"),1.7,true)
		c.draw_line(lamp+Vector2(-3,5),lamp+Vector2(3,5),VIGIL,2.1,true)
		c.middle(p.x+6,p.y+5,name,14,VIGIL,true)

static func tip(c,r,record,tint,selected):
	var i = record.escort
	var heading = "WING BAY"
	var line = "Review available pilots"
	if selected>=0:
		var area = record.service.loss[selected]
		var rank = record.service.rank(selected)
		tint = VIGIL
		heading = (record.ROSTER[selected][0]+"    /    "+record.service.GRADES[rank]).to_upper()
		line = "Lost over "+c.Sector.NAMES[area] if area else "Lost in action"
	elif i>=0:
		heading = ("BERTHED" if record.berthed else "ON WING")+"    /    "+record.service.SKILLS[i].to_upper()
		line = Roster.record_text(record.service,i)
		if c.bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>218:
			line = "Review service record"
	elif record.fallen:
		heading = "ROLL OF HONOR" if record.fallen==7 else "WING BAY    /    ROLL OF HONOR"
		line = "Review crew records"
	var rect = tooltip(r)
	c.cut_panel(rect,tint,7)
	c.cut_panel(rect.grow(-1.5),BASE,6)
	c.caption(rect.position.x+14,rect.position.y+24,heading,16,tint)
	c.label(rect.position.x+14,rect.position.y+49,line,17,c.ICE,true)
	c.chevron(Vector2(rect.end.x-17,rect.position.y+43),tint,.67)

static func tooltip(r):
	return Rect2(r.position+Vector2(-27,-85),Vector2(264,66))

static func wing(c,t,hot,selected=-1):
	var record = c.run.record
	var i = record.escort
	var tint = WingArt.COLORS[i] if i>=0 else VIGIL if record.fallen==7 else c.GREEN
	var r = Rect2(c.CENTER+WING_BAY.position,WING_BAY.size)
	frame(c,r,tint,hot and selected<0)
	var q = r.get_center()
	if i>=0:
		var rank = record.service.rank(i)
		var p = q-Vector2(65,0)
		launch_rails(c,p,tint)
		# The parked airframe is solid. An airborne pilot leaves a faint
		# holographic identification model at their assigned berth.
		var aboard = record.berthed
		c.halo(p,49,Color(tint,.38 if aboard else .24))
		WingArt.model(c,p,54,i,rank,0,Color.WHITE if aboard else Color(tint,.42))
		if not aboard:
			var y = p.y+21*sin(t*1.8)
			c.line(p.x-17,y,p.x+17,y,Color(tint,.68),1.6)
		c.label(q.x-24,q.y-3,record.ROSTER[i][0],18,c.ICE,true)
		Roster.badge(c,q+Vector2(-13,14),rank,tint,.85)
		c.caption(q.x+4,q.y+21,record.service.GRADES[rank].to_upper(),16,tint)
	else:
		for slot in [-1,0,1]:
			var p = q+Vector2(slot*65,0)
			launch_rails(c,p,Color(tint,.49))
			for j in 8:
				var at = p+Vector2(0,j*6-21)
				c.draw_line(at-Vector2(16,0),at+Vector2(16,0),Color("283744"),3,true)
		c.cut_panel(Rect2(q-Vector2(58,13),Vector2(116,26)),Color("08121cf0"),5)
		var title = "IN MEMORY" if record.fallen==7 else "WING BAY"
		c.caption(q.x-(34 if record.fallen==7 else 31),q.y+6,title,17,tint)
		if hot and selected<0:
			c.chevron(q+Vector2(77,0),tint,.75)
	memorial(c,record,t,selected)
	if hot:
		tip(c,r,record,tint,selected)
