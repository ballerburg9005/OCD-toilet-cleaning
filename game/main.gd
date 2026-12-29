extends Node3D
## Persistent bathroom; the other worlds are excursions. Scene content is
## staged from the original user's glTF. No alternate bathroom is generated.
const State = preload("res://game/state.gd")
const Story = preload("res://game/story.gd")
const Player = preload("res://game/player.gd")
const HUD = preload("res://game/hud.gd")
const Fluid = preload("res://fluid/fluid.gd")
const Realm = preload("res://game/realm.gd")
const Sounds = preload("res://game/sounds.gd")
const MODEL := "res://assets/room/bathroom.gltf"
const FLOOR := -1.635
const UV_COLOR := Color("#a87cff")

var state=State.new()
var story=Story.new()
var player: CharacterBody3D
var hud: CanvasLayer
var room: Node3D
var model: Node3D
var lid_pivot: Node3D
var lid_open := true
var fluid: Node3D
var env: Environment
var realm: Node3D
var room_lights: Array[OmniLight3D]=[]
var stain_nodes: Dictionary={}
var stain_textures: Dictionary={}
var bowl: PackedFloat32Array
var tool_id := "cloth"
var uv_on := false
var uv_spot: SpotLight3D
var uv_wand: Node3D
var hints := false
var gnome_hole: Node3D
var gnome_figure: Node3D
var handheld: Node3D
var fume_light: OmniLight3D
var fume_time := 0.0
var haunt_lock := 0.0
var vapour: GPUParticles3D
var sounds: Node
var death_tableau: Node3D
var toast_time := 0.0
var hud_tick := 0.0
var rng := RandomNumberGenerator.new()
var dialogue_queue: Array=[]
var puzzle_steps: Array[String]=[]
var puzzle_def: Dictionary={}
var interactions: Array=[]
var puzzle_defs: Dictionary={}
var rituals: Array=[]
var choice_options: Array=[]
var flush_sequence: Array[String]=[]
var modal_kind := ""
var last_report: Dictionary={}
var inspecting := false
var seated := false
var room_position := Vector3(0.12,FLOOR+0.03,-0.36)
var room_rotation := 0.0
var room_pitch := -0.28
var scene_ready := false

func _ready() -> void:
    rng.randomize()
    interactions=JSON.parse_string(FileAccess.get_file_as_string("res://content/interactions.json"))
    puzzle_defs=JSON.parse_string(FileAccess.get_file_as_string("res://content/puzzles.json"))
    rituals=JSON.parse_string(FileAccess.get_file_as_string("res://content/rituals.json"))
    _make_environment()
    hud=HUD.new(); add_child(hud); hud.action.connect(_action)
    if not ResourceLoader.exists(MODEL):
        _modal("ORIGINAL BATHROOM NOT STAGED","Run tools/prepare_assets.py with the old project directory. The supplied 3D model is required.",[{"id":"quit","text":"Exit"}],"missing")
        return
    room=Node3D.new(); room.name="OriginalBathroom"; add_child(room)
    var packed := load(MODEL) as PackedScene
    if packed==null:
        _modal("ROOM IMPORT FAILED","Open the project in Godot 4.4 or newer once to import the original glTF.",[{"id":"quit","text":"Exit"}],"missing")
        return
    model=packed.instantiate(); room.add_child(model)
    _rig_lid()
    sounds=Sounds.new();room.add_child(sounds)
    _make_room_collision()
    _lights()
    gnome_hole=_make_hole()
    player=Player.new(); player.name="FirstPerson"; add_child(player)
    player.global_position=room_position
    player.face(Vector3(-0.4,-1.05,-1.10))
    fluid=Fluid.new()
    if "--fluid-ultra" in OS.get_cmdline_user_args(): fluid.quality=2
    if "--fluid-balanced" in OS.get_cmdline_user_args(): fluid.quality=0
    room.add_child(fluid)
    fluid.status_changed.connect(func(_message):_refresh_hud())
    if FileAccess.file_exists("res://assets/room/bowl_height.bin"):
        bowl=FileAccess.get_file_as_bytes("res://assets/room/bowl_height.bin").to_float32_array()
    if not "--new-game" in OS.get_cmdline_user_args(): state.load_save()
    _apply_upgrades()
    _make_handheld()
    _make_uv_lamp()
    scene_ready=true
    _begin_day()
    Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
    _event("start")
    _refresh_hud()
    if OS.get_cmdline_user_args().has("--smoke"):
        print("[smoke] room loaded: ",model.get_child_count()," children; day ",state.day,"; stains ",state.stains.size(),"; fluid ",fluid.particles)
        get_tree().create_timer(1.0).timeout.connect(func():get_tree().quit())

func _make_environment() -> void:
    var world := WorldEnvironment.new()
    env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("#101722")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("#dbe9e5")
    env.ambient_light_energy=0.27
    env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    env.ssao_enabled=true
    env.ssao_radius=0.24
    env.ssr_enabled=true
    world.environment=env
    add_child(world)

func _lights() -> void:
    for z in [-1.12,0.0,1.12]:
        var l:=OmniLight3D.new()
        l.position=Vector3(0.12,1.50,z); l.light_color=Color("#fff1da"); l.light_energy=0.82
        l.omni_range=3.0; l.shadow_enabled=true; room.add_child(l); room_lights.append(l)
    fume_light=OmniLight3D.new(); fume_light.position=Vector3(-0.3,-0.9,-1.02)
    fume_light.light_color=Color("#8f32d6"); fume_light.omni_range=2.8; fume_light.light_energy=0.0; room.add_child(fume_light)
    if RenderingServer.get_rendering_device()!=null:_make_vapour()

