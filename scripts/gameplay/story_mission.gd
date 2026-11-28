extends "res://scripts/gameplay/route_mission.gd"
signal star_collected(count: int)
signal story_event(key: String)
signal coin_collected(count: int)
signal crate_smashed(count: int)
signal bill_collected(cents: int)
const Coin = preload("res://scripts/gameplay/route_coin.gd")
const Smashable = preload("res://scripts/gameplay/smashable.gd")
const Bill = preload("res://scripts/gameplay/route_bill.gd")
const COIN_CENTS := 20
const Walker = preload("res://scripts/gameplay/roadside_walker.gd")
const Star = preload("res://scripts/gameplay/story_star.gd")
const G = preload("res://scripts/utilities/geometry.gd")
var challenge: bool = false
var world: Node3D
var traffic_index: int = 0
var traffic_light: Node3D
var stops: Array[int] = []
var completed_stops: Array[int] = []
var stop_time: float = 0
var stars: Array[Node3D] = []
var collected_stars: int = 0
var stop_markers: Array[Node3D] = []
var coins: Array[Node3D] = []
var collected_coins: int = 0
var walkers: Array[Node3D] = []
var crates: Array[Node3D] = []
var bills: Array[Node3D] = []
var collected_bills: int = 0
var money_cents: int = 0
var money_total_cents: int = 0
var half_said: bool = false
var traffic_said: bool = false
var midway_index: int = 0
var smashed_crates: int = 0

func _init() -> void:
	route_mode = true
	story_mode = true

## Polilinea stradale effettiva della missione (esclude il vialetto privato del cortile).
func route_polyline() -> Array[Vector3]:
	var poly: Array[Vector3] = []
	if departure_points > 0:
		for i in range(departure_points - 1, points.size()):
			poly.append(points[i])
		return poly
	if world != null and "spawn" in world:
		var start := Vector3(world.spawn.x, 0.0, world.spawn.z)
		if points.is_empty() or Vector2(start.x - points[0].x, start.z - points[0].z).length() > 0.5:
			poly.append(start)
	for p in points:
		poly.append(p)
	return poly

func polyline_length(poly: Array[Vector3]) -> float:
	var total := 0.0
	for i in range(1, poly.size()):
		total += Vector2(poly[i].x - poly[i - 1].x, poly[i].z - poly[i - 1].z).length()
	return total

func sample_polyline(poly: Array[Vector3], target_distance: float) -> Dictionary:
	var remaining := maxf(target_distance, 0.0)
	for i in range(1, poly.size()):
		var a := poly[i - 1]
		var b := poly[i]
		var seg := Vector2(b.x - a.x, b.z - a.z).length()
		if seg < 0.05:
			continue
		if remaining <= seg or i == poly.size() - 1:
			var t := clampf(remaining / seg, 0.0, 1.0)
			var forward := Vector3(b.x - a.x, 0.0, b.z - a.z) / seg
			var side := Vector3(forward.z, 0.0, -forward.x)
			return {"pos": a.lerp(b, t), "forward": forward, "side": side}
		remaining -= seg
	var last := poly[-1] if not poly.is_empty() else Vector3.ZERO
	return {"pos": last, "forward": Vector3.FORWARD, "side": Vector3.RIGHT}

## Indice di `points` più vicino alla frazione `fraction` della distanza reale.
func index_at_fraction(fraction: float, max_index: int = -1) -> int:
	var limit := points.size() - 2 if max_index < 0 else mini(max_index, points.size() - 2)
	var first := maxi(1, departure_points)
	if limit <= first:
		return first
	var cumulative: Array[float] = [0.0]
	var origin := Vector3(world.spawn.x, 0.0, world.spawn.z) if world != null and "spawn" in world else points[0]
	var total := 0.0
	for i in points.size():
		var prev := origin if i == 0 else points[i - 1]
		total += Vector2(points[i].x - prev.x, points[i].z - prev.z).length()
		cumulative.append(total)
	var target := total * clampf(fraction, 0.0, 1.0)
	var best_index := first
	var best_gap := INF
	for i in range(first, limit + 1):
		var gap := absf(cumulative[i + 1] - target)
		if gap < best_gap:
			best_gap = gap
			best_index = i
	return best_index

