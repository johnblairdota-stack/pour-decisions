extends RefCounted

## The light and the weather, moved out of main.gd: the sun and sky through
## the pour's day, the dawn pour's floodlights, the clouds and haze, and the
## rain and wind touches. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const Story := preload("res://scripts/story.gd")
const F := preload("res://scripts/factory.gd")
const LineScript := preload("res://scripts/line.gd")
const Street := preload("res://scripts/street.gd")
const Wildlife := preload("res://scripts/wildlife.gd")
const Look := preload("res://scripts/look.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const SUNRISE_U := 0.5           # 5:38
## [u, sky top, horizon, sun colour, sun energy, ambient, sun elevation (deg)]
const DAWN_KEYS := [
	# (the ambient is the sky's own light times this, and the 5 AM sky is nearly black: at 0.12 everything
	# outside the floodlights' pools was pure black. A good deal more of that dark blue reads as night
	# you can still see the street by.)
	[0.0, Color("070b1e"), Color("1a2140"), Color("ff8c50"), 0.0, 1.1, -6.0],
	[0.3, Color("162250"), Color("c97a62"), Color("ff8c50"), 0.15, 0.6, 0.0],
	[0.5, Color("2f4f8e"), Color("f0a868"), Color("ffb070"), 0.6, 0.35, 6.0],
	[0.75, Color("3568b0"), Color("e6cdb0"), Color("ffdcb0"), 0.95, 0.5, 20.0],
	[1.0, Color("3a78c9"), Color("cfdfe8"), Color("fff2df"), 1.2, 0.6, 42.0],
]
## River mist (env.fog_height_density under fog_height, just over the water):
## thick before sunrise on the dawn pour, a light breath the rest of the time.
const MIST_DAWN := 0.45
const MIST_DAY := 0.1
## The background beyond the fence sits back: a little more haze than the
## plain light gives, so the city and the river go calm and pale behind the
## site. Not in Knock-off, where you drive out into it.
const HAZE_K := 2.6

var m: Main
var _floods: Array = []             # {light, head, deck}
var _floods_on := false
var _light_now: Array = []   # the story light as last shown ([] after a dawn pour)
var _clouds_shown := -1.0
var _deck_shown := -999.0
## Rain bouncing off the deck while it pours down, everything that faces the
## sky going dark and glossy and then drying off (the `wetness` shader global,
## toon.gdshader and ground.gdshader), and on a windy day leaves and grit
## blowing across the site.
var _splash: CPUParticles3D
var _rain_low: CPUParticles3D   # the same shower down at the street, for the street band
var _blow: CPUParticles3D
var _wet := 0.0
var _wet_shown := -1.0


func _init(main: Main) -> void:
	m = main


func _build_floods() -> void:
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color("fff6dc")
	lamp.emission_enabled = true
	lamp.emission = Color("fff1d0")
	lamp.emission_energy_multiplier = 4.0
	var mast := F.mat("steel")
	# Two on the scaffold at the deck's corners (they climb with it), two on
	# towers over the truck bay and the pump
	var spots := [
		[Vector3(m.SC.x - m.BW * 0.5 - 1.2, 0, m.SC.z + m.BD * 0.5 + 1.2), true],
		[Vector3(m.SC.x + m.BW * 0.5 + 1.2, 0, m.SC.z - m.BD * 0.5 - 1.2), true],
		[Vector3(-22.0, 0, 18.0), false],
		[Vector3(12.0, 0, 18.0), false],
	]
	if m.spire:
		# (Spire's pump, hopper and trucks are at the Ann St kerb, not where Riverlight's yard is: its two
		# ground floods stand against the podium wall either side of the pump and light the kerb. They
		# used to stand at Riverlight's spots, and the street was pitch black at 5 AM.)
		# (off the podium's street edge itself, not the riser: the line's about to move inside the building)
		for i in 2:
			var fx: float = LineScript.PUMP_POS.x - 7.0 if i == 0 else LineScript.BAY.x + 9.0
			var to: Vector3 = (LineScript.PUMP_POS + Vector3(1.0, 0, 1.5)) if i == 0 else (LineScript.BAY + Vector3(-1.0, 0, 1.5))
			var wall: float = maxf(SpireSite.boundary_z(fx), SpireSite.podium_z(fx - 1.0, fx + 1.0) + 0.05)
			spots[2 + i] = [Vector3(fx, 0, wall + 0.5), false, to]
	for sp in spots:
		var at: Vector3 = sp[0]
		var deck: bool = sp[1]
		var n := Node3D.new()
		n.position = at
		m.add_child(n)
		var h := 6.0 if deck else 10.0
		n.add_child(F.box(Vector3(0.18, h, 0.18), mast, Vector3(0, h * 0.5, 0)))
		var head := F.box(Vector3(1.4, 0.7, 0.3), lamp, Vector3(0, h, 0))
		n.add_child(head)
		var l := SpotLight3D.new()
		l.light_color = Color("fff1d6")
		l.light_energy = 7.0
		l.spot_range = 60.0
		l.spot_angle = 58.0
		l.shadow_enabled = false
		l.position = Vector3(0, h + 0.2, 0)
		n.add_child(l)
		var aim: Vector3 = (Vector3(m.SC.x, 0, m.SC.z) if deck else (sp[2] if sp.size() > 2 else Vector3(-4.0, 0, 26.0))) - at
		if sp.size() > 2:
			l.spot_angle = 68.0
		l.look_at_from_position(l.global_position, l.global_position + Vector3(aim.x, -h * (0.9 if deck else 1.4), aim.z), Vector3.UP)
		head.look_at_from_position(head.global_position, head.global_position + Vector3(aim.x, -h, aim.z), Vector3.UP)
		n.visible = false
		_floods.append({"node": n, "light": l, "deck": deck})


## Lights the world for `u` of the way from 5:10 am (0) to full morning (1).
func _apply_daylight(u: float) -> void:
	if absf(u - m._day_shown) < 0.002:
		return
	m._day_shown = u
	var i := 0
	while i < DAWN_KEYS.size() - 2 and u > DAWN_KEYS[i + 1][0]:
		i += 1
	var a: Array = DAWN_KEYS[i]
	var b: Array = DAWN_KEYS[i + 1]
	var w := clampf((u - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var horizon: Color = (a[2] as Color).lerp(b[2], w)
	m.sky_mat.set_shader_parameter("sky_top", (a[1] as Color).lerp(b[1], w))
	m.sky_mat.set_shader_parameter("sky_horizon", horizon)
	m.env.fog_light_color = horizon
	m.env.ambient_light_energy = lerpf(a[5], b[5], w) * Look.k("amb")
	m.sun.light_color = (a[3] as Color).lerp(b[3], w)
	m.sun.light_energy = lerpf(a[4], b[4], w)
	var elev := deg_to_rad(lerpf(a[6], b[6], w))
	var east := Vector3(-1.0, 0.0, -0.45).normalized()
	var to_sun := east * cos(elev) + Vector3.UP * sin(elev)
	var q := Basis.looking_at(-to_sun, Vector3.UP).get_rotation_quaternion()
	# (from the low dawn sun round to the usual morning one over the last quarter)
	m.sun.quaternion = q.slerp(m._day_q, clampf((u - 0.75) / 0.25, 0.0, 1.0))


func _update_story_light(delta: float) -> void:
	var want: Array = Story.LIGHTS["morning"] if m.tutorial else Story.light(m.story_k(m.k))
	if m.picking():
		want = Story.LIGHTS["golden"]
		if m.spire:
			# (Spire's river views are judged against clear-day photos: a blue sky and a higher sun off
			# to one side, keeping some of the golden warmth)
			want = Story.mix(want, Story.LIGHTS["midmorning"], 0.6)
			want[0] = Color("2f6fd0")
			want[1] = Color("d3dbdc")       # (the horizon lights the fog and the shade: blue here turns the whole city blue)
	if m.cfg.get("rain", false) and not m.tutorial:
		var t0: float = m.cfg["rain_at"]
		var t1: float = t0 + float(m.cfg["rain_len"])
		var clock := m.pour_clock if m.phase == "pour" else (t1 + 99.0 if m.phase in ["screed", "cure", "topout"] else 0.0)
		var f := smoothstep(t0 - 25.0, t0, clock) * (1.0 - smoothstep(t1, t1 + 25.0, clock))
		want = Story.mix(want, Story.LIGHTS["storm"], f)
	if _light_now.is_empty():
		_light_now = Story.LIGHTS["morning"]
	if m._light_snap and not m.picking():
		m._light_snap = false
		_light_now = want
	_light_now = Story.mix(_light_now, want, minf(1.0, delta * 0.6))
	var l := _light_now
	# (Warm Haze: the sky and the sun lean golden, but not under a grey sky)
	var wk := Look.warm() * (1.0 - smoothstep(0.6, 0.95, float(l[8])))
	if wk > 0.0:
		var gold: Array = Story.LIGHTS["golden"]
		l = l.duplicate()
		for i in 3:
			l[i] = (l[i] as Color).lerp(gold[i], wk)
	m.sky_mat.set_shader_parameter("sky_top", l[0])
	m.sky_mat.set_shader_parameter("sky_horizon", l[1])
	m.sky_mat.set_shader_parameter("cover", l[8])
	_set_clouds(float(l[8]))
	m.env.fog_height_density = MIST_DAY
	m.env.fog_light_color = l[1]
	m.env.fog_density = l[7] * _haze_k() * Look.k("haze") * (0.25 if m.picking() or m._flying_in() else 1.0)
	m.env.adjustment_contrast = l[9] * Look.k("con")
	m.env.adjustment_saturation = l[10] * Look.k("sat")
	m.env.ambient_light_energy = l[4] * Look.k("amb")
	m.sun.light_color = l[2]
	m.sun.light_energy = l[3]
	var elev := deg_to_rad(l[5])
	var dir: Vector2 = (l[6] as Vector2).normalized()
	var to_sun := Vector3(dir.x, 0.0, dir.y) * cos(elev) + Vector3.UP * sin(elev)
	m.sun.quaternion = Basis.looking_at(-to_sun, Vector3.UP).get_rotation_quaternion()
	# (the street lights come on as the sun goes down on top-out day: still 65% lit with its sun at 12 deg)
	Street.set_lit(1.0 - smoothstep(9.0, 17.0, l[5]))
	Wildlife.dawn = 0.0
	if m.pour != null and m.pour.smat != null:
		m.pour.smat.set_shader_parameter("low_light", 0.0)
	m._day_shown = -1.0


## Cloud shadows from the sky's cover (0 clear .. 1 overcast): patchy and
## darkest at half cover, gone again under a full overcast.
func _set_clouds(cover: float) -> void:
	var k := 0.45 * smoothstep(0.1, 0.45, cover) * (1.0 - smoothstep(0.75, 0.95, cover))
	if absf(k - _clouds_shown) > 0.005:
		_clouds_shown = k
		RenderingServer.global_shader_parameter_set("look_clouds", k)
	var d := m.deck_top()
	if absf(d - _deck_shown) > 0.01:
		_deck_shown = d
		RenderingServer.global_shader_parameter_set("look_deck", d)


func _haze_k() -> float:
	return 1.0 if m.explore != null else HAZE_K


func update_daylight(delta: float) -> void:
	_update_weather_fx(delta)
	if not m.is_dawn() and m._day_u >= 1.0:
		if _floods_on:
			_floods_on = false
			for f in _floods:
				(f["node"] as Node3D).visible = false
		_update_story_light(delta)
		return
	_light_now = []
	m.env.fog_density = 0.00015 * _haze_k() * Look.k("haze") * (0.25 if m.picking() else 1.0)
	# (grey before sunrise, the colour coming up with the sun)
	m.env.adjustment_contrast = 1.04 * Look.k("con")
	m.env.adjustment_saturation = lerpf(0.82, 1.06, smoothstep(0.2, 1.0, m._day_u)) * Look.k("sat")
	m.sky_mat.set_shader_parameter("cover", 0.42)
	_set_clouds(0.42)
	m.env.fog_height_density = lerpf(MIST_DAWN, MIST_DAY, smoothstep(0.3, 1.0, m._day_u))
	if not m.is_dawn():
		m._day_u = move_toward(m._day_u, 1.0, delta * 0.5)
	else:
		match m.phase:
			"pour":
				m._day_u = maxf(m._day_u, minf(1.0, m._filled_ratio()))
			"screed", "cure", "topout":
				m._day_u = move_toward(m._day_u, 1.0, delta * 0.25)
			_:
				m._day_u = 0.0
	_apply_daylight(m._day_u)
	if m.pour != null and m.pour.smat != null:
		m.pour.smat.set_shader_parameter("low_light", 1.0 - smoothstep(0.35, 0.8, m._day_u))
	# (the street lights stay on till the sun's well up)
	Street.set_lit(1.0 - smoothstep(0.3, 0.6, m._day_u) if m.is_dawn() else 0.0)
	# (and the possums are still out)
	Wildlife.dawn = 1.0 - smoothstep(0.3, 0.6, m._day_u) if m.is_dawn() else 0.0
	var want := m.is_dawn() and m._day_u < SUNRISE_U and m.phase in ["columns", "deck", "inspect", "pour"]
	if want != _floods_on:
		if _floods.is_empty():
			_build_floods()
		_floods_on = want
		for f in _floods:
			(f["node"] as Node3D).visible = want
		if not want and m.phase == "pour":
			m.sfx.hit("thunk")
			m.hud.toast("%s · sun's up over Bulimba. Floodlights off." % m.dawn_clock(), 3.0)
	if _floods_on:
		for f in _floods:
			if f["deck"]:
				(f["node"] as Node3D).position.y = m.work_y


func build_weather_fx() -> void:
	_splash = CPUParticles3D.new()
	_splash.amount = 220
	_splash.lifetime = 0.3
	_splash.emitting = false
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_splash.emission_box_extents = Vector3(m.BW * 0.5, 0.02, m.BD * 0.5)
	_splash.direction = Vector3.UP
	_splash.spread = 35.0
	_splash.initial_velocity_min = 0.8
	_splash.initial_velocity_max = 1.8
	_splash.gravity = Vector3(0, -9.8, 0)
	_splash.scale_amount_min = 0.6
	_splash.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.08
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = F.flat_mat(Color(0.85, 0.9, 0.97, 0.7))
	(sm.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash.mesh = sm
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(_splash)
	_rain_low = m.rain.duplicate() as CPUParticles3D
	_rain_low.emitting = false
	_rain_low.amount = 500
	_rain_low.emission_box_extents = Vector3(26, 0.5, 18)
	_rain_low.position = Vector3(14.0, 17.0, 10.0)
	_rain_low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(_rain_low)
	_blow = CPUParticles3D.new()
	_blow.amount = 36
	_blow.lifetime = 3.5
	_blow.emitting = false
	_blow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_blow.emission_box_extents = Vector3(22.0, 3.0, 2.0)
	# (a northerly: it blows from the river side of the site to the south)
	_blow.direction = Vector3(0.25, 0.08, -1.0)
	_blow.spread = 14.0
	_blow.initial_velocity_min = 6.0
	_blow.initial_velocity_max = 10.0
	_blow.gravity = Vector3(0, -0.6, 0)
	_blow.angular_velocity_min = -540.0
	_blow.angular_velocity_max = 540.0
	_blow.particle_flag_rotate_y = true
	_blow.scale_amount_min = 0.7
	_blow.scale_amount_max = 1.4
	_blow.color = Color("7a6a3e")
	_blow.hue_variation_min = -0.06
	_blow.hue_variation_max = 0.08
	var lm := BoxMesh.new()
	lm.size = Vector3(0.09, 0.01, 0.05)
	var lmat := F.flat_mat(Color.WHITE)
	lmat.vertex_color_use_as_albedo = true
	lm.material = lmat
	_blow.mesh = lm
	_blow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(_blow)


func _update_weather_fx(delta: float) -> void:
	if _splash == null:
		return
	var raining: bool = m.rain != null and m.rain.emitting
	_splash.emitting = raining
	# (the deck's shower starts well above it, so it never gets down to the
	# street once the deck's a few floors up: it falls there too)
	_rain_low.emitting = raining and m.work_y > 4.0
	if raining:
		_splash.position = Vector3(m.SC.x, m.deck_top() + 0.04, m.SC.z)
	# Soaked in a few seconds of a downpour, dry again a minute and a half after
	_wet = move_toward(_wet, 1.0, delta * 0.2) if raining else move_toward(_wet, 0.0, delta * 0.011)
	if m.explore != null or m.phase in ["roles", "select"]:
		_wet = 0.0
	if absf(_wet - _wet_shown) > 0.004 or (_wet == 0.0 and _wet_shown != 0.0):
		_wet_shown = _wet
		RenderingServer.global_shader_parameter_set("wetness", _wet)
	var windy: bool = m.explore == null and m.climb != null and m.phase in ["climb", "columns", "deck", "inspect", "pour", "screed"] and (bool(m.cfg.get("gusty", false)) or m.climb.wind_gust > 45.0)
	_blow.emitting = windy
	if windy:
		_blow.position = Vector3(m.SC.x, m.work_y + 2.5, m.SC.z + m.BD * 0.5 + 14.0)
