extends "res://tests/explore_bay_upgrade.gd"

const Bio = Gear.Bio
const Strain = Bio.Strain
const STASH = Gear.RESERVE+Gear.CAPACITY-1
var designs

func setup_pilot():
	# Save in the previous profile format with a living item belonging to
	# a stored build, identical to another copy on the right wing.
	var rare = kit.graft(8)
	rare.level = 10
	rare.mastery = 1
	rare.chip = 2
	rare.tune = {"source":Tune.sources(rare)[0],"target":Tune.sources(rare)[0],"grade":3}
	kit.put(Gear.SUPPORT+1,rare)
	kit.builds.assign(kit,0)
	kit.put(STASH,rare.duplicate(true))
	kit.move_item(Gear.SUPPORT+1,STASH)
	check(not kit.builds.current(kit,0) and kit.builds.holds(kit.at(STASH)),"Saved right wing lives in Stash")
	kit.scrap = 12000
	kit.spores = 80
	check(kit.save_game(path),"Save pilot for migration")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.version = 6
	data.erase("arcade")
	var file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	check(kit.restore(path) and kit.builds.holds(kit.at(STASH)),"Read a pre-Explore profile without losing saved items")

func focus(port,wing=-1):
	tool("craft",port,wing)
	if craft.group!=craft.DESIGNS:
		press_button(craft.category_rect(craft.DESIGNS))

func evolve_spare():
	focus(STASH,Gear.SUPPORT+1)
	var item = kit.at(STASH)
	var right = kit.supports[1]
	var original = item.duplicate(true)
	var funds = kit.scrap
	var spores = kit.spores
	check(designs.evolving(craft) and is_same(item,designs.owned) and craft.mount==Gear.SUPPORT+1,"Evolve starts on the selected copy and wing")
	tap(KEY_ENTER)
	check(not h.confirmation and kit.spores==spores,"The current strain is free to inspect")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(designs.strain==Strain.FERAL and selected_sample().strain==Strain.FERAL and item==original,"Shoulder-independent D-pad strain preview")
	trial("craft")
	pad(JOY_BUTTON_A)
	check(h.confirmation and kit.spores==spores,"Preview asks before changing a living part")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(not h.confirmation and designs.strain==Strain.TIDAL and item==original,"Another strain cancels the request")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	spores -= 1
	var expected = original.duplicate(true)
	Strain.change(expected,Strain.TIDAL)
	check(item==expected and is_same(kit.at(STASH),item) and kit.spores==spores and kit.scrap==funds,"Evolve costs one spore and preserves the original roll")
	check(kit.builds.holds(item) and not kit.builds.holds(right) and right==original,"Duplicate on the right wing is untouched")
	check(designs.changes.is_empty() and designs.current==Strain.TIDAL and h.source==STASH,"After applying, the new strain becomes the baseline")
	var saved = Gear.new()
	check(saved.restore(path) and saved.at(STASH)==expected and saved.builds.holds(saved.at(STASH)),"Save the new strain on the same build after migration")
	check(saved.builds.recall(saved,0) and saved.supports[1]==expected and saved.builds.current(saved,0),"Recall still finds the evolved copy")
	press_button(designs.option(Strain.FERAL))
	kit.spores = 0
	press_button(craft.BUILD)
	check(not h.confirmation and item==expected,"Feral cannot be chosen without a spore")
	press_button(designs.option(Strain.NATIVE))
	press_button(craft.BUILD)
	press_button(craft.BUILD)
	check(item==original and kit.spores==0 and kit.scrap==funds,"Returning to Native is free")
	kit.spores = spores
	press_button(designs.option(Strain.FERAL))
	tap(KEY_ENTER)
	kit.move_item(STASH,Gear.SUPPORT+1)
	tap(KEY_ENTER)
	check(kit.spores==spores and not h.confirmation and kit.at(STASH)==original,"Another physical part cannot inherit a pending evolution")
	kit.move_item(STASH,Gear.SUPPORT+1)

