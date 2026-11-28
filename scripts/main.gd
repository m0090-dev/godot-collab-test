extends Node3D
## ノベル → 3D一人称ホラー探索 → ノベル、の往復サンプル（director-test-1、2026-11-28）。
## 元ネタは Space の「逃げるゲーム ― 霧の森」:
## 霧の森を懐中電灯で進み、光の欠片を5つ集めて北の鳥居から脱出する。
## 追跡者は顔のない黒い影。懐中電灯を向け続けると足止めできて後退する。
## 幽霊の顔アップ等は使わない（気配メーターと赤いビネットで表現）。
##
## 流れ: ノベル(導入) → 探索(一人称3D) → 達成でノベル(結末)に戻る。
## 探索の操作: WASD / 矢印キー / 画面左下のボタンで移動、
## 画面ドラッグで見回し、Shift / ダッシュボタン長押しでダッシュ（スタミナあり）。

const SHARD_POSITIONS: Array[Vector3] = [
	Vector3(-12, 1, -8), Vector3(14, 1, -14), Vector3(-20, 1, -26),
	Vector3(8, 1, -30), Vector3(22, 1, 10),
]
const GATE_POS := Vector3(0, 0, -37)
const START_LINES: Array[String] = [
	"夜の森に着いた。ここから先は、懐中電灯だけが頼りだ。",
	"光の欠片を5つ集めて、北の鳥居から出る。それが約束。",
	"……行こう。何か、いる気配がする。",
]
const END_LINES: Array[String] = [
	"鳥居をくぐった。森の音が、すっと遠くなった。",
	"欠片は全部、ポケットの中で小さく光っている。",
	"おわり。探索パート、クリアだよ。",
]

const WALK_SPEED := 4.2
const DASH_SPEED := 6.8
const GRAVITY := 24.0

var _mode := "novel"  # novel / explore / over
var _lines: Array[String] = START_LINES
var _index := 0
var _yaw := 0.0
var _pitch := 0.0
var _pad := {"up": false, "down": false, "left": false, "right": false, "dash": false}
var _stamina := 100.0
var _shards: Array = []  # {node, pos, taken}
var _shard_count := 0
var _chaser: Node3D
var _chaser_pos := Vector3(-18, 0, 0)
var _explore_time := 0.0
var _message_timer := 0.0
var _rng := RandomNumberGenerator.new()

@onready var _player: CharacterBody3D = $Player
@onready var _head: Node3D = $Player/Head
@onready var _camera: Camera3D = $Player/Head/Camera
@onready var _explore_root: Node3D = $ExploreRoot
@onready var _novel_layer: CanvasLayer = $NovelLayer
@onready var _hud: CanvasLayer = $HUD
@onready var _dialogue_label: Label = $NovelLayer/DialoguePanel/DialogueLabel
@onready var _objective_label: Label = $HUD/ObjectiveLabel
@onready var _presence_label: Label = $HUD/PresenceLabel
@onready var _stamina_label: Label = $HUD/StaminaLabel
@onready var _message_label: Label = $HUD/MessageLabel
@onready var _vignette: ColorRect = $HUD/Vignette
@onready var _retry_button: Button = $HUD/RetryButton


func _ready() -> void:
	_rng.seed = 12345
	_build_forest()
	_show_line()
	_set_mode("novel")


func _set_mode(mode: String) -> void:
	_mode = mode
	_novel_layer.visible = mode == "novel"
	_hud.visible = mode != "novel"
	_explore_root.visible = mode != "novel"
	_player.visible = mode != "novel"
	_retry_button.visible = mode == "over"


func _show_line() -> void:
	_dialogue_label.text = _lines[_index]


func _on_next_button_pressed() -> void:
	if _mode != "novel":
		return
	if _index < _lines.size() - 1:
		_index += 1
		_show_line()
	elif _lines == START_LINES:
		_start_explore()


func _start_explore() -> void:
	_reset_explore()
	_set_mode("explore")
	_show_message("欠片を5つ集めて、北の鳥居へ", 3.0)


func _reset_explore() -> void:
	_player.position = Vector3(0, 1, 34)
	_player.velocity = Vector3.ZERO
	_yaw = 0.0
	_pitch = 0.0
	_chaser_pos = Vector3(-18, 0, 0)
	_shard_count = 0
	_stamina = 100.0
	_explore_time = 0.0
	for s in _shards:
		s["taken"] = false
		(s["node"] as Node3D).visible = true
	_update_objective()


