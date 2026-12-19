extends Node3D

const LEVELS := [
 {"name":"Les quais noyés","shards":2,"length":26,"gap":2.8,"hazards":1,"echo":false},
 {"name":"Les toits silencieux","shards":3,"length":30,"gap":3.0,"hazards":2,"echo":false},
 {"name":"La salle des rouages","shards":3,"length":34,"gap":3.2,"hazards":2,"echo":true},
 {"name":"Le pont des veilleurs","shards":4,"length":36,"gap":3.4,"hazards":3,"echo":true},
 {"name":"La citerne inversée","shards":4,"length":40,"gap":3.5,"hazards":3,"echo":true},
 {"name":"Les dunes de cuivre","shards":4,"length":42,"gap":3.7,"hazards":3,"echo":true},
 {"name":"Le train fantôme","shards":5,"length":45,"gap":3.8,"hazards":4,"echo":true},
 {"name":"L'atelier interdit","shards":5,"length":48,"gap":4.0,"hazards":4,"echo":true},
 {"name":"Le jardin suspendu","shards":5,"length":50,"gap":4.1,"hazards":4,"echo":true},
 {"name":"La tour des masques","shards":5,"length":52,"gap":4.2,"hazards":5,"echo":true},
 {"name":"Le marché des ombres","shards":6,"length":55,"gap":4.3,"hazards":5,"echo":true},
 {"name":"La forge mobile","shards":6,"length":58,"gap":4.4,"hazards":5,"echo":true},
 {"name":"Le labyrinthe d'ambre","shards":6,"length":60,"gap":4.5,"hazards":6,"echo":true},
 {"name":"Les archives vivantes","shards":6,"length":62,"gap":4.6,"hazards":6,"echo":true},
 {"name":"Le bastion fracturé","shards":7,"length":65,"gap":4.7,"hazards":6,"echo":true},
 {"name":"La machine à marées","shards":7,"length":68,"gap":4.8,"hazards":7,"echo":true},
 {"name":"Le palais déphasé","shards":7,"length":70,"gap":4.9,"hazards":7,"echo":true},
 {"name":"La chambre des doubles","shards":8,"length":74,"gap":5.0,"hazards":8,"echo":true},
 {"name":"Le cœur du silence","shards":8,"length":78,"gap":5.1,"hazards":8,"echo":true},
 {"name":"L'ultime résonance","shards":10,"length":84,"gap":5.2,"hazards":9,"echo":true}
]

const SPAWN := Vector3(0.0, 0.3, 1.5)
const BRIDGE_HIDDEN_Y := -40.0
const BRIDGE_ACTIVE_Y := -0.25
const ECHO_DURATION := 7.0
const RUN_SPEED := 7.0
const JUMP_SPEED := 9.0
const GRAVITY := 22.0

var level_index := 0
var collected := 0
var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var title_label: Label
var shard_label: Label
var message_label: Label
var gate: Node3D
var gate_ring: MeshInstance3D
var crystals: Array[Area3D] = []
var hazards: Array[Area3D] = []
var echo_platform: MeshInstance3D
var echo_platform_body: StaticBody3D
var echo_active := false
var echo_timer := 0.0
var level_root: Node3D
var mobile_buttons := {}
var mouse_held := {}
var touches := {}
var touch_held := {}
var jump_buffer := 0.0
var pulse_requested := false
var won := false
var win_cooldown := 0.0
var elapsed := 0.0
var checkpoint := SPAWN
var checkpoint_z := 1.0e9

func _ready():
    _setup_input()
    _build_environment()
    _build_player()
    _build_hud()
    _load_level(0)

func _setup_input():
    var binds = {"move_forward":[KEY_W,KEY_UP],"move_back":[KEY_S,KEY_DOWN],
      "move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],
      "jump":[KEY_SPACE],"pulse":[KEY_E],"restart":[KEY_R]}
    for action in binds:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        for keycode in binds[action]:
            var ev = InputEventKey.new()
            ev.physical_keycode = keycode
            InputMap.action_add_event(action, ev)

func _build_environment():
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.03, 0.05, 0.10)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.68, 0.90)
    env.ambient_light_energy = 0.75
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55.0, 160.0, 0.0)
    sun.light_energy = 1.1
    sun.light_color = Color(0.85, 0.92, 1.0)
    add_child(sun)

