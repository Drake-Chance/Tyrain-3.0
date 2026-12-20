extends RefCounted

# Ordinals are only used by a live sortie. No combat objects go into the save.
enum { GUN, MISSILES, LEFT, RIGHT, AFT, POWERS, RELICS, LIVING, CORE, SURFACE }
const LABELS = ["Main gun","Missiles","Left wing","Right wing","Rear gun","Pulse and chips","Relics","Living parts","Flight core","Chain reactions"]
const TINT = [Color("60e1ff"),Color("ffa64a"),Color("8598ff"),Color("5eebbc"),Color("e986da"),
	Color("ffc855"),Color("ffe995"),Color("b4f65f"),Color("ee80ff"),Color("ff7651")]
var session = {}
var last = {}
var parts = []
var history = {}
var recording = false

func begin(game):
	recording = not game.drill.active and not game.school.active
	if not recording:
		return
	var route = game.record_id()
	last = history.get(route,{})
	var title = game.Routes.NAMES[game.sector]
	if game.gauntlet.active:
		title = "Gauntlet"
	elif game.command.rank>0:
		title = game.command.LEVELS[game.command.rank]+" / "+title
	elif game.hive.active:
		title = "The Hive"
	elif game.vault.active>=0:
		title = game.vault.NAMES[game.vault.active]
	elif game.siege.active>=0:
		title = game.siege.NAMES[game.siege.active]
	elif game.frontier.active>=0:
		title = game.frontier.NAMES[game.frontier.active]
	elif game.secret:
		title = game.Field.NAMES[game.sector]
	elif game.story.active:
		title = game.Story.TITLES[game.sector]
	parts.clear()
	var values = []
	values.resize(LABELS.size())
	values.fill(0.0)
	session = {"route":route,"name":title,"difficulty":game.Challenge.NAMES[game.difficulty],
		"ship":game.Hull.NAMES[game.gear.airframe],"duration":0.0,"damage":values,
		"total":0.0,"hull":0.0,"shield":0.0,"hits":0,"wrecks":0,"ground":0,
		"refits":0,"kills":0,"outcome":"In flight","scrap":0,"overflow":0,"filtered":0,
		"accepted":0,"source":names(game),"defense":game.defense}

func names(game):
	var gear = game.gear
	var values = []
	for item in [gear.equipped[0],gear.equipped[1]]+gear.supports:
		values.append(gear.title(item) if item else "Backup" if values.is_empty() else "Empty")
	var core = gear.Core.NAMES[gear.core] if gear.core>=0 else "No core"
	return values+["Specials","Relic effects","Brood effects",core,"Explosions"]

func refit(game):
	if not recording:
		return
	var current = names(game)
	var changed = false
	for i in 5:
		if session.source[i]!=current[i] and session.source[i]!="Mixed":
			session.source[i] = "Mixed"
			changed = true
	if changed:
		session.refits += 1

func hit(target,amount,source):
	if not recording or amount<=0 or target.hp<=0:
		return
	# Count absorbed damage, including splash on nearby targets, only once.
	var applied = minf(amount,target.hp)
	session.damage[source] += applied
	session.total += applied
	if amount>=target.hp:
		if target.has("local"):
			session.ground += 1
		else:
			session.kills += 1

func incoming(game,amount):
	if not recording:
		return
	session.hits += 1
	session.shield += minf(amount,game.shield)
	session.hull += minf(game.hull,maxf(0,amount-game.shield))
	if amount>=game.shield and game.shield>0:
		session.wrecks += 1

func collect(gear,part,kept,filtered=false):
	if not recording:
		return
	if kept:
		session.accepted += 1
	else:
		if filtered:
			session.filtered += 1
		else:
			session.overflow += 1
		session.scrap += gear.price(part)
	parts.append({"item":part,"kept":kept,"filtered":filtered,"order":parts.size()})

func finish(game):
	if not recording:
		return
	session.duration = game.elapsed
	session.outcome = game.outcome
	session.links = game.reactions.counts.duplicate()
	session.squads = [game.squadrons.stopped,game.squadrons.sent]
	session.fragments = [game.fractures.caught,game.fractures.sent,game.fractures.recovered]
	session.specialists = [game.specialists.wins,game.specialists.sent,game.specialists.breaks]
	if game.tide.sent:
		session.tides = [game.tide.evaded,game.tide.sent,game.tide.centered,game.tide.turns,game.tide.perfect]
		session.spore = game.tide.earned
	# One comparison per route and difficulty. Only aggregate values are kept.
	if game.elapsed>=10:
		history[session.route] = session
	recording = false
