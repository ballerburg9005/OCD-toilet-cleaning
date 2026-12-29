extends Node3D
## GPU position-based fluid with a ceramic heightfield baked from the real room.
## The CPU seeds particles only; each simulation iteration and the rendered
## heightfield are computed on the rendering device.
signal status_changed(message: String)
signal debug_snapshot_ready(stats: Dictionary)

const BOWL := "res://assets/room/bowl_height.bin"
const X0 := -0.75
const X1 := -0.055
const Z0 := -1.378
const Z1 := -0.835
const B := 192
const ITERATIONS := 3
const PBF_SHADER := "res://fluid/pbf.comp"
const WATER_SHADER := preload("res://fluid/water.gdshader")
const DROPLET_SHADER := preload("res://fluid/droplet.gdshader")
@export_enum("Balanced","High","Ultra") var quality: int = 1

var spacing := 0.009
var size := 192
var particles := 0
var grid := Vector3i.ZERO
var cells := 0
var bowl := PackedFloat32Array()
var seed_bytes := PackedByteArray()
var age := -1.0
var flush_strength := 1.0
var brush := Vector4.ZERO
var gpu_brush := Vector4.ZERO
var gpu_flush_strength := 1.0
var accumulator := 0.0
const DT := 1.0/120.0
var clock := 0.0
var active := false
var queued := false
var stopping := false
var rd: RenderingDevice
var shader := RID()
var pipeline := RID()
var uniform_set := RID()
var gpu_texture := RID()
var droplet_rid := RID()
var droplet_size := 0
var droplet_texture: Texture2DRD
var droplet_display: MultiMeshInstance3D
var buffers: Array[RID] = []
var compute_source := ""
var display: MeshInstance3D
var texture: Texture2DRD
var material: ShaderMaterial
var fallback: MeshInstance3D
var notice := "No GPU fluid"

func _ready() -> void:
    if quality == 0:
        spacing = 0.013
        size = 128
    elif quality == 2:
        spacing = 0.006
        size = 256
    _make_fallback()
    if not FileAccess.file_exists(BOWL):
        _notice("Missing baked ceramic; run tools/prepare_assets.py")
        return
    bowl = FileAccess.get_file_as_bytes(BOWL).to_float32_array()
    if bowl.size() != B*B:
        _notice("Invalid ceramic collision data")
        return
    _seed()
    if RenderingServer.get_rendering_device() == null:
        _notice("Static water: Vulkan RenderingDevice unavailable")
        return
    compute_source = FileAccess.get_file_as_string(PBF_SHADER)
    if compute_source.is_empty():
        _notice("Static water: compute shader source missing")
        return
    RenderingServer.call_on_render_thread(_init_gpu)

func _notice(message: String) -> void:
    notice = message
    status_changed.emit(message)
    print("[fluid] ", message)

func _height(x: float,z: float) -> float:
    var ix := clampi(int((x-X0)/(X1-X0)*B),0,B-1)
    var iz := clampi(int((z-Z0)/(Z1-Z0)*B),0,B-1)
    return bowl[iz*B+ix]

func _seed() -> void:
    var data := PackedFloat32Array()
    var rng := RandomNumberGenerator.new()
    rng.seed = 871023
    var x := X0 + spacing
    while x < X1-spacing:
        var z := Z0+spacing
        while z < Z1-spacing:
            var y := -1.55+spacing*ceilf((_height(x,z)+spacing*0.6+1.55)/spacing)
            while y < -1.245:
                var p := Vector3(x,y,z)+Vector3(rng.randf_range(-0.08,0.08),rng.randf_range(-0.08,0.08),rng.randf_range(-0.08,0.08))*spacing
                data.append_array(PackedFloat32Array([p.x,p.y,p.z,1.0,0.0,0.0,0.0,rng.randf_range(0.16,0.70),p.x,p.y,p.z,0.0]))
                y += spacing
            z += spacing
        x += spacing
    seed_bytes = data.to_byte_array()
    particles = int(data.size()/12)
    droplet_size=ceili(sqrt(float(particles)))
    var h := spacing*2.15
    grid = Vector3i(ceili((X1-X0)/h),ceili(0.68/h),ceili((Z1-Z0)/h))
    cells = grid.x*grid.y*grid.z