func _wall(pos: Vector3,dim: Vector3) -> void:
    var body:=StaticBody3D.new(); var col:=CollisionShape3D.new(); var shape:=BoxShape3D.new()
    body.position=pos; shape.size=dim; col.shape=shape; body.add_child(col); room.add_child(body)

func _make_vapour() -> void:
    vapour=GPUParticles3D.new();vapour.position=Vector3(-0.39,-1.05,-1.11)
    vapour.amount=70;vapour.lifetime=2.4;vapour.emitting=false
    var p:=ParticleProcessMaterial.new();p.direction=Vector3.UP;p.spread=50
    p.initial_velocity_min=0.12;p.initial_velocity_max=0.35;p.gravity=Vector3(0,0.09,0)
    p.scale_min=0.35;p.scale_max=1.5;vapour.process_material=p
    var q:=QuadMesh.new();q.size=Vector2(0.22,0.22)
    var mat:=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color=Color(0.69,0.40,0.95,0.20);mat.albedo_texture=_stain_texture("trace")
    q.material=mat;vapour.draw_pass_1=q;room.add_child(vapour)

func _start_haunt(duration: float) -> void:
    fume_time=duration;haunt_lock=minf(3.2,duration)
    player.forced_crouch=true
    if vapour!=null:vapour.emitting=true
    sounds.play_effect("odd")
    _toast("The floor moves closer. The room sounds very large.")

func _end_haunt() -> void:
    haunt_lock=0.0
    player.forced_crouch=false
    if not dialogue_queue.is_empty() and not hud.modal_open:_dialogue()

func _apply_upgrades() -> void:
    player.magnified=state.has("magnifier")
    if state.has("upgrade"):
        var ceramic:=model.find_child("uploads_files_4217571_Vonia",true,false) as MeshInstance3D
        if ceramic!=null and ceramic.mesh!=null:
            for i in ceramic.mesh.get_surface_count():
                var original:=ceramic.mesh.surface_get_material(i) as StandardMaterial3D
                if original!=null and "wckeramika_" in original.resource_name.to_lower():
                    var premium:=original.duplicate() as StandardMaterial3D
                    premium.albedo_color=Color("#fff5db");premium.roughness=0.13
                    ceramic.set_surface_override_material(i,premium)

func _rig_lid() -> void:
    var lid:=model.find_child("toilet_lid",true,false) as Node3D
    if lid==null:
        push_warning("Staged glTF has no hinged lid; rerun prepare_assets.py")
        return
    lid_pivot=Node3D.new();lid_pivot.name="OriginalToiletLidHinge";room.add_child(lid_pivot)
    lid_pivot.position=Vector3(-0.74,-1.007,-1.105)
    lid.reparent(lid_pivot,true)
    lid_pivot.rotation.z=deg_to_rad(93.0)

func _toggle_lid() -> void:
    if lid_pivot==null:return
    lid_open=not lid_open
    var tween:=create_tween()
    tween.tween_property(lid_pivot,"rotation:z",deg_to_rad(93.0) if lid_open else 0.0,0.42).set_trans(Tween.TRANS_SINE)
    _toast("Lid "+("open." if lid_open else "closed."))

func _make_room_collision() -> void:
    # Very low-cost walking proxies; original high-poly meshes remain visible.
    _wall(Vector3(-0.05,FLOOR-0.10,-0.03),Vector3(2.0,0.20,3.55))
    _wall(Vector3(-1.06,0.0,0),Vector3(0.11,3.4,3.55))
    _wall(Vector3(0.955,0.0,0),Vector3(0.1,3.4,3.55))
    _wall(Vector3(0,0.0,-1.77),Vector3(2.0,3.4,0.11))
    _wall(Vector3(0,0.0,1.71),Vector3(2.0,3.4,0.11))
    _wall(Vector3(-0.46,-1.32,-1.105),Vector3(0.77,0.64,0.54))
    _wall(Vector3(0.65,-1.05,-1.24),Vector3(0.54,1.15,0.94))
    _wall(Vector3(0.0,-1.24,1.19),Vector3(1.88,0.8,0.94))

func _make_hole() -> Node3D:
    var node:=Node3D.new(); node.position=Vector3(-0.983,FLOOR+0.092,0.34); room.add_child(node)
    var m:=MeshInstance3D.new(); var s:=SphereMesh.new(); s.radius=0.5; s.height=1.0
    m.mesh=s; m.scale=Vector3(0.017,0.20,0.15); m.material_override=_material(Color("#040408")); node.add_child(m)
    var sign_label:=Label3D.new(); sign_label.text="E"; sign_label.font_size=28; sign_label.pixel_size=0.0025
    sign_label.position=Vector3(0.025,0.14,0); sign_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; sign_label.modulate=Color("#e6bcff"); node.add_child(sign_label)
    node.hide()
    return node

func _material(c: Color,glow := false) -> StandardMaterial3D:
    var m:=StandardMaterial3D.new(); m.albedo_color=c; m.roughness=0.7
    if glow:
        m.emission_enabled=true; m.emission=c; m.emission_energy_multiplier=1.1
    return m