func _game_over() -> void:
	_set_mode("over")
	_message_label.text = "捕まった…… 生存時間 %d 秒" % int(_explore_time)


func _clear() -> void:
	_lines = END_LINES
	_index = 0
	_show_line()
	_set_mode("novel")


func _on_retry_button_pressed() -> void:
	_reset_explore()
	_set_mode("explore")
	_message_label.text = ""


func _show_message(text: String, seconds: float) -> void:
	_message_label.text = text
	_message_timer = seconds


func _update_objective() -> void:
	_objective_label.text = "光の欠片 %d / 5" % _shard_count


func _unhandled_input(event: InputEvent) -> void:
	if _mode != "explore":
		return
	var drag := Vector2.ZERO
	if event is InputEventScreenDrag:
		drag = (event as InputEventScreenDrag).relative
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag = (event as InputEventMouseMotion).relative
	if drag != Vector2.ZERO:
		_yaw -= drag.x * 0.005
		_pitch = clampf(_pitch - drag.y * 0.005, -1.2, 1.2)


func _physics_process(delta: float) -> void:
	if _mode != "explore":
		return
	_explore_time += delta
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			_message_label.text = ""

	# 移動（視点の向き基準）
	var input_dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up") or _pad["up"]:
		input_dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down") or _pad["down"]:
		input_dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left") or _pad["left"]:
		input_dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right") or _pad["right"]:
		input_dir.x += 1.0
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	var want_dash: bool = Input.is_physical_key_pressed(KEY_SHIFT) or bool(_pad["dash"])
	var dashing: bool = want_dash and _stamina > 1.0 and input_dir != Vector2.ZERO
	if dashing:
		_stamina = maxf(_stamina - 30.0 * delta, 0.0)
	else:
		_stamina = minf(_stamina + 15.0 * delta, 100.0)
	_stamina_label.text = "スタミナ %d" % int(_stamina)
	var speed := DASH_SPEED if dashing else WALK_SPEED

	var forward := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	var move := (right * input_dir.x - forward * input_dir.y) * -1.0
	# move は入力をワールド方向へ変換したもの（前が -forward にならないよう整理）
	move = forward * -input_dir.y + right * input_dir.x

	var vel := _player.velocity
	if not _player.is_on_floor():
		vel.y -= GRAVITY * delta
	vel.x = move.x * speed
	vel.z = move.z * speed
	_player.velocity = vel
	_player.rotation.y = _yaw
	_head.rotation.x = _pitch
	_player.move_and_slide()
	_player.position.x = clampf(_player.position.x, -38.0, 38.0)
	_player.position.z = clampf(_player.position.z, -38.0, 38.0)

	_update_shards(delta)
	_update_chaser(delta)

	# 脱出判定
	if _shard_count >= 5:
		var to_gate := Vector2(_player.position.x - GATE_POS.x, _player.position.z - GATE_POS.z)
		if to_gate.length() < 3.0:
			_clear()


func _update_shards(delta: float) -> void:
	for s in _shards:
		if s["taken"]:
			continue
		var node := s["node"] as Node3D
		node.rotation.y += delta * 2.0
		node.position.y = 1.0 + sin(_explore_time * 2.0 + s["pos"].x) * 0.2
		var d := Vector2(_player.position.x - s["pos"].x, _player.position.z - s["pos"].z).length()
		if d < 1.8:
			s["taken"] = true
			node.visible = false
			_shard_count += 1
			_update_objective()
			if _shard_count >= 5:
				_show_message("全部集まった。北の鳥居へ！", 3.0)
			else:
				_show_message("欠片を拾った（%d / 5）" % _shard_count, 2.0)


func _update_chaser(delta: float) -> void:
	var to_player := _player.position - _chaser_pos
	to_player.y = 0.0
	var dist := to_player.length()
	var dir := to_player / maxf(dist, 0.001)

	# 懐中電灯（カメラ正面）に捉えている間は足止め＋後退
	var cam_forward := -_camera.global_transform.basis.z
	var lit := cam_forward.dot(dir) > 0.90 and dist < 14.0
	if lit:
		_chaser_pos -= dir * 1.6 * delta
	else:
		_chaser_pos += dir * 3.1 * delta
	_chaser.position = _chaser_pos + Vector3(0, 1.1 + sin(_explore_time * 1.7) * 0.08, 0)
	if dist > 0.01:
		_chaser.rotation.y = atan2(-dir.x, -dir.z)

	# 気配の表現（メーター＋赤ビネット）
	var presence := clampf(1.0 - dist / 22.0, 0.0, 1.0)
	_presence_label.text = "気配 %d%%" % int(presence * 100.0)
	var c := _vignette.color
	c.a = presence * 0.45
	_vignette.color = c

	if dist < 1.3:
		_game_over()


