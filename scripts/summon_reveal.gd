extends RefCounted

const DURATION := 2.4
const CARD := Rect2(479, 124, 642, 190)
const PORTRAIT_CENTER := Vector2(599, 218)
var recipe := ""
var ascended := false
var lesson := false
var started_at := -DURATION

func show(hero_recipe: String, is_ascended: bool, is_lesson: bool, now: float) -> void:
	recipe = hero_recipe
	ascended = is_ascended
	lesson = is_lesson
	started_at = now

func clear() -> void:
	recipe = ""

func active(now: float) -> bool:
	return recipe != "" and now >= started_at and now < started_at + DURATION

func draw_card(host) -> void:
	if not active(host.time):
		return
	var progress: float = (host.time - started_at) / DURATION
	var record: Dictionary = host.R37Mythic.RECIPES[recipe]
	var tint: Color = host.GOLD if ascended else Color(record.color)
	var suffix := "_asc" if ascended else "_myth"
	var rank = host.loc("초월", "TRANSCENDENT") if ascended else host.loc("신화", "MYTHIC")
	var message = host.loc("소환 비용 · 40 G", "Summon cost · 40 G")
	if lesson:
		message = host.loc("학원 체험 · 전장에 배치", "Academy lesson · deployed")
	elif host.action == "deploy":
		message = host.loc("빈 칸을 선택해 배치", "Choose an empty cell to deploy")
	host.focus_panel(CARD)
	host.draw_rect(Rect2(CARD.position + Vector2(8, 17), Vector2(3, CARD.size.y - 34)), tint)
	var portrait := Rect2(PORTRAIT_CENTER - Vector2(109, 85), Vector2(218, 170))
	if not host.reduced_fx:
		var emergence := smoothstep(0.10, 0.38, progress)
		var phase := smoothstep(0.0, 0.24, progress)
		var radius := lerpf(22, 78, phase)
		host.draw_arc(PORTRAIT_CENTER, radius, progress*3, progress*3+TAU*0.90, 48, Color(tint, 0.8), 2)
		if ascended:
			host.draw_arc(PORTRAIT_CENTER, radius+6, -progress*4, -progress*4+TAU*0.92, 48, host.GOLD, 2)
		for i in range(8 if ascended else 5):
			var angle := TAU*i/(8.0 if ascended else 5.0) + progress*(1.3 if ascended else -1.3)
			var point := PORTRAIT_CENTER + Vector2.from_angle(angle)*radius
			host.draw_rect(Rect2(point.round() - Vector2(2, 2), Vector2(4, 4)), tint)
		var sigil := "fx_" + ("relic_" if ascended else "mythic_") + recipe
		host.image_fit(sigil, portrait.grow(-5), Color(1, 1, 1, 0.9*(1.0-progress)))
		portrait.position.y += (1.0 - emergence)*14.0
		host.image_fit("r37_cutin_" + recipe + suffix, portrait, Color(1, 1, 1, emergence))
	else:
		host.image_fit("r37_cutin_" + recipe + suffix, portrait)
	host.txt(rank, 716, 164, 18, tint, 374)
	host.txt(record.name, 716, 206, 32, host.IVORY, 374)
	host.txt(host.g.progression.weapons[recipe].name if ascended else record.skill, 716, 237, 20, tint, 374)
	host.draw_line(Vector2(716, 251), Vector2(1091, 251), Color(tint, 0.45))
	host.txt(message, 716, 281, 17, host.MUTED, 374)