func _prop_sphere(parent: Node3D,p: Vector3,scale_: Vector3,c: Color,glow := false) -> MeshInstance3D:
    var n:=MeshInstance3D.new(); var mesh:=SphereMesh.new(); mesh.radius=0.5; mesh.height=1.0; mesh.radial_segments=16; mesh.rings=8; n.mesh=mesh
    n.position=p; n.scale=scale_; n.material_override=_material(c,glow); parent.add_child(n); return n

func _prop_box(parent: Node3D,p: Vector3,dim: Vector3,c: Color,glow := false) -> MeshInstance3D:
    var n:=MeshInstance3D.new(); var b:=BoxMesh.new(); b.size=dim; n.mesh=b; n.position=p; n.material_override=_material(c,glow)
    parent.add_child(n); return n

func _make_handheld() -> void:
    if handheld!=null: handheld.queue_free()
    handheld=Node3D.new(); player.camera.add_child(handheld)
    handheld.position=Vector3(0.21,-0.2,-0.40)
    handheld.rotation=Vector3(-0.30,-0.12,-0.22)
    match tool_id:
        "brush":
            _prop_box(handheld,Vector3(0,-0.03,0.04),Vector3(0.026,0.026,0.27),Color("#dbdad3"))
            _prop_sphere(handheld,Vector3(0,0.0,-0.11),Vector3(0.12,0.10,0.14),Color("#9ab7a8"))
            for i in 12:
                var a:=float(i)*TAU/12
                _prop_box(handheld,Vector3(cos(a)*0.051,sin(a)*0.045,-0.12),Vector3(0.018,0.022,0.11),Color("#d0d6c6"))
        "precision":
            _prop_box(handheld,Vector3(0,0,0.04),Vector3(0.016,0.018,0.26),Color("#8acbbd"))
            _prop_box(handheld,Vector3(0,0,-0.10),Vector3(0.026,0.018,0.07),Color("#3a8b7b"))
            for i in 8:_prop_box(handheld,Vector3(0,0.018,-0.126+0.008*i),Vector3(0.019,0.023,0.004),Color.WHITE)
        "agent":
            _prop_box(handheld,Vector3.ZERO,Vector3(0.10,0.20,0.085),Color("#ae73b7"))
            _prop_box(handheld,Vector3(0,0.115,-0.015),Vector3(0.07,0.045,0.10),Color("#33343c"))
        "cosmic_polish":
            _prop_sphere(handheld,Vector3.ZERO,Vector3(0.12,0.15,0.12),Color("#85c7ff"),true)
        "uv":
            _prop_box(handheld,Vector3.ZERO,Vector3(0.055,0.075,0.24),Color("#32284b"))
            _prop_box(handheld,Vector3(0,0,-0.127),Vector3(0.065,0.08,0.018),UV_COLOR,true)
        _:
            var sponge:=_prop_box(handheld,Vector3.ZERO,Vector3(0.14,0.051,0.13),Color("#dcbc6c"))
            _prop_box(sponge,Vector3(0,0.027,0),Vector3(0.14,0.012,0.13),Color("#648e74"))

func _begin_day() -> void:
    for id in stain_nodes: stain_nodes[id].queue_free()
    stain_nodes.clear()
    state.begin_day()
    rng.seed=2891+state.day*7919
    var ordinary:=12+mini(10,state.day*2)
    if state.has("upgrade"): ordinary-=5
    for i in ordinary: _spawn_stain("rust" if i%5==0 else "ordinary",i)
    if state.flagged("gnomes_seen"):gnome_hole.show()
    if state.has("uv"):
        _add_contamination("trace",5+state.day)
        gnome_hole.show()
    if state.has("microscope"): state.add_micro(4+mini(7,state.day))
    uv_on=false
    _set_uv(false)
    _event("morning")
    _refresh_hud()

func _bowl_height(x: float,z: float) -> float:
    if bowl.size()!=192*192: return -1.033
    var ix:=clampi(int((x+0.75)/0.695*192),0,191); var iz:=clampi(int((z+1.378)/0.543*192),0,191)
    return bowl[iz*192+ix]

func _location(i: int) -> Dictionary:
    # Pick actual modeled surfaces, not screen coordinates. In addition to
    # floor/counter/flush panel, the bowl is located by its baked geometry.
    var pos:=Vector3.ZERO; var normal:=Vector3.UP
    match i%4:
        0:
            pos=Vector3(rng.randf_range(-0.42,0.29),FLOOR+0.004,rng.randf_range(-0.72,0.67))
        1:
            var a:=rng.randf_range(0,TAU)
            var x:=-0.41+0.285*cos(a); var z:=-1.105+0.212*sin(a)
            var y:=_bowl_height(x,z)
            # Avoid the exterior (the bake uses -1.0 as an exterior sentinel).
            var tries:=0
            while (y>=-1.012 or y< -1.235) and tries<30:
                a=rng.randf_range(0,TAU)
                x=-0.41+rng.randf_range(0.19,0.29)*cos(a);z=-1.105+rng.randf_range(0.14,0.22)*sin(a)
                y=_bowl_height(x,z);tries+=1
            if y>=-1.012 or y< -1.235:
                x=-0.26;z=-1.10;y=_bowl_height(x,z)
            var dx:=(_bowl_height(x+0.004,z)-_bowl_height(x-0.004,z))/0.008
            var dz:=(_bowl_height(x,z+0.004)-_bowl_height(x,z-0.004))/0.008
            normal=Vector3(-dx,1,-dz).normalized()
            pos=Vector3(x,y,z)+normal*0.008
        2:
            pos=Vector3(rng.randf_range(0.77,0.85),-0.517,rng.randf_range(-1.65,-0.89))
        _:
            pos=Vector3(-0.794,rng.randf_range(-0.18,-0.025),rng.randf_range(-1.23,-0.96))
            normal=Vector3.RIGHT
    return {"position":pos,"normal":normal}

