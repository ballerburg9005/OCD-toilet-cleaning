extends Node3D
## Reusable first-person excursion: three themes, same combat/query API.
signal won(kind: String)
signal died(kind: String)
signal message(text: String)

var kind := "gnome"
var enemy_type := "gnome"
var ceiling := true
var architectural_materials: Dictionary={}
const SURFACE_SHADER=preload("res://game/realm_surface.gdshader")
var health := 100
var enemies: Array = []
var map: Array[String] = []
var size := 2.7
var spawn := Vector3.ZERO
var player: CharacterBody3D
var shade := Color("#4b254e")
var glow := Color("#da69ff")
var cooldown := 0.0
var complete := false
var path_clock := 0.0
var title := "Drain Below"
var instruction := "Cleanse the three gnome bailiffs. LMB casts, WASD moves."
var goal_count := 3

func build(mode: String,actor: CharacterBody3D) -> void:
    kind=mode; player=actor
    var defs=JSON.parse_string(FileAccess.get_file_as_string("res://content/realms.json"))
    var def:Dictionary=defs.get(mode,defs["gnome"])
    title=def["title"];instruction=def["instruction"];shade=Color(def["color"]);glow=Color(def["glow"])
    enemy_type=def.get("enemy","gnome");ceiling=def.get("ceiling",true)
    map.assign(def["map"])
    var w := map[0].length()
    var d := map.size()
    _box(Vector3(w*size,0.3,d*size),Vector3((w-1)*size/2.0,-0.15,(d-1)*size/2.0),shade.darkened(0.55),true)
    if ceiling:
        _box(Vector3(w*size,0.3,d*size),Vector3((w-1)*size/2.0,3.8,(d-1)*size/2.0),shade.darkened(0.4),true)
    for z in d:
        for x in w:
            var chara := map[z][x]
            var p := Vector3(x*size,0.0,z*size)
            if chara=="#":
                _box(Vector3(size,3.75,size),p+Vector3.UP*1.87,shade,true)
                if (x+z)%2==0:
                    _box(Vector3(size*0.93,0.075,size*0.93),p+Vector3.UP*0.19,glow,false,true)
            elif chara=="P": spawn=global_position+p+Vector3(0,0.06,0)
            elif chara=="B": _enemy(p+Vector3.UP*0.05)
            elif (x+z)%3==0:
                var light := OmniLight3D.new(); light.position=p+Vector3.UP*2.7
                light.light_color=glow; light.light_energy=2.1; light.omni_range=7.0; add_child(light)
                _shape("sphere",Vector3(0.11,0.11,0.11),p+Vector3.UP*3.1,glow,self,true)
            if chara!="#" and (x+z)%2==0:
                _box(Vector3(size*0.92,0.015,size*0.92),p+Vector3.UP*0.012,shade.lightened(0.15),false)
    if enemy_type=="stellar":
        var rng := RandomNumberGenerator.new(); rng.seed=425
        for i in 150:
            var p:=Vector3(rng.randf_range(-18,40),rng.randf_range(4,22),rng.randf_range(-18,40))
            _shape("sphere",Vector3.ONE*rng.randf_range(0.02,0.11),p,Color("#bad6ff"),self,true)
        _shape("sphere",Vector3(2.4,2.4,2.4),Vector3(10,9,10),Color("#5573a8"),self,true)
        _box(Vector3(5,0.3,1.1),Vector3(12,5.3,13),Color("#d1cfbc"),false,true)