func restart() -> void:
	super.restart()
	collected_stars = 0
	collected_coins = 0
	collected_bills = 0
	smashed_crates = 0
	money_cents = 0
	money_total_cents = 0
	half_said = false
	traffic_said = false
	completed_stops.clear()
	stop_time = 0
	traffic_light.reset()
	for star in stars:
		star.queue_free()
	stars.clear()
	stops.clear()
	for marker in stop_markers:
		marker.queue_free()
	stop_markers.clear()
	midway_index = index_at_fraction(0.5)
	if challenge:
		var stop_a := index_at_fraction(0.30, traffic_index - 2)
		var stop_b := index_at_fraction(0.65, traffic_index - 1)
		if stop_b <= stop_a:
			stop_b = mini(traffic_index - 1, stop_a + 1)
		stops.assign([stop_a, stop_b])
		for index in stops:
			var marker := Node3D.new()
			add_child(marker)
			G.cylinder(marker, points[index] + Vector3.UP*0.08, 3.0, 0.08, Color("7ab5be"))
			stop_markers.append(marker)
	for node in coins + walkers + crates + bills:
		node.queue_free()
	coins.clear()
	walkers.clear()
	crates.clear()
	bills.clear()
	var poly := route_polyline()
	var total := polyline_length(poly)
	if not challenge:
		scatter_coins(poly, total)
		scatter_crates(poly, total)
		scatter_bills(poly, total)
		money_total_cents = coins.size() * COIN_CENTS
		for bill in bills:
			money_total_cents += bill.value
		scatter_walkers(poly, total)
	for fraction: float in [0.25, 0.55, 0.80]:
		var sample := sample_polyline(poly, total * fraction)
		var star := Node3D.new()
		star.set_script(Star)
		star.position = sample.pos + sample.side * 1.2 + Vector3.UP * 1.4
		add_child(star)
		stars.append(star)

## Scia di monete a zig-zag dolce distribuite per distanza reale lungo tutta la strada.
func scatter_coins(poly: Array[Vector3], total: float) -> void:
	var dist := 16.0
	var limit := total - 14.0
	while dist < limit:
		var sample := sample_polyline(poly, dist)
		var wave := sin(dist * 0.11) * 1.1
		var coin := Node3D.new()
		coin.set_script(Coin)
		coin.position = sample.pos + sample.side * wave + Vector3.UP * 1.0
		add_child(coin)
		coins.append(coin)
		dist += 7.5

## Banconote perse dal nonno: distribuite equamente lungo il percorso e fuori traiettoria.
func scatter_bills(poly: Array[Vector3], total: float) -> void:
	var fractions := [0.12, 0.27, 0.43, 0.58, 0.74, 0.88]
	var values := [500, 1000, 1000, 2000, 2000, 5000]
	for n in fractions.size():
		var sample := sample_polyline(poly, total * float(fractions[n]))
		var primary: float = 1.9 if n % 2 == 0 else -1.9
		var chosen_pos: Vector3 = sample.pos
		for offset: float in [primary, -primary, 0.0]:
			var candidate: Vector3 = sample.pos + sample.side * offset
			if clear_roadside(candidate, 0.35):
				chosen_pos = candidate
				break
		var bill := Node3D.new()
		bill.set_script(Bill)
		bill.value = values[n]
		bill.position = chosen_pos + Vector3.UP * 1.1
		add_child(bill)
		bills.append(bill)

func money_ratio() -> float:
	return float(money_cents) / maxf(1.0, float(money_total_cents))

## "win" = quasi tutto o tutto recuperato (≥95%), "ok" = almeno 60%, "lose" = nonna Angela lo saprà.
func money_result() -> String:
	if money_total_cents > 0 and money_ratio() >= 0.95:
		return "win"
	return "ok" if money_ratio() >= 0.6 else "lose"

