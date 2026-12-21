extends "res://tests/expedition.gd"

const Wanted = Gear.Wanted

func validation():
	var gear = Gear.new()
	gear.initial(false)
	var file = "user://reward-format-%d.json"%Time.get_ticks_usec()
	var data
	check(Wanted.icon(0)==null and Wanted.summary(6)=="" and Wanted.pay(-1)==0,"No accidental harbor reward")
	for zone in range(1,6):
		var preview = Wanted.preview(zone,0,gear)
		var slot = Wanted.MOUNTS[zone]
		check(Wanted.valid(preview) and Gear.Affix.valid(preview),"A trait with a valid slot and model")
		check(gear.title(preview)==Wanted.NAMES[zone] and gear.SLOTS[slot]==Wanted.SLOTS[zone],"Chart and inventory names")
		check(Wanted.summary(zone).length()<=48 and Wanted.summary(zone).contains(Gear.Affix.NAMES[preview.affix]),"Chart describes the trait")
		check(Wanted.preview(zone,100,gear).level==8,"Base capture level cap")
		gear.equipped[slot].level = 10
		var matched = Wanted.preview(zone,0,gear)
		check(matched.level==7 and Gear.Affix.grade(matched)==3,"Preserve firing ranks in a high-level ship")
		gear.collect(matched)
		gear.move_item(gear.locate(matched),gear.destination(matched))
		check(Wanted.recovered(gear,zone),"Fitted kit counts as recovered")
	check(gear.save_game(file),"Save all named parts")
	var copy = Gear.new()
	check(copy.restore(file) and copy.equipped==gear.equipped,"Named parts survive JSON number normalization")
	data = JSON.parse_string(FileAccess.get_file_as_string(file))
	var original = data.gear[6]
	for fault in [{"bounty":0},{"bounty":-1},{"bounty":1.5},{"bounty":"1"},{"bounty":6},{"bounty":true},
			{"bounty":5},{"tier":1},{"model":0},{"affix":Gear.Affix.LUNGE},{"affix":null},{"vault":2},{"living":true}]:
		var broken = original.duplicate(true)
		broken.merge(fault,true)
		data.gear[6] = broken
		var out = FileAccess.open(file,FileAccess.WRITE)
		out.store_string(JSON.stringify(data))
		out.close()
		check(not copy.restore(file) and copy.equipped==gear.equipped,"Corrupt award rejected without replacing working ship %s"%str(fault))
	DirAccess.remove_absolute(file)

func readout():
	var gear = game.gear
	var card = panel.loot
	gear.auto_salvage = 1
	run.loot(game,gear.roll(5,0),run.pos)
	check(not card.drop,"Auto-sold equipment never offers inspect")
	# Three simultaneous drops, same slot, two identical rolls. The best
	# notice wins and another pickup will not replace it immediately.
	var first = gear.relic(1)
	var latest = first.duplicate(true)
	run.loot(game,first,run.pos)
	run.loot(game,latest,run.pos)
	run.loot(game,gear.roll(0,1),run.pos)
	gear.sort_bay(0)
	check(is_same(card.drop,latest),"Pick the best drop by identity")
	var last = card.left
	tap(KEY_TAB)
	tick(65)
	check(card.left==last,"The map pauses the inspection clock")
	tap(KEY_ESCAPE)
	run.rounds.append({"bad":true,"pos":card.AREA.get_center()-mode.offset()})
	card.advance(mode,.05)
	check(card.obscured>0 and card.inspect(gear)==-1,"Yield to an incoming shot")
	run.rounds.clear()
	card.advance(mode,.5)
	tap(KEY_I)
	check(panel.panel=="stash" and is_same(gear.at(panel.address(panel.selected)),latest),"Inspect exact duplicate")
	check(panel.finds.size()==3 and not card.drop,"Other drops stay unreviewed")
	tap(KEY_ESCAPE)
	var smaller = gear.roll(5,1)
	run.loot(game,smaller,run.pos)
	pad(JOY_BUTTON_Y)
	check(is_same(gear.at(panel.address(panel.selected)),smaller),"Y selects the new arrival before unreviewed legendary gear")
	tap(KEY_ESCAPE)
	check(gear.reward(240)==11,"First pattern from equipped gear")
	run.refresh()
	check(card.trained==11 and card.growth.slot==0 and card.bonus(gear)==Gear.pattern(gear.equipped[0]),"Play one pattern notice for simultaneous growth")
	var part = Wanted.claim(run,game,{"pos":run.pos})
	check(card.drop==part and card.growth and card.detail(gear)==Gear.Affix.detail(part),"Named capture takes priority over training")
	card.advance(mode,5)
	check(not card.drop and card.growth and card.left>0,"New pattern follows the recovery")
	card.advance(mode,4)
	check(not card.growth and card.left==0,"No permanent overlay")
	var dupe = Wanted.claim(run,game,{"pos":run.pos})
	check(part.locked and not dupe.locked,"Protect first copy only")
	panel.loot_rect = card.AREA
	click(card.CHECK.get_center())
	check(panel.panel=="stash" and is_same(gear.at(panel.address(panel.selected)),dupe),"Inspect button opens the exact thrusters")
	tap(KEY_ENTER)
	check(is_same(gear.equipped[6],dupe) and run.systems.traits.active[Gear.Affix.SALVO]==Gear.Affix.grade(dupe),"Ace part powers activate when fitted")
	tap(KEY_ESCAPE)
	while gear.free_slot()>=0:
		gear.collect(gear.roll(3,1))
	card.clear()
	mode.arrive(2)
	var waiting = Wanted.claim(run,game,{"pos":run.pos})
	check(waiting.locked and card.drop==waiting and card.queued and card.detail(gear).contains("Queued"),"Full bays show a queue message")
	check(gear.pending_rewards.size()==1 and card.inspect(gear)<0,"No stale address for queued gear")
	var safe = gear.cargo.find_custom(gear.can_recycle)
	check(safe>=0 and gear.salvage(safe) and is_same(gear.at(safe),waiting) and gear.pending_rewards.is_empty(),"Waiting prototype delivers on next free slot")

func test():
	seed(802)
	validation()
	path = "user://earned-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	mode.jump(1)
	readout()
	mode.leave()
	var hidden = game.gear.roll(2,1)
	game.gear.collect(hidden)
	check(not is_same(hidden,panel.loot.drop),"No award listener on title screen")
	mode.start()
	check(not panel.loot.drop and not panel.loot.growth,"No stale receipt on restart")
	mode.jump(1)
	var gun = game.gear.equipped[0]
	game.gear.reward(5000)
	run.refresh()
	check(is_same(panel.loot.growth,gun) and gun.level==10,"Bank a real weapon mastery")
	var wallet = game.gear.scrap
	tap(KEY_O)
	var ship = game.ship_ui
	check(ship.visible and ship.page=="upgrade" and is_same(ship.item(),gun),"Present the exact newly mastered item in Ship")
	click(ship.upgrade.branch_rect(1).get_center())
	tap(KEY_ENTER)
	check(not ship.confirmation.is_empty() and not gun.has("mastery"),"Preview first mastery before accepting")
	tap(KEY_ENTER)
	check(ship.visible and gun.get("mastery")==1 and game.gear.scrap==wallet,"First mastery costs no scrap")
	tap(KEY_ESCAPE)
	check(mode.visible and panel.panel=="" and run.systems.mastery.has_cells,"Return to Explore with Heavy charge active")
	game.free()
	print("%d of %d recovery checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
