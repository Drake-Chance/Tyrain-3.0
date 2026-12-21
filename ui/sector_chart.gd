extends RefCounted

# Label positions and hit boxes are fixed for the lifetime of the paused chart.
# Route each selection to the real point in space, never to the text offset.
const Gate = preload("res://ui/explore_fx_gate.gd")
const LABEL = Color("061322f7")
const TARGET = Color("ffc783")
var pins = []
var index = -1

func build(h):
	index = -1
	pins.clear()
	var run = h.a.run
	var map = run.map
	var scale = h.CHART.size/map.bounds.size
	var origin = h.CHART.get_center()
	var avoid = [Rect2(origin+run.pos*scale-Vector2(13,13),Vector2(26,26))]
	var threats = []
	for enemy in run.enemies:
		var p = origin+enemy.pos*scale
		if enemy.elite:
			avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
			if enemy.id!=map.jailer():
				pins.append(pin(enemy.pos,null,p,enemy.title,TARGET))
		else:
			threats.append(p)
	for s in map.sites:
		var p = origin+s.pos*scale
		var color = h.ICE
		match s.kind:
			"stargate": color = Gate.color(h,s)
			"cache": color = h.GOLD
			"witness": color = h.GREEN
			_: color = h.AQUA if not map.area or run.record.unlocked(s.to) else h.RED
		avoid.append(Rect2(p-Vector2(13,13),Vector2(26,26)))
		pins.append(pin(s.pos,s,p,s.title,color))
	for item in pins:
		# Lockers get the same hover/selection affordance without filling
		# narrow corridors with duplicate labels.
		if item.goal and item.goal.kind=="cache":
			continue
		var width = h.bold.get_string_size(item.title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+12
		item.box = place(h.CHART,item.point,width,avoid,threats)
		avoid.append(item.box.grow(2))

func pin(world,goal,p,title,color):
	return {"world":world,"goal":goal,"point":p,"title":title,"color":color,"box":Rect2()}

func place(chart,p,width,avoid,threats):
	var best = INF
	var rect = Rect2()
	var size = Vector2(width,23)
	var half = size*.5
	var area = chart.grow(-3)
	for shift in [Vector2(0,30),Vector2(0,-30),Vector2(half.x+19,0),Vector2(-half.x-19,0),
			Vector2(29,30),Vector2(-29,30),Vector2(29,-30),Vector2(-29,-30),Vector2(0,51),Vector2(0,-51)]:
		var pos = (p+shift-half).clamp(area.position,area.end-size).round()
		var candidate = Rect2(pos,size)
		var cost = candidate.get_center().distance_to(p)
		for block in avoid:
			if candidate.intersects(block):
				cost += 200+candidate.intersection(block).get_area()
		for enemy in threats:
			if candidate.grow(4).has_point(enemy):
				cost += 30
		if cost<best:
			best = cost
			rect = candidate
	return rect

func at(p):
	for i in pins.size():
		if pins[i].point.distance_to(p)<15:
			return i
	for i in pins.size():
		if pins[i].box.has_point(p):
			return i
	return -1

func cycle(h,step):
	if pins.is_empty():
		return
	index = posmod((0 if step<0 and index<0 else index)+step,pins.size())
	h.feedback = ""
	h.a.g.sfx("tick")

func plot(h,i):
	var item = pins[i]
	h.course_to(item.world,item.goal)

func draw(h):
	var hover = at(h.get_local_mouse_position()) if index<0 else index
	for i in pins.size():
		var item = pins[i]
		var hot = i==hover
		if hot:
			h.ring(item.point.x,item.point.y,17,h.ICE,2)
		if not item.box.has_area():
			continue
		var rect = item.box
		var nearest = item.point.clamp(rect.position,rect.end)
		h.draw_line(item.point.move_toward(nearest,12),nearest,Color(item.color,.68),1.3,true)
		h.draw_rect(rect,item.color if hot else LABEL)
		h.middle(rect.get_center().x,rect.position.y+17,item.title,16,h.INK if hot else item.color,true)
	if hover>=0:
		var target = pins[hover]
		h.label(165,692,"›   "+target.title,18,target.color,true)
		if target.goal and target.goal.kind=="stargate":
			h.label(398,691,target.goal.duration+"    /    "+target.goal.reward,16,h.SILVER)
