extends RefCounted
## Experimental post-animation spine motion. The skeleton (including attached
## fin roots) owns the bend, rather than a second deformation in the shader.
const NAMES := ["Chest", "belly front", "belly end", "hip", "end"]
const DISTRIBUTION := [0.08, 0.17, 0.24, 0.28, 0.23]
const STROKE := [0.025, 0.055, 0.090, 0.135, 0.170]
var bones: Array[int] = []
var neutral: Array[Quaternion] = []
var phase := 0.0
var curve := Vector2.ZERO
var drive := 0.0
var model_right := Vector3.RIGHT
func configure(s: Skeleton3D) -> void:
	bones.clear()
	neutral.clear()
	for name in NAMES:
		var bone := s.find_bone(name)
		if bone < 0:
			bones.clear()
			neutral.clear()
			return
		bones.append(bone)
		neutral.append(s.get_bone_pose_rotation(bone))
func reset() -> void:
	phase = 0.0
	curve = Vector2.ZERO
	drive = 0.0
func apply(s: Skeleton3D, dt: float, requested: Vector2, effort: float) -> void:
	if bones.size() != NAMES.size(): return
	dt = clampf(dt, 0.0, 0.10)
	curve = curve.lerp(requested.limit_length(1.75), 1.0 - exp(-15.0 * dt))
	drive = lerpf(drive, clampf((effort - 0.06) / 0.95, 0.0, 1.0), 1.0 - exp(-7.0 * dt))
	var cruise_gain := drive * (1.0 - clampf(curve.length() / 1.8, 0.0, 0.92))
	for i in bones.size():
		var bone := bones[i]
		var parent := s.get_bone_parent(bone)
		var parent_frame := s.get_bone_global_pose(parent).basis.orthonormalized()
		# Positive heading yaw turns towards -model-X; the posterior trails +X.
		# Model +Z is forward. Keep the actual head, eyes and root untouched.
		var yaw_angle: float = -curve.x * DISTRIBUTION[i] + sin(phase - float(i)*0.55) * STROKE[i] * cruise_gain
		var pitch_angle: float = curve.y * DISTRIBUTION[i]
		var yaw_axis: Vector3 = parent_frame.inverse() * Vector3.UP
		var pitch_axis: Vector3 = parent_frame.inverse() * model_right
		var base := neutral[i].slerp(s.get_bone_pose_rotation(bone), 0.28)
		var extra := Quaternion(yaw_axis.normalized(), yaw_angle) * Quaternion(pitch_axis.normalized(), pitch_angle)
		s.set_bone_pose_rotation(bone, (extra * base).normalized())
		s.force_update_all_bone_transforms()