func _build_player():
    player = CharacterBody3D.new()
    player.name = "Explorer"
    add_child(player)
    var capsule = CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.65
    var body = MeshInstance3D.new()
    body.mesh = capsule
    body.position.y = 0.85
    body.material_override = _mat(Color(0.16, 0.82, 0.92))
    player.add_child(body)
    var collision = CollisionShape3D.new()
    var shape = CapsuleShape3D.new()
    shape.radius = 0.42
    shape.height = 1.65
    collision.shape = shape
    collision.position.y = 0.85
    player.add_child(collision)
    camera = Camera3D.new()
    camera.fov = 70
    add_child(camera)
    camera.current = true

func _make_label(pos:Vector2, font_size:int, color:Color) -> Label:
    var l := Label.new()
    l.position = pos
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    l.add_theme_constant_override("outline_size", 6)
    hud.add_child(l)
    return l

func _build_hud():
    hud = CanvasLayer.new()
    add_child(hud)
    title_label = _make_label(Vector2(24, 18), 25, Color(0.45, 0.95, 1.0))
    shard_label = _make_label(Vector2(24, 58), 19, Color(1, 1, 1))
    message_label = _make_label(Vector2(24, 94), 17, Color(1.0, 0.82, 0.4))
    _make_button("AVANT", "forward", Vector2(84, 84))
    _make_button("GAUCHE", "left", Vector2(84, 84))
    _make_button("DROITE", "right", Vector2(84, 84))
    _make_button("ARRIÈRE", "back", Vector2(84, 84))
    _make_button("SAUT", "jump", Vector2(104, 104))
    _make_button("ÉCHO", "pulse", Vector2(104, 104))
    _make_button("RECOMMENCER", "restart", Vector2(150, 46))
    _layout_mobile_buttons()
    get_viewport().size_changed.connect(_layout_mobile_buttons)

func _make_button(caption:String, action:String, btn_size:Vector2):
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = btn_size
    b.size = btn_size
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 15)
    b.modulate = Color(0.75, 0.95, 1.0, 0.82)
    hud.add_child(b)
    b.button_down.connect(_on_mouse_button.bind(action, true))
    b.button_up.connect(_on_mouse_button.bind(action, false))
    mobile_buttons[action] = b

func _layout_mobile_buttons():
    var s := get_viewport().get_visible_rect().size
    var m := 22.0
    var bs := 84.0
    var g := 6.0
    var layout := {
        "forward": Vector2(m + bs + g, s.y - m - 3.0 * bs - 2.0 * g),
        "left": Vector2(m, s.y - m - 2.0 * bs - g),
        "right": Vector2(m + 2.0 * bs + 2.0 * g, s.y - m - 2.0 * bs - g),
        "back": Vector2(m + bs + g, s.y - m - bs),
        "jump": Vector2(s.x - m - 104.0, s.y - m - 104.0),
        "pulse": Vector2(s.x - m - 104.0, s.y - m - 208.0 - g),
        "restart": Vector2(s.x - m - 150.0, m),
    }
    for action in layout:
        if mobile_buttons.has(action):
            mobile_buttons[action].position = layout[action]

# Souris (PC) : un seul bouton à la fois.
func _on_mouse_button(action:String, pressed:bool):
    mouse_held[action] = pressed
    _refresh_button_colors()
    if pressed:
        _on_action_down(action)

# Tactile (Android) : plusieurs doigts en même temps (déplacement + saut).
func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            touches[event.index] = event.position
            if won:
                pulse_requested = true
        else:
            touches.erase(event.index)
        _refresh_touch()
    elif event is InputEventScreenDrag:
        touches[event.index] = event.position
        _refresh_touch()

func _refresh_touch():
    var now := {}
    for idx in touches:
        for action in mobile_buttons:
            var b:Button = mobile_buttons[action]
            if b.get_global_rect().grow(10.0).has_point(touches[idx]):
                now[action] = true
    var fresh := []
    for action in now:
        if not touch_held.has(action):
            fresh.append(action)
    touch_held = now
    _refresh_button_colors()
    for action in fresh:
        _on_action_down(action)

func _refresh_button_colors():
    for action in mobile_buttons:
        var b:Button = mobile_buttons[action]
        if _is_held(action):
            b.modulate = Color(1, 1, 1, 1.0)
        else:
            b.modulate = Color(0.75, 0.95, 1.0, 0.82)

func _is_held(action:String) -> bool:
    return touch_held.has(action) or bool(mouse_held.get(action, false))

func _on_action_down(action:String):
    match action:
        "jump": jump_buffer = 0.2
        "pulse": pulse_requested = true
        "restart": _load_level(level_index)

