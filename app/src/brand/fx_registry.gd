class_name FxRegistry
extends RefCounted
## The effects registry (KAT-004 effects library): every named effect and its
## quiet twin in one place, so a new effect cannot ship without one. Effects
## themselves live next to what they act on (FxLand on the stage, Motion on
## controls); this table is the contract the tests enforce.

const EFFECTS := {
	&"fx.land": {"quiet": "no dust, no squash", "node": "FxLand"},
	&"fx.nope": {"quiet": "fade back, no sideways movement", "node": "Motion.wobble"},
	&"fx.select": {"quiet": "no bounce, outline only", "node": "Motion.bounce"},
	&"fx.target": {"quiet": "static glow", "node": "Motion.pulse"},
}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: StringName in EFFECTS:
		out.append(k)
	return out


static func quiet_twin(id: StringName) -> String:
	return String(EFFECTS.get(id, {}).get("quiet", ""))
