class_name CustomerRequest
extends RefCounted


static func random_method(rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	if roll < 0.4:
		return RepairSim.Method.PLUG
	elif roll < 0.8:
		return RepairSim.Method.PATCH
	elif roll < 0.9:
		return RepairSim.Method.PATCH_PLUG
	else:
		return RepairSim.Method.NEW_TIRE


static func request_key(m: int) -> String:
	match m:
		RepairSim.Method.PLUG:
			return "REQ_PLUG"
		RepairSim.Method.PATCH:
			return "REQ_PATCH"
		RepairSim.Method.PATCH_PLUG:
			return "REQ_PATCH_PLUG"
		RepairSim.Method.NEW_TIRE:
			return "REQ_NEW_TIRE"
		_:
			return ""
