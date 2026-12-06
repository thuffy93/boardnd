class_name Sound
extends RefCounted
## A static front for the Audio autoload, so code (and the tests, which run
## without autoloads) can ask for sounds without depending on it existing.


static func _audio() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Audio") if tree else null


static func sfx(name: String, volume := 1.0) -> void:
	var a := _audio()
	if a:
		a.sfx(name, volume)


static func jingle(name: String) -> void:
	var a := _audio()
	if a:
		a.jingle(name)


static func music(slot: String, track := "") -> void:
	var a := _audio()
	if a:
		a.music(slot, track)


## Which music fits the moment, from this player's point of view (Homeland:
## only your own fight brings in battle music). [slot, track].
static func slot_for(fighting: bool, in_danger: bool, scene: bool, place: String) -> Array:
	if scene:
		return ["event", "event"]
	if fighting:
		return ["danger", "danger"] if in_danger else ["battle", "battle"]
	match place:
		"hollow":
			return ["field", "home"]
		"barrows", "mire":
			return ["field", "eerie"]
	return ["field", "field"]
