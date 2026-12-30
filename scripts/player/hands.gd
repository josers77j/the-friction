class_name Hands
extends Node3D

# Poses estilo Outlast 2: manos bajas/relajadas en reposo, asimétricas con herramienta,
# dos manos abrazando objetos grandes, y oferta hacia el cinturón al mirar abajo.
const LEFT_FREE_POS := Vector3(-0.34, -0.44, -0.34)
const LEFT_FREE_ROT := Vector3(-0.38, 0.24, 0.30)
const RIGHT_FREE_POS := Vector3(0.34, -0.44, -0.34)
const RIGHT_FREE_ROT := Vector3(-0.38, -0.24, -0.30)

const RIGHT_TOOL_POS := Vector3(0.24, -0.22, -0.46)
const RIGHT_TOOL_ROT := Vector3(0.10, -0.18, 0.12)

const LEFT_JACK_POS := Vector3(-0.22, -0.26, -0.44)
const LEFT_JACK_ROT := Vector3(0.06, 0.30, 0.14)
const RIGHT_JACK_POS := Vector3(0.22, -0.26, -0.44)
const RIGHT_JACK_ROT := Vector3(0.06, -0.30, -0.14)

const LEFT_TIRE_POS := Vector3(-0.30, -0.20, -0.52)
const LEFT_TIRE_ROT := Vector3(0.12, 0.44, -0.24)
const RIGHT_TIRE_POS := Vector3(0.30, -0.20, -0.52)
const RIGHT_TIRE_ROT := Vector3(0.12, -0.44, 0.24)

const GRAB_LOCAL_OFFSET := Vector3(-0.14, -0.28, -1.05)
const MIN_HOLD_HORIZ_DIST: float = 0.88
const GRAB_TIRE_DIST: float = 2.2
const MIN_TIRE_FLOOR_CLEARANCE: float = 0.08
const DROP_HOLD_DURATION: float = 0.35
const WALL_CHECK_DIST: float = 0.82
const CENTER_WALL_CHECK_DIST: float = 0.76
const TIRE_ROLL_SCROLL_STEP_RAD: float = deg_to_rad(12.0)

signal tire_grabbed(tire: TireBody)

@onready var _left_hand: Node3D = $LeftHand
@onready var _right_hand: Node3D = $RightHand
@onready var _lug_wrench_visual: Node3D = $RightHand/LugWrenchVisual
@onready var _hammer_visual: Node3D = $RightHand/HammerVisual
@onready var _oil_can_visual: Node3D = $RightHand/OilCanVisual
@onready var _jack_visual: Node3D = $RightHand/JackVisual
@onready var _marker_visual: Node3D = $RightHand/MarkerVisual
@onready var _eraser_visual: Node3D = $RightHand/EraserVisual
@onready var _lug_nuts_visual: Node3D = $RightHand/LugNutsVisual
@onready var _air_chuck_visual: Node3D = $RightHand/AirChuckVisual
@onready var _psi_gauge_visual: Node3D = $RightHand/PsiGaugeVisual
@onready var _gauge_rod: Node3D = $RightHand/PsiGaugeVisual/GaugeRod
@onready var _air_hose_visual: Node3D = $RightHand/AirHoseVisual
@onready var _hose_chuck_tip: Node3D = $RightHand/AirHoseVisual/HoseChuckTip
@onready var _hose_attach_point: Node3D = $RightHand/AirHoseVisual/HoseAttachPoint
@onready var _pliers_visual: Node3D = $RightHand/PliersVisual
@onready var _reamer_visual: Node3D = $RightHand/ReamerVisual
@onready var _plug_tool_visual: Node3D = $RightHand/PlugToolVisual

var belt_inventory: BeltInventoryState = BeltInventoryState.new()
var equipped_tool: int = ToolTypes.Type.NONE
var lug_nuts_carried: int = 0
var held_tire: TireBody = null
var held_tire_yaw_angle: float = 0.0
var held_tire_roll_angle: float = 0.0
var held_tire_blocked: bool = false
var held_tire_block_normal := Vector3.ZERO
var held_tire_pushback_depth: float = 0.0
var wall_retract_amount: float = 0.0

var _belt_rig: ToolBeltRig = null
var _wall_cast: ShapeCast3D = null
var _center_wall_cast: ShapeCast3D = null
var _tire_sweep_shape := SphereShape3D.new()
var _active_hose: AirCompressor = null
var _gauge_rod_target: float = 0.0
var _gauge_rod_current: float = 0.0
var _holder_rid: RID = RID()
var _wait_grab_release: bool = false
var _drop_hold_time: float = 0.0
var _equipped_source: Node = null
var _magnet_hub: MountedWheel = null
var _hint_hub: MountedWheel = null
var _magnet_phase: int = WheelHubSim.MagnetPhase.OUT_OF_RANGE
var _magnet_align_status: int = WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS

var _sway_spring := CameraSpring.new()
var _action_spring := CameraSpring.new()
var _idle_time: float = 0.0
var _walk_phase: float = 0.0
var _walk_blend: float = 0.0
var _offer_blend: float = 0.0
var _ready_blend: float = 0.0
var _left_pose_pos: Vector3 = LEFT_FREE_POS
var _left_pose_rot: Vector3 = LEFT_FREE_ROT
var _right_pose_pos: Vector3 = RIGHT_FREE_POS
var _right_pose_rot: Vector3 = RIGHT_FREE_ROT


func _ready() -> void:
	_sway_spring.configure(110.0, 15.0)
	_action_spring.configure(180.0, 16.0)
	_tire_sweep_shape.radius = 0.30
	_update_tool_visuals()
	_emit_belt_changed()


