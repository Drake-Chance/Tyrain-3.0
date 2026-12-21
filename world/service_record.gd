extends RefCounted

# A pilot's log belongs to the profile, across warrants. Only combat
# defeats recorded by the map and successful gate returns earn experience.
const GRADES = ["Recruit","Wingmate","Veteran"]
const SKILLS = ["Crossfire","Patch kit","Rail burst"]
const NEED = [0,12,72]
const GATE_XP = 12
const MAX_TOTAL = 2147483647
var xp = [0,0,0]
var kills = [0,0,0]
var flights = [0,0,0]
var loss = [0,0,0]

func rank(i):
	if i<0 or i>=xp.size():
		return -1
	return 2 if xp[i]>=NEED[2] else 1 if xp[i]>=NEED[1] else 0

func award(i,amount):
	var before = rank(i)
	if before<0 or amount<=0 or loss[i]:
		return false
	xp[i] = mini(MAX_TOTAL,xp[i]+amount)
	return rank(i)>before

func kill(i,amount):
	if rank(i)<0 or loss[i] or amount not in [1,3,6]:
		return false
	kills[i] = mini(MAX_TOTAL,kills[i]+1)
	return award(i,amount)

func win(i):
	if rank(i)<0 or loss[i]:
		return false
	flights[i] = mini(MAX_TOTAL,flights[i]+1)
	return award(i,GATE_XP)

func encode():
	return {"xp":xp.duplicate(),"kills":kills.duplicate(),"flights":flights.duplicate(),"loss":loss.duplicate()}

func decode(data,fallen,last_sector):
	if data is not Dictionary:
		return false
	var next = {}
	for key in ["xp","kills","flights","loss"]:
		var values = data.get(key,[0,0,0])
		if values is not Array or values.size()!=SKILLS.size():
			return false
		var row = []
		for i in values.size():
			var n = values[i]
			if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<0 or n>MAX_TOTAL or int(n)!=n:
				return false
			if key=="loss" and (n>last_sector or (n>0 and not (fallen & (1<<i)))):
				return false
			row.append(int(n))
		next[key] = row
	xp = next.xp
	kills = next.kills
	flights = next.flights
	loss = next.loss
	return true