func _make_fallback() -> void:
    fallback = MeshInstance3D.new()
    var ellipse := SphereMesh.new()
    ellipse.radius = 1.0
    ellipse.height = 2.0
    fallback.mesh = ellipse
    fallback.position = Vector3(-0.437,-1.247,-1.105)
    fallback.scale = Vector3(0.137,0.005,0.108)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.18,0.45,0.48,0.70)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.roughness = 0.09
    mat.metallic = 0.1
    fallback.material_override = mat
    add_child(fallback)

func _ssbo(binding: int,n: int,data := PackedByteArray()) -> RDUniform:
    var id := rd.storage_buffer_create(n,data)
    buffers.append(id)
    var u := RDUniform.new()
    u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
    u.binding = binding
    u.add_id(id)
    return u

func _init_gpu() -> void:
    if stopping:
        return
    rd = RenderingServer.get_rendering_device()
    if rd == null or particles == 0:
        call_deferred("_notice","No usable GPU or fluid particles")
        return
    var source := RDShaderSource.new()
    source.source_compute=compute_source
    var spirv := rd.shader_compile_spirv_from_source(source,true)
    var compile_error := spirv.get_stage_compile_error(RenderingDevice.SHADER_STAGE_COMPUTE)
    if not compile_error.is_empty():
        call_deferred("_notice","Fluid compute shader error: "+compile_error)
        return
    shader = rd.shader_create_from_spirv(spirv)
    if not shader.is_valid():
        call_deferred("_notice","Fluid shader failed to create")
        return
    pipeline = rd.compute_pipeline_create(shader)
    if not pipeline.is_valid():
        call_deferred("_notice","Fluid pipeline failed to create")
        return
    var uniforms: Array[RDUniform] = []
    uniforms.append(_ssbo(0,seed_bytes.size(),seed_bytes))
    uniforms.append(_ssbo(1,cells*4))
    uniforms.append(_ssbo(2,particles*4))
    uniforms.append(_ssbo(3,particles*16))
    uniforms.append(_ssbo(4,bowl.size()*4,bowl.to_byte_array()))
    uniforms.append(_ssbo(5,size*size*16))
    var format := RDTextureFormat.new()
    format.texture_type = RenderingDevice.TEXTURE_TYPE_2D
    format.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
    format.width = size
    format.height = size
    format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
    gpu_texture = rd.texture_create(format,RDTextureView.new())
    if not gpu_texture.is_valid():
        call_deferred("_notice","Compute surface texture failed")
        return
    var image := RDUniform.new()
    image.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
    image.binding = 6
    image.add_id(gpu_texture)
    uniforms.append(image)
    format.width=droplet_size;format.height=droplet_size
    droplet_rid=rd.texture_create(format,RDTextureView.new())
    if not droplet_rid.is_valid():
        call_deferred("_notice","Compute spray texture failed")
        return
    var spray:=RDUniform.new();spray.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE;spray.binding=7;spray.add_id(droplet_rid)
    uniforms.append(spray)
    uniform_set = rd.uniform_set_create(uniforms,shader,0)
    if not uniform_set.is_valid():
        call_deferred("_notice","Compute uniform set failed")
        return
    var list := rd.compute_list_begin()
    rd.compute_list_bind_compute_pipeline(list,pipeline)
    rd.compute_list_bind_uniform_set(list,uniform_set,0)
    _dispatch(list,7,size*size,0.0,-1.0,0.0)
    _dispatch(list,8,particles,0.0,-1.0,0.0)
    _dispatch(list,9,size*size,0.0,-1.0,0.0)
    _dispatch(list,11,droplet_size*droplet_size,0.0,-1.0,0.0)
    rd.compute_list_end()
    call_deferred("_attach_surface")