func _exit_tree() -> void:
	_clear_magnet_state()
	if has_tire():
		_clear_collision_exception(held_tire)


func attach_belt_rig(rig: ToolBeltRig) -> void:
	_belt_rig = rig
	if _belt_rig != null:
		_belt_rig.refresh_visuals()


func attach_wall_cast(cast: ShapeCast3D) -> void:
	_wall_cast = cast


func attach_wall_casts(hand_cast: ShapeCast3D, center_cast: ShapeCast3D) -> void:
	_wall_cast = hand_cast
	_center_wall_cast = center_cast


static func evaluate_blocked_velocity(velocity: Vector3, block_normal: Vector3) -> Vector3:
	var flat_n := Vector3(block_normal.x, 0.0, block_normal.z)
	if flat_n.length_squared() < 0.0001:
		return velocity
	flat_n = flat_n.normalized()
	var flat_v := Vector3(velocity.x, 0.0, velocity.z)
	var into_wall: float = flat_v.dot(flat_n)
	if into_wall < 0.0:
		flat_v -= flat_n * into_wall
		return Vector3(flat_v.x, velocity.y, flat_v.z)
	return velocity


static func compute_min_body_clearance(
	axle: Vector3,
	flat_fwd: Vector3,
	wheel_scale: float = 1.0
) -> float:
	var ws: float = maxf(0.5, wheel_scale)
	var face_dot: float = absf(axle.normalized().dot(flat_fwd.normalized())) if axle.length_squared() > 0.0001 and flat_fwd.length_squared() > 0.0001 else 0.0
	var tire_fwd_half: float = lerpf(TireBody.RADIUS * ws, TireBody.WIDTH * 0.5 * ws, face_dot)
	return 0.36 + tire_fwd_half + 0.02


static func evaluate_pushback_step(depth: float, block_normal: Vector3) -> Vector3:
	if depth <= 0.01 or absf(block_normal.y) > 0.7:
		return Vector3.ZERO
	var flat_n := Vector3(block_normal.x, 0.0, block_normal.z)
	if flat_n.length_squared() < 0.04:
		return Vector3.ZERO
	var step_len: float = minf(depth * 0.35, 0.02)
	return flat_n.normalized() * step_len


static func compute_held_tire_raw_target(
	camera: Camera3D,
	player_pos: Vector3,
	player_basis: Basis,
	handling: Dictionary,
	wheel_scale: float = 1.0
) -> Vector3:
	var ws: float = maxf(0.5, wheel_scale)
	var flat_fwd := Vector3(-player_basis.z.x, 0.0, -player_basis.z.z)
	if flat_fwd.length_squared() < 0.0001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()
	var right := Vector3(player_basis.x.x, 0.0, player_basis.x.z)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()

	var cam_target: Vector3 = camera.to_global(GRAB_LOCAL_OFFSET)
	var min_y: float = player_pos.y + TireBody.RADIUS * ws + MIN_TIRE_FLOOR_CLEARANCE
	var max_y: float = maxf(min_y, player_pos.y + float(handling["max_lift_offset_y"]))
	var target_y: float = clampf(cam_target.y, min_y, max_y)

	var horiz_dist: float = maxf(MIN_HOLD_HORIZ_DIST, 0.78 + TireBody.RADIUS * ws * 0.35)
	return Vector3(player_pos.x, target_y, player_pos.z) + flat_fwd * horiz_dist + right * -0.10


func get_carry_speed_mult(default_mult: float) -> float:
	if has_tire():
		return float(held_tire.get_handling_profile()["carry_speed_mult"])
	return default_mult


static func evaluate_wall_retract(
	has_hit: bool,
	hit_fraction: float,
	tool_reach: float,
	check_dist: float
) -> float:
	if not has_hit:
		return 0.0
	var hit_dist: float = clampf(hit_fraction, 0.0, 1.0) * maxf(0.1, check_dist)
	if hit_dist >= tool_reach:
		return 0.0
	return clampf((tool_reach - hit_dist) / maxf(0.12, tool_reach - 0.16), 0.0, 1.0)


func is_offering_to_belt() -> bool:
	return _belt_rig != null and _belt_rig.active_offer_slot != -1


func is_looking_at_belt() -> bool:
	return _belt_rig != null and _belt_rig.is_looking_down_at_belt


func get_left_wrist_global() -> Vector3:
	return _left_hand.to_global(Vector3(0.0, 0.0, 0.07))


func get_right_wrist_global() -> Vector3:
	return _right_hand.to_global(Vector3(0.0, 0.0, 0.07))


func get_hose_attach_global() -> Vector3:
	if _hose_attach_point != null:
		return _hose_attach_point.global_position
	return _right_hand.global_position


func get_hose_attachment() -> int:
	if _active_hose != null and is_instance_valid(_active_hose):
		return _active_hose.attached_attachment
	return ToolTypes.HoseAttachment.NONE


func set_psi_gauge_reading(psi: float) -> void:
	_gauge_rod_target = clampf(psi / 60.0, 0.0, 1.0) * 0.095


func update_locomotion(
	delta: float,
	local_vel: Vector3,
	is_grounded: bool,
	is_crouching: bool,
	has_world_focus: bool
) -> void:
	var horiz_speed: float = Vector2(local_vel.x, local_vel.z).length()
	var walking_now: bool = is_grounded and horiz_speed > 0.15
	var target_walk: float = clampf(horiz_speed / 3.5, 0.0, 1.2) if walking_now else 0.0
	_walk_blend = lerpf(_walk_blend, target_walk, 1.0 - exp(-8.0 * delta))
	if walking_now:
		var freq: float = 6.2 if is_crouching else 7.6
		_walk_phase += delta * freq * maxf(0.5, target_walk)

	var want_ready: float = 1.0 if (has_world_focus and equipped_tool == ToolTypes.Type.NONE and not has_tire()) else 0.0
	_ready_blend = lerpf(_ready_blend, want_ready, 1.0 - exp(-9.0 * delta))


