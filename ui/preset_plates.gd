extends RefCounted

# All four rows stay in place while the shared comparison follows selection.
const Fits = preload("res://world/loadouts.gd")
const Hull = preload("res://world/airframes.gd")
const Core = preload("res://world/cores.gd")
const Bio = preload("res://world/biology.gd")
const Powers = preload("res://world/set_powers.gd")
const Rivals = preload("res://world/rivals.gd")
const DETAILS = Rect2(535,550,883,250)
const TITLES = ["SAVED SHIPS","AIRFRAMES","FLIGHT CORES","GEAR SETS"]
const SHORT = ["Damage","Missiles","Crit","Fire rate","Shield","Hull","Speed","Range","Wings","Rear gun"]
const BODY = 405

func has_alt(b,h):
	match b.group:
		b.SAVED: return not h.gear.builds.slots[b.cursor[b.SAVED]].is_empty()
		b.CORE: return b.cursor[b.CORE]!=b.REMOVAL
		b.SET: return b.review(h)>=0
	return false

func checkmark(h,p):
	var points = PackedVector2Array([p+Vector2(-5,0),p+Vector2(-1,4),p+Vector2(6,-4)])
	h.draw_polyline(points,h.AQUA,2.1,true)

func airframe(h,i,p,d,owned):
	var rect = Rect2(p-Vector2.ONE*d*.5,Vector2.ONE*d)
	var color = Color.WHITE if owned else Color(.52,.61,.7)
	h.draw_texture_rect(h.Textures.fetch(Hull.LIVERY[i]),rect,false,color)

func saved(h,n,r):
	var builds = h.gear.builds
	var x = r.position.x
	var y = r.position.y
	var title = "Ship %d"%(n+1)
	var p = r.position+Vector2(40,42)
	var empty = builds.slots[n].is_empty()
	var active = builds.current(h.gear,n)
	if empty:
		h.ring(p.x,p.y,21,h.STEEL,1.6)
		h.middle(p.x,p.y+8,"+",24,h.SILVER,true)
	else:
		airframe(h,builds.frames[n],p,68,true)
		title += "    /    "+Hull.NAMES[builds.frames[n]]
	h.fit_text(x+80,y+36,title,146,19,h.ICE,true)
	var label = "Empty" if empty else "Equipped" if active else "Saved"
	h.label(x+80,y+62,label,17,h.AQUA if active else h.SILVER)
	if active:
		checkmark(h,r.end-Vector2(18,26))

func hull(h,n,r):
	var frame = h.gear.airframe
	var open = Hull.unlocked(h.gear,n)
	var x = r.position.x+76
	var y = r.position.y
	airframe(h,n,r.position+Vector2(38,42),64,open)
	h.label(x,y+36,Hull.NAMES[n],19,h.ICE,true)
	var state = "Equipped" if n==frame else "Ready" if open else "Locked"
	h.label(x,y+62,state,16,h.AQUA if n==frame else h.SILVER)

func computer(h,n,r):
	var none = n==Core.NAMES.size()
	var active = h.gear.core==(-1 if none else n)
	var owned = none or h.gear.cores[n]
	var p = r.get_center()+Vector2.UP*13
	if none:
		h.ring(p.x,p.y,17,h.SILVER,1.5)
		h.line(p.x-12,p.y+12,p.x+12,p.y-12,h.SILVER,1.5)
	else:
		Rivals.sprite(h,n,p,52,Color.WHITE if owned else Color(.66,.70,.81))
	var title = "No core" if none else Core.NAMES[n]
	h.middle(p.x,r.end.y-11,title,16,h.ICE if owned else h.SILVER,true)
	var mark = r.position+Vector2(15,16)
	if active:
		checkmark(h,mark)
	elif not owned:
		h.draw_arc(mark,4,PI,TAU,10,h.SILVER,1.5,true)
		h.box(mark.x-5,mark.y,10,7,h.SILVER)

