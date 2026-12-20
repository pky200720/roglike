extends "res://tests/m2_base.gd"
const Build = preload("res://m2/build.gd")
func run() -> void:
	var b := Build.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 418
	var counts := [0,0,0,0]
	var clean := true
	for n in 10000:
		var draw := Build.draw(rng)
		counts[draw.grade]+=1
		var unique := {}
		for id in draw.items:
			unique[id] = true
		clean = clean and unique.size()==draw.grade and (draw.grade!=3 or draw.items[0] in Build.EXCLUSIVE)
	for i in 4:
		var p: float = [0.5,0.3,0.15,0.05][i]
		verify(absf(counts[i]-10000*p)<3*sqrt(10000*p*(1-p)),"3 sigma %d"%i)
	verify(clean and b.AFFIX.size()==13,"distinct draw, exclusive and catalogue")
	profile("10000 draws %s"%str(counts))
	for id in ["split","echo","blast","guard","balance","haste"]:
		verify(b.equip(id),"equip "+id)
	verify(b.combos==["万家灯火","金钟罩"],"two simultaneous")
	verify(not b.equip("siphon") and not b.equip("echo"),"no overwrite or level overflow")
	var p := b.preview("siphon","blast")
	verify(p.lost==["万家灯火"] and p.new==["生生不息"] and b.rank("blast")==1,"preview only")
	verify(b.equip("siphon","blast") and b.combos==["金钟罩","生生不息"] and b.found.size()==3,"commit diff")
	verify(b.equip("guard") and not b.equip("guard"),"upgrade full slots")
	verify(b.offers(rng,true,false,false,[])==["shield","shield","shield"],"empty fallback")
	verify(b.offers(rng,true)[0]=="siphon","sustain guaranteed")
	b.equip("siphon")
	verify(b.offers(rng,true)[0]=="shield","sustain capped")
	b.level = 4
	verify(not b.automatic() and b.base()==26 and is_equal_approx(b.interval(),0.5/1.12),"level and haste stay manual")
	verify(b.regenerate(99)==100 and b.shield==3,"overheal 3")
	verify(b.regenerate(50)==50,"heal cooldown")
	b.advance(2.0)
	verify(b.regenerate(50)==54,"heal rearmed")
	b.add_shield(25)
	verify(b.shield==24 and b.absorb(30)==6 and b.shield==0,"shield cap and spill")
	profile("equipment, rewards and healing")