func _process(delta: float) -> void:
	_idle_time += delta
	var sway: Vector3 = _sway_spring.step(delta, Vector3.ZERO)
	var action: Vector3 = _action_spring.step(delta, Vector3.ZERO)

	var offer_target: float = 1.0 if is_offering_to_belt() else 0.0
	_offer_blend = lerpf(_offer_blend, offer_target, 1.0 - exp(-10.0 * delta))

	var target_left_pos: Vector3 = LEFT_FREE_POS
	var target_left_rot: Vector3 = LEFT_FREE_ROT
	var target_right_pos: Vector3 = RIGHT_FREE_POS
	var target_right_rot: Vector3 = RIGHT_FREE_ROT

	if has_tire():
		target_left_pos = LEFT_TIRE_POS
		target_left_rot = LEFT_TIRE_ROT
		target_right_pos = RIGHT_TIRE_POS
		target_right_rot = RIGHT_TIRE_ROT
	elif ToolTypes.is_two_handed(equipped_tool):
		target_left_pos = LEFT_JACK_POS
		target_left_rot = LEFT_JACK_ROT
		target_right_pos = RIGHT_JACK_POS
		target_right_rot = RIGHT_JACK_ROT
	elif equipped_tool != ToolTypes.Type.NONE:
		target_left_pos = LEFT_FREE_POS
		target_left_rot = LEFT_FREE_ROT
		target_right_pos = RIGHT_TOOL_POS
		target_right_rot = RIGHT_TOOL_ROT
	else:
		# Manos libres: leve preparación de la mano derecha cuando apuntas a un objeto
		target_right_pos = RIGHT_FREE_POS + Vector3(-0.04, 0.09, -0.06) * _ready_blend
		target_right_rot = RIGHT_FREE_ROT.lerp(Vector3(-0.14, -0.18, -0.12), _ready_blend)

	if _offer_blend > 0.001 and equipped_tool != ToolTypes.Type.NONE and not has_tire():
		var offer_bob: float = sin(_idle_time * 4.2) * 0.014
		var offer_pos := Vector3(0.06, -0.33 + offer_bob, -0.38)
		if _belt_rig != null:
			var slot_local: Vector3 = to_local(_belt_rig.get_offer_slot_global_pos())
			offer_pos = Vector3(
				clampf(slot_local.x, -0.26, 0.28),
				clampf(slot_local.y + 0.14 + offer_bob, -0.38, -0.18),
				clampf(slot_local.z + 0.04, -0.46, -0.28)
			)
		var offer_rot := Vector3(deg_to_rad(-38.0), deg_to_rad(28.0), deg_to_rad(26.0))
		target_right_pos = target_right_pos.lerp(offer_pos, _offer_blend)
		target_right_rot = target_right_rot.lerp(offer_rot, _offer_blend)

	var target_retract: float = 0.0
	if not has_tire() and not is_offering_to_belt() and is_inside_tree():
		var reach: float = _get_tool_wall_reach()
		if _wall_cast != null:
			_wall_cast.force_shapecast_update()
			target_retract = maxf(
				target_retract,
				evaluate_wall_retract(
					_wall_cast.is_colliding(),
					_wall_cast.get_closest_collision_safe_fraction(),
					reach,
					WALL_CHECK_DIST
				)
			)
		if _center_wall_cast != null:
			_center_wall_cast.force_shapecast_update()
			target_retract = maxf(
				target_retract,
				evaluate_wall_retract(
					_center_wall_cast.is_colliding(),
					_center_wall_cast.get_closest_collision_safe_fraction(),
					reach,
					CENTER_WALL_CHECK_DIST
				)
			)
	wall_retract_amount = lerpf(wall_retract_amount, target_retract, 1.0 - exp(-16.0 * delta))

	if wall_retract_amount > 0.001:
		var r: float = wall_retract_amount
		target_right_pos += Vector3(-0.10, -0.14, 0.32) * r
		target_right_rot += Vector3(1.10, 0.92, 0.45) * r
		if ToolTypes.is_two_handed(equipped_tool):
			target_left_pos += Vector3(0.10, -0.14, 0.32) * r
			target_left_rot += Vector3(1.10, -0.92, -0.45) * r

	var pose_t: float = 1.0 - exp(-11.0 * delta)
	_left_pose_pos = _left_pose_pos.lerp(target_left_pos, pose_t)
	_left_pose_rot = _left_pose_rot.lerp(target_left_rot, pose_t)
	_right_pose_pos = _right_pose_pos.lerp(target_right_pos, pose_t)
	_right_pose_rot = _right_pose_rot.lerp(target_right_rot, pose_t)

	var breath_y: float = sin(_idle_time * 1.9) * 0.005
	var breath_x: float = cos(_idle_time * 0.95) * 0.0025
	var swing_z: float = sin(_walk_phase) * 0.032 * _walk_blend
	var swing_y: float = absf(cos(_walk_phase)) * 0.014 * _walk_blend

	var sway_pos := Vector3(
		clampf(sway.x, -0.055, 0.055),
		clampf(sway.y, -0.055, 0.055),
		0.0
	)
	var sway_rot := Vector3(
		clampf(sway.y * 1.4, -0.12, 0.12),
		clampf(-sway.x * 1.8, -0.15, 0.15),
		clampf(-sway.x * 1.2, -0.12, 0.12)
	)

	var left_swing := Vector3(breath_x, breath_y + swing_y, swing_z)
	var right_swing := Vector3(-breath_x, -breath_y + swing_y, -swing_z)

	_left_hand.position = _left_pose_pos + left_swing + sway_pos
	_left_hand.rotation = _left_pose_rot + sway_rot

	_right_hand.position = _right_pose_pos + right_swing + sway_pos + action
	_right_hand.rotation = _right_pose_rot + sway_rot + Vector3(action.y * 1.8, 0.0, action.x * 1.6)

	if _gauge_rod != null:
		_gauge_rod_current = lerpf(_gauge_rod_current, _gauge_rod_target, 1.0 - exp(-12.0 * delta))
		_gauge_rod.position.z = 0.02 + _gauge_rod_current