static func euro(cents: int) -> String:
	return "%d,%02d" % [cents / 100, cents % 100]

## Vero se il punto a bordo strada non entra in edifici, piazzali riservati o muri del sottopasso.
func clear_roadside(pos: Vector3, radius: float = 0.7) -> bool:
	if world == null:
		return true
	if "underpass" in world and world.underpass != null and world.underpass.near_walls(pos, 2.5 + radius):
		return false
	if "town" in world and world.town != null:
		var xy := Vector2(pos.x, pos.z)
		for frontage: PackedVector2Array in world.town.reserved_frontages:
			if Geometry2D.is_point_in_polygon(xy, frontage):
				return false
		for outline: PackedVector2Array in world.town.footprints:
			if Geometry2D.is_point_in_polygon(xy, outline):
				return false
			for i in outline.size():
				if Geometry2D.get_closest_point_to_segment(xy, outline[i], outline[(i + 1) % outline.size()]).distance_to(xy) < radius:
					return false
	return true

## Cataste di casse e cassette di frutta ai lati della strada, distribuite per distanza reale.
func scatter_crates(poly: Array[Vector3], total: float) -> void:
	var dist := 42.0
	var limit := total - 36.0
	var n := 0
	while dist < limit:
		var sample := sample_polyline(poly, dist)
		var forward: Vector3 = sample.forward
		var side: Vector3 = sample.side
		var primary: float = 3.4 if n % 2 == 0 else -3.4
		var count := 2 if n % 2 == 0 else 1
		for offset: float in [primary, -primary]:
			var spots: Array[Vector3] = []
			var valid := true
			for k in count:
				var spot: Vector3 = sample.pos + side * offset + forward * (k * 1.2)
				if not clear_roadside(spot, 0.7):
					valid = false
					break
				spots.append(spot)
			if valid:
				for k in spots.size():
					var crate := Node3D.new()
					crate.set_script(Smashable)
					crate.fruit = (n + k) % 2 == 1
					crate.position = spots[k]
					add_child(crate)
					crates.append(crate)
				break
		n += 1
		dist += 46.0

## Passanti sul bordo strada distribuiti per distanza reale, fuori da edifici e sottopasso.
func scatter_walkers(poly: Array[Vector3], total: float) -> void:
	var dist := 58.0
	var limit := total - 48.0
	var n := 0
	while dist < limit:
		var sample := sample_polyline(poly, dist)
		var forward: Vector3 = sample.forward
		var side: Vector3 = sample.side
		var primary: float = 4.6 if n % 2 == 0 else -4.6
		var span := 8.0 + (n % 3) * 2.0
		for offset: float in [primary, -primary]:
			var origin: Vector3 = sample.pos + side * offset
			if clear_roadside(origin, 0.6) and clear_roadside(origin + forward * (span * 0.5), 0.6) and clear_roadside(origin - forward * (span * 0.5), 0.6):
				var walker := Node3D.new()
				walker.set_script(Walker)
				walker.position = origin
				walker.axis = forward
				walker.span = span
				add_child(walker)
				var shirts := [Color("d8584a"), Color("4f8fbf"), Color("e0b640"), Color("6aa86a"), Color("9a6bb5")]
				walker.setup(shirts[n % shirts.size()], Color("3f4a5c"), n % 3 == 2)
				walkers.append(walker)
				break
		n += 1
		dist += 105.0

