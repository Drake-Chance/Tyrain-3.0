extends RefCounted

# An override references one original affix. Keep the actual roll intact so
# a factory reset always restores the same item, including a blank socket.
const FACTOR = [.42, .54, .67, .82]
const SPORES = [0,1,3,6]
const COLORS = [Color("ff875b"),Color("ffcd54"),Color("ee75db"),Color("c399ff"),
	Color("5ecfff"),Color("75efae"),Color("84fff8"),Color("e6e7ff")]

static func sources(item):
	var result = []
	for key in item.mods:
		result.append(int(key))
	result.sort()
	if result.is_empty():
		result.append(-1)
	return result

static func allowed(item,source,target):
	return target>=0 and target<8 and target!=item.slot and (target==source or not item.mods.has(str(target)))

static func valid(item):
	if not item.has("tune"):
		return true
	var spec = item.tune
	if spec is not Dictionary:
		return false
	for key in ["source","target","grade"]:
		if typeof(spec.get(key)) not in [TYPE_FLOAT,TYPE_INT] or spec[key]!=int(spec[key]):
			return false
		spec[key] = int(spec[key])
	return spec.source in sources(item) and allowed(item,spec.source,spec.target) and spec.grade in range(4) and spec.grade*3<item.level

static func amount(power,stat,grade):
	return maxi(1,roundi(power[stat]*FACTOR[grade]))

static func price(item,grade):
	var paid = item.tune.grade if item.has("tune") else 0
	return [60+30*item.tier+15*item.level,SPORES[grade]-SPORES[paid]]

static func preview(item,source,target,grade):
	var copy = item.duplicate(true)
	copy.tune = {"source":source,"target":target,"grade":grade}
	return copy

static func reason(gear,item,source,target,grade):
	if not item or gear.locate(item)<0:
		return "Select an owned part"
	if item.has("tune"):
		if source!=item.tune.source:
			return "Restore first to change the other bonus"
		if grade<item.tune.grade:
			return "This part already has a higher grade"
		if target==item.tune.target and grade==item.tune.grade:
			return "Already fitted"
	if source not in sources(item) or not allowed(item,source,target):
		return "Pick a different stat"
	if grade not in range(4) or grade*3>=item.level:
		return "Requires level %d"%(grade*3+1)
	if not item.has("tune") and target==source and item.mods[str(source)]>=amount(gear.POWER,target,grade):
		return "Already at this strength"
	var cost = price(item,grade)
	if gear.scrap<cost[0]:
		return "Need %d more scrap"%(cost[0]-gear.scrap)
	if gear.spores<cost[1]:
		return "Need %d more spores"%(cost[1]-gear.spores)
	return ""

static func install(gear,item,source,target,grade):
	if reason(gear,item,source,target,grade)!="":
		return false
	var cost = price(item,grade)
	gear.scrap -= cost[0]
	gear.spores -= cost[1]
	item.tune = {"source":source,"target":target,"grade":grade}
	item.locked = true
	return true

static func restore(gear,item):
	if not item or not item.has("tune") or gear.locate(item)<0:
		return false
	item.erase("tune")
	return true

# Luminous facets indicate strength even when a chip covers the usual lamp.
static func facets(canvas,item,p,size,compact=false):
	if not item or not item.has("tune"):
		return
	var tint = COLORS[item.tune.target]
	var n = item.tune.grade+1
	var angle = Vector2(size*.7,-size*.35)
	if compact:
		canvas.draw_circle(p,size*1.5,canvas.INK)
		canvas.draw_circle(p,size,tint)
		return
	for i in n:
		var v = p+Vector2(0,(i-(n-1)*.5)*size)
		canvas.draw_line(v-angle,v+angle,canvas.INK,size*.96,true)
		canvas.draw_line(v-angle,v+angle,tint,size*.60,true)
