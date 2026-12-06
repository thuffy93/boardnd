class_name SfxLedger
extends RefCounted
## Bookkeeping for the effect pool (no audio here, so it can be tested):
## the same sound started within a frame of itself merges into one, and
## the louder one wins.

const MERGE_FRAMES := 1

var _recent := {}  # name -> {frame, volume, player}
var _order: Array = []  # players by start, oldest first


## Should this start play? {merge: player index or -1, louder: bool}
func admit(name: String, volume: float, frame: int) -> Dictionary:
	var r = _recent.get(name)
	if r != null and absi(frame - int(r.frame)) <= MERGE_FRAMES:
		var louder: bool = volume > float(r.volume)
		if louder:
			r.volume = volume
		return {"merge": int(r.player), "louder": louder}
	return {"merge": -1, "louder": false}


func started(name: String, volume: float, frame: int, player: int) -> void:
	_recent[name] = {"frame": frame, "volume": volume, "player": player}
	_order.erase(player)
	_order.append(player)


func oldest() -> int:
	return _order.front() if not _order.is_empty() else 0