func _spawn_stain(kind: String,index: int) -> void:
    var loc:=_location(index)
    var trace:=kind=="trace"
    var r:=rng.randf_range(0.029,0.070) if not trace else rng.randf_range(0.010,0.021)
    var weight:=0.0007 if trace else (1.45 if kind=="rust" else 1.0)
    var stain=state.add_stain(kind,loc["position"],loc["normal"],r,weight)
    var node:=MeshInstance3D.new()
    var q:=QuadMesh.new(); q.size=Vector2.ONE*r*2.0; node.mesh=q
    node.position=stain["position"]; room.add_child(node)
    var n:Vector3=stain["normal"]
    node.look_at(node.position+n,Vector3.FORWARD if absf(n.y)>0.9 else Vector3.UP)
    node.rotate_object_local(Vector3.FORWARD,rng.randf_range(0,TAU))
    var mat:=StandardMaterial3D.new()
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
    mat.roughness=0.98
    mat.albedo_texture=_stain_texture(kind)
    if trace:
        mat.emission_enabled=true;mat.emission=UV_COLOR;mat.emission_energy_multiplier=1.3
    node.material_override=mat
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.visible=not trace or uv_on
    stain_nodes[stain["id"]]=node
    var marker:=Label3D.new()
    marker.name="InspectionMarker"; marker.text="·"; marker.font_size=54; marker.pixel_size=0.0014
    marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED; marker.modulate=Color("#ffd385"); marker.no_depth_test=true
    node.add_child(marker); marker.hide()

func _stain_texture(kind: String) -> ImageTexture:
    if stain_textures.has(kind): return stain_textures[kind]
    var image:=Image.create(64,64,false,Image.FORMAT_RGBA8)
    var noise:=FastNoiseLite.new();noise.seed=1234+kind.hash();noise.frequency=0.12
    var color:=Color("#77613b")
    if kind=="rust": color=Color("#9c4b26")
    elif kind=="trace": color=Color("#ba7cff")
    for y in 64:
        for x in 64:
            var p:=Vector2((x-31.5)/31.5,(y-31.5)/31.5)
            var d:=p.length()+0.22*noise.get_noise_2d(x,y)
            var a:=clampf(1.0-d,0.0,1.0)*clampf(0.85+noise.get_noise_2d(x*2,y*2)*0.4,0.3,1.0)
            var c:=color.lightened(noise.get_noise_2d(x*1.5,y*1.5)*0.18)
            c.a=a*(0.95 if kind=="trace" else 0.82)
            image.set_pixel(x,y,c)
    var tex:=ImageTexture.create_from_image(image);stain_textures[kind]=tex;return tex

func _add_contamination(kind: String,count: int) -> void:
    if kind=="micro": state.add_micro(count)
    else:
        for i in count: _spawn_stain(kind,state.stains.size()+i)

func _target() -> int:
    var center:=get_viewport().get_visible_rect().size*0.5
    var closest:=52.0 if tool_id=="precision" else (75.0 if tool_id=="brush" else 95.0)
    var result:=-1
    for st in state.stains:
        if st["remaining"]<=0.0 or (st["kind"]=="trace" and (not uv_on or not stain_nodes[st["id"]].visible)): continue
        var pos:Vector3=st["position"]
        if not lid_open and pos.x< -0.07 and pos.z> -1.38 and pos.z< -0.83 and pos.y< -0.98:continue
        if player.camera.is_position_behind(pos): continue
        if player.camera.global_position.distance_to(pos)>2.0: continue
        var d: float=player.camera.unproject_position(pos).distance_to(center)
        if d<closest:
            closest=d;result=st["id"]
    return result

func _scrub(id: int,delta: float) -> void:
    if id<0: return
    var st=state.stains[id]
    var power:=1.0
    match tool_id:
        "brush":power=2.0 if st["kind"]=="rust" else 1.05
        "precision":power=4.5 if st["kind"]=="trace" else 1.5
        "agent":power=2.5
        "cosmic_polish":power=6.0
        "uv":power=0.45
        _:power=0.55 if st["kind"]=="rust" else 1.6
    if tool_id=="agent": _event("agent_used")
    if tool_id=="brush":
        var p: Vector3=st["position"]
        if p.x< -0.07 and p.z< -0.83 and p.z> -1.38:
            fluid.disturb(p,1.9)
    if state.clean(id,delta*power):
        sounds.scrub(tool_id)
        var node:MeshInstance3D=stain_nodes[id]
        var mat:StandardMaterial3D=node.material_override
        mat.albedo_color.a=float(st["remaining"])
        if st["remaining"]<=0.0:
            node.hide()
            _toast("Trace removed.")
            sounds.play_effect("click")
        handheld.position.y=-0.20+0.022*sin(Time.get_ticks_msec()*0.03)
        handheld.rotation.z=-0.22+0.1*sin(Time.get_ticks_msec()*0.025)

