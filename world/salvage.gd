extends RefCounted

enum { FIELD, LOCKER, OFFICER, BOSS, WITNESS, FLIGHT }

# Index by current level. A first Rift clear can pay for a level on a
# seasoned weapon. The last three levels together take more than one flight.
const COST = [0, 30, 60, 90, 120, 160, 220, 550, 950, 1400, 0]

static func upgrade_cost(item):
	return COST[item.level]

static func fitted_level(gear, slot):
	# A sidekick can replace either wing, including the stronger one.
	var best = 1
	for part in gear.equipped + gear.supports:
		if part and part.slot == slot:
			best = maxi(best, part.level)
	return best

# Apply once at reward creation, before the preview and inventory delivery.
# Shops, gambling and the relic library keep their own prices and levels.
static func prepare(gear, item, source = FIELD):
	if not item or (source == FIELD and item.tier < 2) or gear.filtered(item):
		return item
	# The special flight challenges award parts with authored ranks.
	if source == FLIGHT and (item.has("living") or item.has("vault") or item.has("signature")):
		return item
	for bay in [gear.equipped, gear.supports, gear.cargo, gear.reserve, gear.pending_rewards]:
		for owned in bay:
			if is_same(owned, item):
				return item

	var level = fitted_level(gear, item.slot)
	var gap = 2
	if source in [BOSS, WITNESS, FLIGHT] or item.tier == 3:
		gap = 1
	elif source == LOCKER and item.tier < 2:
		gap = 3
	# Keep the first two weapon patterns available on a replacement. The
	# final pattern still requires training or investment in that part.
	var minimum = mini(level - gap, 7)
	if item.slot in [0, 1] and item.tier >= 2:
		minimum = maxi(minimum, 7 if level >= 7 else 4 if level >= 4 else 1)
	item.level = maxi(item.level, minimum)
	return item
