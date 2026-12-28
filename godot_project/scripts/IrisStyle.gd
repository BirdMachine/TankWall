extends RefCounted
## Current known Gusai eye UVs only. CPU reference is used by regression tests;
## the shader implements the same annulus and keeps original color when off.
const PRESETS := {"Jackdaw":"e4e8d0","Moonstone":"b4e5f3","Honey":"e7b96b","Mint":"a5ddbb","Orchid":"d1b6ea"}

static func _ring(uv:Vector2,centre:Vector2,outer:Vector2,inner:Vector2)->float:
	var q=uv-centre
	return smoothstep(.95,1.2,(q/inner).length())*(1.0-smoothstep(.88,1.02,(q/outer).length()))

static func mask(uv:Vector2)->float:
	var p=Vector2(fposmod(uv.x,1.0),fposmod(uv.y,1.0))
	return maxf(_ring(p,Vector2(.727,.288),Vector2(.267,.282),Vector2(.139,.115)),
		_ring(p,Vector2(.322,.705),Vector2(.266,.270),Vector2(.142,.115)))