func _physics_process(delta: float) -> void:
	if not active or finished:
		return
	for crate in crates:
		if is_instance_valid(crate) and not crate.smashed:
			var gap: Vector3 = vehicle.position - crate.position
			if Vector2(gap.x, gap.z).length() < 2.4 and absf(vehicle.speed) > 2.0:
				var heading := Vector3(-gap.x, 0, -gap.z).normalized()
				crate.smash(heading + Vector3(-vehicle.global_transform.basis.z) * 0.5)
				smashed_crates += 1
				crate_smashed.emit(smashed_crates)
				if smashed_crates == 5:
					story_event.emit("crates_5")
				elif smashed_crates == 20:
					story_event.emit("crates_20")
	for bill in bills:
		var distance: Vector3 = vehicle.position - bill.position
		if not bill.collected and Vector2(distance.x, distance.z).length() < 2.6 and absf(distance.y) < 3.0:
			bill.collect()
			collected_bills += 1
			money_cents += bill.value
			bill_collected.emit(bill.value)
			story_event.emit("bill_first")
			check_half()
	for coin in coins:
		var gap: Vector3 = vehicle.position - coin.position
		if not coin.collected and Vector2(gap.x, gap.z).length() < 2.3 and absf(gap.y) < 3.0:
			coin.collect()
			collected_coins += 1
			money_cents += COIN_CENTS
			coin_collected.emit(collected_coins)
			check_half()
			if collected_coins == 15:
				story_event.emit("coins_15")
			elif collected_coins == 50:
				story_event.emit("coins_50")
	for star in stars:
		var offset: Vector3 = vehicle.position - star.position
		if not star.collected and Vector2(offset.x, offset.z).length() < 2.4:
			star.collect()
			collected_stars += 1
			star_collected.emit(collected_stars)
	# Il cerchio finale vale anche se si salta una tappa di guida, ma mai prima del semaforo verde e delle soste.
	var final_offset := vehicle.position - points[points.size() - 1]
	var mandatory_done: bool = bool(traffic_light.released) and completed_stops.size() >= stops.size()
	if mandatory_done and stage < points.size() - 1 and Vector2(final_offset.x, final_offset.z).length() < 5.0:
		stage = points.size() - 1
		changed.emit()
		story_event.emit("arrival")
	if stage == traffic_index and not traffic_light.released:
		if not traffic_said:
			traffic_said = true
			story_event.emit("traffic")
		if stopped_near_target():
			stop_time += delta
			if stop_time >= 1.0:
				traffic_light.release()
				stop_time = 0
				story_event.emit("green")
		else:
			stop_time = 0
		return
	if stage in stops and not stage in completed_stops:
		if stopped_near_target():
			stop_time += delta
			if stop_time >= 1.0:
				completed_stops.append(stage)
				stop_time = 0
				story_event.emit("parking")
		else:
			stop_time = 0
		return
	var previous := stage
	super._physics_process(delta)
	if stage != previous:
		if stage >= midway_index:
			story_event.emit("midway")
		if stage == points.size()-1:
			story_event.emit("arrival")

func check_half() -> void:
	if not half_said and money_ratio() >= 0.5:
		half_said = true
		story_event.emit("money_half")

func stopped_near_target() -> bool:
	var offset := vehicle.position - destination()
	return Vector2(offset.x, offset.z).length() < 5 and absf(vehicle.speed) < 0.4

func instructions() -> String:
	var final_gap := vehicle.position - points[points.size() - 1]
	if Vector2(final_gap.x, final_gap.z).length() < 8.0:
		if completed_stops.size() < stops.size():
			return "Prima completa tutte le soste (%d / %d)!" % [completed_stops.size(), stops.size()]
		if not traffic_light.released:
			return "Prima fermati al semaforo rosso per un secondo!"
	if stage == traffic_index and not traffic_light.released:
		if stop_time > 0.0:
			return "ROSSO · Rimani fermo... %d%%" % mini(100, roundi(stop_time * 100.0))
		return "ROSSO · Fermati al punto guida per un secondo"
	if stage in stops and not stage in completed_stops:
		if stop_time > 0.0:
			return "SOSTA %d / 3 · Rimani fermo... %d%%" % [completed_stops.size() + 1, mini(100, roundi(stop_time * 100.0))]
		return "SOSTA %d / 3 · Fermati nel punto guida" % (completed_stops.size() + 1)
	if stage == points.size() - 1:
		if parking_time > 0.0:
			return "Sosta finale · Rimani fermo... %d%%" % mini(100, roundi(parking_time * 100.0))
		return "Sosta finale · Fermati nel cerchio azzurro"
	return super.instructions()