func _attach_surface() -> void:
    if stopping:
        return
    texture = Texture2DRD.new()
    texture.texture_rd_rid = gpu_texture
    display = MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(X1-X0,Z1-Z0)
    plane.subdivide_width = mini(size-1,190)
    plane.subdivide_depth = mini(size-1,190)
    display.mesh = plane
    display.position = Vector3((X0+X1)*0.5,0.0,(Z0+Z1)*0.5)
    display.extra_cull_margin = 2.0
    display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    material = ShaderMaterial.new()
    material.shader = WATER_SHADER
    material.set_shader_parameter("surface",texture)
    material.set_shader_parameter("resolution",float(size))
    display.material_override = material
    add_child(display)
    _attach_droplets()
    fallback.hide()
    active = true
    _notice("GPU PBF • %s particles • %s² surface" % [particles,size])

func _attach_droplets() -> void:
    droplet_texture=Texture2DRD.new();droplet_texture.texture_rd_rid=droplet_rid
    var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
    var quad:=QuadMesh.new();quad.size=Vector2(2.0,2.0);mm.mesh=quad
    mm.instance_count=particles
    for i in particles:mm.set_instance_transform(i,Transform3D.IDENTITY)
    mm.custom_aabb=AABB(Vector3(-0.8,-1.6,-1.45),Vector3(0.9,0.9,0.7))
    droplet_display=MultiMeshInstance3D.new();droplet_display.multimesh=mm
    var mat:=ShaderMaterial.new();mat.shader=DROPLET_SHADER
    mat.set_shader_parameter("droplets",droplet_texture)
    mat.set_shader_parameter("texture_size",droplet_size)
    mat.set_shader_parameter("particle_radius",spacing*0.55)
    droplet_display.material_override=mat
    droplet_display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(droplet_display)

func disturb(position_: Vector3,strength: float) -> void:
    brush=Vector4(position_.x,position_.y,position_.z,clampf(strength,0.0,3.0))

func flush(strength := 1.0) -> void:
    age = 0.0
    flush_strength=strength
    if not active and fallback != null:
        var tween := create_tween()
        tween.tween_property(fallback,"scale",Vector3(0.055,0.003,0.039),0.65)
        tween.tween_interval(0.55)
        tween.tween_property(fallback,"scale",Vector3(0.137,0.005,0.108),1.6)

func _process(delta: float) -> void:
    brush.w=maxf(0.0,brush.w-delta*8.0)
    if not active:
        if age>=0.0:
            age+=delta
            if age>5.2: age=-1.0
        return
    if stopping:return
    accumulator=minf(accumulator+minf(delta,0.05),0.05)
    if queued or accumulator<DT:return
    var steps:=clampi(floori(accumulator/DT),1,4)
    var elapsed:=steps*DT
    accumulator-=elapsed
    queued=true
    var start_age:=age
    var start_clock:=clock
    if age>=0.0:
        age+=elapsed
        if age>5.2:age=-1.0
    clock+=elapsed
    RenderingServer.call_on_render_thread(_step_gpu.bind(steps,start_age,start_clock,brush,flush_strength))

func _params(phase: int,dt: float,flush_age: float,t: float) -> PackedByteArray:
    var p := PackedInt32Array([phase,particles,cells,size,grid.x,grid.y,grid.z,droplet_size]).to_byte_array()
    p.append_array(PackedFloat32Array([dt,spacing,flush_age,t,gpu_brush.x,gpu_brush.y,gpu_brush.z,gpu_brush.w,gpu_flush_strength,0.0,0.0,0.0]).to_byte_array())
    return p