func _mat(c:Color, emission:bool=false):
    var m = StandardMaterial3D.new()
    m.albedo_color = c
    if emission:
        m.emission_enabled = true
        m.emission = c
        m.emission_energy_multiplier = 1.5
    return m

func _box(parent:Node3D, pos:Vector3, size:Vector3, color:Color, solid:=true, glow:=false):
    var mesh = BoxMesh.new()
    mesh.size = size
    var mi = MeshInstance3D.new()
    mi.mesh = mesh
    mi.position = pos
    mi.material_override = _mat(color, glow)
    parent.add_child(mi)
    if solid:
        var body = StaticBody3D.new()
        body.position = pos
        parent.add_child(body)
        var cs = CollisionShape3D.new()
        var sh = BoxShape3D.new()
        sh.size = size
        cs.shape = sh
        body.add_child(cs)
    return mi

func _load_level(idx:int):
    level_index = clampi(idx, 0, 19)
    collected = 0
    won = false
    elapsed = 0.0
    echo_active = false
    pulse_requested = false
    jump_buffer = 0.0
    if is_instance_valid(level_root):
        level_root.queue_free()
    level_root = Node3D.new()
    level_root.name = "Level_" + str(level_index + 1)
    add_child(level_root)
    crystals.clear()
    hazards.clear()
    var data = LEVELS[level_index]
    var length:float = data.length
    var has_gap:bool = data.echo
    var gap_w:float = data.gap
    var gap_c:float = length * 0.5
    var g0:float = gap_c - gap_w * 0.5
    var g1:float = gap_c + gap_w * 0.5
    title_label.text = "LES VOLEURS D'ÉCHOS  -  %02d/20  %s" % [level_index + 1, data.name]
    if has_gap:
        message_label.text = "Un vide barre la route : appuie sur ÉCHO pour créer un pont (7 s)."
    else:
        message_label.text = "Trouve les éclats, évite les sentinelles et atteins le portail."
    var floor_col := Color(0.12, 0.17, 0.27)
    if has_gap:
        _box(level_root, Vector3(0, -0.5, (g0 - 4.0) * 0.5), Vector3(12, 1, g0 + 4.0), floor_col)
        _box(level_root, Vector3(0, -0.5, (g1 + length + 4.0) * 0.5), Vector3(12, 1, length + 4.0 - g1), floor_col)
        _box(level_root, Vector3(0, 0.02, g0 - 0.1), Vector3(12, 0.04, 0.2), Color(1.0, 0.55, 0.2), false, true)
        _box(level_root, Vector3(0, 0.02, g1 + 0.1), Vector3(12, 0.04, 0.2), Color(1.0, 0.55, 0.2), false, true)
    else:
        _box(level_root, Vector3(0, -0.5, length * 0.5), Vector3(12, 1, length + 8.0), floor_col)
    # Plateformes et piliers le long de la route (pas au-dessus du vide).
    for i in range(1, 9):
        var pz := float(i) * length / 9.0
        if has_gap and absf(pz - gap_c) < gap_w * 0.5 + 1.5:
            continue
        var px := sin(float(i) * 1.7 + level_index) * 2.0
        var ph := 0.15 + float((i + level_index) % 3) * 0.45
        _box(level_root, Vector3(px, ph, pz), Vector3(3.2, 0.45, 2.4), Color(0.2, 0.36, 0.5))
        if i % 2 == 0:
            _box(level_root, Vector3(px + 2.6, ph + 1.0, pz + 0.2), Vector3(0.7, 2.0, 0.7), Color(0.28, 0.55, 0.68))
    # Éclats à collecter.
    for i in range(data.shards):
        var cz := 5.0 + (length - 11.0) * (float(i) + 0.5) / float(data.shards)
        var cx := sin(float(i) * 2.4 + level_index) * 2.0
        _add_crystal(Vector3(cx, 1.35, cz))
    # Sentinelles qui patrouillent d'un côté à l'autre.
    for i in range(data.hazards):
        var hz := 8.0 + (length - 15.0) * (float(i) + 0.5) / float(data.hazards)
        if has_gap and absf(hz - gap_c) < gap_w * 0.5 + 1.6:
            hz = (g0 - 2.5) if hz < gap_c else (g1 + 3.5)
        var hx := cos(float(i) * 1.9 + level_index) * 2.6
        _add_hazard(Vector3(hx, 0.45, hz), hx, float(i))
    # Pont d'Écho : maillage et collision sont déplacés ensemble.
    echo_platform = _box(level_root, Vector3(0, BRIDGE_HIDDEN_Y, gap_c), Vector3(6, 0.5, gap_w + 1.2), Color(0.15, 0.9, 0.95), true, true)
    echo_platform_body = echo_platform.get_parent().get_child(echo_platform.get_index() + 1) as StaticBody3D
    echo_platform.visible = false
    echo_platform_body.visible = false
    # Portail d'arrivée.
    _box(level_root, Vector3(0, 0.7, length + 1.4), Vector3(4, 1.4, 0.6), Color(0.12, 0.85, 0.72), false)
    gate = Node3D.new()
    gate.position = Vector3(0, 0, length + 1.2)
    level_root.add_child(gate)
    gate_ring = MeshInstance3D.new()
    gate_ring.mesh = torus_mesh()
    gate_ring.rotation_degrees = Vector3(90, 0, 0)
    gate_ring.position.y = 1.5
    gate_ring.material_override = _mat(Color(0.9, 0.3, 0.25), true)
    gate.add_child(gate_ring)
    checkpoint = SPAWN
    checkpoint_z = (g1 + 1.0) if has_gap else 1.0e9
    player.global_position = SPAWN
    player.velocity = Vector3.ZERO
    camera.global_position = player.global_position + Vector3(0, 4.7, -7.5)
    camera.look_at(player.global_position + Vector3(0, 1.0, 2.0), Vector3.UP)
    _update_hud()