func add_look_sway(delta_yaw: float, delta_pitch: float) -> void:
	_sway_spring.add_impulse(Vector3(
		clampf(-delta_yaw * 3.2, -0.65, 0.65),
		clampf(delta_pitch * 3.2, -0.65, 0.65),
		0.0
	))


func play_right_action() -> void:
	_action_spring.add_impulse(Vector3(0.0, 0.18, -1.65))


func play_belt_tuck() -> void:
	_action_spring.add_impulse(Vector3(-0.35, -1.35, 0.45))


func play_belt_draw() -> void:
	_action_spring.add_impulse(Vector3(0.25, 1.15, -0.45))


func equip_tool(tool_type: int, source_pickup: Node = null) -> void:
	if _active_hose != null and source_pickup != _active_hose:
		var old_hose: AirCompressor = _active_hose
		_active_hose = null
		if is_instance_valid(old_hose):
			old_hose.return_to_rack()

	if equipped_tool != ToolTypes.Type.NONE and source_pickup != _equipped_source:
		if ToolTypes.fits_on_belt(equipped_tool) and BeltInventorySim.can_store_tool(belt_inventory, equipped_tool):
			var res: Dictionary = BeltInventorySim.evaluate_store_tool(belt_inventory, equipped_tool)
			if bool(res.get("ok", false)):
				BeltInventorySim.apply_store_tool(belt_inventory, int(res["slot"]), equipped_tool, _equipped_source)
				_emit_belt_changed()
		elif _equipped_source != null and is_instance_valid(_equipped_source):
			if _equipped_source.has_method("return_to_rack"):
				_equipped_source.call("return_to_rack")

	equipped_tool = tool_type
	_equipped_source = source_pickup
	if tool_type != ToolTypes.Type.PSI_GAUGE:
		_gauge_rod_target = 0.0
	if Input.is_action_pressed("hand_right"):
		_wait_grab_release = true
	play_belt_draw()
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))


func equip_air_hose(hose: AirCompressor) -> void:
	_active_hose = hose
	equip_tool(ToolTypes.Type.AIR_HOSE, hose)
	_active_hose = hose
	_update_tool_visuals()


func stow_tool_in_belt(preferred_slot: int = -1) -> bool:
	if equipped_tool == ToolTypes.Type.LUG_NUTS:
		return stow_lug_nuts_in_pouch()
	var res: Dictionary = BeltInventorySim.evaluate_store_tool(belt_inventory, equipped_tool, preferred_slot)
	if not bool(res.get("ok", false)):
		var reason: String = String(res.get("reason", ""))
		if reason == "belt_full":
			UiEvents.emit_message_requested("MSG_BELT_FULL", 1.8)
		elif reason == "not_small":
			UiEvents.emit_message_requested("MSG_BELT_TOO_LARGE", 1.8)
		return false

	BeltInventorySim.apply_store_tool(belt_inventory, int(res["slot"]), equipped_tool, _equipped_source)
	equipped_tool = ToolTypes.Type.NONE
	_equipped_source = null
	if Input.is_action_pressed("hand_right"):
		_wait_grab_release = true
	play_belt_tuck()
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	_emit_belt_changed()
	UiEvents.emit_message_requested("MSG_BELT_STORED", 1.6)
	return true


func take_tool_from_belt(slot: int) -> bool:
	var eval_res: Dictionary = BeltInventorySim.evaluate_take_from_slot(belt_inventory, slot, equipped_tool)
	if not bool(eval_res.get("ok", false)):
		if String(eval_res.get("reason", "")) == "hands_full_heavy":
			UiEvents.emit_message_requested("MSG_BELT_TOO_LARGE", 1.8)
		return false

	var hand_tool_to_swap: int = equipped_tool if ToolTypes.fits_on_belt(equipped_tool) else ToolTypes.Type.NONE
	var hand_source_to_swap: Node = _equipped_source if ToolTypes.fits_on_belt(equipped_tool) else null
	var taken: Dictionary = BeltInventorySim.apply_take_from_slot(
		belt_inventory,
		slot,
		hand_tool_to_swap,
		hand_source_to_swap
	)
	equipped_tool = int(taken["tool"])
	_equipped_source = taken["source"] as Node
	if Input.is_action_pressed("hand_right"):
		_wait_grab_release = true
	play_belt_draw()
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	_emit_belt_changed()
	return true


