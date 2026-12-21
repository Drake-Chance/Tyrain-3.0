extends RefCounted

# All three operations use the exact instance selected in Parts. Proposals
# are copies, including when the pilot takes one into the firing range.
const Gear = preload("res://gear.gd")
const Tune = Gear.Tune
const M = Gear.Mastery
const PORTS = Gear.Loadouts.MOUNTS
const HEADER = Rect2(535,178,883,122)
const BENCH = Rect2(535,312,503,488)
const BRANCHES = Rect2(1050,312,368,488)
const LEVEL = Rect2(1178,195,219,51)
const RESTORE = Rect2(861,323,155,38)
const APPLY = Rect2(779,731,237,50)
const COMMIT = Rect2(1071,731,325,50)
const PARTS = Rect2(843,540,267,54)
const GRADES = ["I","II","III","IV"]
enum { TRAIN, TUNE, RESET, MASTER }
var address = -1
var part
var source = -1
var sources = []
var target = 0
var grade = 0
var branch = 0
var focus = TRAIN
var proposal
var differences = []

func enter(h):
	address = h.source if h.picked() else h.port
	part = h.item()
	proposal = part
	focus = TRAIN
	if not part:
		h.propose(null)
		return
	sources = Tune.sources(part)
	branch = part.get("mastery",0)
	if part.has("tune"):
		source = part.tune.source
		target = part.tune.target
		grade = part.tune.grade
	else:
		source = sources[0]
		grade = 0
		target = next_stat(-1,1)
		if target==source and Tune.reason(h.gear,part,source,target,grade)!="":
			target = next_stat(target,1)
	focus = MASTER if part.level==Gear.MAX_LEVEL else TRAIN
	project(h)

func current(h):
	return is_same(h.gear.at(address),part) and is_same(h.item(),part)

func project(h):
	var parts = h.gear.equipped+h.gear.supports
	var mount = PORTS.find(h.port)
	parts[mount] = part
	var before = h.gear.stats_for(parts)
	var tuned = part
	if focus==RESET:
		tuned = part.duplicate(true)
		tuned.erase("tune")
	elif Tune.allowed(part,source,target):
		tuned = Tune.preview(part,source,target,grade)
	parts[mount] = tuned
	var after = h.gear.stats_for(parts)
	differences.clear()
	for i in before.size():
		if before[i]!=after[i]:
			differences.append([i,before[i],after[i]])
	match focus:
		TRAIN:
			proposal = part.duplicate(true)
			h.gear.add_xp(proposal,h.gear.need(part)-part.xp)
		MASTER:
			proposal = part.duplicate(true)
			proposal.mastery = branch
		_:
			proposal = tuned
	h.propose(proposal)

func next_stat(start,step):
	# Exhaust the current column before moving to another one.
	for stride in [step,signi(step)]:
		for i in 8:
			var stat = posmod(start+(i+1)*stride,8)
			if stat!=start and Tune.allowed(part,source,stat):
				return stat
	return start if Tune.allowed(part,source,start) else -1

func preview(h,next):
	h.cancel()
	focus = next
	project(h)
	h.g.sfx("tick")

func choose_source(h,n):
	if part.has("tune") and source!=n:
		h.notice("Restore the original roll to tune a different bonus.",false)
		return
	source = n
	if not Tune.allowed(part,source,target):
		target = next_stat(target,1)
	preview(h,TUNE)

func choose_target(h,n):
	if not Tune.allowed(part,source,n):
		h.notice("Choose a stat that isn't already on the part.",false)
		return
	target = n
	preview(h,TUNE)

func choose_grade(h,n):
	if part.has("tune") and n<part.tune.grade:
		h.notice("Restore the original roll before choosing a lower grade.",false)
		return
	if n>Gear.rank(part):
		h.notice("Grade %s opens at level %d."%[GRADES[n],n*3+1],false)
		return
	grade = n
	preview(h,TUNE)

func choose_branch(h,n):
	if part.level<Gear.MAX_LEVEL:
		h.notice("Level this part to 10 to choose a mastery.",false)
		return
	branch = n
	preview(h,MASTER)

