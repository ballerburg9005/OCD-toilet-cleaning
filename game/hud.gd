extends CanvasLayer

signal action(id: String)
var root: Control
var overlay: PanelContainer
var title_label: Label
var body_label: Label
var buttons: VBoxContainer
var top: VBoxContainer
var status: Label
var score: Label
var detail: Label
var bar: ProgressBar
var objective: Label
var tool: Label
var hint: Label
var toast: Label
var fluid: Label
var key_guide: Label
var cross: Label
var modal_open := false
var lens: ColorRect
var lens_mat: ShaderMaterial

func _ready() -> void:
    root=Control.new()
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    lens=ColorRect.new();root.add_child(lens);lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
    lens_mat=ShaderMaterial.new();lens_mat.shader=preload("res://game/lens.gdshader");lens.material=lens_mat;lens.hide()
    var top_panel := _panel(Color(0.026,0.046,0.052,0.88))
    root.add_child(top_panel)
    top_panel.position=Vector2(24,22)
    top_panel.custom_minimum_size=Vector2(318,0)
    top=VBoxContainer.new()
    top.add_theme_constant_override("separation",7)
    top_panel.add_child(top)
    status=_label("DOMESTIC AUDIT",13,Color("#a6c4bd")); top.add_child(status)
    score=_label("0%",44,Color("#eaf5e9")); top.add_child(score)
    bar=ProgressBar.new(); bar.max_value=100.0; bar.show_percentage=false; bar.custom_minimum_size=Vector2(0,6); top.add_child(bar)
    var fill := StyleBoxFlat.new(); fill.bg_color=Color("#9be2bc"); fill.set_corner_radius_all(3); bar.add_theme_stylebox_override("fill",fill)
    var back := StyleBoxFlat.new(); back.bg_color=Color("#253a3a"); back.set_corner_radius_all(3); bar.add_theme_stylebox_override("background",back)
    detail=_label("",14,Color("#bdceca")); top.add_child(detail)
    objective=_label("",14,Color("#f6ce83")); objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; objective.custom_minimum_size.x=285; top.add_child(objective)
    fluid=_label("",11,Color("#88a8ab")); top.add_child(fluid)

    var bottom := _panel(Color(0.026,0.046,0.052,0.90))
    root.add_child(bottom)
    bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    bottom.position.x=24
    bottom.offset_bottom=-22
    bottom.offset_top=-126
    bottom.custom_minimum_size=Vector2(380,0)
    var stack := VBoxContainer.new(); bottom.add_child(stack)
    tool=_label("01 / MICROFIBRE CLOTH",18,Color("#f0eee3")); stack.add_child(tool)
    hint=_label("",13,Color("#c1d9d4")); hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; hint.custom_minimum_size.x=365; stack.add_child(hint)
    key_guide = _label("WASD move  ·  C crouch  ·  RMB focus  ·  TAB catalogue  ·  R inspect",11,Color("#9ab6b4")); stack.add_child(key_guide)

    cross=_label("+",25,Color(1,1,1,0.9))
    root.add_child(cross)
    cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    cross.position-=Vector2(9,17)
    toast=_label("",17,Color("#ffe6a9")); toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    root.add_child(toast)
    toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    toast.offset_left=-360; toast.offset_right=360
    toast.offset_top=28; toast.offset_bottom=92
    toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

    overlay=_panel(Color(0.035,0.052,0.064,0.98))
    root.add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    overlay.offset_left=-330; overlay.offset_right=330; overlay.offset_top=-250; overlay.offset_bottom=250
    overlay.custom_minimum_size=Vector2(660,0)
    var contents := VBoxContainer.new(); contents.add_theme_constant_override("separation",14); overlay.add_child(contents)
    title_label=_label("",27,Color("#e7f2e7")); contents.add_child(title_label)
    body_label=_label("",17,Color("#b9cdca")); body_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    contents.add_child(body_label)
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size.y=180; scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL; contents.add_child(scroll)
    buttons=VBoxContainer.new(); buttons.size_flags_horizontal=Control.SIZE_EXPAND_FILL; buttons.add_theme_constant_override("separation",7); scroll.add_child(buttons)
    overlay.hide()

func _panel(c: Color) -> PanelContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new(); style.bg_color=c; style.set_corner_radius_all(8)
    style.border_color=Color(0.36,0.54,0.51,0.55); style.set_border_width_all(1)
    style.content_margin_left=18; style.content_margin_right=18; style.content_margin_top=14; style.content_margin_bottom=14
    panel.add_theme_stylebox_override("panel",style)
    panel.mouse_filter=Control.MOUSE_FILTER_STOP
    return panel

func _label(t: String,font_size: int,color: Color) -> Label:
    var label := Label.new(); label.text=t; label.add_theme_font_size_override("font_size",font_size); label.add_theme_color_override("font_color",color); label.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return label

func set_realm_filter(kind: String) -> void:
    lens.visible=kind!=""
    lens_mat.set_shader_parameter("mode",1 if kind=="micro" else (2 if kind=="gnome" else (3 if kind=="stellar" else 0)))

func update_house(state,objective_text: String, fluid_text: String) -> void:
    key_guide.text="WASD move  ·  C crouch  ·  RMB focus  ·  TAB catalogue  ·  R inspect"
    status.text="DAY %02d   /   HOUSEHOLD AUDIT    €%d" % [state.day,state.wallet]
    score.text=state.score_text()
    bar.value=state.score()
    detail.text="Husband  %d    Marriage  %d\nNeighbour  %d    Morale  %d\nOutstanding traces  %d" % [roundi(state.husband),roundi(state.marriage),roundi(state.neighbour),roundi(state.morale),state.remaining_count()+state.micro_count]
    objective.text=objective_text
    fluid.text=fluid_text

func update_realm(name: String,health: int,enemies: int,description: String) -> void:
    key_guide.text="WASD move  ·  LMB cast  ·  E speak  ·  ESC pause"
    status.text=name.to_upper()+"  /  SANITY EXCURSION"
    score.text="%d HP" % health
    bar.value=health
    detail.text="Remaining dissenters  %d" % enemies
    objective.text=description
    fluid.text="Dimensional travel does not count as a break."

func show_modal(title: String,body: String,items: Array) -> void:
    modal_open=true
    title_label.text=title
    body_label.text=body
    for child in buttons.get_children():
        buttons.remove_child(child); child.queue_free()
    for entry in items:
        var button := Button.new()
        button.text=str(entry.get("text","Continue"))
        button.alignment=HORIZONTAL_ALIGNMENT_LEFT
        button.custom_minimum_size.y=42
        button.disabled=bool(entry.get("disabled",false))
        button.add_theme_font_size_override("font_size",15)
        var id: String=str(entry.get("id","close"))
        button.pressed.connect(func():action.emit(id))
        buttons.add_child(button)
    overlay.show()
    cross.hide()
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func close_modal() -> void:
    modal_open=false
    overlay.hide()
    cross.show()
    Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