func equip_lug_nuts_from_pouch() -> bool:
	if belt_inventory.lug_nuts <= 0:
		return false
	if ToolTypes.carry_class(equipped_tool) == ToolTypes.CarryClass.HANDS_ONLY:
		UiEvents.emit_message_requested("MSG_BELT_TOO_LARGE", 1.8)
		return false
	if ToolTypes.fits_on_belt(equipped_tool):
		if BeltInventorySim.can_store_tool(belt_inventory, equipped_tool):
			var res: Dictionary = BeltInventorySim.evaluate_store_tool(belt_inventory, equipped_tool)
			BeltInventorySim.apply_store_tool(belt_inventory, int(res["slot"]), equipped_tool, _equipped_source)
			_emit_belt_changed()
		elif _equipped_source != null and is_instance_valid(_equipped_source) and _equipped_source.has_method("return_to_rack"):
			_equipped_source.call("return_to_rack")

	equipped_tool = ToolTypes.Type.LUG_NUTS
	_equipped_source = null
	if Input.is_action_pressed("hand_right"):
		_wait_grab_release = true
	play_belt_draw()
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	return true


func stow_lug_nuts_in_pouch() -> bool:
	if equipped_tool != ToolTypes.Type.LUG_NUTS:
		return false
	equipped_tool = ToolTypes.Type.NONE
	_equipped_source = null
	if Input.is_action_pressed("hand_right"):
		_wait_grab_release = true
	play_belt_tuck()
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	UiEvents.emit_message_requested("MSG_LUG_NUTS_STORED", 1.6)
	return true


func get_equipped_source() -> Node:
	return _equipped_source


func consume_equipped_tool() -> void:
	equipped_tool = ToolTypes.Type.NONE
	_equipped_source = null
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))


func drop_tool() -> bool:
	if equipped_tool == ToolTypes.Type.NONE:
		return false
	if equipped_tool == ToolTypes.Type.LUG_NUTS:
		return stow_lug_nuts_in_pouch()
	if _equipped_source != null and is_instance_valid(_equipped_source):
		if _equipped_source.has_method("return_to_rack"):
			_equipped_source.call("return_to_rack")
	_active_hose = null
	equipped_tool = ToolTypes.Type.NONE
	_equipped_source = null
	_update_tool_visuals()
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	UiEvents.emit_message_requested("MSG_TOOL_DROPPED", 1.8)
	return true


func add_lug_nut(amount: int = 1, silent: bool = false) -> void:
	belt_inventory.lug_nuts = BeltInventorySim.evaluate_add_lug_nuts(belt_inventory, amount)
	lug_nuts_carried = belt_inventory.lug_nuts
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_lug_nuts_changed(lug_nuts_carried)
	if not silent:
		UiEvents.emit_message_requested("MSG_LUG_PICKED_UP", 1.5)


func consume_lug_nut() -> bool:
	var res: Dictionary = BeltInventorySim.evaluate_consume_lug_nut(belt_inventory)
	if not bool(res["ok"]):
		return false
	belt_inventory.lug_nuts = int(res["next_count"])
	lug_nuts_carried = belt_inventory.lug_nuts
	if belt_inventory.lug_nuts <= 0 and equipped_tool == ToolTypes.Type.LUG_NUTS:
		equipped_tool = ToolTypes.Type.NONE
		_equipped_source = null
		_update_tool_visuals()
		UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	if _belt_rig != null:
		_belt_rig.refresh_visuals()
	UiEvents.emit_lug_nuts_changed(lug_nuts_carried)
	return true


func consume_held_tire() -> TireState:
	if not has_tire():
		return null
	_clear_magnet_state()
	var tire: TireBody = held_tire
	var saved_state: TireState = tire.state
	held_tire = null
	held_tire_blocked = false
	held_tire_block_normal = Vector3.ZERO
	held_tire_pushback_depth = 0.0
	_wait_grab_release = true
	_clear_collision_exception(tire)
	tire.queue_free()
	return saved_state


func has_tire() -> bool:
	return held_tire != null and is_instance_valid(held_tire)


func is_tire_magnetized() -> bool:
	return has_tire() and _magnet_hub != null and is_instance_valid(_magnet_hub)


func get_magnet_prompt_key() -> String:
	if not has_tire() or _magnet_phase == WheelHubSim.MagnetPhase.OUT_OF_RANGE:
		return ""
	match _magnet_phase:
		WheelHubSim.MagnetPhase.HINT_WRONG_FACE:
			if _magnet_align_status == WheelHubSim.MountAlignStatus.WRONG_FACE_BACKWARDS:
				return "PROMPT_MOUNT_WHEEL_BACKWARDS"
			return "PROMPT_MOUNT_WHEEL_FACE"
		WheelHubSim.MagnetPhase.HINT_APPROACH:
			return "PROMPT_MOUNT_MOVE_CLOSER"
		WheelHubSim.MagnetPhase.MAGNET_HOVER_ALIGN_HOLES:
			if _magnet_align_status == WheelHubSim.MountAlignStatus.READY:
				return "PROMPT_MAGNET_SNAPPING"
			return "PROMPT_MAGNET_SCROLL_ALIGN"
		WheelHubSim.MagnetPhase.SNAP_MOUNT_NOW:
			return "PROMPT_MAGNET_SNAPPING"
		_:
			return ""


func _clear_magnet_state() -> void:
	if _hint_hub != null and is_instance_valid(_hint_hub):
		_hint_hub.set_magnet_feedback(WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS, false)
	if has_tire():
		held_tire.set_magnet_mode(false)
	_magnet_hub = null
	_hint_hub = null
	_magnet_phase = WheelHubSim.MagnetPhase.OUT_OF_RANGE
	_magnet_align_status = WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS


func update_magnet_snap(player: Player) -> bool:
	if not has_tire() or held_tire.state == null or held_tire.state.assembly_state != TireState.AssemblyState.FULL_WHEEL or not is_inside_tree():
		_clear_magnet_state()
		return false

	var handling: Dictionary = held_tire.get_handling_profile()
	var ws: float = held_tire.get_wheel_scale()
	var raw_target: Vector3 = compute_held_tire_raw_target(
		player.camera,
		player.global_position,
		player.global_transform.basis,
		handling,
		ws
	)

	var best_hub: MountedWheel = null
	var best_eval: Dictionary = {}
	var best_dist: float = INF
	var tire_axle: Vector3 = get_held_tire_desired_axle(player.global_transform.basis)
	for node in get_tree().get_nodes_in_group("wheel_hubs"):
		if not (node is MountedWheel):
			continue
		var hub: MountedWheel = node as MountedWheel
		var eval_res: Dictionary = WheelHubSim.evaluate_magnetic_snap(
			hub.to_local(raw_target),
			hub.to_local(held_tire.global_position),
			tire_axle,
			hub.global_transform.basis.x,
			held_tire_roll_angle,
			hub.hub_state.detached,
			hub.is_car_raised,
			true
		)
		var ph: int = int(eval_res["phase"])
		var d: float = float(eval_res["dist"])
		if ph != WheelHubSim.MagnetPhase.OUT_OF_RANGE and d < best_dist:
			best_dist = d
			best_hub = hub
			best_eval = eval_res

	if best_hub == null:
		_clear_magnet_state()
		return false

	if _hint_hub != null and _hint_hub != best_hub and is_instance_valid(_hint_hub):
		_hint_hub.set_magnet_feedback(WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS, false)
	_hint_hub = best_hub
	_magnet_phase = int(best_eval["phase"])
	_magnet_align_status = int(best_eval["align_status"])
	best_hub.set_magnet_feedback(_magnet_align_status, true)

	if _magnet_phase == WheelHubSim.MagnetPhase.SNAP_MOUNT_NOW:
		return best_hub.try_mount_wheel(player)

	if _magnet_phase == WheelHubSim.MagnetPhase.MAGNET_HOVER_ALIGN_HOLES:
		_magnet_hub = best_hub
		held_tire.set_magnet_mode(true)
	else:
		_magnet_hub = null
		held_tire.set_magnet_mode(false)
	return false


func nudge_held_tire_roll(delta_rad: float) -> void:
	if has_tire():
		held_tire_roll_angle = wrapf(held_tire_roll_angle + delta_rad, -PI, PI)


func get_held_tire_desired_axle(player_basis: Basis) -> Vector3:
	var right := Vector3(player_basis.x.x, 0.0, player_basis.x.z)
	if right.length_squared() < 0.001:
		return Vector3.RIGHT
	return right.normalized().rotated(Vector3.UP, held_tire_yaw_angle).normalized()


func process_free_input(player: Player, delta: float) -> void:
	var has_focused_interactable: bool = player.interaction_detector.focused != null
	var looking_belt: bool = is_looking_at_belt()

	if is_offering_to_belt() and not has_focused_interactable and Input.is_action_just_pressed("hand_right"):
		if equipped_tool == ToolTypes.Type.LUG_NUTS:
			stow_lug_nuts_in_pouch()
		elif _belt_rig != null:
			stow_tool_in_belt(_belt_rig.active_offer_slot)
		_wait_grab_release = true
		return

	if Input.is_action_pressed("hand_right"):
		if not has_tire() and not _wait_grab_release and not has_focused_interactable:
			if not looking_belt and try_grab_tire(player.camera, player.get_rid()):
				_drop_hold_time = 0.0
			elif not looking_belt and equipped_tool != ToolTypes.Type.NONE:
				_drop_hold_time += delta
				if _drop_hold_time >= DROP_HOLD_DURATION:
					drop_tool()
					_drop_hold_time = 0.0
					_wait_grab_release = true
			else:
				_drop_hold_time = 0.0
		else:
			_drop_hold_time = 0.0

		if has_tire():
			var yaw_input: float = Input.get_action_strength("tire_rotate_right") - Input.get_action_strength("tire_rotate_left")
			if absf(yaw_input) > 0.05:
				held_tire_yaw_angle = wrapf(held_tire_yaw_angle + yaw_input * 2.2 * delta, -PI, PI)
			var spin_input: float = Input.get_action_strength("tire_spin_right") - Input.get_action_strength("tire_spin_left")
			if absf(spin_input) > 0.05:
				held_tire_roll_angle = wrapf(held_tire_roll_angle + spin_input * 2.6 * delta, -PI, PI)
			if update_magnet_snap(player):
				return
			update_held_tire(
				player.camera,
				player.global_position,
				player.global_transform.basis,
				player.velocity,
				player.wheel_balance
			)
	else:
		_wait_grab_release = false
		_drop_hold_time = 0.0
		if has_tire():
			release_tire(player.velocity)

	if Input.is_action_just_pressed("hand_left"):
		if has_tire():
			if is_tire_magnetized():
				if _magnet_align_status == WheelHubSim.MountAlignStatus.READY:
					_magnet_hub.try_mount_wheel(player)
			elif not has_focused_interactable:
				play_right_action()
				var basis_yaw := Basis(Vector3.UP, player.rotation.y)
				launch_tire_rolling(-basis_yaw.z, player.velocity, player.wheel_balance)
		elif not has_focused_interactable:
			play_right_action()


func grab_tire(tire: TireBody, holder_rid: RID) -> void:
	if has_tire():
		release_tire(Vector3.ZERO)
	_clear_magnet_state()
	held_tire = tire
	held_tire_yaw_angle = 0.0
	held_tire_roll_angle = 0.0
	_holder_rid = holder_rid
	held_tire.set_held_physics(true)
	if _holder_rid.is_valid():
		PhysicsServer3D.body_add_collision_exception(_holder_rid, held_tire.get_rid())
		PhysicsServer3D.body_add_collision_exception(held_tire.get_rid(), _holder_rid)
	tire_grabbed.emit(held_tire)