func _dispatch(list: int,phase: int,n: int,dt: float,flush_age: float,t: float) -> void:
    var p := _params(phase,dt,flush_age,t)
    rd.compute_list_set_push_constant(list,p,p.size())
    rd.compute_list_dispatch(list,ceili(float(n)/128.0),1,1)
    rd.compute_list_add_barrier(list)

func _step_gpu(substeps: int,flush_age: float,t: float,brush_snapshot: Vector4,flush_snapshot: float) -> void:
    if stopping or not pipeline.is_valid():
        call_deferred("_tick_finished")
        return
    var dt := DT
    gpu_brush=brush_snapshot
    gpu_flush_strength=flush_snapshot
    var list := rd.compute_list_begin()
    rd.compute_list_bind_compute_pipeline(list,pipeline)
    rd.compute_list_bind_uniform_set(list,uniform_set,0)
    for step in substeps:
        if step>0:
            t+=dt
            if flush_age>=0.0:flush_age+=dt
        _dispatch(list,0,particles,dt,flush_age,t)
        for iteration in ITERATIONS:
            _dispatch(list,1,cells,dt,flush_age,t)
            _dispatch(list,2,particles,dt,flush_age,t)
            _dispatch(list,3,particles,dt,flush_age,t)
            _dispatch(list,4,particles,dt,flush_age,t)
            _dispatch(list,5,particles,dt,flush_age,t)
        _dispatch(list,10,particles,dt,flush_age,t)
        _dispatch(list,6,particles,dt,flush_age,t)
    _dispatch(list,7,size*size,dt,flush_age,t)
    _dispatch(list,8,particles,dt,flush_age,t)
    _dispatch(list,9,size*size,dt,flush_age,t)
    _dispatch(list,11,droplet_size*droplet_size,dt,flush_age,t)
    rd.compute_list_end()
    call_deferred("_tick_finished")

## Test-only GPU readback; normal gameplay never copies particles to the CPU.
func request_debug_snapshot() -> void:
    if active and not stopping:RenderingServer.call_on_render_thread(_readback_gpu)

func _readback_gpu() -> void:
    if stopping or buffers.is_empty():return
    var data:=rd.buffer_get_data(buffers[0]).to_float32_array()
    var live:=0;var bad:=0;var max_speed:=0.0;var total_dye:=0.0;var centroid:=Vector3.ZERO
    for i in range(0,data.size(),12):
        if data[i+3]<0.5:continue
        var p:=Vector3(data[i],data[i+1],data[i+2])
        var v:=Vector3(data[i+4],data[i+5],data[i+6])
        if not p.is_finite() or not v.is_finite():bad+=1;continue
        live+=1;centroid+=p;max_speed=maxf(max_speed,v.length());total_dye+=data[i+7]
    var stats:={"particles":particles,"live":live,"non_finite":bad,"max_speed":max_speed,"centroid":centroid/maxi(1,live),"dye":total_dye/maxi(1,live)}
    call_deferred("_emit_debug_snapshot",stats)

func _emit_debug_snapshot(stats: Dictionary) -> void:
    debug_snapshot_ready.emit(stats)

func _tick_finished() -> void:
    queued = false

func _exit_tree() -> void:
    stopping = true
    active = false
    if texture != null:
        texture.texture_rd_rid = RID()
    if droplet_texture!=null:droplet_texture.texture_rd_rid=RID()
    if rd != null:
        RenderingServer.call_on_render_thread(_free_gpu)

func _free_gpu() -> void:
    if uniform_set.is_valid(): rd.free_rid(uniform_set)
    if pipeline.is_valid(): rd.free_rid(pipeline)
    if shader.is_valid(): rd.free_rid(shader)
    for buffer in buffers:
        if buffer.is_valid(): rd.free_rid(buffer)
    if gpu_texture.is_valid(): rd.free_rid(gpu_texture)
    if droplet_rid.is_valid():rd.free_rid(droplet_rid)
