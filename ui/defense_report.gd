extends RefCounted

const COUNT = 18
const NEXT = Rect2(1290,789,78,57)
const PREVIOUS = Rect2(1054,789,78,57)
const HEADERS = ["Hull repaired","Shield restored","Rounds stopped","Hull saved by Plating"]
var shown = false
var names = []
var page = 0
var rates = false
var pages = 1

func open(c):
	shown = true
	rates = false
	page = 0
	names = c.logbook.session.defense.ranked()
	pages = maxi(1,ceili(names.size()/float(COUNT)))
	c.game.sfx("equip")

func switch(c,delta):
	page = posmod(page+delta,pages)
	c.game.sfx("tick")

func handle(c,event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_D, KEY_I:
				shown = false
				c.close_report()
			KEY_ESCAPE, KEY_V: shown = false
			KEY_TAB: rates = not rates
			KEY_PAGEUP, KEY_LEFT, KEY_UP: switch(c,-1)
			KEY_PAGEDOWN, KEY_RIGHT, KEY_DOWN: switch(c,1)
			_: return
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			switch(c,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if c.BACK.has_point(event.position):
				shown = false
			elif c.COMPARE.has_point(event.position):
				rates = not rates
			elif NEXT.has_point(event.position) and pages>1:
				switch(c,1)
			elif PREVIOUS.has_point(event.position) and pages>1:
				switch(c,-1)
			else:
				return
	else:
		return
	c.game.sfx("tick")

func value(amount,seconds):
	return amount*60.0/maxf(seconds,1) if rates else amount

func number(amount):
	if amount==0:
		return "–"
	if amount<.05:
		return "<0.1"
	return "%.1f"%amount if rates or absf(amount-roundf(amount))>.049 else str(roundi(amount))

func summary(s):
	var d = s.defense
	return [d.hull,d.shield,d.rounds,d.plating]

func draw(c,s,pad):
	var tint = [c.GREEN,c.AQUA,Color("d8a3ff"),c.ORANGE]
	var prev = c.logbook.last
	var prior = summary(prev) if prev else []
	var totals = summary(s)
	var note = "Per minute" if rates else "This flight"
	for i in 4:
		var x = 74+i*327
		var val = value(totals[i],s.duration)
		c.frame(Rect2(x,157,312,115),c.PANEL,c.LINE)
		c.box(x,157,312,3,tint[i])
		c.label(x+18,190,HEADERS[i],18,c.ICE,true)
		c.label(x+18,241,number(val) if val>0 else "0",34,tint[i],true)
		c.right(x+293,219,note,15,c.SILVER)
		if prior:
			var before = value(prior[i],prev.duration)
			c.right(x+293,246,"Prior   "+(number(before) if before>0 else "0"),16,c.SILVER,true)
	var best = 1.0
	for source in names:
		var row = s.defense.sources[source]
		best = maxf(best,row.shield+row.hull)
	for col in 2:
		var x = 74+col*654
		c.frame(Rect2(x,293,638,409),c.PANEL)
		c.caption(x+21,325,"DEFENSE     /     SOURCE",18,c.SILVER)
		for i in 3:
			c.right(x+420+i*98,326,["Hull","Shield","Rounds"][i],16,tint[i],true)
		c.line(x+20,341,x+616,341,c.LINE)
		for j in 9:
			var n = page*COUNT+col*9+j
			if n>=names.size():
				break
			var name = names[n]
			var row = s.defense.sources[name]
			var y = 369+39*j
			c.label(x+22,y,name,17,c.ICE,true)
			var bar = x+209
			var size = 124.0/best
			c.box(bar,y-9,124,6,c.LINE)
			c.box(bar,y-9,row.hull*size,6,tint[0])
			c.box(bar+row.hull*size,y-9,row.shield*size,6,tint[1])
			if row.rounds>0:
				c.draw_circle(Vector2(bar-12,y-6),4,tint[2])
			for i in 3:
				var amount = [row.hull,row.shield,row.rounds][i]
				c.right(x+420+i*98,y,number(value(amount,s.duration)),17,tint[i] if amount else c.STEEL,true)
		if page*COUNT+col*9>=names.size():
			if not col:
				c.middle(x+319,483,"No repairs or interceptions yet",23,c.SILVER,true)
				c.middle(x+319,531,"Only gains that fit your hull and shield count.",17,c.SILVER)
			else:
				c.caption(x+33,391,"DAMAGE TAKEN     /     THIS FLIGHT",18,c.SILVER)
				c.label(x+33,447,"%d hull    /    %d shield"%[roundi(s.hull),roundi(s.shield)],29,c.ICE,true)
				c.label(x+33,485,"%s    •    %s"%[c.count_label(s.hits,"hit"),c.count_label(s.wrecks,"shield break")],17,c.SILVER)
				c.label(x+33,556,"A redirection, reflection or clear counts as one round.",17,c.ICE)
				c.label(x+33,589,"Repairs can fill new capacity gained by leveling up.",17,c.SILVER)
				c.label(x+33,640,"Plating shows hull damage your armor prevented.",17,c.ORANGE)
	if s.has("tides"):
		c.label(76,737,"Tides evaded    %d / %d     •     Centered turns    %d / %d     •     Perfect tides    %d"%s.tides,17,c.ICE,true)
		c.right(1366,737,"+1 bonus spore" if s.spore else "Win with two perfect tides for a spore",17,c.ORANGE,true)
	else:
		c.label(76,737,"Only actual repairs count. Rounds include projectiles cleared by pulse, reflected by Mirror or caught by equipment.",17,c.ICE)
	var hint = "Previous flight on this route   %02d:%02d"%[int(prev.duration+.00001)/60,int(prev.duration+.00001)%60] if prev else "Fly this route again for a comparison. The previous flight must last 10 seconds."
	c.label(76,765,hint,16,c.SILVER)
	c.button(c.BACK,"‹   Flight log"+("    [B]" if pad else "    [Esc]"))
	c.button(c.COMPARE,("Show totals" if rates else "Per minute")+("    [Y]" if pad else "    [Tab]"),rates)
	if pages>1:
		c.button(PREVIOUS,"‹")
		c.button(NEXT,"›")
		c.middle(1212,824,"%d   /   %d"%[page+1,pages],18,c.SILVER,true)