func torus_mesh():
    var t = TorusMesh.new()
    t.inner_radius = 0.62
    t.outer_radius = 0.82
    t.rings = 32
    t.ring_segments = 12
    return t

func _add_crystal(pos:Vector3):
    var a := Area3D.new()
    a.position = pos
    level_root.add_child(a)
    var m := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.38
    sphere.height = 0.8
    m.mesh = sphere
    m.material_override = _mat(Color(0.2, 0.95, 1.0), true)
    a.add_child(m)
    var cs := CollisionShape3D.new()
    var sh := SphereShape3D.new()
    sh.radius = 0.8
    cs.shape = sh
    a.add_child(cs)
    a.body_entered.connect(_on_crystal_body.bind(a))
    crystals.append(a)

func _on_crystal_body(body:Node3D, a:Area3D):
    if body == player:
        _collect(a)

func _collect(a:Area3D):
    if not is_instance_valid(a) or a.is_queued_for_deletion():
        return
    a.queue_free()
    crystals.erase(a)
    collected += 1
    _update_hud()
    if collected >= LEVELS[level_index].shards:
        gate_ring.material_override = _mat(Color(0.2, 0.95, 0.85), true)
        message_label.text = "Tous les éclats sont récupérés : le portail est ouvert !"
    else:
        message_label.text = "Éclat récupéré. Le Cœur d'Écho réagit..."

func _add_hazard(pos:Vector3, base_x:float, phase:float):
    var a := Area3D.new()
    a.position = pos
    a.set_meta("base_x", base_x)
    a.set_meta("phase", phase * 1.7)
    a.set_meta("speed", 0.8 + float(level_index) * 0.07)
    a.set_meta("amp", 2.0)
    level_root.add_child(a)
    var m := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.65
    mesh.bottom_radius = 0.65
    mesh.height = 0.9
    m.mesh = mesh
    m.material_override = _mat(Color(1.0, 0.25, 0.22), true)
    a.add_child(m)
    var cs := CollisionShape3D.new()
    var sh := CylinderShape3D.new()
    sh.radius = 0.8
    sh.height = 1.5
    cs.shape = sh
    a.add_child(cs)
    a.body_entered.connect(_on_hazard_body)
    hazards.append(a)

func _on_hazard_body(body:Node3D):
    if body == player:
        _respawn.call_deferred("Sentinelle ! Reprends ton approche.")

func _respawn(msg:String):
    player.global_position = checkpoint
    player.velocity = Vector3.ZERO
    message_label.text = msg

func _update_hud():
    var echo_txt := "PRÊT"
    if not LEVELS[level_index].echo:
        echo_txt = "VERROUILLÉ"
    elif echo_active:
        echo_txt = "ACTIF %.1f s" % maxf(echo_timer, 0.0)
    shard_label.text = "ÉCLATS  %d / %d     |     ÉCHO : %s" % [collected, LEVELS[level_index].shards, echo_txt]