func mastery_cost():
	return M.PRICE if part.has("mastery") and part.mastery!=branch else 0

func price_text():
	var cost = Tune.price(part,grade)
	var text = "%d scrap"%cost[0]
	if cost[1]:
		text += " + %d "%cost[1]+("spore" if cost[1]==1 else "spores")
	return text

func request(action):
	return "upgrade/%d/%d/%d/%d/%d/%d/%d"%[address,part.level,action,source,target,grade,branch]

func commit(h,action):
	if not current(h):
		h.cancel()
		enter(h)
		h.notice("Selection changed. Check the part before spending.",false)
		return
	if not part:
		h.switch("parts")
		return
	var gear = h.gear
	var title = gear.title(part)
	var message = ""
	match action:
		TRAIN:
			if part.level>=Gear.MAX_LEVEL:
				h.notice("This part is already level 10.")
				return
			var cost = gear.upgrade_cost(part)
			if gear.scrap<cost:
				h.notice("Earn %d more scrap to level up %s."%[cost-gear.scrap,title],false)
				return
			message = "Spend %d scrap to raise %s to level %d?"%[cost,title,part.level+1]
		TUNE:
			var reason = Tune.reason(gear,part,source,target,grade)
			if reason:
				h.notice(reason,false)
				return
			message = "Tune and pin %s for %s?"%[title,price_text()]
		RESET:
			if not part.has("tune"):
				h.notice("This part has its original bonuses.")
				return
			message = "Restore %s? Spent materials won't be refunded."%title
		MASTER:
			if part.level!=Gear.MAX_LEVEL or part.get("mastery",-1)==branch:
				h.notice("Reach level 10 to specialize." if part.level!=Gear.MAX_LEVEL else "This mastery is already active.",false)
				return
			if gear.scrap<mastery_cost():
				h.notice("Earn %d more scrap to change mastery."%(mastery_cost()-gear.scrap),false)
				return
			var cost = "%d scrap"%mastery_cost() if mastery_cost() else "free"
			message = "Choose %s for %s and pin %s?"%[M.NAMES[part.slot][branch],cost,title]
	if focus!=action:
		focus = action
		project(h)
	if not h.ask(request(action),message+"   Confirm to apply."):
		return
	match action:
		TRAIN:
			if not gear.upgrade(part):
				h.notice("Unable to level up this part.",false)
				return
			message = "%s reached level %d."%[title,part.level]
		TUNE:
			if not Tune.install(gear,part,source,target,grade):
				h.notice("Unable to tune this part.",false)
				return
			message = "%s tuned and pinned."%title
		RESET:
			if not Tune.restore(gear,part):
				h.notice("Unable to restore this part.",false)
				return
			message = "Original bonuses restored on %s."%title
		MASTER:
			gear.scrap -= mastery_cost()
			part.mastery = branch
			part.locked = true
			message = "%s specialized in %s and pinned."%[title,M.name(part)]
	h.changed(message)
	# Leave a newly installed tune visible instead of jumping straight to
	# another preview. Training can unlock a higher grade or mastery.
	if action==TUNE:
		project(h)
	else:
		enter(h)

func source_rect(i):
	var width = 226 if sources.size()==2 else 460
	if sources.size()>2:
		i = 0
	return Rect2(556+i*234,390,width,43)

func target_rect(i):
	return Rect2(556+i%2*234,469+i/2*42,226,37)

func grade_rect(i):
	return Rect2(630+i*98,643,92,40)

func branch_rect(i):
	return Rect2(1071,365+i*162,325,152)