func _make_uv_lamp() -> void:
    uv_spot=SpotLight3D.new();uv_spot.position=Vector3(-0.15,-0.10,-0.04);uv_spot.light_color=UV_COLOR;uv_spot.light_energy=2.8;uv_spot.spot_range=2.5;uv_spot.spot_angle=32;player.camera.add_child(uv_spot);uv_spot.hide()
    uv_wand=Node3D.new();player.camera.add_child(uv_wand);uv_wand.position=Vector3(-0.23,-0.20,-0.42);uv_wand.rotation.z=0.15
    _prop_box(uv_wand,Vector3.ZERO,Vector3(0.055,0.065,0.23),Color("#32284b"))
    _prop_box(uv_wand,Vector3(0,0,-0.122),Vector3(0.065,0.075,0.017),UV_COLOR,true)
    uv_wand.hide()

func _trace_scan() -> void:
    if realm!=null or player==null:return
    for st in state.stains:
        if st["kind"]!="trace" or not stain_nodes.has(st["id"]):continue
        var node:MeshInstance3D=stain_nodes[st["id"]]
        var direction:Vector3=st["position"]-player.camera.global_position
        var illuminated:bool=direction.length()<2.5 and direction.normalized().dot(-player.camera.global_basis.z)>0.80
        node.visible=uv_on and st["remaining"]>0.0 and illuminated

func _set_uv(enable: bool) -> void:
    uv_on=enable and state.has("uv")
    if uv_spot!=null:uv_spot.visible=uv_on and realm==null
    if uv_wand!=null:uv_wand.visible=uv_on and realm==null
    for l in room_lights:
        l.light_color=Color("#c8b9db") if uv_on else Color("#fff1da")
        l.light_energy=0.25 if uv_on else 0.82
    _trace_scan()
    if uv_on:_toast("Violet Verdict: sweep its beam across the room.")

func _event(name: String,context: Dictionary={}) -> void:
    _execute_actions(story.actions(name,state,context))

func _execute_actions(actions: Array) -> void:
    for action in actions:
        match action["op"]:
            "set_flag":state.flags[action["key"]]=action.get("value",true)
            "grant":state.inventory[action["item"]]=true
            "funds":state.wallet+=int(action["amount"])
            "dialogue","choice":dialogue_queue.append(action)
            "haunt":_start_haunt(float(action.get("duration",6)))
            "spawn_gnome":_spawn_gnome()
            "puzzle":_puzzle(action.get("id","shrink"))
            "realm":_enter_realm(action["id"])
            "shift_objects":_shift_objects()
            "contamination":_add_contamination(action["kind"],int(action["count"]))
            "toast":_toast(action["text"])
            "embody":_embody(action["target"])
            "clear_micro":state.micro_count=0
            "prop_move":_move_object(action)
            _:push_warning("Unknown story action: "+str(action["op"]))
    if not dialogue_queue.is_empty() and not hud.modal_open and not inspecting and haunt_lock<=0: _dialogue()

func _spawn_gnome() -> void:
    gnome_hole.show()
    gnome_figure=Node3D.new(); room.add_child(gnome_figure)
    gnome_figure.position=Vector3(-0.1,FLOOR,0.49)
    _prop_sphere(gnome_figure,Vector3(0,0.13,0),Vector3(0.13,0.2,0.13),Color("#377d78"))
    _prop_sphere(gnome_figure,Vector3(0,0.26,0),Vector3(0.105,0.1,0.1),Color("#ce9d79"))
    var hat:=MeshInstance3D.new();var cone:=CylinderMesh.new();cone.top_radius=0;cone.bottom_radius=0.076;cone.height=0.20;hat.mesh=cone;hat.position.y=0.39;hat.material_override=_material(Color("#ba4057"));gnome_figure.add_child(hat)
    var tween:=create_tween()
    tween.tween_property(gnome_figure,"position",Vector3(-0.96,FLOOR,0.34),2.3)
    tween.tween_property(gnome_figure,"scale",Vector3.ONE*0.05,0.7)
    tween.finished.connect(gnome_figure.queue_free)

func _move_object(action: Dictionary) -> void:
    var node:=model.find_child(str(action.get("node","")),true,false) as Node3D
    if node==null:return
    var d:Array=action.get("delta",[0,0,0])
    node.position+=Vector3(float(d[0]),float(d[1]),float(d[2]))
    node.position=node.position.clamp(Vector3.ONE*(-0.15),Vector3.ONE*0.15)
    node.rotation.y+=float(action.get("yaw",0.0))

func _shift_objects() -> void:
    for name in ["faucet_soap_dispenser","faucet_soap_tray","faucet_toothbrush_cup","faucet_toothbrush"]:
        var node:=model.find_child(name,true,false) as Node3D
        if node!=null:
            node.position.z=clampf(node.position.z+rng.randf_range(-0.026,0.026),-0.045,0.045)
            node.rotation.y=clampf(node.rotation.y+rng.randf_range(-0.11,0.11),-0.20,0.20)

