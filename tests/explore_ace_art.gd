extends SceneTree

const Art = preload("res://ui/pursuit_art.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const Signals = preload("res://ui/pursuit_signals.gd")
const Hits = preload("res://ui/explore_fx_hits.gd")
const Canvas = preload("res://ui/canvas.gd")
const Pursuit = preload("res://world/pursuit.gd")
const Fields = preload("res://world/pursuit_fields.gd")

var failures = 0
var checks = 0

func check(result,label):
	checks += 1
	if not result:
		failures += 1
		if failures<=5:
			push_error(label)

func models():
	var frames = []
	for i in Pursuit.STYLE.size():
		var frame = Art.hull_source(i)
		check(not frame in frames and Rect2(0,0,1536,1024).encloses(frame),"Unique captain hull inside atlas")
		frames.append(frame)
		for path in Art.art_paths(i):
			check(ResourceLoader.exists(path),"Missing captain asset "+path)
		for module in Art.MOUNTS[i]:
			var tile = module[0]
			check(tile.x in range(4) and tile.y in range(2 if tile.z==3 else 3),"Equipment atlas bounds")

func counters():
	var run = {"dash":0.0,"charge":0.0,"pursuit":{"hazards":[]}}
	var e = {"engaged":true,"ward":false,"rush":0,"stun":0,"windup":.4,"hint":""}
	for action in Craft.COUNTER:
		e.hint = action
		run.pursuit.hazards = [{"kind":"mine","live":false,"hit":false}] if action=="Mines" else []
		for state in 2:
			run.dash = state
			run.charge = state
			var message = Craft.cue(e,run)
			check(message==Craft.COUNTER[action][state],"Wrong cooldown instruction for "+action)
			check(Canvas.SECTION_FONT.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<162,"Oversized "+message)
	e.ward = true
	check(Craft.cue(e,run)=="DESTROY LINK SHIPS","Fallback while dash unavailable")
	e.stun = .4
	check(Craft.cue(e,run).begins_with("EXPOSED"),"Counter success takes priority")

func rings():
	for variant in 3:
		for enraged in [false,true]:
			var e = {"aim":Vector2.LEFT,"phase":2,"pos":Vector2(30,70),"duration":.8,"power":19,"enraged":enraged}
			var squad = {"variant":variant,"leader":e,"hazards":[]}
			Fields.wave(squad)
			var h = squad.hazards.front()
			var span = Signals.ring_span(h)
			for i in 72:
				var angle = TAU*i/72
				var point = h.pos+Vector2.from_angle(angle)*h.radius
				var drawn = fposmod(angle-span.x,TAU)<span.y-span.x
				check(drawn==Fields.touches({"pos":point},h),"Wave opening must match collision")

func spacing():
	for lead in [Vector2(-55,-40),Vector2.ZERO,Vector2(55,40)]:
		var hero = Vector2(720,454)+lead
		var hull = Rect2(hero-Vector2(53,54),Vector2(106,108))
		for x in range(0,1440,40):
			for y in range(80,806,40):
				var plate = Craft.title_rect(Vector2(x,y),hero,true)
				check(Craft.PLAYFIELD.encloses(plate) and not hull.intersects(plate),"Nameplate hides pilot or HUD")
		var placed = [hull]
		var item = Hits.label_rect(hero,92,placed)
		var bounty = Hits.label_rect(hero,117,placed,true)
		check(not (hull.intersects(item) or hull.intersects(bounty) or item.intersects(bounty)),"Loot and bounty overlap")

func _initialize():
	models()
	counters()
	rings()
	spacing()
	print("Captain art and cues: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