func _physics_process(delta):
    jump_buffer -= delta
    if Input.is_action_just_pressed("restart"):
        _load_level(level_index)
        return
    if Input.is_action_just_pressed("jump"):
        jump_buffer = 0.2
    var pulse_pressed := pulse_requested or Input.is_action_just_pressed("pulse")
    pulse_requested = false
    if won:
        win_cooldown -= delta
        if win_cooldown <= 0.0 and (pulse_pressed or jump_buffer > 0.0):
            _advance()
        return
    elapsed += delta
    # La caméra regarde vers +Z : "avant" = +Z, "droite" = -X.
    var ix := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
    var iy := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
    if _is_held("right"): ix += 1.0
    if _is_held("left"): ix -= 1.0
    if _is_held("forward"): iy += 1.0
    if _is_held("back"): iy -= 1.0
    var input_dir := Vector2(ix, iy).limit_length(1.0)
    var direction := Vector3(-input_dir.x, 0.0, input_dir.y)
    player.velocity.x = direction.x * RUN_SPEED
    player.velocity.z = direction.z * RUN_SPEED
    if player.is_on_floor():
        if jump_buffer > 0.0:
            player.velocity.y = JUMP_SPEED
            jump_buffer = 0.0
    else:
        player.velocity.y -= GRAVITY * delta
    if pulse_pressed:
        _activate_echo()
    player.move_and_slide()
    if echo_active:
        echo_timer -= delta
        if echo_timer <= 0.0:
            _deactivate_echo()
        else:
            _update_hud()
    var pos := player.global_position
    if pos.y < -8.0:
        _respawn("Chute dans le vide ! Retour au dernier point de contrôle.")
        return
    if pos.z > checkpoint_z and checkpoint.z < checkpoint_z and player.is_on_floor():
        checkpoint = Vector3(0.0, 0.3, checkpoint_z + 0.5)
        message_label.text = "Point de contrôle atteint."
    var gate_pos := gate.global_position + Vector3(0.0, 1.0, 0.0)
    if pos.distance_to(gate_pos) < 2.2:
        if collected >= LEVELS[level_index].shards:
            _complete_level()
            return
        else:
            message_label.text = "Le portail est verrouillé : récupère tous les éclats."
    # Caméra à la troisième personne, avec lissage.
    var target := pos + Vector3(0.0, 4.7, -7.5)
    camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-5.0 * delta))
    camera.look_at(pos + Vector3(0.0, 1.0, 2.0), Vector3.UP)
    _animate(delta)

func _animate(delta:float):
    for h in hazards:
        if is_instance_valid(h):
            var bx:float = h.get_meta("base_x")
            var ph:float = h.get_meta("phase")
            var sp:float = h.get_meta("speed")
            var amp:float = h.get_meta("amp")
            h.position.x = bx + sin(elapsed * sp + ph) * amp
            h.rotate_y(delta * 1.3)
    for c in crystals:
        if is_instance_valid(c) and not c.is_queued_for_deletion():
            var mi := c.get_child(0) as Node3D
            mi.position.y = sin(elapsed * 2.5 + c.position.z) * 0.15
            mi.scale = Vector3.ONE * (1.0 + 0.1 * sin(elapsed * 5.0 + c.position.z))
    gate.rotate_y(delta * 0.8)

func _activate_echo():
    if not LEVELS[level_index].echo:
        message_label.text = "Le Cœur d'Écho s'éveille au niveau 3."
        return
    echo_active = true
    echo_timer = ECHO_DURATION
    echo_platform.visible = true
    echo_platform.position.y = BRIDGE_ACTIVE_Y
    echo_platform_body.visible = true
    echo_platform_body.position.y = BRIDGE_ACTIVE_Y
    message_label.text = "RÉSONANCE ! Le pont existe pendant 7 secondes."
    _update_hud()

func _deactivate_echo():
    echo_active = false
    echo_platform.visible = false
    echo_platform.position.y = BRIDGE_HIDDEN_Y
    echo_platform_body.visible = false
    echo_platform_body.position.y = BRIDGE_HIDDEN_Y
    _update_hud()

func _complete_level():
    won = true
    win_cooldown = 0.7
    player.velocity = Vector3.ZERO
    if level_index == 19:
        message_label.text = "FIN : le Cœur d'Écho a retrouvé sa mémoire. Appuie sur ÉCHO pour rejouer."
    else:
        message_label.text = "NIVEAU %d TERMINÉ !  Appuie sur ÉCHO (ou SAUT) pour continuer." % (level_index + 1)

func _advance():
    pulse_requested = false
    jump_buffer = 0.0
    if level_index < 19:
        _load_level(level_index + 1)
    else:
        _load_level(0)
