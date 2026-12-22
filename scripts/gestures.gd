class_name Gestures
## Hand-tracking gestures from the joints; the runtime's own grasp and pinch values are unreliable
## (grasp reads 1.0 on an open hand, pinch fires inside a fist).

const TIPS := [XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_TIP,
	XRHandTracker.HAND_JOINT_RING_FINGER_TIP, XRHandTracker.HAND_JOINT_PINKY_FINGER_TIP]


## The joint tracker for "left_hand" / "right_hand", or null.
static func tracker_for(hand: StringName) -> XRHandTracker:
	return XRServer.get_tracker("/user/hand_tracker/" + ("left" if hand == &"left_hand" else "right")) as XRHandTracker


## 0 open .. 1 fist from the fingertips' distance to the palm; -1 without joint data.
static func fist(ht: XRHandTracker) -> float:
	if ht == null or not ht.has_tracking_data:
		return -1.0
	var palm := ht.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM).origin
	var d := 0.0
	for j in TIPS:
		d += ht.get_hand_joint_transform(j).origin.distance_to(palm)
	return clampf((0.085 - d / TIPS.size()) / 0.045, 0.0, 1.0)


## Thumb and index tips together with the other fingers open; once on, holds until the tips part.
static func pinch(ht: XRHandTracker, fist_amount: float, was: bool) -> bool:
	var d := ht.get_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP).origin.distance_to(
		ht.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin)
	if was:
		return d < 0.045
	return d < 0.022 and fist_amount < 0.45
