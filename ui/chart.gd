extends RefCounted

const Mission = preload("res://world/frontier.gd")
const PLANET = preload("res://ui/orbit.gdshader")
const POINTS = [Vector2(221,435),Vector2(471,306),Vector2(476,576),Vector2(735,416)]
const RADII = [67,54,61,77]
const SURFACES = [Color("02446f"),Color("9a3412"),Color("442373"),Color("231f35")]
const AIR = [Color("67cbff"),Color("ee9944"),Color("cf70ee"),Color("8b858a")]
const ROUTES = [[0,1],[0,2],[1,3],[2,3]]
const LINE = Color("3c5c79")
var spheres = []

func place(canvas):
	var white = GradientTexture2D.new()
	white.gradient = Gradient.new()
	white.width = 256
	white.height = 256
	for i in 4:
		var sprite = Sprite2D.new()
		sprite.material = ShaderMaterial.new()
		sprite.material.shader = PLANET
		sprite.material.set_shader_parameter("rock",SURFACES[i])
		sprite.material.set_shader_parameter("sky",AIR[i])
		sprite.material.set_shader_parameter("seed",i*5.3)
		sprite.texture = white
		sprite.position = POINTS[i]
		sprite.scale = Vector2.ONE*(2.2*RADII[i]/256.0)
		sprite.hide()
		canvas.add_child(sprite)
		spheres.append(sprite)

func set_visible(enabled):
	for sprite in spheres:
		sprite.visible = enabled

func region(i):
	var size = RADII[i]+28
	return Rect2(POINTS[i]-Vector2(size,size),Vector2(2*size,2*size+49))

func path(c,a,b,selected,clock):
	var from = POINTS[a]
	var to = POINTS[b]
	var direction = from.direction_to(to)
	from += direction*(RADII[a]+13)
	to -= direction*(RADII[b]+13)
	var tint = Mission.LIGHTS[b] if selected else LINE
	c.draw_line(from,to,Color(tint,.35),1.5,true)
	for i in 8:
		var f = fposmod(i/8.0+clock*.19,1.0)
		c.draw_circle(from.lerp(to,f),2.6 if selected else 1.7,tint)

func draw(c):
	var game = c.pilot
	var selection = c.selection
	var clock = c.time if not game.options.values.reduced_motion else 0
	var origin = POINTS[selection]
	c.subpage("Frontier chart",game.Challenge.HINT[game.difficulty])
	c.difficulty_button()
	c.frame(Rect2(74,170,804,568),Color("060e1b"),c.LINE)
	for y in 11:
		var v = 206+y*48
		c.line(76,v,876,v,Color("142335"),1)
	for x in 16:
		var u = 113+x*48
		c.line(u,171,u,737,Color("142335"),1)
	for i in 224:
		var p = Vector2(86+fposmod(i*731.91+clock*.67,782),180+fposmod(i*219.337+(i%17)*i*3.3,540))
		c.draw_circle(p,.61+(i%5)*.218,Color(c.ICE,.31+.23*sin(clock+i)))
	for segment in ROUTES:
		var a = segment[0]
		var b = segment[1]
		path(c,a,b,selection in segment and Mission.won(game.gear,a),clock)
	var completed = 0
	for i in 4:
		var open = Mission.unlocked(game.gear,i)
		var done = Mission.won(game.gear,i)
		completed += int(done)
		var here = selection==i
		var p = POINTS[i]
		var r = RADII[i]
		var tint = Mission.LIGHTS[i]
		var ink = tint if open or here else c.DIM
		var sprite = spheres[i]
		sprite.material.set_shader_parameter("rotation",clock*(.10 if i%2 else -.155)+i)
		sprite.material.set_shader_parameter("exposure",1.18 if open else .61)
		c.draw_texture_rect(game.glow,Rect2(p-Vector2.ONE*r*2,Vector2.ONE*r*4),false,Color(tint,.92 if here else .5))
		c.ring(p.x,p.y,r+9,Color(ink,.65 if here else .43),1.4)
		if here or region(i).has_point(c.get_local_mouse_position()):
			for j in 4:
				var angle = clock*.21+j*PI*.5
				c.draw_arc(p,r+16,angle,angle+.8,18,ink,3,true)
		var y = p.y+r+42
		c.frame(Rect2(p.x-91,y-21,182,31),Color("081422ee"),ink.darkened(.5) if here else c.LINE)
		c.middle(p.x,y,"%02d   %s"%[i+1,Mission.NAMES[i]],16,ink,true)
		c.middle(p.x,y+34,"CLEARED" if done else "OPEN" if open else "LOCKED",13,c.GREEN if done else c.SILVER if open else c.DIM,true)
	c.caption(99,204,"OUTER SYSTEM     /     01 – 04",16,c.SILVER)
	c.caption(99,716,"D-PAD   /   SELECT PLANET" if game.controls.pad else "ARROWS   /   SELECT PLANET",16,c.SILVER)
	c.caption(273,817,"%d OF 4 WORLDS CLEARED"%completed,18,c.SILVER)
	var tint = Mission.LIGHTS[selection]
	var lock = not Mission.unlocked(game.gear,selection)
	var best = game.gear.records.get(game.Challenge.record(Mission.record(selection),game.difficulty),{})
	c.frame(Rect2(900,170,467,568),c.PANEL,c.STEEL)
	c.draw_texture_rect_region(c.Textures.fetch(Mission.MAPS[selection]),Rect2(901,171,465,152),Rect2(1,[783,890,642,552][selection],939,308),Color(.69,.75,.82))
	c.box(901,321,465,3,tint)
	c.caption(928,359,Mission.NAMES[selection].to_upper()+"    /    3–5 MIN",18,tint)
	c.label(926,406,Mission.TITLES[selection],30,c.ICE,true)
	for i in 3:
		c.label(927,447+i*25,Mission.BRIEF[selection][i],17,c.PEARL)
	c.line(926,525,1339,525,c.STEEL)
	c.caption(927,559,"FLAGSHIP",17,c.SILVER)
	c.right(1339,559,Mission.BOSSES[selection],18,c.ICE,true)
	c.caption(927,600,"BONUS",17,c.SILVER)
	c.right(1339,600,Mission.ORDERS[selection]+"  ×"+str(Mission.GOAL[selection]),17,c.ICE,true)
	var chip = Mission.PAYOUT[selection]
	game.gear.builds.icon(c,chip,Vector2(951,639),46)
	c.label(987,646,game.gear.builds.NAMES[chip]+" chip  +  150 scrap",17,game.gear.builds.COLOR[chip],true)
	if game.difficulty>0:
		c.label(987,670,"+ "+game.fleet.counter.Planets.BONUS[selection],16,c.GREEN,true)
	c.line(927,682,1339,682,c.STEEL)
	if lock:
		var required = "Red Mesa or Nacre" if selection==3 else "Iona"
		c.middle(1133,713,"Clear "+required+" to unlock",17,c.ORANGE,true)
	else:
		c.caption(927,713,"BEST SCORE",17,c.SILVER)
		c.right(1339,714,"%08d"%best.get("score",0),21,tint,true)
	c.button(c.LOADOUT,"Outfitting   [X]" if game.controls.pad else "Outfitting   [I]",false,lock)
	c.button(c.ACTION,"Locked" if lock else "Launch    [A]    ›" if game.controls.pad else "Launch    [Enter]    ›",not lock,lock)
