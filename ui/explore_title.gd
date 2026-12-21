extends RefCounted

const Gate = preload("res://ui/explore_fx_gate.gd")
const MENU = ["Explore","Flight guide","Settings","Jukebox","Quit"]
const HELP = Rect2(88,803,170,54)
const TRAIN = Rect2(267,803,180,54)
const THRUSTERS = [Vector2(798,601),Vector2(934,646)]
var shade = GradientTexture2D.new()

func _init():
	shade.width = 256
	shade.height = 8
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0,.22,.46,.68,1])
	shade.gradient.colors = PackedColorArray([Color("020919b8"),Color("02091980"),Color("02091922"),Color.TRANSPARENT,Color.TRANSPARENT])
	shade.fill_from = Vector2.ZERO
	shade.fill_to = Vector2.RIGHT

static func entry(i):
	if i==0:
		return Rect2(92,378,414,76)
	return Rect2(92,479+(i-1)*61,280,56)

static func objective(state):
	if not state.started:
		return "Two lost flight logs can clear your name."
	if state.evidence(2):
		return "Warrant cleared. Your ship awaits at port."
	if state.unlocked(5):
		return "Broadcast the original order at High Court."
	if state.unlocked(4):
		return "Defeat Marshal Pell in Crown Reach." if state.seen(4) else "Take the north gate to Crown Reach."
	if state.evidence(0) or state.evidence(1):
		return "Find the last log aboard %s."%("Blue Mercy" if state.evidence(0) else "Cinder Maru")
	if not state.seen(1):
		return "Leave Breakwater for Picket Drift."
	return "Search the derelicts in Picket Drift."

func paint(c):
	var still = c.pilot.options.values.reduced_motion
	var t = 0.0 if still else c.time
	var pad = c.pilot.controls.pad
	var state = c.pilot.gear.arcade
	var drift = Vector2(2.5*sin(t*.26),4*sin(t*.42))
	c.draw_texture_rect(c.TITLE_ART,Rect2(Vector2(-6,-6)+drift,Vector2(1452,912)),false)
	if not still:
		exhaust(c,drift,t)
		starfield(c,t)
	c.draw_texture_rect(shade,Rect2(0,0,1440,900),false)
	c.wordmark(Vector2(106,123),.99)
	c.label(94,326,objective(state),22,c.PEARL)
	launch(c,state,pad,t)
	for i in range(1,MENU.size()):
		tool_row(c,i,pad)
	shortcut(c,HELP,"VIEW" if pad else "F1","Controls")
	shortcut(c,TRAIN,"RT" if pad else "F2","Practice")
	var version = ProjectSettings.get_setting("application/config/version").get_slice(".",3)
	c.right(1376,848,"PLAYTEST   %02d"%int(version),16,c.PEARL,true)

func starfield(c,t):
	for i in 55:
		var speed = 6+i%12
		var x = fposmod(137.4*i-t*speed,1440)
		var y = fposmod(311.7*i+t*speed*1.13,900)
		var alpha = .21+.12*sin(t*1.2+i)
		c.draw_circle(Vector2(x,y),.7+(i%3)*.42,Color(c.ICE,alpha))

func exhaust(c,drift,t):
	# Paint the engine cores in the same space as the moving title art.
	for i in THRUSTERS.size():
		var p = THRUSTERS[i]+drift
		var r = 78 if c.pilot.options.values.low_flash else 78+8*sin(t*4.9+i)+4*sin(t*7)
		c.halo(p,r,Color("66e5ff73"))
		var heading = Vector2(-.7+.05*i,.75).normalized()
		for j in 9:
			var distance = fposmod(t*(.53+.008*j)+.29*j+.13*i,1.0)
			var spread = heading.orthogonal()*sin(i+j*2.7)*(12+distance*27)
			var start = p+heading*(45+distance*343)+spread
			var end = start+heading*(5+j%6*1.8)
			c.draw_line(start,end,Color(c.ICE,.45*sin(distance*PI)),1.4,true)

func launch(c,state,pad,t):
	var active = c.selection==0
	var rect = entry(0)
	var y = rect.get_center().y
	var fill = c.ORANGE if active else Color("102136ed")
	var ink = c.INK if active else c.ICE
	c.cut_panel(rect,fill,13)
	if active:
		var x = 269-173*cos(t*.83)
		c.line(x,380,x+46,380,Color("ffdcac"),2)
	else:
		c.box(92,378,4,61,c.ORANGE)
	c.chevron(Vector2(121,y),ink,1.12)
	c.chevron(Vector2(131,y),ink,1.12)
	c.label(158,y+10,"CONTINUE" if state.started else MENU[0].to_upper(),30,ink,true)
	if active:
		c.caption(450 if pad else 427,y+7,"A" if pad else "ENTER",19,ink)