func click(h,p):
	if not current(h):
		h.cancel()
		enter(h)
		return true
	if not part:
		if PARTS.has_point(p):
			h.switch("parts")
		return true
	if focus==RESET and APPLY.has_point(p):
		target = part.tune.target
		grade = part.tune.grade
		preview(h,TUNE)
		return true
	if LEVEL.has_point(p) and part.level==Gear.MAX_LEVEL:
		return false
	for pair in [[LEVEL,TRAIN],[RESTORE,RESET],[APPLY,TUNE],[COMMIT,MASTER]]:
		if pair[0].has_point(p):
			commit(h,pair[1])
			return true
	for i in sources.size():
		if source_rect(i).has_point(p):
			if sources.size()>2:
				i = (sources.find(source)+1)%sources.size()
			choose_source(h,sources[i])
			return true
	for i in 8:
		if target_rect(i).has_point(p):
			choose_target(h,i)
			return true
	for i in 4:
		if grade_rect(i).has_point(p):
			choose_grade(h,i)
			return true
	for i in 2:
		if branch_rect(i).has_point(p):
			choose_branch(h,i)
			return true
	return false

func key(h,code):
	if not current(h):
		h.cancel()
		enter(h)
		return true
	if code in [KEY_ENTER,KEY_KP_ENTER]:
		commit(h,focus)
		return true
	if not part:
		return false
	match code:
		KEY_Y,KEY_U:
			if code==KEY_U and h.pad:
				commit(h,RESET)
			elif part.level<Gear.MAX_LEVEL:
				commit(h,TRAIN)
			else:
				choose_branch(h,1-branch if focus==MASTER else branch)
		KEY_DELETE:
			commit(h,RESET)
		KEY_Q:
			choose_source(h,sources[(sources.find(source)+1)%sources.size()])
		KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP:
			var stride = {KEY_UP:-2,KEY_DOWN:2,KEY_LEFT:-1,KEY_RIGHT:1}[code]
			choose_target(h,next_stat(target,stride))
		KEY_PAGEUP,KEY_PAGEDOWN:
			var first = part.tune.grade if part.has("tune") else 0
			var step = 1 if code==KEY_PAGEDOWN else -1
			choose_grade(h,first+posmod(grade-first+step,1+Gear.rank(part)-first))
		KEY_1,KEY_2,KEY_3,KEY_4:
			choose_grade(h,code-KEY_1)
		_:
			return false
	return true

func bonus_text(stat,amount):
	return "+%d%s  %s"%[amount,Gear.UNITS[stat],Gear.STATS[stat]]

func header(h):
	var maxed = part.level==Gear.MAX_LEVEL
	var c = Color(Gear.COLORS[part.tier])
	var origin = "Fitted" if not h.picked() else "Cargo" if address<Gear.CAPACITY else "Stash"
	h.corner(HEADER)
	var center = Vector2(598,239)
	h.halo(center,55,Color(c,.25))
	h.ring(center.x,center.y,43,Color(c,.4))
	h.icon(part,center,83)
	h.caption(660,209,(origin+"   /   "+Gear.RARITY[part.tier]).to_upper(),17,c)
	h.fit_text(659,244,h.gear.title(part),244,25,h.ICE,true)
	var power = h.gear.power(part)
	var text = bonus_text(part.slot,power)
	if not maxed:
		var level = part.duplicate()
		level.level += 1
		text += "    to    +%d%s"%[h.gear.power(level),Gear.UNITS[part.slot]]
	h.fit_text(660,275,text,246,17,h.SILVER)
	h.line(921,199,921,279,h.LINE)
	h.label(943,220,"Level %d"%part.level,20,h.ICE,true)
	var xp = "MAX" if maxed else "%d / %d XP"%[part.xp,h.gear.need(part)]
	h.right(1154,219,xp,16,h.SILVER)
	h.meter(943,236,211,1.0 if maxed else float(part.xp)/h.gear.need(part),c,8)
	var note = "Fit to earn XP on kills" if h.picked() else "Kills earn equipment XP"
	match part.level:
		3: note = "Lv 4 unlocks a chip slot"
		6: note = "Lv 7 unlocks grade III"
		9: note = "Lv 10 unlocks mastery"
		10: note = "All grades unlocked"
	h.fit_text(943,275,note,213,16,h.SILVER)
	if maxed:
		var trained = part.has("mastery")
		var skill = part.get("mastery",branch)
		var mid = LEVEL.get_center()
		h.line(1178,199,1178,279,h.LINE)
		h.middle(mid.x,212,"Current mastery" if trained else "Mastery preview",16,h.SILVER)
		M.seal(h,mid+Vector2(0,14),skill,13)
		h.middle(mid.x,275,M.NAMES[part.slot][skill],19,M.TINT[skill],true)
		return
	var price = h.gear.upgrade_cost(part)
	var can = h.gear.scrap>=price
	var title = "Confirm" if h.confirmation==request(TRAIN) else "Level to %d"%(part.level+1)
	h.action(LEVEL,h.short(title,"Y","Y"),focus==TRAIN and can,can)
	var cost = "%d scrap"%price if can else "Need %d more scrap"%(price-h.gear.scrap)
	h.middle(LEVEL.get_center().x,275,cost,17,h.ORANGE,true)

