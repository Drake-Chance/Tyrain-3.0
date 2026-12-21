extends RefCounted

# Actual chip artwork gives each weapon a recognizable shape as well as a
# color. The open socket is a hint, never a second occupied mount.
const Rules = preload("res://world/reactions.gd")
const Fits = Rules.Fits
const INK = Color("050e1b")
const PLAY = Rect2(14,92,1412,702)
const RADAR = Rect2(1150,98,275,145)
const WING = Rect2(16,98,258,124)
const COMMS = Rect2(18,570,480,116)
# Rearm is longer than a burst. Remember just its last unobstructed
# position so a dash past the target doesn't flip a caption mid-word.
static var displayed
static var displacement = Vector2.ZERO

static func chip(c,p,kind,size,alpha):
	var sheet = Fits.IMAGE
	var cell = sheet.get_width()*.5
	var src = Rect2(Vector2(kind%2,kind/2)*cell+Vector2.ONE*3,Vector2.ONE*(cell-6))
	var dst = Rect2(p-Vector2.ONE*size*.5,Vector2.ONE*size)
	c.draw_circle(p,size*.49,Color(INK,.93*alpha),true,-1,true)
	c.draw_texture_rect_region(sheet,dst,src,Color(Color.WHITE,alpha))

static func order(b):
	var pair = Rules.PAIRS[b.pair]
	return [pair[1],pair[0]] if b.get("first",-1)==pair[1] else pair

static func partner(links,e):
	var found = -1
	for j in links.socket.size():
		var next = links.socket[j]
		if j==e.link_channel or next<0 or next==e.link_chip:
			continue
		if found>=0 and found!=next:
			return -2
		found = next
	return found

static func primed(links,e):
	return links.enabled and links.cooldown<=0 and not links.expired(e)

static func primer(c,e,p,hero):
	var links = c.run.links
	if not primed(links,e):
		return
	var next = partner(links,e)
	if next==-1:
		return
	var left = e.link_until-links.time
	var arc = clampf(left/Rules.WINDOW,0,1)
	var alpha = smoothstep(0,.16,left)
	var tone = Fits.COLOR[e.link_chip]
	var side = -1 if p.x<hero.x else 1
	for j in 2:
		var q = p+Vector2(side*(e.radius+25),-minf(e.radius*.46,26))
		var link = q+Vector2(side*(32 if next>=0 else 20),0)
		var box = Rect2(q-Vector2.ONE*14,Vector2.ONE*28).expand(link+Vector2(side*11,0))
		if not PLAY.encloses(box) or RADAR.intersects(box) or box.grow(46).has_point(hero) or (c.focus and box.grow(20).has_point(c.mouse)):
			side = -side
			continue
		if (c.run.record.enlisted() and WING.intersects(box)) or (c.radio.left>0 and COMMS.intersects(box)):
			side = -side
			continue
		var plus = link
		if next>=0:
			# A single possible partner can be shown explicitly. Outline the
			# missing chip in dashes so color is not the only distinction.
			plus = q+Vector2(side*18,0)
			chip(c,link,next,19,.79*alpha)
			for i in 4:
				var a = i*PI*.5
				c.draw_arc(link,9.,a,a+1.,7,Color(Fits.COLOR[next],alpha),1.4,true)
		c.draw_circle(plus,6,Color(INK,alpha),true,-1,true)
		c.draw_line(plus-Vector2(3.4,0),plus+Vector2(3.4,0),Color(c.ICE,alpha),1.5,true)
		c.draw_line(plus-Vector2(0,3.4),plus+Vector2(0,3.4),Color(c.ICE,alpha),1.5,true)
		c.draw_circle(q,14,Color(INK,alpha),true,-1,true)
		chip(c,q,e.link_chip,21,alpha)
		c.draw_arc(q,12,-PI*.5,-PI*.5+TAU*arc,26,Color(tone,alpha),2.2,true)
		break

static func breach(c,e,p):
	var remaining = clampf(e.breach-c.run.links.time,0,3)
	var tint = Rules.TINT[Rules.BREACH]
	var alpha = smoothstep(0,.18,remaining)
	for side in [-1,1]:
		var q = p+Vector2(side*(e.radius+7),0)
		var path = PackedVector2Array([q+Vector2(side*8,-10),q,q+Vector2(side*8,10)])
		c.draw_polyline(path,Color(INK,alpha),5.6,true)
		c.draw_polyline(path,Color(tint,alpha),2.8,true)
	# Three scored notches count down the three seconds of extra damage.
	var start = p+Vector2(-16,e.radius+11)
	for i in 3:
		var a = start+Vector2(11*i,0)
		c.draw_line(a,a+Vector2(9,0),Color(INK,alpha),5.5)
		if remaining>i:
			c.draw_line(a,a+Vector2(9*minf(1.,remaining-i),0),Color(tint,alpha),2.8)

static func gain(value):
	return "<0.01" if value<.005 else "+"+String.num(value,2).trim_suffix(".0")

