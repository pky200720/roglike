extends "res://m3/charm_weapon.gd"
## All ornaments read the cast snapshot. No extra hits, RNG draws or projectiles.
var stamps := []

func clear() -> void:
	stamps.clear()
	super.clear()

func main_hit(ball: Dictionary, foe) -> void:
	var batch = ball.b
	if effects and batch.heavy and not batch.used:
		stamps.append({"at":foe.position+player.HAND,"model":batch.model,"start":tick})
	super.main_hit(ball,foe)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	while stamps and tick-stamps[0].start>=17:
		stamps.pop_front()

func _draw() -> void:
	if effects:
		for ball in balls:
			if ball.kind=="main" and not ball.back:
				trail(ball)
	super._draw()
	if effects:
		for mark in stamps:
			seal(mark.at,mark.model,(tick-mark.start)/17.0)

func trail(ball: Dictionary) -> void:
	var b = ball.b
	var p: Vector2 = ball.p
	var d: Vector2 = ball.d
	var side := d.orthogonal()
	var ink: Color = b.tint
	var tail := p-d*minf(ball.distance,58)
	if b.tier>=2:
		draw_line(tail,p,Color(ink,0.18),8,true)
		draw_circle(tail.lerp(p,0.36),3,Color(ink,0.76))
	if b.tier>=3:
		for signum in [-1,1]:
			draw_line(tail,p+side*5*signum,Color(ink,0.85),1.6,true)
	match b.model:
		"double":
			for i in [1,2]:
				draw_arc(p-d*(i*12),6-i,0,TAU,12,Color(ink,0.95-i*0.2),2,true)
		"bloom":
			for signum in [-1,1]:
				var petal: Vector2 = p-d*14+side*signum*8
				draw_line(p,petal,Color(ink,0.8),2,true)
				draw_circle(petal,2.5,ink)
	if b.heavy:
		draw_arc(p,16,0.0,TAU,28,Color("ffda78"),1.6,true)

func seal(p: Vector2, model: String, t: float) -> void:
	var gold := Color(Color("ffdc89"),1-t*t)
	var violet := Color(Color("edafff"),1-t)
	var r := 15.0+33.0*(1-(1-t)*(1-t))
	match model:
		"double":
			for side in [-1,1]:
				var center := p+Vector2(side*r*0.4,0)
				draw_arc(center,r*0.66,0,TAU,36,gold,3,true)
				draw_arc(center,r*0.82,0,TAU,36,violet,2,true)
		"bloom":
			for i in 8:
				var d := Vector2.from_angle(i*TAU/8+t*0.45)
				var wing := d.orthogonal()*r*0.22
				var mid := p+d*r*0.6
				draw_polyline(PackedVector2Array([p+d*r*0.18,mid+wing,p+d*r,mid-wing,p+d*r*0.18]),gold if i%2 else violet,2,true)
		_:
			draw_set_transform(p,PI/4)
			for scale_factor in [0.62,0.8]:
				var h: float = r*scale_factor
				draw_rect(Rect2(-h,-h,h*2,h*2),gold if h>r*0.7 else violet,false,3,true)
			draw_set_transform(Vector2.ZERO)
			draw_line(p-Vector2(r*0.35,0),p+Vector2(r*0.35,0),gold,4,true)
			draw_line(p-Vector2(0,r*0.35),p+Vector2(0,r*0.35),gold,4,true)