func _embody(target: String) -> void:
    var p:=Vector3(0.86,0.12,-1.24) if target=="mirror" else (Vector3(-0.95,0.14,0.34) if target=="wall" else Vector3(0.80,-0.39,-1.277))
    var face:=Node3D.new();face.position=p;room.add_child(face)
    if target=="wall":face.rotation.y=PI
    face.scale=Vector3.ONE*0.04
    create_tween().tween_property(face,"scale",Vector3.ONE,1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _prop_sphere(face,Vector3.ZERO,Vector3(0.035,0.26,0.19),Color("#8eb2ba"),true)
    for z in [-0.047,0.047]:_prop_sphere(face,Vector3(-0.023,0.045,z),Vector3(0.022,0.048,0.045),Color("#222e39"),true)
    _prop_sphere(face,Vector3(-0.023,-0.05,0),Vector3(0.023,0.025,0.07),Color("#482842"))
    var lbl:=Label3D.new();lbl.text="MIRIAM" if target=="mirror" else ("NEIGHBOUR" if target=="wall" else "TOOTH");lbl.billboard=BaseMaterial3D.BILLBOARD_ENABLED;lbl.position.y=0.18;lbl.pixel_size=0.0013;face.add_child(lbl)

func _dialogue() -> void:
    if dialogue_queue.is_empty(): return
    var d=dialogue_queue.pop_front()
    if d.get("op")=="choice":
        choice_options=d.get("options",[])
        var entries:Array=[]
        for i in choice_options.size():entries.append({"id":"choice:"+str(i),"text":choice_options[i]["text"]})
        _modal(d.get("speaker","VOICE"),d.get("text",""),entries,"choice")
    else:_modal(d.get("speaker","VOICE"),d.get("text",""),[{"id":"dialogue_next","text":"Continue"}],"dialogue")

func _modal(title: String,body: String,items: Array,kind: String) -> void:
    modal_kind=kind;hud.show_modal(title,body,items)
    if player!=null:player.enabled=false
    if realm!=null:realm.set_process(false)

func _close() -> void:
    hud.close_modal();modal_kind=""
    if player!=null:player.enabled=true
    if realm!=null:realm.set_process(true)
    if not dialogue_queue.is_empty():_dialogue()

func _toast(message: String) -> void:
    hud.toast.text=message;toast_time=3.0

func _shop() -> void:
    var items: Array=[]
    for item in state.catalog:
        if item["type"]=="relic" and not state.has(item["id"]):continue
        var owned: bool=state.has(item["id"]) and item["type"]!="consumable"
        var suffix:="    OWNED" if owned else "    €%s" % item["price"]
        if state.day<int(item.get("day",1)):suffix+="  • Day %s" % item["day"]
        if item.has("flag") and not state.flagged(item["flag"]):suffix+="  • Relic required"
        items.append({"id":"buy:"+item["id"],"text":item["name"]+suffix+"\n"+item["desc"],"disabled":not state.can_buy(item["id"])})
    items.append({"id":"close","text":"Return to bathroom"})
    _modal("DOMESTIC CATALOGUE  /  €%d" % state.wallet,"Your work has been converted into purchasing power.",items,"shop")

func _inspect() -> void:
    if inspecting or realm!=null:return
    inspecting=true
    last_report=state.inspect()
    _event("inspection")
    _modal("HOUSEHOLD AUDIT  /  DAY %02d" % state.day,
        "Cleanliness: %s\nHusband satisfaction: %d / 100\nMarriage stability: %d / 100\nNeighbour impression: %d / 100\n\nAllowance issued: €%d" % [last_report["score"],roundi(last_report["husband"]),roundi(last_report["marriage"]),roundi(last_report["neighbour"]),last_report["pay"]],
        [{"id":"next_day","text":"Sign the report. Begin tomorrow."}],"report")

func _puzzle(id: String) -> void:
    puzzle_steps.clear()
    puzzle_def=puzzle_defs.get(id,{})
    if puzzle_def.is_empty():_toast("The puzzle has no definition.");return
    _modal(puzzle_def["title"],puzzle_def["prompt"],_puzzle_buttons(),"puzzle")

func _puzzle_buttons() -> Array:
    var entries:Array=[]
    for symbol in puzzle_def["symbols"]:entries.append({"id":"rune:"+symbol["token"],"text":symbol["label"]})
    entries.append({"id":"close","text":"Step away"})
    return entries

func _action(id: String) -> void:
    if id.begins_with("choice:"):
        var choice:=int(id.trim_prefix("choice:"))
        if choice>=0 and choice<choice_options.size():
            var actions:Array=choice_options[choice].get("actions",[])
            hud.close_modal();modal_kind="";player.enabled=true
            if realm!=null:realm.set_process(true)
            _execute_actions(actions);state.save()
        return
    if id.begins_with("buy:"):
        var item:=id.trim_prefix("buy:")
        if state.purchase(item):
            _toast("Purchased: "+str(state.item(item)["name"]))
            _apply_upgrades();_event("purchase",{"item":item});state.save()
        _shop();return
    if id.begins_with("rune:"):
        puzzle_steps.append(id.trim_prefix("rune:"))
        if puzzle_steps.size()==puzzle_def["solution"].size():
            if Array(puzzle_steps)==puzzle_def["solution"]:
                _close();_enter_realm(puzzle_def["realm"])
            else:
                puzzle_steps.clear();_modal(puzzle_def["title"],"The hole rejects your dimensions. Start again.",_puzzle_buttons(),"puzzle")
        else:_modal(puzzle_def["title"],"Entered: "+" / ".join(puzzle_steps),_puzzle_buttons(),"puzzle")
        return
    match id:
        "close","dialogue_next":_close()
        "quit":get_tree().quit()
        "next_day":
            state.day+=1;inspecting=false;_begin_day();state.save();_close()
        "shop":_shop()
        "new_game_confirm":
            _modal("RESET HOUSEHOLD?","This erases the current household checkpoint.",[{"id":"new_game","text":"Reset"},{"id":"close","text":"Cancel"}],"reset")
        "new_game":
            if FileAccess.file_exists(state.SAVE_PATH):DirAccess.remove_absolute(ProjectSettings.globalize_path(state.SAVE_PATH))
            get_tree().reload_current_scene()
        "wake":_return_from_realm(false)
        "return_realm":_return_from_realm(true)
        "debug_gnome":_close();_enter_realm("gnome")
        "debug_micro":_close();_enter_realm("micro")
        "debug_stellar":_close();_enter_realm("stellar")

func _flush(long: bool) -> void:
    fluid.flush(1.45 if long else 0.85);sounds.flush(long);_toast("Cistern: "+("LONG" if long else "SHORT"))
    # Flush rhythm is a fictional traversal mechanic. No movement required.
    flush_sequence.append("L" if long else "S")
    if flush_sequence.size()>12:flush_sequence.pop_front()
    for recipe in rituals:
        if recipe.get("seated",false) and not seated:continue
        if not state.flagged(recipe.get("requires","")):continue
        var seq:Array=recipe["sequence"]
        if flush_sequence.size()>=seq.size() and Array(flush_sequence.slice(-seq.size()))==seq:
            flush_sequence.clear();_event(recipe["event"]);break

func _sit() -> void:
    seated=not seated;player.seated=seated;flush_sequence.clear()
    if seated:
        player.global_position=Vector3(-0.40,-0.984,-1.105);player.face(Vector3(0.18,-0.4,-1.105))
        _toast("Seated. The cistern is listening.")
    else:
        player.global_position=Vector3(0.12,FLOOR+0.02,-0.62);player.face(Vector3(-0.41,-1.0,-1.105))

func _enter_realm(kind: String) -> void:
    if realm!=null:return
    seated=false;player.seated=false
    room_position=player.global_position;room_rotation=player.rotation.y;room_pitch=player.pitch
    room.hide();fluid.set_process(false)
    if uv_spot!=null:uv_spot.hide();uv_wand.hide()
    realm=Realm.new();realm.position=Vector3(65,0,0);add_child(realm);realm.build(kind,player)
    hud.set_realm_filter(realm.enemy_type)
    realm.won.connect(_realm_won);realm.died.connect(_realm_died);realm.message.connect(_toast)
    player.global_position=realm.spawn;player.velocity=Vector3.ZERO
    player.face(realm.spawn+Vector3(0,1.05,8));player.speed=3.8
    env.ambient_light_color=realm.glow;env.ambient_light_energy=0.42
    _close();_toast(realm.title+" — "+realm.instruction)

func _realm_won(kind: String) -> void:
    _modal("EXCURSION COMPLETE","The realm's sanitation authority grants your safe return.",[{"id":"return_realm","text":"Return to the bathroom"}],"realm_result")

func _realm_died(kind: String) -> void:
    # Non-graphic, surreal death tableau in the original bathroom.
    realm.hide();room.show();hud.set_realm_filter("");player.global_position=Vector3(0.10,FLOOR+0.03,0.20);player.face(Vector3(0.0,-0.85,1.12))
    env.ambient_light_energy=0.12
    death_tableau=Node3D.new();death_tableau.position=Vector3(0.05,-0.78,1.20);room.add_child(death_tableau)
    _prop_sphere(death_tableau,Vector3(0.0,0.0,-0.44),Vector3(0.20,0.12,0.19),Color("#79828b"))
    _prop_sphere(death_tableau,Vector3(0,0,0.02),Vector3(0.4,0.13,0.83),Color("#465661"))
    for side in [-1,1]:_prop_sphere(death_tableau,Vector3(side*0.10,0,0.58),Vector3(0.16,0.12,0.55),Color("#465661"))
    for l in room_lights:l.light_energy=0.23;l.light_color=Color("#b2b6d2")
    _modal("DEATH IN THE "+kind.to_upper()+" WORLD","Death in the gnome world means death in real life.\n\nThe fluorescent light goes out. In the bathroom, the clock stops. The room refuses your existence.\n\nRestart from the morning checkpoint.",[{"id":"wake","text":"Wake at the checkpoint"}],"realm_result")

func _return_from_realm(won: bool) -> void:
    if realm==null:return
    var kind:String=realm.kind;realm.queue_free();realm=null
    room.show();fluid.set_process(true);hud.set_realm_filter("")
    if death_tableau!=null:death_tableau.queue_free();death_tableau=null
    for l in room_lights:l.light_energy=0.82
    _set_uv(uv_on)
    player.global_position=Vector3(0.12,FLOOR+0.04,-0.48) if not won else room_position
    player.rotation.y=room_rotation;player.pitch=room_pitch;player.camera.rotation.x=room_pitch;player.speed=1.55;player.velocity=Vector3.ZERO
    env.ambient_light_color=Color("#dbe9e5");env.ambient_light_energy=0.48
    _close()
    if won:_event("realm_won",{"realm":kind});state.save()
    else:state.morale=maxf(0,state.morale-10);_toast("The bathroom has reissued your existence.")

func _select(id: String) -> void:
    if not state.has(id):_toast("Not in inventory.");return
    tool_id=id;_make_handheld()

func _refresh_hud() -> void:
    if not scene_ready:return
    if realm!=null:
        hud.update_realm(realm.title,realm.health,realm.remaining(),realm.instruction)
        hud.tool.text="CLEANSING SPELL   ·   LMB";hud.hint.text="Aim at the dissenters. Avoid contact. WASD / mouse."
        return
    var objective:="Remove ordinary surface stains. R submits the daily audit."
    if state.flagged("gnomes_seen") and not state.flagged("gnome_relic"):objective="E: investigate the mouse hole. The napkin knows more."
    elif state.has("microscope") and state.micro_count>0:objective="M: enter specimen. U toggles the Violet Verdict."
    elif state.has("uv"):objective="U: expose hidden traces. Microscope available in catalogue."
    if state.flagged("stellar_code"):objective="T: sit. F, Shift+F, F opens the stellar cistern."
    _trace_scan()
    hud.update_house(state,objective,str(fluid.notice))
    hud.tool.text=str(state.item(tool_id).get("name",tool_id)).to_upper()+("   /  UV ACTIVE" if uv_on else "")
    var target:=_target()
    if target>=0:
        var st=state.stains[target]
        hud.hint.text="%s  •  %d%% residue  •  Hold LMB to scrub" %[str(st["kind"]).capitalize(),ceili(float(st["remaining"])*100)]
        hud.cross.modulate=Color("#f9d692")
    else:
        hud.hint.text="1 cloth  ·  2 brush  ·  3 agent  ·  F flush  ·  L lid  ·  H inspection marks"
        hud.cross.modulate=Color.WHITE

func _process(delta: float) -> void:
    if not scene_ready:return
    if toast_time>0.0:
        toast_time-=delta
        if toast_time<=0:hud.toast.text=""
    if haunt_lock>0.0 and realm==null:
        haunt_lock=maxf(0.0,haunt_lock-delta)
        player.face(gnome_hole.global_position+Vector3(0,0.10,0))
        if haunt_lock<=0.0:_end_haunt()
    if fume_time>0.0:
        fume_time=maxf(0,fume_time-delta)
        fume_light.light_energy=minf(4.0,fume_time*1.3)*(0.8+0.2*sin(Time.get_ticks_msec()*0.018))
    else:
        fume_light.light_energy=0.0
        if vapour!=null:vapour.emitting=false
    if not hud.modal_open and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
            if realm!=null:
                if realm.cooldown<=0.0:sounds.play_effect("spell")
                realm.fire(player.camera)
            else:_scrub(_target(),delta)
        elif handheld!=null:
            handheld.position.y=lerpf(handheld.position.y,-0.2,minf(1,delta*10))
    hud_tick-=delta
    if hud_tick<=0:
        hud_tick=0.10;_refresh_hud()
        for st in state.stains:
            if stain_nodes.has(st["id"]):
                var n:MeshInstance3D=stain_nodes[st["id"]]
                var mark:=n.get_node_or_null("InspectionMarker") as Label3D
                if mark!=null:mark.visible=hints and n.visible and st["remaining"]>0

func _interact() -> void:
    # First-person contextual interactions use actual room positions.
    var options: Array=interactions
    var center:=get_viewport().get_visible_rect().size*0.5
    var best:=145.0;var target:Dictionary={}
    for opt in options:
        if opt.has("requires") and not state.flagged(opt["requires"]):continue
        var a:Array=opt["position"];var p:=Vector3(float(a[0]),float(a[1]),float(a[2]))
        if player.camera.is_position_behind(p) or player.camera.global_position.distance_to(p)>2.0:continue
        var d: float=player.camera.unproject_position(p).distance_to(center)
        if d<best:best=d;target=opt
    match target.get("action",""):
        "flush":_flush(false)
        "lid":_toggle_lid()
        "event":
            if target.get("event")=="object" and not state.flagged("gnome_relic"):_toast("An apparently ordinary "+str(target["label"])+".")
            else:_event(target.get("event","object"),{"target":target["id"]})
        _:_toast("Look directly at the cistern, lid, or an object.")

func _unhandled_input(event: InputEvent) -> void:
    if not scene_ready:return
    if event is InputEventKey and event.pressed and not event.echo:
        var key: int=event.physical_keycode
        if key==KEY_ESCAPE:
            if hud.modal_open:
                if modal_kind not in ["report","realm_result","missing"]:_close()
            else:
                var items: Array=[{"id":"close","text":"Resume"},{"id":"new_game_confirm","text":"Reset checkpoint"},{"id":"quit","text":"Quit"}]
                if "--dev" in OS.get_cmdline_user_args():
                    items.append({"id":"debug_gnome","text":"DEV: Drain Below"})
                    items.append({"id":"debug_micro","text":"DEV: Microscope"})
                    items.append({"id":"debug_stellar","text":"DEV: Stellar"})
                _modal("PAUSED","A bathroom is still a bathroom when unattended.",items,"pause")
            get_viewport().set_input_as_handled();return
        if hud.modal_open:return
        if realm!=null:
            if key==KEY_E:_event("realm_conversation",{"realm":realm.kind})
            return
        match key:
            KEY_1:_select("cloth")
            KEY_2:_select("brush")
            KEY_3:_select("agent")
            KEY_4:_select("cosmic_polish")
            KEY_5:_select("precision")
            KEY_F:_flush(event.shift_pressed)
            KEY_TAB:_shop()
            KEY_R:_inspect()
            KEY_U:
                if state.has("uv"):_set_uv(not uv_on)
                else:_toast("The Violet Verdict has not been discovered.")
            KEY_H:hints=not hints;_toast("Inspection marks "+("enabled" if hints else "disabled"))
            KEY_E:_interact()
            KEY_M:
                if state.has("microscope"):_enter_realm("micro")
                else:_toast("No microscope in inventory.")
            KEY_T:_sit()
            KEY_L:_toggle_lid()
        get_viewport().set_input_as_handled()