func fitting_all():
	# Each model can be built even when a similar one is already fitted.
	# The old Shipyard's static blueprint is the single source of truth.
	var money = kit.scrap
	var spores = kit.spores
	var original = kit.equipped+kit.supports
	var count = 0
	seed(77023)
	var roll = randi()
	seed(77023)
	for port in h.PORTS:
		focus(port)
		var slot = kit.mount_type(port)
		for n in Gear.NAMES[slot].size()+1:
			press_button(craft.entry(n))
			check(selected_sample()==game.yard.blueprint(slot,n) and h.pin==port,"Faithful, deterministic blueprint at %d/%d"%[port,n])
			check(designs.preview.after==kit.stats_for(h.candidate),"Preview uses real totals including families")
	check(randi()==roll and kit.scrap==money and kit.spores==spores,"Browsing every fixed roll cannot spend currency or loot RNG")
	focus(37)
	press_button(craft.entry(1))
	trial("craft")
	press_button(craft.entry(designs.grow))
	trial("craft")
	for port in h.PORTS:
		var slot = kit.mount_type(port)
		for n in Gear.NAMES[slot].size()+1:
			focus(port)
			var living = n==Gear.NAMES[slot].size()
			var expected = game.yard.blueprint(slot,n)
			var destination = kit.free_slot()
			press_button(craft.entry(n))
			press_button(craft.BUILD)
			check(h.confirmation and not kit.at(destination) and kit.scrap==money and kit.spores==spores,"Paid build requires a second action")
			press_button(craft.BUILD)
			money -= 240 if living else 180
			spores -= 4 if living else 0
			count += 1
			check(kit.scrap==money and kit.spores==spores and kit.at(destination)==expected,"Exact cost and physical delivery %d/%d"%[port,n])
			check(h.page=="parts" and h.source==destination and h.port==port and h.picked(),"New part returns to Parts on the same mount")
			check(is_same(h.fitted(),original[h.PORTS.find(port)]) and not is_same(h.item(),craft.proposal),"Building never silently replaces an installed part")
			if living:
				check(Bio.alien(h.item()) and h.item().locked and Strain.id(h.item())==Strain.NATIVE,"A newly grown part arrives pinned and Native")
	check(count==47 and kit.free_slot()>=Gear.RESERVE,"All eleven mounts, including both wings, work across both storage bays")
	var saved = Gear.new()
	check(saved.restore(path) and saved.reserve==kit.reserve and saved.cargo==kit.cargo and saved.supports==kit.supports,"All fixed blueprints survive reload")

func follow_mount():
	focus(34)
	for port in h.PORTS:
		h.select_port(port)
		check(craft.group==craft.DESIGNS and h.pin==port and craft.mount==port and selected_sample().slot==kit.mount_type(port),"Designs stay open while choosing mount %d"%port)
		var index = designs.grow+int(designs.owned!=null)
		check(craft.entry(index).end.y<craft.LIST.end.y,"Every row fits the fixed catalogue")
	h.switch("parts")
	h.switch("craft")
	check(craft.group==1 and craft.mount==Gear.SUPPORT+2,"Returning from Parts resets to the selected rear gun recipe")

func strain_totals():
	var start = kit.scrap
	var spores = kit.spores
	for port in h.PORTS:
		var slot = kit.mount_type(port)
		var address = kit.free_slot()
		var growth = kit.graft(slot)
		Strain.change(growth,Strain.FERAL)
		kit.put(address,growth)
		focus(address,port)
		var old = kit.equipped+kit.supports
		old[h.PORTS.find(port)] = growth
		var stats = kit.stats_for(old)
		for i in 3:
			press_button(designs.option(i))
			var sample = growth.duplicate(true)
			Strain.change(sample,i)
			var proposed = old.duplicate()
			proposed[h.PORTS.find(port)] = sample
			var expected = kit.stats_for(proposed)
			var delta = []
			for stat in expected.size():
				if expected[stat]!=stats[stat]:
					delta.append([stat,stats[stat],expected[stat]])
			check(h.pin==port and h.candidate==proposed and designs.changes==delta,"Strain %d on mount %d compares this copy after caps and offsets"%[i,port])
		check(Strain.id(growth)==Strain.FERAL and kit.scrap==start and kit.spores==spores,"No charge or mutation while browsing living variants")
		kit.put(address,null)