func _on_pad_down(dir: String) -> void:
	_pad[dir] = true


func _on_pad_up(dir: String) -> void:
	_pad[dir] = false


func _mat(color: Color, emission := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if emission:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.0
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material, collision := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if collision:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.position = pos
		body.add_child(shape)
		parent.add_child(body)
	return mi


func _build_forest() -> void:
	var ground_mat := _mat(Color(0.05, 0.09, 0.05))
	_box(_explore_root, Vector3(84, 1, 84), Vector3(0, -0.5, 0), ground_mat, true)

	# 木々（幹＋葉）: 決め打ち乱数で配置。 spawn / 欠片 / 鳥居の近くは空ける
	var trunk_mat := _mat(Color(0.12, 0.08, 0.05))
	var leaf_mat := _mat(Color(0.04, 0.12, 0.06))
	var avoid: Array[Vector3] = [Vector3(0, 0, 34), GATE_POS]
	for p in SHARD_POSITIONS:
		avoid.append(p)
	var placed := 0
	var tries := 0
	while placed < 46 and tries < 300:
		tries += 1
		var pos := Vector3(_rng.randf_range(-38.0, 38.0), 0, _rng.randf_range(-38.0, 38.0))
		var ok := true
		for a in avoid:
			if Vector2(pos.x - a.x, pos.z - a.z).length() < 4.0:
				ok = false
		if not ok:
			continue
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.22
		trunk.bottom_radius = 0.34
		trunk.height = 7.0
		var tmi := MeshInstance3D.new()
		tmi.mesh = trunk
		tmi.position = pos + Vector3(0, 3.5, 0)
		tmi.material_override = trunk_mat
		_explore_root.add_child(tmi)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4
		cyl.height = 7.0
		shape.shape = cyl
		body.position = pos + Vector3(0, 3.5, 0)
		body.add_child(shape)
		_explore_root.add_child(body)
		var leaves := CylinderMesh.new()
		leaves.top_radius = 0.1
		leaves.bottom_radius = 2.0
		leaves.height = 5.0
		var lmi := MeshInstance3D.new()
		lmi.mesh = leaves
		lmi.position = pos + Vector3(0, 8.0, 0)
		lmi.material_override = leaf_mat
		_explore_root.add_child(lmi)
		placed += 1

	# 鳥居（北）
	var torii_mat := _mat(Color(0.55, 0.08, 0.06))
	for sx in [-3.0, 3.0]:
		var pillar := CylinderMesh.new()
		pillar.top_radius = 0.35
		pillar.bottom_radius = 0.35
		pillar.height = 5.5
		var pmi := MeshInstance3D.new()
		pmi.mesh = pillar
		pmi.position = GATE_POS + Vector3(sx, 2.75, 0)
		pmi.material_override = torii_mat
		_explore_root.add_child(pmi)
	_box(_explore_root, Vector3(9.5, 0.8, 0.9), GATE_POS + Vector3(0, 5.6, 0), torii_mat)
	_box(_explore_root, Vector3(7.0, 0.6, 0.7), GATE_POS + Vector3(0, 4.4, 0), torii_mat)

	# 光の欠片
	var shard_mat := _mat(Color(0.6, 0.95, 1.0), true)
	for p in SHARD_POSITIONS:
		var sphere := SphereMesh.new()
		sphere.radius = 0.35
		sphere.height = 0.7
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.position = p
		mi.material_override = shard_mat
		_explore_root.add_child(mi)
		_shards.append({"node": mi, "pos": p, "taken": false})

	# 追跡者（顔のない黒い影）
	_chaser = Node3D.new()
	var body_mat := _mat(Color(0.01, 0.01, 0.02))
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.45
	capsule.height = 2.2
	var bmi := MeshInstance3D.new()
	bmi.mesh = capsule
	bmi.material_override = body_mat
	_chaser.add_child(bmi)
	var head := SphereMesh.new()
	head.radius = 0.32
	head.height = 0.64
	var hmi := MeshInstance3D.new()
	hmi.mesh = head
	hmi.position = Vector3(0, 1.35, 0)
	hmi.material_override = body_mat
	_chaser.add_child(hmi)
	_chaser.position = _chaser_pos
	_explore_root.add_child(_chaser)