func family(h,i,r,counts,trial,trained):
	var x = r.position.x
	var y = r.position.y
	var ink = Bio.COLORS[i]
	h.label(x+14,y+27,Bio.LINES[i],19,ink,true)
	var summary = "%d fitted"%counts[i] if counts[i]==trial[i] else "%d to %d"%[counts[i],trial[i]]
	h.right(r.end.x-13,y+27,summary,16,h.SILVER if counts[i]==trial[i] else ink)
	h.label(x+14,y+52,Powers.NAMES[i],16,h.ICE)
	for k in Powers.NEED:
		h.box(x+14+k*26,y+63,22,5,ink if k<trained[i] else h.STEEL)

func rows(b,h):
	var fits = h.gear.builds
	var active = h.gear.equipped+h.gear.supports
	var counts = Bio.counts(active)
	var trial = Bio.counts(h.candidate)
	var trained = Powers.tally(h.candidate)
	var saved_count = 0
	var ready = 0
	for row in fits.slots:
		saved_count += int(not row.is_empty())
	for n in Hull.NAMES.size():
		ready += int(Hull.unlocked(h.gear,n))
	var info = ["%d of 3"%saved_count,"%d of 4"%ready,"%d of 6"%h.gear.cores.count(true),"Auto-fit"]
	for row in b.SIZES.size():
		var y = b.slot(row,0).position.y
		h.caption(540,y+36,TITLES[row],17,h.AQUA if row==b.group else h.SILVER)
		h.label(540,y+61,info[row],16,h.ICE if row==b.group else h.SILVER)
		for i in b.SIZES[row]:
			var r = b.slot(row,i)
			var selected = row==b.group and b.cursor[row]==i
			h.corner(r,selected)
			if not h.pad and r.has_point(h.mouse):
				h.cut_panel(r.grow(-2),Color(h.ICE,.058))
			if selected:
				h.box(r.position.x+10,r.end.y-3,r.size.x-20,3,h.AQUA)
			match row:
				b.SAVED: saved(h,i,r)
				b.FRAME: hull(h,i,r)
				b.CORE: computer(h,i,r)
				b.SET: family(h,i,r,counts,trial,trained)

func totals(gear,parts,frame,core):
	var stats = gear.stats_for(parts,frame,core)
	for slot in [8,9]:
		var power = 0
		for part in parts:
			if part and part.slot==slot:
				power += gear.power(part)
		stats.append(power)
	return stats

func power_note(active,proposed):
	# A six-chip special can disappear when replacing a set of parts.
	# The number of matching equipment pieces alone won't reveal that loss.
	var before = Fits.special(active)
	var after = Fits.special(proposed)
	var names = Fits.SPECIALS
	if before==after:
		before = Powers.full(active) if active[0] else -1
		after = Powers.full(proposed) if proposed[0] else -1
		names = Powers.NAMES
	if before==after:
		return ""
	if after<0:
		return "Lose "+names[before]
	if before<0:
		return "Gain "+names[after]
	return names[before]+" to "+names[after]

func comparison(h):
	var gear = h.gear
	var active = gear.equipped+gear.supports
	var before = totals(gear,active,gear.airframe,gear.core)
	var after = totals(gear,h.candidate,h.frame_id,h.core_id)
	h.line(978,568,978,717,h.LINE)
	h.caption(999,584,"SHIP TOTALS",17,h.AQUA)
	var note = power_note(active,h.candidate)
	if note:
		h.right(1397,584,note,16,h.GREEN if note.begins_with("Gain ") else h.ORANGE,true)
	else:
		h.right(1397,584,"Preview    /    Change",16,h.SILVER)
	for i in SHORT.size():
		var x = 999+(i/5)*208
		var y = 611+(i%5)*25
		var unit = gear.UNITS[i]
		var delta = after[i]-before[i]
		h.label(x,y,SHORT[i],16,h.SILVER)
		h.right(x+123,y,str(after[i])+unit,16,h.ICE,true)
		if delta:
			h.right(x+190,y,"%+d"%delta+unit,16,h.GREEN if delta>0 else h.RED,true)

func primary(h,b,title,enabled=true):
	h.action(b.APPLY,h.short(title,"Enter","A") if enabled else title,true,enabled)