func limits():
	var money = kit.scrap
	var spores = kit.spores
	focus(36)
	kit.scrap = 179
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==179,"A fixed design needs 180 scrap")
	press_button(craft.entry(designs.grow))
	kit.scrap = 239
	tap(KEY_ENTER)
	check(not h.confirmation and kit.spores==spores,"Growth needs the full scrap cost")
	kit.scrap = money
	kit.spores = 3
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==money,"Growth needs all four spores")
	kit.spores = spores
	tap(KEY_ENTER)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(craft.group==2 and not h.confirmation,"Leaving Designs drops the pending purchase")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_DPAD_UP)
	check(craft.group==craft.DESIGNS and craft.row==designs.grow,"Pad can select Grow from a mechanical blueprint")
	pad(JOY_BUTTON_A)
	h.select_port(35)
	check(not h.confirmation and h.pin==35 and kit.scrap==money and kit.spores==spores,"Changing mounts cancels an armed growth")
	tap(KEY_ESCAPE)
	mode.arrive(Sector.DRIFT,run.record.gates.get_site("0").pos)
	tap(KEY_I)
	focus(34)
	tap(KEY_ENTER)
	check(h.confirmation and not h.home() and not h.field(),"Designs are available between gate flights")
	tap(KEY_ESCAPE)
	mode.interact(run.map.closest(run.pos))
	tap(KEY_ENTER)
	tap(KEY_I)
	check(h.field() and game.flying,"Pause a real gate flight")
	focus(36)
	tap(KEY_ENTER)
	check(not h.confirmation,"A gate flight blocks building")
	press_button(craft.entry(designs.grow))
	tap(KEY_ENTER)
	check(not h.confirmation,"A gate flight blocks growing")
	focus(Gear.SUPPORT+1)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==money and kit.spores==spores,"A gate flight blocks evolution")
	tap(KEY_ESCAPE)
	game.finish(false)
	game.trip.resume()
	mode.arrive(Sector.PORT)
	panel.open("stash",32)

func fitted():
	var item = kit.supports[1]
	for i in [0,1]:
		kit.equipped[i] = kit.graft(i)
		Strain.change(kit.equipped[i],Strain.FERAL)
	focus(Gear.SUPPORT+1)
	tap(KEY_RIGHT)
	check(Strain.count(h.candidate,Strain.FERAL)==3 and Strain.count(kit.equipped+kit.supports,Strain.FERAL)==2,"Third Feral threshold is previewed")
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(is_same(item,h.fitted()) and item.strain==Strain.FERAL and game.strains.feral==3 and run.stats==kit.stats(),"Fitted evolution refreshes the live ship")
	while kit.free_slot()>=0:
		kit.put(kit.free_slot(),kit.roll())
	var money = kit.scrap
	var spores = kit.spores
	focus(35)
	tap(KEY_ENTER)
	check(not h.confirmation,"Building is blocked with full storage")
	press_button(craft.entry(designs.grow))
	tap(KEY_ENTER)
	check(not h.confirmation and kit.scrap==money and kit.spores==spores,"Growing cannot charge or queue a part with full storage")
	focus(Gear.SUPPORT+1)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(kit.free_slot()<0 and kit.spores==spores-1 and item.strain==Strain.TIDAL,"Existing items evolve in place even when storage is full")

func test():
	seed(7721)
	path = "user://designs-%d.json"%Time.get_ticks_usec()
	boot()
	kit = game.gear
	setup_pilot()
	kit.arcade.enter(kit)
	mode.start()
	h = game.ship_ui
	craft = h.craft
	designs = craft.designs
	panel.open("stash",32)
	evolve_spare()
	fitting_all()
	follow_mount()
	strain_totals()
	limits()
	fitted()
	tap(KEY_ESCAPE)
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d inline design checks passed"%[checks-failures,checks])
	quit(int(failures>0))