func try_grab_tire(camera: Camera3D, holder_rid: RID) -> bool:
	if _wait_grab_release:
		return false
	if has_tire():
		return true
	var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var end: Vector3 = origin - camera.global_transform.basis.z * GRAB_TIRE_DIST
	var query := PhysicsRayQueryParameters3D.create(origin, end, 5) # world (1) | tires (4)
	if holder_rid.is_valid():
		query.exclude = [holder_rid]
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if collider is TireBody:
		grab_tire(collider as TireBody, holder_rid)
		return true
	return false


func update_held_tire(
	camera: Camera3D,
	player_pos: Vector3,
	player_basis: Basis,
	player_velocity: Vector3,
	balance: WheelRemovalBalance,
	is_crouching: bool = false,
	mount_hub_normal: Vector3 = Vector3.ZERO
) -> void:
	if not has_tire():
		held_tire = null
		held_tire_blocked = false
		held_tire_block_normal = Vector3.ZERO
		held_tire_pushback_depth = 0.0
		return

	var handling: Dictionary = held_tire.get_handling_profile()
	var ws: float = held_tire.get_wheel_scale()
	var magnetized: bool = is_tire_magnetized()
	var target_pos: Vector3 = compute_held_tire_raw_target(camera, player_pos, player_basis, handling, ws)

	var flat_fwd := Vector3(-player_basis.z.x, 0.0, -player_basis.z.z)
	if flat_fwd.length_squared() < 0.0001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()
	var axle: Vector3 = _magnet_hub.global_transform.basis.x.normalized() if magnetized else get_held_tire_desired_axle(player_basis)

	held_tire_blocked = false
	held_tire_block_normal = Vector3.ZERO
	held_tire_pushback_depth = 0.0

	if magnetized:
		target_pos = _magnet_hub.get_magnet_hover_global_pos()
		var mag_offset: Vector3 = target_pos - held_tire.global_position
		var mag_vel: Vector3 = mag_offset * 14.0
		if mag_vel.length() > 5.5:
			mag_vel = mag_vel.normalized() * 5.5
		held_tire.linear_velocity = mag_vel
	else:
		# Barrido físico para que el punto objetivo nunca quede dentro de una pared, vehículo ni del propio jugador
		var face_dot: float = absf(axle.dot(flat_fwd))
		_tire_sweep_shape.radius = lerpf(0.30, 0.20, face_dot) * ws
		var min_body_dist: float = compute_min_body_clearance(axle, flat_fwd, ws)

		var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
		var sweep_origin := Vector3(player_pos.x, target_pos.y, player_pos.z)
		var motion: Vector3 = target_pos - sweep_origin
		var motion_len: float = motion.length()
		if motion_len > 0.02:
			var shape_query := PhysicsShapeQueryParameters3D.new()
			shape_query.shape = _tire_sweep_shape
			shape_query.transform = Transform3D(Basis.IDENTITY, sweep_origin)
			shape_query.motion = motion
			shape_query.collision_mask = TireBody.MASK_HELD
			var excl: Array[RID] = [held_tire.get_rid()]
			if _holder_rid.is_valid():
				excl.append(_holder_rid)
			shape_query.exclude = excl

			var cast_res: PackedFloat32Array = space_state.cast_motion(shape_query)
			var safe_frac: float = cast_res[0] if cast_res.size() >= 1 else 1.0
			var unsafe_frac: float = cast_res[1] if cast_res.size() >= 2 else 1.0
			if safe_frac < 0.995:
				shape_query.transform = Transform3D(Basis.IDENTITY, sweep_origin + motion * unsafe_frac)
				shape_query.motion = Vector3.ZERO
				var rest_info: Dictionary = space_state.get_rest_info(shape_query)
				var hit_normal: Vector3 = rest_info.get("normal", Vector3.ZERO) if not rest_info.is_empty() else Vector3.ZERO
				if hit_normal.length_squared() < 0.001:
					hit_normal = -motion.normalized()
				if absf(hit_normal.y) <= 0.7:
					held_tire_blocked = true
					held_tire_block_normal = hit_normal
					var safe_dist: float = motion_len * maxf(0.0, safe_frac - 0.02)
					target_pos = sweep_origin + (motion / motion_len) * maxf(safe_dist, 0.42)
					held_tire_pushback_depth = clampf(min_body_dist - safe_dist, 0.0, 0.35)

		var offset: Vector3 = target_pos - held_tire.global_position
		if offset.length() > balance.tire_hold_max_dist:
			release_tire(Vector3.ZERO)
			_wait_grab_release = true
			return

		var spring_k: float = balance.tire_hold_spring * float(handling["hold_spring_mult"])
		var desired_vel: Vector3 = player_velocity + offset * spring_k
		if held_tire_blocked:
			desired_vel = evaluate_blocked_velocity(desired_vel, held_tire_block_normal)
			if desired_vel.length() > 3.2:
				desired_vel = desired_vel.normalized() * 3.2
		elif desired_vel.length() > balance.tire_hold_max_speed:
			desired_vel = desired_vel.normalized() * balance.tire_hold_max_speed
		held_tire.linear_velocity = desired_vel

	# Orientación manual en dos ejes (o paralela al buje cuando el imán está activo):
	# - Q/E (LB/RB): voltea la llanta 360° sobre su eje vertical (cara delantera, banda, cara trasera).
	# - Scroll (Cruceta izq./der.): gira la rueda sobre su propio eje (rayos y 5 hoyos).
	var base_up := Vector3.UP
	var base_fwd: Vector3 = axle.cross(base_up).normalized()
	var desired_basis := Basis(axle, base_up, base_fwd).rotated(axle, held_tire_roll_angle).orthonormalized()
	var current_basis: Basis = held_tire.global_transform.basis.orthonormalized()
	var delta_quat: Quaternion = (desired_basis * current_basis.inverse()).get_rotation_quaternion().normalized()
	if delta_quat.w < 0.0:
		delta_quat = -delta_quat
	var angle: float = delta_quat.get_angle()
	if angle > 0.005:
		var axis: Vector3 = delta_quat.get_axis()
		var ang_gain: float = 10.0 if held_tire_blocked else 14.0
		held_tire.angular_velocity = axis * minf(angle * ang_gain, 14.0)
	else:
		held_tire.angular_velocity = Vector3.ZERO


