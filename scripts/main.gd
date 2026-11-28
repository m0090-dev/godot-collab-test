extends Node3D
## 3Dラン + ノベル風サンプル（director-test-1 で追加、2026-11-28）。
## 広場を走り回れる3Dの上に、ノベル風のセリフ枠を重ねた形。
## 移動: WASD / 矢印キー / 画面右のボタン（前・左・後・右）。
## 「進む」でセリフが進み、最初だけキャラがぴょんと跳ねる演出が入る。

const LINES: Array[String] = [
	"3Dの広場に着いたよ。走り回ってみて。",
	"今、ぴょんと跳ねる演出がかかってる。",
	"セリフ枠はノベル風のまま、下に残してあるよ。",
	"おわり。走れるし、会話も進む。これが両立の形。",
]

const SPEED := 6.0
const GRAVITY := 24.0

var _index := 0
var _pad := {"up": false, "down": false, "left": false, "right": false}

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Camera3D = $Camera
@onready var _dialogue_label: Label = $UI/DialoguePanel/DialogueLabel


func _ready() -> void:
	_show_line()


func _physics_process(delta: float) -> void:
	var input_dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up") or _pad["up"]:
		input_dir.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down") or _pad["down"]:
		input_dir.z += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left") or _pad["left"]:
		input_dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right") or _pad["right"]:
		input_dir.x += 1.0
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	var vel := _player.velocity
	if not _player.is_on_floor():
		vel.y -= GRAVITY * delta
	vel.x = input_dir.x * SPEED
	vel.z = input_dir.z * SPEED
	if input_dir != Vector3.ZERO:
		var target_yaw := atan2(-input_dir.x, -input_dir.z)
		_player.rotation.y = lerp_angle(_player.rotation.y, target_yaw, 0.2)
	_player.velocity = vel
	_player.move_and_slide()


func _process(_delta: float) -> void:
	_camera.global_position = _player.global_position + Vector3(0.0, 11.0, 9.0)
	_camera.look_at(_player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)


func _show_line() -> void:
	_dialogue_label.text = LINES[_index]


func _on_next_button_pressed() -> void:
	if _index == 0 and _player.is_on_floor():
		_player.velocity.y = 7.5
	_index = mini(_index + 1, LINES.size() - 1)
	_show_line()


func _on_pad_down(dir: String) -> void:
	_pad[dir] = true


func _on_pad_up(dir: String) -> void:
	_pad[dir] = false
