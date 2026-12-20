extends RefCounted

# One per launch. Store realized recovery after all caps, and count only
# rounds actually removed, reflected or converted. No assumed damage value.
var sources = {}
var hull = 0.0
var shield = 0.0
var rounds = 0
var plating = 0.0

func row(source):
	if not sources.has(source):
		sources[source] = {"hull":0.0,"shield":0.0,"rounds":0}
	return sources[source]

func health(source,amount):
	if amount>0:
		hull += amount
		row(source).hull += amount

func charge(source,amount):
	if amount>0:
		shield += amount
		row(source).shield += amount

func clear_rounds(source,count=1):
	if count>0:
		rounds += count
		row(source).rounds += count

func ranked():
	var names = sources.keys()
	names.sort_custom(func(a,b):
		var value = sources[a].hull+sources[a].shield
		var other = sources[b].hull+sources[b].shield
		if value!=other:
			return value>other
		if sources[a].rounds!=sources[b].rounds:
			return sources[a].rounds>sources[b].rounds
		return a<b)
	return names