func _mat(c: Color,emissive := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new(); m.albedo_color=c; m.roughness=0.68
    if emissive:
        m.emission_enabled=true; m.emission=c; m.emission_energy_multiplier=1.6
    return m

func _architecture(c:Color) -> ShaderMaterial:
    var key:=c.to_html()
    if architectural_materials.has(key):return architectural_materials[key]
    var mat:=ShaderMaterial.new();mat.shader=SURFACE_SHADER
    mat.set_shader_parameter("base_color",c);mat.set_shader_parameter("accent",glow)
    mat.set_shader_parameter("theme",1 if enemy_type=="micro" else (2 if enemy_type=="stellar" else 0))
    architectural_materials[key]=mat
    return mat

func _box(dim: Vector3,pos: Vector3,c: Color,solid: bool,emissive := false) -> MeshInstance3D:
    var mesh := MeshInstance3D.new(); var b := BoxMesh.new(); b.size=dim
    mesh.mesh=b; mesh.material_override=_mat(c,emissive) if emissive else _architecture(c); mesh.position=pos; add_child(mesh)
    if solid:
        var body := StaticBody3D.new(); var col := CollisionShape3D.new(); var shape := BoxShape3D.new(); shape.size=dim; col.shape=shape
        mesh.add_child(body); body.add_child(col)
    return mesh

func _shape(type: String,dim: Vector3,pos: Vector3,c: Color,parent: Node3D,emissive := false) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    if type=="cone":
        var cone := CylinderMesh.new(); cone.top_radius=0.0; cone.bottom_radius=0.5; cone.height=1.0; mesh.mesh=cone
    else:
        var sphere := SphereMesh.new(); sphere.radial_segments=16; sphere.rings=8; sphere.radius=0.5; sphere.height=1.0; mesh.mesh=sphere
    mesh.scale=dim; mesh.position=pos; mesh.material_override=_mat(c,emissive); parent.add_child(mesh)
    return mesh

func _enemy(pos: Vector3) -> void:
    var node := Node3D.new(); node.position=pos; add_child(node)
    var area := Area3D.new(); area.collision_layer=4; area.collision_mask=0; area.position.y=0.65
    var col := CollisionShape3D.new(); var s:=SphereShape3D.new(); s.radius=0.53; col.shape=s
    node.add_child(area); area.add_child(col)
    var id := enemies.size()
    area.set_meta("enemy_id",id)
    if enemy_type=="gnome":
        _shape("sphere",Vector3(0.65,0.72,0.48),Vector3(0,0.4,0),Color("#2b8a78"),node)
        _shape("sphere",Vector3(0.48,0.43,0.43),Vector3(0,0.86,0),Color("#dfac88"),node)
        _shape("cone",Vector3(0.65,0.83,0.65),Vector3(0,1.33,0),Color("#b43152"),node)
        _shape("cone",Vector3(0.44,0.5,0.3),Vector3(0,0.64,-0.13),Color("#e6ddd1"),node)
        for side in [-1,1]: _shape("sphere",Vector3(0.11,0.11,0.07),Vector3(side*0.13,0.9,-0.2),Color("#f7cd74"),node,true)
    elif enemy_type=="micro":
        _shape("sphere",Vector3(0.95,0.86,0.86),Vector3.UP*0.65,Color("#5da572"),node,true)
        for i in 12:
            var a:=float(i)*TAU/12
            _shape("sphere",Vector3(0.20,0.2,0.20),Vector3(cos(a)*0.47,0.65+sin(a*3)*0.3,sin(a)*0.47),Color("#e1c276"),node,true)
    else:
        for i in 6:
            _shape("sphere",Vector3.ONE*(0.67-float(i)*0.055),Vector3(0,0.65,sin(float(i)*0.65)*0.35+float(i)*0.28),Color("#b97df0"),node,true)
        _shape("sphere",Vector3(0.17,0.17,0.17),Vector3(0,0.73,-0.32),Color("#a2fcff"),node,true)
    enemies.append({"node":node,"area":area,"hp":3,"alive":true,"attack":0.0,"target":pos})

func _cell(p: Vector3) -> Vector2i:
    var lp:=p-global_position
    return Vector2i(roundi(lp.x/size),roundi(lp.z/size))

func _walkable(c: Vector2i) -> bool:
    return c.y>=0 and c.y<map.size() and c.x>=0 and c.x<map[0].length() and map[c.y][c.x]!="#"

func _next_cell(from: Vector2i,to: Vector2i) -> Vector2i:
    if not _walkable(from) or not _walkable(to): return from
    if from==to: return to
    var todo: Array[Vector2i]=[from]; var parent: Dictionary={from:from}; var index:=0
    while index<todo.size():
        var c:=todo[index]; index+=1
        if c==to:
            var p:=to
            while parent[p]!=from: p=parent[p]
            return p
        for dir in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
            var n: Vector2i=c+dir
            if _walkable(n) and not parent.has(n): parent[n]=c; todo.append(n)
    return from

func _process(delta: float) -> void:
    if complete or player==null: return
    cooldown=maxf(0.0,cooldown-delta)
    path_clock-=delta
    var update_path:=path_clock<=0.0
    if update_path: path_clock=0.33
    for entry in enemies:
        if not entry["alive"]: continue
        var n: Node3D=entry["node"]
        var delta_p:=player.global_position-n.global_position; delta_p.y=0
        var distance:=delta_p.length()
        if update_path:
            var from:=_cell(n.global_position); var to:=_cell(player.global_position)
            var next:=_next_cell(from,to)
            if from==to: entry["target"]=player.global_position
            else: entry["target"]=global_position+Vector3(next.x*size,0,next.y*size)
        if distance>0.72:
            var dir: Vector3=entry["target"]-n.global_position; dir.y=0
            n.position+=dir.normalized()*delta*minf(1.45,0.9+float(enemies.size())*0.07)
            if dir.length_squared()>0.01: n.rotation.y=atan2(-dir.x,-dir.z)
        entry["attack"]=maxf(0.0,float(entry["attack"])-delta)
        if distance<1.04 and entry["attack"]<=0.0:
            entry["attack"]=0.95; health=maxi(0,health-9); message.emit("A dissenting party demands your attention. -9 HP.")
            if health==0: complete=true; died.emit(kind); return

func remaining() -> int:
    var count:=0
    for entry in enemies:
        if entry["alive"]: count+=1
    return count

func fire(camera: Camera3D) -> void:
    if cooldown>0.0 or complete: return
    cooldown=0.22
    var start:=camera.global_position
    var end:=start-camera.global_basis.z*30.0
    var query:=PhysicsRayQueryParameters3D.create(start,end,5)
    query.collide_with_areas=true
    var hit:=get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        end=hit["position"]
        var object=hit["collider"]
        if object is Area3D and object.has_meta("enemy_id"):
            var id: int=object.get_meta("enemy_id")
            var entry=enemies[id]; entry["hp"]-=1
            if entry["hp"]<=0 and entry["alive"]:
                entry["alive"]=false; entry["node"].queue_free()
                message.emit("Objection dissolved.")
                if remaining()==0: complete=true; won.emit(kind)
            else: message.emit("Sanitation injunction: %d objections remaining." % entry["hp"])
    # Transient spatial bolt. It is an abstract cleaning spell, not a weapon.
    var beam:=MeshInstance3D.new(); var mesh:=ImmediateMesh.new()
    mesh.surface_begin(Mesh.PRIMITIVE_LINES); mesh.surface_add_vertex(to_local(start)); mesh.surface_add_vertex(to_local(end)); mesh.surface_end()
    beam.mesh=mesh; beam.material_override=_mat(glow,true); add_child(beam)
    get_tree().create_timer(0.09).timeout.connect(beam.queue_free)
