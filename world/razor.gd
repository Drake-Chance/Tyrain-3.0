extends RefCounted

const COLOR = Color("fb87c1")
const RADIUS = 109
const HINT = "Razor    /    Dash turns nearby rounds into guided thorns."
var quota = 0
var remaining = 0
var caught = 0
var flash = 0.0

static func valid(item):
	if not item.has("razor"):
		return true
	if typeof(item.razor)!=TYPE_BOOL or not item.razor or not item.get("living",false) or item.level<7:
		return false
	for field in ["affix","crown","signature","vault","relic"]:
		if item.has(field):
			return false
	return true

func reset():
	remaining = 0
	caught = 0
	flash = 0

func fit(parts):
	var count = 0
	for item in parts:
		if item and item.has("razor"):
			count += 1
	quota = mini(8,2+count) if count else 0
	remaining = mini(remaining,quota)

func dash():
	remaining = quota

func tick(g,dt):
	flash = maxf(0,flash-dt)
	if g.burst_time<=0:
		remaining = 0
	if not remaining:
		return
	for i in range(g.shots.size()-1,-1,-1):
		var b = g.shots[i]
		if not b.bad or b.get("dispelled",false) or b.pos.distance_squared_to(g.pilot)>RADIUS*RADIUS:
			continue
		remaining -= 1
		caught += 1
		if g.relay.attack:
			g.relay.razor_catch(g,b,dt)
		g.shots.remove_at(i)
		g.defense.clear_rounds("Razor")
		var target = g.nearest(b.pos)
		var ray = b.pos.direction_to(target.pos) if target else Vector2.UP
		g.shoot(b.pos,(ray if ray!=Vector2.ZERO else Vector2.UP)*653,g.stats[0]*1.8,false,true,"spine",g.Logbook.LIVING)
		g.shots.back().razor = true
		g.burst(b.pos,COLOR,6)
		if not flash:
			g.sfx("fork",b.pos.x,1.5)
		flash = .24
		if not remaining:
			break

func draw(g):
	if quota==0:
		return
	var active = g.burst_time>0
	var size = RADIUS if active else 57
	var hue = COLOR if g.dash<=0 or active else COLOR.darkened(.6)
	for side in [-1,1]:
		var mid = 0.0 if side==1 else PI
		var f = 1.11 if active else .46
		g.draw_arc(g.pilot,size,mid-f,mid+f,20,g.INK,4.0,true)
		g.draw_arc(g.pilot,size,mid-f,mid+f,20,hue,2.0,true)
		var p = g.pilot+Vector2(side*size,0)
		g.draw_circle(p,3.6,g.INK)
		g.draw_circle(p,2.2,hue)
	if flash>0 and not g.options.values.low_flash:
		g.draw_arc(g.pilot,RADIUS,0,TAU,51,Color(COLOR,flash*2.0),3,true)

static func fangs(c,p,d):
	for side in [-1,1]:
		var start = p+d*Vector2(.29*side,.26)
		var bend = p+d*Vector2(.54*side,-.06)
		var end = p+d*Vector2(.38*side,-.39)
		var line = PackedVector2Array([start,bend,end])
		var w = maxf(1.2,d.x*.06)
		c.draw_polyline(line,Color("290d1c"),w*2.25,true)
		c.draw_polyline(line,COLOR,w,true)
		c.draw_circle(end,w*.77,Color("ffebac"))