func preset_detail(b,h,i):
	var gear = h.gear
	var builds = gear.builds
	var row = builds.slots[i]
	var name = "Ship %d"%(i+1)
	if not row:
		h.label(554,587,name+"    /    Empty",22,h.ICE,true)
		h.fit_text(554,621,"Save your fitted frame, core and all 11 mounts.",BODY,17,h.ICE)
		h.fit_text(554,652,"Your saved ships share the actual parts.",BODY,17,h.SILVER)
		h.fit_text(554,680,"Upgrades carry over to every build.",BODY,17,h.SILVER)
		h.fit_text(554,768,"Saved parts are protected from recycling.",471,17,h.SILVER)
		primary(h,b,"Save current ship")
		return
	var current = builds.current(gear,i)
	var changes = 0
	for j in Fits.MOUNTS.size():
		changes += int(not is_same(gear.at(Fits.MOUNTS[j]),row[j]))
	var k = Fits.MOUNTS.find(h.port)
	var core = Core.NAMES[h.core_id] if h.core_id>=0 else "No core"
	h.fit_text(554,587,name+"    /    "+Hull.NAMES[h.frame_id]+"    /    "+core,BODY,21,h.ICE,true)
	h.fit_text(554,617,"%d mount changes    /    %d empty"%[changes,row.count(null)],BODY,17,h.SILVER)
	h.caption(554,649,h.NAMES[k].to_upper(),17,h.AQUA)
	for j in 2:
		var part = h.fitted() if not j else row[k]
		var y = 677+28*j
		h.label(554,y,"Current" if not j else "Saved",16,h.SILVER)
		h.fit_text(644,y,gear.title(part) if part else "Empty",254,17,h.ICE,true)
		if part:
			h.right(956,y,"Lv %d"%part.level,16,h.SILVER)
	var clear = h.confirmation=="clear-%d"%i
	var overwrite = h.confirmation=="overwrite-%d"%i
	h.action(b.CLEAR,h.short("Confirm clear" if clear else "Clear","Del","RS click"),false,true,clear)
	h.action(b.ALT,h.short("Confirm overwrite" if overwrite else "Overwrite","R","X"),false,true,overwrite)
	if current:
		primary(h,b,"Equipped",false)
	elif b.blocked(h,h.frame_id,h.core_id):
		primary(h,b,"Finish flight to switch",false)
	elif not b.eligible(gear,h.frame_id,h.core_id):
		primary(h,b,"Locked",false)
	else:
		primary(h,b,"Equip "+name)

func frame_detail(b,h,i):
	var feat = Hull.FEATS[i]
	var unlocked = Hull.unlocked(h.gear,i)
	h.fit_text(554,587,Hull.NAMES[i]+"    /    "+Hull.TYPES[i],BODY,22,h.ICE,true)
	h.label(554,619,feat[0],18,Hull.COLORS[i],true)
	for k in 2:
		h.fit_text(554,650+27*k,feat[k+1],BODY,17,h.ICE)
	h.label(554,708,"Base dash cooldown    %.1f s"%Hull.DASH[i],16,h.SILVER,true)
	var hint = "Your equipment carries over to this airframe." if unlocked else Hull.LOCK[i]
	h.fit_text(554,768,hint,470,17,h.SILVER)
	if i==h.gear.airframe:
		primary(h,b,"Equipped",false)
	elif not unlocked:
		primary(h,b,"Locked",false)
	elif h.field():
		primary(h,b,"Finish flight to switch",false)
	else:
		primary(h,b,"Equip "+Hull.NAMES[i])

