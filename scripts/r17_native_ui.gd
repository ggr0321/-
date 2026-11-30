extends Control

var host
var pending: Array = []
var scheduled := false
var counts: Dictionary = {}
var style_cache: Dictionary = {}

func flat_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var st=StyleBoxFlat.new()
	st.bg_color=fill
	st.border_color=edge
	st.set_border_width_all(3)
	st.set_corner_radius_all(0)
	st.content_margin_left=9
	st.content_margin_right=9
	return st

func pixel_style(key: String) -> StyleBoxTexture:
	var st=StyleBoxTexture.new()
	st.texture=host.tex["r18_ui_"+key]
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		st.set_texture_margin(side,24.0)
		st.set_content_margin(side,6.0)
	return st

func setup_style(b: Button, info: Dictionary):
	var primary=info.id=="start" or (info.id in ["new","tutorial_start","training_claim"] and info.highlight)
	var summon=info.id=="summon_random"
	var danger=info.id in ["unlink_pick","unlink"]
	var special=info.highlight and not primary and not summon and not danger
	var kind="primary" if primary else ("summon" if summon else ("danger" if danger else ("selected" if special else "button")))
	if not style_cache.has(kind):
		style_cache[kind]=[pixel_style(kind),pixel_style(kind if primary else "hover"),pixel_style(kind if primary else "selected")]
	if not style_cache.has("disabled"): style_cache["disabled"]=pixel_style("disabled")
	var styles=style_cache[kind]
	for i in range(3): b.add_theme_stylebox_override(["normal","hover","pressed"][i],styles[i])
	b.add_theme_stylebox_override("disabled",style_cache["disabled"])
	b.add_theme_color_override("font_color",Color("231a12") if primary else Color("fff5e1"))
	b.add_theme_color_override("font_hover_color",Color("231a12") if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color",Color("231a12") if primary else Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("8895a4"))
	b.focus_mode=Control.FOCUS_NONE
	if host != null: b.add_theme_font_override("font",host.font)


func begin_frame() -> void:
	pending.clear()
	counts.clear()

func record(kind: String, scope: String, rect: Rect2, info: Dictionary) -> void:
	var key = "%s_%s_%d_%d" % [scope, kind, roundi(rect.position.x), roundi(rect.position.y)]
	if kind == "button": key += "_" + str(info.id)
	if kind == "label": key = scope + "_label"
	var count = int(counts.get(key,0))
	counts[key] = count + 1
	var unique = key if count==0 else key+"_"+str(count)
	pending.append({"key":unique,"kind":kind,"scope":scope,"rect":rect,"info":info})

func finish_frame() -> void:
	if not scheduled:
		scheduled = true
		call_deferred("_apply")

func _dispatch_control(b: Button) -> void:
	if host != null and b.visible and not b.disabled:
		host.dispatch(b.get_meta("action_id"),b.get_meta("payload") if b.has_meta("payload") else null)

func _apply() -> void:
	scheduled = false
	var seen := {}
	for index in range(pending.size()):
		var q = pending[index]
		var info = q.info
		var group = get_node_or_null(q.scope)
		if group == null: group = $Popup
		var node = group.get_node_or_null(q.key)
		if node == null:
			match q.kind:
				"button": node = Button.new()
				"label": node = Label.new()
				"image": node = TextureRect.new()
				_: continue
			node.name = q.key
			group.add_child(node)
			node.position = q.rect.position
			node.size = q.rect.size
			node.mouse_filter = Control.MOUSE_FILTER_STOP if q.kind == "button" else Control.MOUSE_FILTER_IGNORE
		if q.kind == "button":
			var b = node as Button
			if not b.has_meta("wired"):
				b.pressed.connect(_dispatch_control.bind(b))
				b.set_meta("wired",true)
			b.set_meta("action_id",info.id)
			b.set_meta("payload",info.payload)
			b.disabled = not info.active
			b.text = str(b.get_meta("custom_text",info.label)) + ("\n" + str(info.sub) if info.sub != "" else "")
			b.theme_type_variation = &"PrimaryButton" if info.id == "start" else (&"SummonButton" if info.id == "summon_random" else (&"MythicButton" if info.id == "fusion" else &"Button"))
			b.add_theme_font_size_override("font_size",mini(24 if info.id in ["start","summon_random","reserve","link","move","unit_growth"] else 20,maxi(12,int(b.size.y/(3.1 if info.sub != "" else 1.8)))))
			b.clip_text = true
			var icon_key={"summon_random":"dice","reserve":"chest","start":"swords","settings":"settings","more":"settings"}.get(str(info.id),"")
			b.icon=host.tex.get("r36_icon_"+icon_key) if host!=null and icon_key!="" and b.size.x>=110 else null
			b.expand_icon=true
			b.add_theme_constant_override("icon_max_width",38)
			b.modulate = Color.WHITE
			setup_style(b,info)
		elif q.kind == "label":
			var l = node as Label
			l.text = str(l.get_meta("custom_text",info.text))
			l.add_theme_font_override("font",info.font)
			l.add_theme_font_size_override("font_size",info.fs)
			l.add_theme_color_override("font_color",info.color)
			l.clip_text = true
			l.position = q.rect.position
			l.size = q.rect.size
		elif q.kind == "image":
			var t = node as TextureRect
			t.texture = info.texture
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.modulate = info.tint
		node.visible = true
		node.set_meta("last_seen",Time.get_ticks_msec())
		if q.kind != "button": node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seen[str(group.name)+"/"+q.key] = true
	for group in get_children():
		for node in group.get_children():
			if node is Control and not seen.has(str(group.name)+"/"+str(node.name)):
				node.visible = false
				if Time.get_ticks_msec()-int(node.get_meta("last_seen",Time.get_ticks_msec()))>3000: node.queue_free()
