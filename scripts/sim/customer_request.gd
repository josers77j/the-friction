class_name CustomerRequest
extends RefCounted


static func random_method(rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	if roll < 0.4:
		return Repair.Method.PLUG
	elif roll < 0.8:
		return Repair.Method.PATCH
	elif roll < 0.9:
		return Repair.Method.PATCH_PLUG
	else:
		return Repair.Method.NEW_TIRE


static func request_text(m: int) -> String:
	match m:
		Repair.Method.PLUG:
			return "Solo póngale un tapón, voy con prisa"
		Repair.Method.PATCH:
			return "Parchéelo, pero barato"
		Repair.Method.PATCH_PLUG:
			return "Quiero la reparación buena"
		Repair.Method.NEW_TIRE:
			return "Póngale uno nuevo"
		_:
			return ""