func source_buttons(h):
	for i in sources.size():
		var n = sources[i]
		# Released gear rolls at most two bonuses. Older or imported saves
		# may have more. Cycle through those in the same single row.
		if sources.size()>2 and n!=source:
			continue
		var actual = part.tune.target if part.has("tune") and part.tune.source==n else n
		var title = "Empty bonus slot" if actual<0 else bonus_text(actual,h.gear.bonuses(part)[actual])
		if sources.size()>2:
			title += "    %d / %d    ›"%[i+1,sources.size()]
		var allowed = not part.has("tune") or part.tune.source==n
		h.action(source_rect(i),title,false,allowed,n==source)
	h.caption(556,382,"BONUS TO REPLACE",17,h.SILVER)
	var hint = "Fixed until restored" if part.has("tune") else h.short("Switch bonus","Q","X") if sources.size()>1 else "One slot"
	h.right(1016,382,hint,15,h.SILVER)

func target_buttons(h):
	h.caption(556,458,"NEW BONUS",17,h.SILVER)
	h.right(1016,458,"D-pad chooses a bonus" if h.pad else "Arrows choose a bonus",15,h.SILVER)
	for i in 8:
		var r = target_rect(i)
		var selected = i==target and focus!=RESET
		var allowed = Tune.allowed(part,source,i)
		var hover = allowed and r.has_point(h.mouse)
		var tint = Tune.COLORS[i]
		var border = tint if selected else h.SILVER if hover else h.LINE
		h.frame(r,h.PANEL.lerp(tint,.16 if selected else .08 if hover else .0),border)
		if selected:
			h.box(r.position.x,r.position.y,4,r.size.y,tint)
		h.label(r.position.x+13,r.position.y+25,Gear.STATS[i],17,h.ICE if allowed else h.DIM,selected)
		var value = "+%d%s"%[Tune.amount(Gear.POWER,i,grade),Gear.UNITS[i]]
		h.right(r.end.x-12,r.position.y+25,value if allowed else "—",17,tint if allowed else h.STEEL,true)
	h.caption(556,659,"GRADE",17,h.SILVER)
	h.label(556,680,"LB / RB" if h.pad else "1 – 4",15,h.SILVER)
	for i in 4:
		var unlocked = i<=Gear.rank(part) and (not part.has("tune") or i>=part.tune.grade)
		h.action(grade_rect(i),GRADES[i]+"  Lv %d"%(1+i*3),false,unlocked,grade==i and focus!=RESET)

func comparison(h):
	if not differences:
		h.label(556,713,"No change to stats when fitted" if h.picked() else "No change to ship stats",16,h.SILVER)
		return
	var context = "RESTORE" if focus==RESET else "IF FITTED" if h.picked() else "IF TUNED"
	h.caption(556,713,context,16,h.SILVER)
	for i in differences.size():
		var row = differences[i]
		var up = row[2]>row[1]
		var stat = row[0]
		var unit = Gear.UNITS[stat]
		var text = "%s   %d%s to %d%s"%[Gear.STATS[stat],row[1],unit,row[2],unit]
		h.fit_text(639+193*i,713,text,184,16,h.GREEN if up else h.RED,true)