func release_tire(player_velocity: Vector3) -> void:
	_clear_magnet_state()
	held_tire_blocked = false
	held_tire_block_normal = Vector3.ZERO
	held_tire_pushback_depth = 0.0
	if not has_tire():
		held_tire = null
		_holder_rid = RID()
		return
	var tire: TireBody = held_tire
	held_tire = null
	_clear_collision_exception(tire)
	tire.set_held_physics(false)
	tire.linear_velocity = player_velocity
	tire.angular_velocity = Vector3.ZERO


func launch_tire_rolling(
	forward_flat: Vector3,
	player_velocity: Vector3,
	balance: WheelRemovalBalance
) -> void:
	_clear_magnet_state()
	held_tire_blocked = false
	held_tire_block_normal = Vector3.ZERO
	held_tire_pushback_depth = 0.0
	if not has_tire():
		held_tire = null
		_holder_rid = RID()
		return
	_wait_grab_release = true
	var tire: TireBody = held_tire
	var handling: Dictionary = tire.get_handling_profile()
	held_tire = null
	_clear_collision_exception(tire)
	var fwd: Vector3 = forward_flat.normalized()
	tire.set_held_physics(false)
	var right_roll: Vector3 = fwd.cross(Vector3.UP).normalized()
	if right_roll.length_squared() > 0.001:
		tire.global_transform.basis = Basis(right_roll, Vector3.UP, -fwd).orthonormalized()
	var speed: float = balance.tire_roll_launch_speed * float(handling["roll_launch_mult"])
	tire.linear_velocity = fwd * speed + player_velocity
	tire.angular_velocity = Vector3.UP.cross(fwd) * (speed / TireBody.RADIUS)


func _get_tool_wall_reach() -> float:
	match equipped_tool:
		ToolTypes.Type.HYDRAULIC_JACK:
			return 0.84
		ToolTypes.Type.LUG_WRENCH, ToolTypes.Type.HAMMER:
			return 0.78
		ToolTypes.Type.AIR_HOSE:
			return 0.72
		ToolTypes.Type.OIL_CAN:
			return 0.62
		ToolTypes.Type.MARKER, ToolTypes.Type.ERASER, ToolTypes.Type.AIR_CHUCK, ToolTypes.Type.PSI_GAUGE, ToolTypes.Type.LUG_NUTS, ToolTypes.Type.PLIERS, ToolTypes.Type.REAMER, ToolTypes.Type.PLUG_TOOL:
			return 0.46
		_:
			return 0.40


func _clear_collision_exception(tire: TireBody) -> void:
	if _holder_rid.is_valid() and is_instance_valid(tire):
		PhysicsServer3D.body_remove_collision_exception(_holder_rid, tire.get_rid())
		PhysicsServer3D.body_remove_collision_exception(tire.get_rid(), _holder_rid)
	_holder_rid = RID()


func _emit_belt_changed() -> void:
	var keys: Array[String] = []
	for tool_type in belt_inventory.slots:
		if tool_type != ToolTypes.Type.NONE:
			keys.append(ToolTypes.name_key(tool_type))
	UiEvents.emit_belt_changed(keys, BeltInventoryState.MAX_TOOL_SLOTS)


func _update_tool_visuals() -> void:
	if _lug_wrench_visual == null:
		return
	_lug_wrench_visual.visible = equipped_tool == ToolTypes.Type.LUG_WRENCH
	_hammer_visual.visible = equipped_tool == ToolTypes.Type.HAMMER
	_oil_can_visual.visible = equipped_tool == ToolTypes.Type.OIL_CAN
	_jack_visual.visible = equipped_tool == ToolTypes.Type.HYDRAULIC_JACK
	_marker_visual.visible = equipped_tool == ToolTypes.Type.MARKER
	_eraser_visual.visible = equipped_tool == ToolTypes.Type.ERASER
	if _lug_nuts_visual != null:
		_lug_nuts_visual.visible = equipped_tool == ToolTypes.Type.LUG_NUTS
	if _air_chuck_visual != null:
		_air_chuck_visual.visible = equipped_tool == ToolTypes.Type.AIR_CHUCK
	if _psi_gauge_visual != null:
		_psi_gauge_visual.visible = equipped_tool == ToolTypes.Type.PSI_GAUGE
	if _air_hose_visual != null:
		_air_hose_visual.visible = equipped_tool == ToolTypes.Type.AIR_HOSE
	if _hose_chuck_tip != null:
		_hose_chuck_tip.visible = equipped_tool == ToolTypes.Type.AIR_HOSE and get_hose_attachment() == ToolTypes.HoseAttachment.AIR_CHUCK
	if _pliers_visual != null:
		_pliers_visual.visible = equipped_tool == ToolTypes.Type.PLIERS
	if _reamer_visual != null:
		_reamer_visual.visible = equipped_tool == ToolTypes.Type.REAMER
	if _plug_tool_visual != null:
		_plug_tool_visual.visible = equipped_tool == ToolTypes.Type.PLUG_TOOL