static func effect(b):
	match b.pair:
		Rules.BREACH:
			return "+30% damage"
		Rules.ARC:
			if not b.count:
				return "No chain"
			return "%d jump"%b.count+("s" if b.count>1 else "")
		Rules.FLARE:
			return "10 shards"
		Rules.TRANSFER:
			return gain(b.amount)+" shield" if b.amount>0 else "Shield full"
		Rules.STASIS:
			return "65% slower shots"
		Rules.SURGE:
			if b.offline:
				return "No cell bank"
			return gain(b.amount)+" cell" if b.amount>0 else "Cells full"
	return ""

static func label_rect(p,hero,r,width,avoid,clearance=0.,previous=Vector2.ZERO):
	# Offset large ships farther to leave the commander and attack labels
	# clear. Keep captions in the world, away from the pilot and navigation.
	var half = Vector2(ceilf(width*.5),15)
	var x = clampf(p.x,PLAY.position.x+half.x,PLAY.end.x-half.x)
	var y = clampf(p.y,PLAY.position.y+half.y,PLAY.end.y-half.y)
	var dx = (maxf(r+44,clearance)+half.x)*(1 if p.x>hero.x else -1)
	var dy = maxf(r+(122 if r>=43 else 59),clearance)*(1 if p.y>=hero.y else -1)
	var choices = [Vector2(x,p.y+dy),Vector2(x,p.y-dy),Vector2(p.x+dx,y),Vector2(p.x-dx,y)]
	if previous!=Vector2.ZERO:
		choices.push_front(p+previous)
	for center in choices:
		var rect = Rect2(center.round()-half,half*2)
		if not PLAY.encloses(rect) or rect.grow(62).has_point(hero) or RADAR.intersects(rect):
			continue
		var blocked = false
		for obstacle in avoid:
			if rect.intersects(obstacle):
				blocked = true
				break
		if not blocked:
			return rect
	return Rect2()

static func place(c,d,b,width):
	var p = b.pos+d
	var avoid = []
	var clearance = 0.
	for site in c.run.map.sites:
		if b.pos.distance_squared_to(site.pos)>740*740:
			continue
		var plate = c.View.site_rect(c,site)
		if plate.has_area():
			avoid.append(plate.grow(5))
		if site.kind in ["stargate","descent"]:
			avoid.append(Rect2(site.pos+d-Vector2.ONE*84,Vector2.ONE*168))
	for e in c.run.enemies:
		if e.hp<=0 or e.dormant or e.pos.distance_squared_to(b.pos)>630*630:
			continue
		if e.id==b.enemy and e.get("press",-1)>=0:
			# Leave the full rotating sweep tell clear around either press.
			clearance = 216.
		var reach = Vector2.ONE*(e.radius+10)
		avoid.append(Rect2(e.pos+d-reach,reach*2))
	if c.run.record.enlisted():
		avoid.append(WING)
		avoid.append(Rect2(c.run.wing+d-Vector2.ONE*43,Vector2.ONE*86))
	if c.radio.left>0:
		avoid.append(COMMS)
	if c.run.bridge.active:
		avoid.append(Rect2(373,87,694,98))
	if c.run.notice_time>0:
		avoid.append(Rect2(345,740,750,65))
	if c.focus:
		avoid.append(Rect2(c.mouse-Vector2.ONE*20,Vector2.ONE*40))
	# Loot drifts upward from a dead ship during the same second as a
	# reaction. Reserve that whole lane to avoid racing the animated text.
	for s in c.run.sparks:
		if s.words and s.kind in ["loot","dodge","patch","bounty"]:
			var width_px = c.bold.get_string_size(s.words,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+26
			var y = 126 if s.kind!="bounty" else 82
			avoid.append(Rect2(s.pos+d-Vector2(width_px*.5,y),Vector2(width_px,89)))
	var previous = displacement if is_same(displayed,b) else Vector2.ZERO
	var rect = label_rect(p,c.run.pos+d,b.radius,width,avoid,clearance,previous)
	if rect.has_area() and (previous==Vector2.ZERO or (p+previous).round()!=rect.get_center()):
		displayed = b
		displacement = rect.get_center()-p
	return rect

static func announce(c,d,b):
	if not PLAY.grow(32).has_point(b.pos+d):
		return
	var title = Rules.NAMES[b.pair].to_upper()
	var detail = effect(b)
	var a = c.SECTION_FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var width = a+65+c.bold.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	var rect = place(c,d,b,width)
	if not rect.has_area():
		return
	var fade = smoothstep(0,.25,b.life)
	var pair = order(b)
	var left = rect.position+Vector2(13,15)
	chip(c,left,pair[0],25,fade)
	chip(c,left+Vector2(21,0),pair[1],25,fade)
	var where = left+Vector2(39,7)
	var note = where+Vector2(a+10,-1)
	var tint = Rules.TINT[b.pair]
	c.draw_string_outline(c.SECTION_FONT,where,title,HORIZONTAL_ALIGNMENT_LEFT,-1,21,5,Color(INK,fade))
	c.draw_string_outline(c.bold,note,detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16,5,Color(INK,fade))
	c.draw_string(c.SECTION_FONT,where,title,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color(tint,fade))
	c.draw_string(c.bold,note,detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(c.ICE,fade))