func bench(h):
	h.corner(BENCH)
	h.label(556,349,"Tune a bonus",23,h.ICE,true)
	var armed = h.confirmation==request(RESET)
	h.action(RESTORE,h.short("Confirm" if armed else "Restore","Del","RS"),armed,part.has("tune"))
	source_buttons(h)
	target_buttons(h)
	comparison(h)
	if focus==RESET:
		h.label(556,750,"Free restore",17,h.AQUA,true)
		h.label(556,775,"No material refund",16,h.SILVER)
		h.action(APPLY,"Keep current tune")
		return
	var reason = Tune.reason(h.gear,part,source,target,grade)
	var title = "Confirm tune" if h.confirmation==request(TUNE) else "Tune part"
	var active = focus==TUNE
	h.action(APPLY,h.short(title,"Enter","A") if active else title,active and not reason,not reason)
	var installed = part.has("tune") and part.tune.target==target and part.tune.grade==grade
	var cost = "Grade %s installed"%GRADES[grade] if installed else price_text()
	h.fit_text(556,750,cost,214,17,h.AQUA if installed else h.ORANGE,true)
	var tip = "Choose another bonus" if installed else reason if reason else "Tuning pins the part"
	h.fit_text(556,775,tip,213,16,h.SILVER)

func paragraph(h,x,y,text,width,size,tint):
	# Cards have room for two lines at normal font size.
	if h.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x<=width:
		h.label(x,y,text,size,tint)
		return
	var words = text.split(" ")
	var line = words[0]
	for i in range(1,words.size()):
		var next = line+" "+words[i]
		if h.font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
			h.label(x,y,line,size,tint)
			h.fit_text(x,y+21," ".join(words.slice(i)),width,size,tint)
			return
		line = next

func branches(h):
	var maxed = part.level==Gear.MAX_LEVEL
	var installed = part.get("mastery",-1)
	h.corner(BRANCHES)
	h.label(1071,349,"Mastery",23,h.ICE,true)
	h.right(1396,348,h.short("Choose","Y","Y") if maxed else "Level 10",16,h.AQUA if maxed else h.SILVER,true)
	for i in 2:
		var r = branch_rect(i)
		var tint = M.TINT[i] if maxed else h.SILVER
		var selected = maxed and branch==i
		var hover = maxed and r.has_point(h.mouse)
		h.frame(r,h.PANEL.lerp(tint,.11 if selected else .05 if hover else .0),tint if selected or hover else h.LINE)
		var top = r.position.y
		if selected:
			h.box(r.position.x,top,4,r.size.y,tint)
		M.seal(h,Vector2(1099,top+28),i,13)
		h.fit_text(1123,top+35,M.NAMES[part.slot][i],174,20,tint,true)
		if installed==i or selected:
			h.right(1380,top+34,"Chosen" if installed==i else "Preview",15,tint,true)
		h.line(1088,top+50,1379,top+50,h.LINE)
		paragraph(h,1088,top+76,M.DESCRIPTION[part.slot][i],290,17,h.ICE)
		paragraph(h,1088,top+122,M.NOTES[part.slot][i],290,16,h.SILVER)
	var cost = mastery_cost()
	var note = "First choice free   /   Switch for %d scrap"%M.PRICE
	h.fit_text(1071,713,note,325,16,h.SILVER)
	var title = "Confirm mastery" if h.confirmation==request(MASTER) else "Switch for %d scrap"%cost if cost else "Choose for free"
	if not maxed:
		title = "Unlocks at level 10"
	elif installed==branch:
		title = "Mastery chosen"
	elif h.gear.scrap<cost:
		title = "Need %d more scrap"%(cost-h.gear.scrap)
	var enabled = maxed and installed!=branch and h.gear.scrap>=cost
	var active = focus==MASTER and enabled
	h.action(COMMIT,h.short(title,"Enter","A") if active else title,active,enabled)

func draw(h):
	if not current(h):
		h.cancel()
		enter(h)
	if not part:
		h.corner(Rect2(535,178,883,622))
		h.middle(976,433,"This mount is empty",25,h.ICE,true)
		h.middle(976,478,"Select a fitted part on the ship or choose a spare in Parts.",18,h.SILVER)
		h.action(PARTS,h.short("View parts","Enter","A"),true)
		return
	h.propose(proposal)
	header(h)
	bench(h)
	branches(h)