func tool_row(c,i,pad):
	var rect = entry(i)
	var y = rect.get_center().y
	var active = c.selection==i
	var ink = c.ORANGE if active else c.PEARL
	if active:
		c.cut_panel(rect,Color("142637f2"),8)
		c.box(rect.position.x,rect.position.y+7,4,42,c.ORANGE)
	glyph(c,i,122,y,ink if active else c.SILVER)
	c.label(158,y+8,MENU[i],22,ink,true)
	if active:
		c.chevron(Vector2(345,y),ink,.85)
	elif i==1 or i==3:
		c.caption(339,y+6,("Y" if pad else "G") if i==1 else ("X" if pad else "J"),17,c.SILVER)

func glyph(c,i,x,y,color):
	match i:
		1:
			for d in [-1,1]:
				c.draw_polyline(PackedVector2Array([Vector2(x,y-7),Vector2(x+5*d,y-10),Vector2(x+12*d,y-10),
					Vector2(x+12*d,y+8),Vector2(x+5*d,y+8),Vector2(x,y+11),Vector2(x,y-7)]),color,2,true)
		2:
			c.ring(x,y,8.8,color,2)
			c.ring(x,y,3.5,color,2)
			for tooth in 8:
				var u = Vector2.from_angle(tooth*PI/4)
				c.draw_line(Vector2(x,y)+u*9,Vector2(x,y)+u*13,color,3,true)
		3:
			for bar in 5:
				var h = [3,8,12,6,4][bar]
				c.box(x-13+bar*6,y-h,3,h*2,color)
		4:
			c.draw_arc(Vector2(x,y+1),10.5,-PI*.32,PI*1.32,40,color,2.3,true)
			c.line(x,y-12,x,y,color,2.3)

func shortcut(c,rect,key,text):
	var x = rect.position.x+4
	var y = rect.position.y+13
	var over = rect.has_point(c.get_local_mouse_position()) and not c.pilot.controls.keyboard_focus
	var tint = c.ORANGE if over else c.SILVER
	c.box(x,y,48,30,Color("0d1e31"))
	c.draw_rect(Rect2(x,y,48,30),tint,false,1.4,true)
	c.middle(x+24,y+21,key,15,tint,true)
	c.label(x+60,y+22,text,18,c.ORANGE if over else c.PEARL,true)

func guide(c):
	var pad = c.pilot.controls.pad
	var stages = [
		["Breakwater",0,"Home port",
			"Fit your spare Twin lance or spend",
			"scrap on gear. Hire a mercenary",
			"with care. They only have one life.",
			"Choose Waypoints, then Picket Drift." if pad else "Press 5, then Enter for Picket Drift."],
		["Picket Drift",1,"Free flight",
			"Fly northwest or northeast to",
			"board a derelict. Find the bridge",
			"key and defeat the captain.",
			"Recover a log from each freighter."],
		["Stargates",3,"Gate flight",
			"Gold diamonds mark stargates.",
			"Fly close to see the destination",
			"and the reward for clearing it.",
			"Use A to enter and confirm." if pad else "Press E, then Enter to launch."]
	]
	for i in stages.size():
		var row = stages[i]
		var x = 74+438*i
		var accent = [c.AQUA,c.ORANGE,Gate.GOLD][i]
		c.frame(Rect2(x,164,416,398),c.PANEL,c.LINE)
		c.sector_image(i,Rect2(x+1,165,414,199),Color("374c64"))
		var center = Vector2(x+281,264)
		if i==2:
			var t = 0.0 if c.pilot.options.values.reduced_motion else c.time
			Gate.ring_art(c,center,accent,t,false,false,{"sector":0,"route":"sector"})
		else:
			c.halo(center,141,Color(accent,.55))
			c.View.sprite(c,row[1],center,247 if i==1 else 180)
		c.caption(x+23,234,"0%d"%[i+1],33,accent)
		c.label(x+23,295,row[2],20,c.ICE,true)
		c.box(x,363,416,3,accent)
		c.label(x+23,405,row[0],29,c.ICE,true)
		for j in 3:
			c.label(x+23,438+j*28,row[3+j],19,c.PEARL)
		c.label(x+23,536,row[6],18,accent,true)
	var keys = [
		["Move","Click or WASD","Stick or D-pad"],
		["Interact","E or click","A"],
		["Dash","Shift","RB"],
		["Pulse","Q","X"],
		["Cargo","I","Y"],
		["Map","Tab","View"],
		["Recall","T","LB"],
		["Pause","Esc","B or Start"]
	]
	for i in keys.size():
		var x = 74+327*(i%4)
		var y = 597+59*floori(i/4.0)
		var row = keys[i]
		c.frame(Rect2(x,y,161,45),Color("122940"),c.LINE)
		c.middle(x+81,y+29,row[2 if pad else 1],18,c.AQUA,true)
		c.label(x+179,y+30,row[0],20,c.ICE,true)
	var port = "Use the right stick to aim and fire. Press it at port to outfit your ship." if pad else "Hold right mouse to aim. Press O at port to outfit your ship."
	c.label(75,752,port+" Inside a stargate, the screen scrolls. See Gate flight for controls.",18,c.SILVER)