func core_detail(b,h,i):
	if i==b.REMOVAL:
		h.label(554,587,"No flight core",22,h.ICE,true)
		h.fit_text(554,622,"Fly without a core or its trade-off.",BODY,18,h.SILVER)
		h.fit_text(554,655,"Captured cores stay in your collection.",BODY,17,h.SILVER)
		h.fit_text(554,768,"Defeat rivals in stargate flights to capture cores.",470,17,h.SILVER)
		if h.gear.core<0:
			primary(h,b,"No core fitted",false)
		elif h.field():
			primary(h,b,"Finish flight to switch",false)
		else:
			primary(h,b,"Remove core")
		return
	var name = Rivals.PILOTS[i]
	h.fit_text(554,587,Core.NAMES[i]+"    /    "+name,BODY,22,h.ICE,true)
	var site = h.gear.arcade.gates.get_site(str(i/2))
	var location = "%s   /   %s   /   Wave %d"%[h.gear.arcade.gates.Region.NAMES[site.area],site.title,2 if i%2==0 else 5]
	h.fit_text(554,615,location,BODY,17,Rivals.COLORS[i],true)
	for k in 3:
		h.fit_text(554,645+k*24,Core.NOTES[i][k],BODY,17,h.ORANGE if k==2 else h.ICE,k==2)
	h.fit_text(554,718,Rivals.ORDERS[i],BODY,16,h.SILVER)
	h.fit_text(554,768,"Captured" if h.gear.cores[i] else "Capture in a gate",192,17,h.SILVER)
	h.action(b.ALT,h.short("Train vs "+name,"Q","X") if h.home() else "Train at port",false,h.home())
	if i==h.gear.core:
		primary(h,b,"Equipped",false)
	elif not h.gear.cores[i]:
		primary(h,b,"Defeat "+name,false)
	elif h.field():
		primary(h,b,"Finish flight to switch",false)
	else:
		primary(h,b,"Fit "+Core.NAMES[i])

func set_detail(b,h,i):
	var n = Bio.counts(h.candidate)[i]
	var trained = Powers.tally(h.candidate)[i]
	var limits = [2,4] if i==3 else [3,5]
	h.fit_text(554,582,"%s    /    %d fitted    /    %d kept"%[Bio.LINES[i],n,b.plan.fixed.size()],BODY,21,h.ICE,true)
	var guide = "Rescue all three witnesses or defeat the Hive."
	if i!=3:
		guide = "%s    /    Wave 6    /    Mine 4 ore for Lv 7"%h.g.Routes.NAMES[i]
	if trained>=Powers.NEED:
		guide = "Automatic in Explore. Tap fire in gate flights." if h.candidate[0] else "Fit a main gun to activate this power."
	h.fit_text(554,607,guide,BODY,16,h.SILVER)
	for k in 2:
		h.fit_text(554,632+k*23,"%d×    %s"%[limits[k],Bio.BONUSES[i][k]],BODY,17,Bio.COLORS[i] if n>=limits[k] else h.SILVER)
	var charging = "At full charge" if trained>=Powers.NEED else "Locked"
	var power = "%s    /    %d of 6 Lv 7    /    %s"%[Powers.NAMES[i],mini(trained,6),charging]
	h.fit_text(554,683,power,BODY,18,Bio.COLORS[i],true)
	h.fit_text(554,707,Powers.EFFECTS[i],BODY,16,h.ICE)
	h.action(b.CLEAR,h.short("Try power","Y","Y") if h.home() else "Try at port",false,h.home())
	var index = b.review(h)
	if index>=0:
		var keep = index in b.plan.fixed
		var verb = "Review " if Fits.MOUNTS[index]!=h.port else "Release " if keep else "Keep "
		h.action(b.ALT,h.short(verb+h.NAMES[index].to_lower(),"Q","X"),false,true,keep)
	else:
		h.fit_text(785,768,"Trials use loaned parts.",242,17,h.SILVER)
	var swaps = b.plan.swaps
	var prompt = "Confirm" if h.confirmation=="set-%d"%i else "Fit"
	var action = "%s %d change"%[prompt,swaps]+("s" if swaps!=1 else "")
	var idle = "Set equipped" if trained>=Powers.NEED else "No changes to fit"
	primary(h,b,action if swaps else idle,swaps>0)

func draw(b,h):
	rows(b,h)
	h.corner(DETAILS)
	comparison(h)
	h.line(553,727,1401,727,h.LINE)
	var i = b.cursor[b.group]
	match b.group:
		b.SAVED: preset_detail(b,h,i)
		b.FRAME: frame_detail(b,h,i)
		b.CORE: core_detail(b,h,i)
		b.SET: set_detail(b,h,i)
