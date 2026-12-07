class_name WorldDef
## Crumbwick and the Pit, as data: a picture-book world with an unhinged
## narrator (docs/PIT.md), shaped after Homeland's systems (structure only:
## no Homeland names, text or content). Ids (maps, flags, items) are the
## engine's and stay put; only what players read is the storybook.
##
## - Characters: Life, POW, Power, Speed, Wisdom; a class sets the fixed
##   growth per level and the techniques learned along the way.
## - Techniques cost POW. Statuses are mechanical (poison, sleep, ...).
## - Story is incidents (step chains that end Done or Failed). Each incident
##   that resolves moves the world to its next stage; some incidents fail
##   when the world moves past them; when every incident is resolved the
##   world reaches an ending shaped by the outcomes.
## - Defeated monsters stay down only while their zone stays loaded.
##
## Conditions ("if") and requirements ("needs"): {"flag": f} set, {"not": f}
## unset (either may be a list), {"bol": n} the player's money, {"item": id}
## carried by the one acting.
## Effects ("ops"): {"set": f}, {"clear": f}, {"learn": incident}, {"bol": +-n},
## {"give": item}, {"take": item}, {"status": s}, {"damage": n},
## {"fight": thing id}, {"hire": class}, {"heal": "all"}, {"sell": "valuables"},
## {"exp": n}, {"scene": id}, {"news": text}.

const START_BOL := 20
## Hand-holding (Homeland's chains, our numbers). Each member's rank is how
## many others in the chain stand with it here.
const CHAIN_MAX := 8
const LINK_RANGE := 2.6  # how close to reach out a hand
const LINK_FOLLOW := 3.2  # how far a member may trail the one ahead
const OFFER_TICKS := 300  # a hand held out waits this long

const PARTY_MAX := 3  # you plus two hirelings
const HIRE_COST := 10
## A pack left on a dungeon floor waits this long for a rescue (host ticks).
const RESCUE_TICKS := 30 * 60 * 20

## Critters you play: a paper cutout (PaperArt.CRITTERS) with what it
## wears (PaperArt.WEARABLES), a walking pace, and the old 3D look
## (`look`, `gear`) kept for --kaykit. The art test of docs/PIT.md.
const CLASSES := {
	"fighter": {"name": "Toastling", "paper": "toaster", "wear": ["party_hat", "spoon"], "move": 5.8,
		"look": "Knight", "gear": ["1H_Sword", "Round_Shield"]},
	"scout": {"name": "Cabbage", "paper": "cabbage", "wear": ["sock_cape", "spoon"], "move": 6.6,
		"look": "Rogue_Hooded", "gear": ["Knife", "Knife_Offhand"]},
	"mage": {"name": "Teapot", "paper": "teapot", "wear": ["sock_cape", "party_hat"], "move": 6.0,
		"look": "Mage", "gear": ["2H_Staff"]},
}

## Monsters. They don't fight: a touch bonks you (`bonk_anim` plays).
## Behaviour (Homeland's movement modes, see Zone._tick_monster): `move` is
## its resting mode (lurk, wander, watch, run); `aggro` how far it sees;
## `roam` how far it wanders from home; `keep` the distance a watcher holds;
## `call` the radius it calls allies from when it starts hunting; `leash`
## how far it chases before giving up and walking home.
const MONSTERS := {
	"skeleton": {"name": "Too-Big Teddy", "speed": 4.6, "aggro": 7.0, "move": "lurk", "leash": 14.0,
		"look": "Skeleton_Warrior", "height": 1.4, "bonk_anim": "1H_Melee_Attack_Chop"},
	"minion": {"name": "Sock Goblin", "speed": 4.0, "aggro": 6.0, "move": "wander", "roam": 4.0, "call": 8.0, "leash": 12.0,
		"look": "Skeleton_Minion", "height": 1.25, "bonk_anim": "Unarmed_Melee_Attack_Punch_A"},
	"caller": {"name": "Shushing Ghost", "speed": 4.2, "aggro": 10.0, "move": "watch", "keep": 6.5, "roam": 3.0, "call": 14.0, "leash": 16.0,
		"look": "Skeleton_Mage", "height": 1.4, "bonk_anim": "Spellcast_Shoot"},
	"skulker": {"name": "Dust Bunny", "speed": 6.4, "aggro": 8.0, "move": "run", "roam": 5.0, "leash": 10.0,
		"look": "Skeleton_Rogue", "height": 1.3, "bonk_anim": "1H_Melee_Attack_Stab"},
	"thief": {"name": "Bandit Crow", "speed": 5.4, "aggro": 0.0,
		"look": "Rogue", "gear": ["Knife", "Knife_Offhand"], "height": 1.25, "bonk_anim": "Dualwield_Melee_Attack_Stab"},
	"gatekeeper": {"name": "The Lamp that Watches", "speed": 4.2, "aggro": 0.0,
		"look": "Barbarian", "gear": ["Mug"], "height": 1.3, "bonk_anim": "Unarmed_Melee_Attack_Punch_A"},
}

## Groups that can spawn together: [type, x offset, z offset] from the
## spawn point.
const GROUPS := {
	"minions": [["minion", 0, 0], ["minion", 2.0, 1.2]],
	"caller_pack": [["caller", 0, -2.5], ["minion", -1.5, 1.0], ["minion", 1.5, 1.0]],
	"skulker": [["skulker", 0, 0]],
	"skulkers": [["skulker", -1.5, 0], ["skulker", 1.5, 0.5]],
	"bones": [["skeleton", 0, 0]],
	"crowd": [["caller", 0, -2.0], ["minion", -2.0, 0.5], ["minion", 2.0, 0.5], ["minion", 0, 2.0]],
}

## Things you carry. Kinds: weapon, shield, charm (worn), use (consumed),
## valuable (only for selling; never thrown away). Gear changes play:
## `parry` multiplies the parry window, `exp` the Exp you earn, `ward`
## lists statuses you can't catch.
const LIFE := 10  # everyone: standing (full) or bonked flat (0)
const BAG_SIZE := 12
const SLOTS := ["weapon", "shield", "charm"]
const ITEMS := {
	"salve": {"name": "Plaster", "kind": "use", "heal": 30, "text": "A sticking plaster with a dinosaur on it."},
	"tonic": {"name": "Juice Box", "kind": "use", "pow": 12, "text": "Apple. The straw is already bent."},
	"antidote": {"name": "Tummy Syrup", "kind": "use", "cure": ["poison"], "text": "Pink, and it tastes pink."},
	"herb": {"name": "Mint Leaf", "kind": "use", "cure": ["poison", "blind", "silence", "paralysis", "sleep"], "text": "Smells like the inside of a toothbrush."},
	"bread": {"name": "Crust Sandwich", "kind": "use", "pow": 20, "text": "Packed for the Pit. The crusts are left on, as a warning."},
	"revivestone": {"name": "Wake-Up Whistle", "kind": "use", "revive": 0.5, "text": "One toot and nobody stays asleep."},
	"club": {"name": "Rolling Pin", "kind": "weapon", "power": 2, "text": "For pastry, and emergencies."},
	"blade": {"name": "Butter Knife", "kind": "weapon", "power": 4, "text": "Very dangerous to butter."},
	"luckyknife": {"name": "Lucky Fork", "kind": "weapon", "power": 1, "exp": 1.5, "text": "It has never once dropped a pea."},
	"wand": {"name": "Glitter Wand", "kind": "weapon", "wisdom": 4, "text": "Sheds glitter. Forever. Everywhere."},
	"shield": {"name": "Pot Lid", "kind": "shield", "def": 2, "text": "Goes CLANG."},
	"buckler": {"name": "Saucer", "kind": "shield", "parry": 2.0, "text": "From the good tea set. Don't tell anyone."},
	"lifestone": {"name": "Hot Water Bottle", "kind": "charm", "life": 15, "text": "Still warm. Nobody knows how."},
	"swiftcharm": {"name": "Fast Laces", "kind": "charm", "speed": 3, "text": "Stripy laces. Your feet feel quicker just looking at them."},
	"ward": {"name": "Lucky Sock", "kind": "charm", "ward": ["poison", "blind"], "text": "It has no partner. It has made peace with this."},
	"silver": {"name": "Shiny Button", "kind": "valuable", "worth": 8, "text": "Worth 8 Crumbs to Auntie Teapot."},
	"moonstone": {"name": "Big Marble", "kind": "valuable", "worth": 20, "text": "Worth 20 Crumbs to Auntie Teapot. There's a tiny galaxy inside."},
}

## Incidents. `fail_stage`: fails if the world reaches that stage first.
const INCIDENTS := {
	"altar": {
		"title": "The Great Night-Light", "kind": "main", "known": true,
		"summary": "The Great Night-Light on the hill has gone out, and the bedtime things are getting ideas.",
		"steps": [
			{"text": "Find some Glow Juice.", "when": "hasOil"},
			{"text": "Fill the Great Night-Light at the end of the Bedtime Road.", "when": "altarLit"},
		],
		"board": {"open": "Past the yarn tangle, the Bedtime Road is pitch dark.",
			"done": "The Great Night-Light glows. The little one in Crumbwick glows too.",
			"failed": "The Night-Light stayed dark. Everyone sleeps with the big light on now."},
	},
	"mill": {
		"title": "The Bubble Mill", "kind": "other", "fail_stage": 2,
		"summary": "The Bubble Mill has stopped. No bubbles anywhere. Bath time is ruined.",
		"steps": [
			{"text": "Find out what stopped the bubbles.", "when": "weirSeen"},
			{"text": "Shoo the rubber ducks out of the stream.", "when": "jamCleared"},
			{"text": "Tell the Bubble Miller.", "when": "millDone"},
		],
		"fail_ops": [{"set": "millFailed"}],
		"board": {"open": "No bubbles from the mill.", "done": "The Bubble Mill burbles again.",
			"failed": "The Bubble Miller packed up and moved into a puddle."},
	},
	"graves": {
		"title": "The Toybox Hills", "kind": "other", "fail_stage": 3,
		"summary": "Forgotten toys are wandering the hills. Some of them are very big.",
		"steps": [
			{"text": "Find out why the old toys won't sleep.", "when": "stoneRead"},
			{"text": "Get the Lullaby Box back.", "when": "hasLantern"},
			{"text": "Put it back on its shelf by the big toy chest.", "when": "gravesDone"},
		],
		"board": {"open": "Squeaking in the hills.", "done": "The old toys are fast asleep.",
			"failed": "The old toys wander the roads now. Some of them hug too hard."},
	},
	# A job-board request: someone lost on a floor of the Pit.
	"farmhand": {
		"title": "Little Boot Is Lost", "kind": "request", "known": true,
		"summary": "Little Boot went down the Pit and hasn't come back up.",
		"steps": [
			{"text": "Find Little Boot on the third floor of the Pit.", "when": "farmhandFound"},
			{"text": "Tell Grandpa Bulb that Little Boot is safe.", "when": "farmhandHome"},
		],
		"board": {"open": "WANTED: someone brave to find Little Boot, lost in the Pit (3F).",
			"done": "Little Boot is home and tucked in.", "failed": "Nobody went after Little Boot."},
	},
}

## Places. `bounds` is the walkable rectangle (x, z, width, depth); exits sit
## on its edges. `things` are people, foes, obstacles and objects to use.
## `spawns`: each point rolls one group from its weighted `table` when the
## zone opens ("" = nothing this time), so a place can be different each
## visit (Homeland's weighted spawn events).
const MAPS := {
	"town": {
		"name": "Crumbwick", "palette": "town", "bounds": [-20, -20, 40, 40], "arrive": [0, 3], "home": true,
		"paths": [[0, 0, 0, -20], [0, 0, 20, 0], [0, 0, -20, 0], [0, 0, 0, 20]], "clearing": [0, 0, 9.5],
		"scenes": [{"on": "enter", "scene": "welcome", "once": "welcomed"}],
		"exits": [
			{"id": "north", "to": "road", "pos": [0, -19.5], "arrive": [0, 3.5], "label": "Bedtime Road"},
			{"id": "east", "to": "marsh", "pos": [19.5, 0], "arrive": [-18, 0], "label": "Bedtime Marsh"},
			{"id": "west", "to": "hills", "pos": [-19.5, 0], "arrive": [12, 0], "label": "Toybox Hills"},
			{"id": "south", "to": "farm", "pos": [0, 19.5], "arrive": [0, -10], "label": "Bubble Mill"},
			{"id": "pit", "to": "cave1", "pos": [11, 11], "label": "The Pit", "stairs": true},
		],
		"things": [
			{"id": "elder", "kind": "npc", "name": "Grandpa Bulb", "pos": [-4.5, -2.5], "look": "Mage", "gear": ["2H_Staff"], "talk": "elder"},
			{"id": "villager", "kind": "npc", "name": "Mrs. Cabbage", "pos": [5.0, 3.5], "look": "Rogue_Hooded", "gear": [], "talk": "villager"},
			{"id": "hiring", "kind": "npc", "name": "Friend Hall", "pos": [6.5, -3.5], "look": "Barbarian", "gear": [], "talk": "hiring"},
			{"id": "keeper", "kind": "npc", "name": "Lost & Found", "pos": [-4.0, 8.0], "look": "Barbarian", "gear": [], "talk": "keeper"},
			{"id": "healer", "kind": "use", "name": "Nap Mat", "pos": [-7.0, -2.8], "action": "rest", "prompt": "Have a little nap (back on your feet)"},
			{"id": "board", "kind": "use", "name": "Notice board", "pos": [3.0, -6.0], "action": "board", "prompt": "Read the notice board"},
			{"id": "lamp", "kind": "use", "name": "Little Night-Light", "pos": [-2.5, 4.5], "reach": 2.2, "action": "warp",
				"to": "altar", "arrive": [0, 2.5], "needs": {"flag": "altarLit"}, "prompt": "Hop by night-light to the hill",
				"refuse": "The little night-light is dark. It glows when the Great one does."},
		],
	},
	"road": {
		"name": "Bedtime Road", "palette": "road", "bounds": [-14, -104, 28, 114], "arrive": [0, 4],
		"paths": [[0, 10, 0, -104]], "dark_from": -45.0, "lit_by": "altarLit", "lanterns": [6, -100, 10],
		"exits": [
			{"id": "south", "to": "town", "pos": [0, 9.5], "arrive": [0, -14], "label": "Crumbwick"},
			{"id": "north", "to": "altar", "pos": [0, -103.5], "arrive": [0, 10], "label": "Night-Light Hill"},
		],
		"things": [
			{"id": "thicket", "kind": "obstacle", "name": "Yarn Tangle", "pos": [0, -38], "hp": 30, "width": 9.0, "block": true,
				"if": {"not": "thicketCut"}, "sets": "thicketCut", "prompt": "Unpick the yarn",
				"hack_text": "pulls the last loop free. The road is open!"},
			{"id": "pack", "kind": "use", "name": "Dropped lunchbox", "pos": [-9, -52], "action": "loot", "items": ["club", "silver"],
				"if": {"not": "packLooted"}, "once": "packLooted", "prompt": "Open the lunchbox"},
			{"id": "gatekeeper", "kind": "npc", "name": "The Lamp that Watches", "pos": [0, -64], "look": "Barbarian", "gear": ["Mug"],
				"talk": "gatekeeper", "block": 8.0, "aside_if": "gateOpen", "aside_pos": [3.2, -63.4], "reach": 3.9},
			{"id": "roadbones", "kind": "monster", "type": "minion", "pos": [1.5, -6], "if": {"flag": "stage1", "not": "gravesDone"}},
		],
		"spawns": [
			{"at": [0, -20], "table": [["minions", 3], ["skulker", 2], ["", 2]]},
			{"at": [-4, -82], "table": [["caller_pack", 3], ["skulkers", 2], ["", 1]]},
		],
	},
	"altar": {
		"name": "Night-Light Hill", "palette": "altar", "bounds": [-16, -16, 32, 32], "arrive": [0, 10],
		"paths": [[0, 16, 0, -2]], "clearing": [0, -3, 5.0],
		"exits": [{"id": "south", "to": "road", "pos": [0, 15.5], "arrive": [0, -98], "label": "Bedtime Road"}],
		"things": [
			{"id": "altarstone", "kind": "use", "name": "The Great Night-Light", "pos": [0, -4], "action": "use", "ticks": 60, "reach": 2.6, "scene": "altar_lit",
				"ops": [{"clear": "hasOil"}, {"set": "altarLit"}],
				"needs": {"flag": "hasOil"}, "if": {"not": "altarLit"}, "prompt": "Fill the Great Night-Light",
				"refuse": "The Night-Light is bone dry. It needs Glow Juice."},
			{"id": "altarwarp", "kind": "use", "name": "The Great Night-Light", "pos": [0, -4], "reach": 2.6, "action": "warp", "to": "town",
				"arrive": [0, 2.5], "if": {"flag": "altarLit"}, "prompt": "Hop by night-light to Crumbwick"},
		],
	},
	"farm": {
		"name": "Bubble Mill", "palette": "farm", "bounds": [-24, -16, 48, 40], "arrive": [0, -10],
		"paths": [[0, -16, 0, 5], [0, 5, 8, 8]], "brook": 11.0,
		"exits": [{"id": "north", "to": "town", "pos": [0, -15.5], "arrive": [0, 14], "label": "Crumbwick"}],
		"things": [
			{"id": "miller", "kind": "npc", "name": "The Bubble Miller", "pos": [4.5, 6.0], "look": "Barbarian", "gear": ["Mug"],
				"talk": "miller", "if": {"not": "millFailed"}},
			{"id": "logjam", "kind": "obstacle", "name": "Duck Jam", "pos": [-15, 10.5], "hp": 45, "width": 4.0,
				"if": {"not": "jamCleared"}, "sets": "jamCleared", "seen": "weirSeen",
				"prompt": "Shoo the rubber ducks", "hack_text": "shoos the last duck away. The bubbles flow again!"},
		],
		"spawns": [
			{"at": [14, -6], "table": [["minions", 1], ["", 3]]},
		],
	},
	"hills": {
		"name": "Toybox Hills", "palette": "hills", "bounds": [-28, -18, 46, 36], "arrive": [12, 0], "seen": "hillsSeen",
		"paths": [[18, 0, -6, -2], [-6, -2, -13, -4]],
		"scenes": [{"on": "enter", "scene": "hills_first", "once": "hillsScene", "if": {"not": "gravesDone"}}],
		"exits": [{"id": "east", "to": "town", "pos": [17.5, 0], "arrive": [-14, 0], "label": "Crumbwick"}],
		"things": [
			{"id": "stone", "kind": "use", "name": "Big toy block", "pos": [-4, -8], "action": "read", "prompt": "Read the toy block",
				"text": "Carved on the block: \"While the Lullaby Box plays, the old toys sleep.\" The shelf by the big toy chest is empty.",
				"ops": [{"set": "stoneRead"}, {"learn": "graves"}]},
			{"id": "tomb", "kind": "use", "name": "Big toy chest", "pos": [-13, -4], "action": "use", "reach": 2.8,
				"needs": {"flag": "hasLantern"}, "if": {"not": "gravesDone"}, "prompt": "Put the Lullaby Box back on its shelf",
				"refuse": "An empty shelf by the toy chest. It looks lonely.",
				"text": "The Lullaby Box tinkles. All over the hills, the old toys yawn and lie down.",
				"ops": [{"clear": "hasLantern"}, {"set": "gravesDone"}]},
			{"id": "cairn", "kind": "use", "name": "Lost-sock pile", "pos": [-20, -10], "action": "loot", "items": ["moonstone", "buckler"],
				"if": {"not": "cairnLooted"}, "once": "cairnLooted", "prompt": "Dig through the lost socks"},
			{"id": "bones1", "kind": "monster", "type": "skeleton", "pos": [-5, 2], "if": {"not": "gravesDone"}},
			{"id": "bones2", "kind": "monster", "type": "minion", "pos": [-15, 7], "if": {"flag": "stage1", "not": "gravesDone"}},
		],
		"spawns": [
			{"at": [-20, 8], "if": {"not": "gravesDone"}, "table": [["caller_pack", 3], ["minions", 2]]},
		],
	},
	"marsh": {
		"name": "Bedtime Marsh", "palette": "marsh", "bounds": [-24, -20, 48, 40], "arrive": [-18, 0],
		"paths": [[-24, 0, -6, 2], [-6, 2, -8, 8], [-6, 2, 10, -7]],
		"exits": [{"id": "west", "to": "town", "pos": [-23.5, 0], "arrive": [14, 0], "label": "Crumbwick"}],
		"things": [
			{"id": "merchant", "kind": "npc", "name": "Auntie Teapot", "pos": [-8, 8], "look": "Mage", "gear": ["Spellbook"], "talk": "merchant"},
			{"id": "stump", "kind": "use", "name": "Old slipper", "pos": [6, 10], "action": "loot", "items": ["ward"],
				"if": {"not": "stumpLooted"}, "once": "stumpLooted", "prompt": "Reach into the old slipper"},
			{"id": "thief", "kind": "npc", "name": "Bandit Crow", "pos": [10, -7.5], "look": "Rogue", "gear": ["Knife", "Knife_Offhand"],
				"talk": "thief", "if": {"not": ["thiefBeaten", "thiefDone"]}, "reach": 3.0},
		],
		"spawns": [
			{"at": [10, 10], "table": [["skulker", 3], ["skulkers", 1], ["", 2]]},
		],
	},
	# The Hollow Cave: three generated floors (core/floor_gen.gd). Each is
	# built fresh when its zone opens; `gen` says how. `spawn` rolls in every
	# ordinary room, `house` in the setback room, `guard` by the stairs,
	# `cache` fills the reward room. `clock`: after `warn` seconds spent on the
	# floor, more monsters come every `every` seconds.
	"cave1": {
		"name": "The Pit 1F", "palette": "cave", "bounds": [-35, -27.5, 70, 55], "arrive": [0, 0], "exits": [], "things": [],
		"gen": {"floor": 1, "w": 28, "h": 22, "rooms": 6, "next": "cave2",
			"back": "town", "back_arrive": [9, 9], "back_label": "Climb out",
			"junk": {"count": 9, "mult": 1.0, "luck": 0},
			"spawn": [["minions", 3], ["skulker", 2], ["", 3]], "house": [["caller_pack", 1]],
			"cache": {"count": 2, "table": [["salve", 3], ["bread", 3], ["antidote", 1], ["silver", 2]]},
			"clock": {"warn": 180, "every": 60}}},
	"cave2": {
		"name": "The Pit 2F", "palette": "cave", "bounds": [-35, -27.5, 70, 55], "arrive": [0, 0], "exits": [], "things": [],
		"gen": {"floor": 2, "w": 28, "h": 22, "rooms": 7, "next": "cave3",
			"back": "town", "back_arrive": [9, 9], "back_label": "Climb out",
			"junk": {"count": 10, "mult": 1.6, "luck": 1},
			"spawn": [["minions", 3], ["caller_pack", 2], ["skulkers", 1], ["", 2]], "house": [["crowd", 1]],
			"cache": {"count": 2, "table": [["salve", 3], ["bread", 2], ["tonic", 2], ["moonstone", 1], ["revivestone", 1]]},
			"clock": {"warn": 180, "every": 50}}},
	"cave3": {
		"name": "The Pit 3F", "palette": "cave", "bounds": [-35, -27.5, 70, 55], "arrive": [0, 0], "exits": [], "things": [],
		"gen": {"floor": 3, "w": 28, "h": 22, "rooms": 7,
			"back": "town", "back_arrive": [9, 9], "back_label": "Climb out",
			"junk": {"count": 11, "mult": 2.5, "luck": 2},
			"spawn": [["caller_pack", 3], ["skulkers", 2], ["bones", 1], ["", 1]], "house": [["crowd", 1]], "guard": [["bones", 1]],
			"cache": {"count": 3, "table": [["salve", 2], ["bread", 2], ["herb", 1], ["moonstone", 2], ["lifestone", 1]]},
			"goal": [{"id": "farmhand", "kind": "npc", "name": "Little Boot", "look": "Rogue_Hooded", "gear": [], "talk": "farmhand",
				"if": {"not": "farmhandFound"}}],
			"clock": {"warn": 180, "every": 40}}},
}

## Junk: what lies around the Pit, picked up by walking over it and worth
## coin once carried out. [name, model, value, weight]; a floor's `mult`
## scales the value. Placeholder props for now.
## Loot (core/loot.gd): every find is a unique instance with a rarity and
## rolled traits. Rarity names are placeholders. `odds`: weights at floor
## luck 0, 1, 2 (deeper floors roll higher).
const RARITIES := [
	{"name": "Mid", "mult": 1.0, "color": "cfd8dc", "odds": [70, 52, 36]},
	{"name": "Bussin", "mult": 1.6, "color": "7bd389", "odds": [22, 30, 32]},
	{"name": "Goated", "mult": 2.5, "color": "4ea8ff", "odds": [7, 13, 20]},
	{"name": "Unhinged", "mult": 4.0, "color": "c77dff", "odds": [1, 4, 9]},
	{"name": "Cursed", "mult": 7.0, "color": "ff3b6b", "odds": [0, 1, 3]},
]
## Quirks a find may roll (0-2 of them). `roll`: weight when rolled at
## random; 0 = only ever earned (Fell Far: carried down two floors or more).
const TRAITS := {
	"soggy": {"name": "Soggy", "mult": 0.8, "roll": 10},
	"haunted": {"name": "Haunted", "mult": 1.5, "roll": 4},
	"upside_down": {"name": "Upside-Down", "mult": 1.2, "roll": 6},
	"glittered": {"name": "Glittered", "mult": 1.4, "roll": 5},
	"crunchy": {"name": "Crunchy", "mult": 1.1, "roll": 8},
	"fell_far": {"name": "Fell Far", "mult": 1.3, "roll": 0},
}
const TRAIT_CHANCE := 25  # percent per trait slot
const FELL_FAR_AT := 2  # floors fallen to earn Fell Far

## The junk itself: [name, model, base value, weight, wear slot]. Models are
## under res://assets/kaykit/world/. Slots: head, face, back, hand, aura.
const JUNK := [
	["Damp Sack of Vibes", "decoration/props/sack.gltf", 4, 10, "back"],
	["Rock That Looks Like Dad", "decoration/props/resource_stone.gltf", 3, 10, "head"],
	["Emotional Support Bucket", "decoration/props/bucket_water.gltf", 5, 8, "head"],
	["Barrel of Mystery Juice", "decoration/props/barrel.gltf", 6, 8, "back"],
	["Box (Do Not Open)", "decoration/props/crate_A_small.gltf", 7, 8, "head"],
	["Flag of No Country", "decoration/props/flag_red.gltf", 5, 6, "back"],
	["Bullseye (Missed)", "decoration/props/target.gltf", 6, 6, "face"],
	["Sus Stick", "../gear/staff.gltf", 8, 6, "hand"],
	["Very Pointy Dagger", "../gear/dagger.gltf", 9, 5, "hand"],
	["Shield That Has Seen Things", "../gear/shield_round.gltf", 10, 5, "back"],
	["Book of Forbidden Recipes", "../gear/spellbook_closed.gltf", 12, 4, "hand"],
	["Wizard's Lost Wand", "../gear/wand.gltf", 14, 3, "hand"],
	["Ladder to Nowhere", "decoration/props/ladder.gltf", 18, 2, "back"],
	["Wheelbarrow of Destiny", "decoration/props/wheelbarrow.gltf", 25, 2, "hand"],
	["Golden Axe of Some Guy", "../gear/axe_1handed.gltf", 40, 1, "hand"],
]

## Bonked: how long a monster loses interest after knocking someone down
## (ticks), and the share of carried loot that spills where you fell.
const BONK_REST := 60
const BONK_SPILL := 0.5
const BONK_FULL := 300  # after a bonk a monster ignores everyone for 10 s


## God mode: the host plays the Pit. Chaos is earned from what players do
## down there and spent on miracles. `aim`: "spot" (click the map),
## "player" (click someone), or "" (the whole floor).
const CHAOS_START := 20
const CHAOS_MAX := 200
## Chaos pays for drama, not cruelty: wipes earn little; near-escapes, falls
## survived and rescues earn most. Plus a tenth of every banked haul.
const CHAOS_FOR := {"grabbed": 1, "bonk": 1, "wiped": 2}
const CHAOS_CLOSE_CALL := 17  # banked mid-collapse: this minus 2 per wave still to fall (min 3)
const CHAOS_PER_FLOOR_FALLEN := 5  # banked after falling: per floor fallen this dive
const CHAOS_RESCUE := 10  # someone brought a friend's pack home
const MIRACLES := {
	"bait": {"name": "Golden Bait", "cost": 10, "aim": "spot", "text": "Something shiny appears...",
		"detail": "Drop a juicy golden idol. Greed does the rest."},
	"wake": {"name": "Wake the Toys", "cost": 15, "aim": "spot", "text": "Something squeaks. Something BIG is coming.",
		"detail": "A pack rises where you point, already hunting."},
	"mark": {"name": "Marked", "cost": 20, "aim": "player", "text": "%s has been MARKED. Everything wants them.",
		"detail": "Every monster on the floor hunts one player."},
	"bless": {"name": "Blessed Junk", "cost": 20, "aim": "", "text": "Blessed junk! Everything down here just got RARER!",
		"detail": "Every find on this floor goes up a rarity. Lures them deeper."},
	"shake": {"name": "Shake", "cost": 25, "aim": "", "text": "The Pit SHAKES! The floor is giving way!",
		"detail": "The next stretch of floor crumbles now (or the collapse starts)."},
	"brace": {"name": "Brace", "cost": 10, "aim": "", "text": "The floor steadies... for now.",
		"detail": "Holds the next crumble off a while. Mercy, or a longer tease."},
}
## The collapse (Collapse): waves of tiles crack, then drop, toward the way out.
const CRUMBLE_WAVES := 6
const CRUMBLE_EVERY := 180  # ticks between waves
const CRACK_TICKS := 60  # how long a wave shows its cracks before it drops


## What people say. Each entry is a bark ("line", with optional ops) or a
## conversation ("greeting" + "choices"). The first entry whose "if" holds is
## used; entries with "once" are skipped after they've been heard. Whether a
## choice works depends on story state, money and items: never a roll.
const TALKS := {
	"elder": [
		{"if": {"flag": "farmhandFound", "not": "farmhandHome"}, "once": "farmhandHome",
			"line": "\"Little Boot is safe? Oh, thank goodness. Here, for your trouble.\"", "ops": [{"bol": 15}, {"give": "revivestone"}]},
		{"if": {"flag": "altarLit", "not": "elderThanks"}, "once": "elderThanks",
			"line": "\"It's glowing! You can hop there by the little night-light here in town now.\"", "ops": [{"bol": 10}]},
		{"once": "elderIntro", "line": "\"The Great Night-Light at the end of the Bedtime Road has gone out. Take it some Glow Juice.\"",
			"ops": [{"learn": "altar"}]},
		{"if": {"not": "hasOil"}, "line": "\"The Lamp on the road has Glow Juice. So does Auntie Teapot in the marsh, and the Bubble Miller, when the bubbles flow.\""},
		{"line": "\"The notice board has the news. I'd read it myself, but I'm a lightbulb.\""},
	],
	"villager": [
		{"once": "villagerMill", "if": {"not": ["millDone", "millFailed"]},
			"line": "\"The Bubble Mill stopped. South of here. My bath is just water now. WATER.\"", "ops": [{"learn": "mill"}]},
		{"once": "villagerGraves", "if": {"not": "gravesDone"},
			"line": "\"Something squeaks in the hills to the west. Something big.\"", "ops": [{"learn": "graves"}]},
		{"once": "villagerFarmhand", "if": {"not": "farmhandFound"},
			"line": "\"Little Boot went down the Pit and hasn't come back up.\"", "ops": [{"learn": "farmhand"}]},
		{"if": {"flag": "stage1", "not": "gravesDone"}, "line": "\"There's a sock on the Bedtime Road and it LOOKED at me.\""},
		{"line": "\"Lovely day. Suspiciously lovely.\""},
	],
	"hiring": [
		{"greeting": "\"Need a friend out there? Ten Crumbs and they're yours. Friendship is a business.\"",
			"choices": [
				{"id": "fighter", "text": "Hire a Toastling (10 Crumbs)", "needs": {"bol": 10},
					"win": "A Toastling pops up and falls in behind you.", "win_ops": [{"bol": -10}, {"hire": "fighter"}],
					"lose": "\"Ten Crumbs. I don't make the rules. I do make the rules.\""},
				{"id": "scout", "text": "Hire a Cabbage (10 Crumbs)", "needs": {"bol": 10},
					"win": "A Cabbage nods, leafily.", "win_ops": [{"bol": -10}, {"hire": "scout"}],
					"lose": "\"Ten Crumbs.\""},
				{"id": "mage", "text": "Hire a Teapot (10 Crumbs)", "needs": {"bol": 10},
					"win": "A Teapot joins you, steaming gently.", "win_ops": [{"bol": -10}, {"hire": "mage"}],
					"lose": "\"Ten Crumbs.\""},
			]},
	],
	"gatekeeper": [
		{"if": {"flag": "gateOpen"}, "line": "\"Go on through. I'm watching. I'm always watching.\""},
		{"greeting": "The Lamp blocks the bridge and stares at you with its one big eye. \"Toll's fifteen Crumbs.\"",
			"choices": [
				{"id": "pay", "text": "Pay the toll (15 Crumbs)", "needs": {"bol": 15},
					"win": "It shuffles aside and hands you a jar of Glow Juice. \"Juice is thrown in.\"",
					"win_ops": [{"bol": -15}, {"set": "gateOpen"}, {"set": "hasOil"}],
					"lose": "\"Fifteen.\" It blinks. Slowly."},
				{"id": "flour", "text": "\"The Bubble Mill's going again.\"", "needs": {"flag": "millDone"},
					"win": "\"Bubbles! At LAST!\" It shuffles aside and gives you Glow Juice.", "win_ops": [{"set": "gateOpen"}, {"set": "hasOil"}],
					"lose": "\"The mill's stopped. Everyone knows that. I watched it stop.\""},
			]},
	],
	"keeper": [
		{"greeting": "\"Things turn up here. Packs from the Pit, mostly. One sock. Always one sock.\"",
			"choices": [
				{"id": "reclaim", "text": "Collect anything of mine",
					"win": "The Lost & Found checks the shelves.", "win_ops": [{"reclaim": true}]},
			]},
	],
	"farmhand": [
		{"line": "\"You came all the way down for me? I'll find my own way up now. Tell Grandpa Bulb I'm all right!\"",
			"ops": [{"set": "farmhandFound"}, {"give": "bread"}]},
	],
	"miller": [
		{"if": {"flag": "millDone"}, "line": "\"Listen to those bubbles. Pop. Pop. Pop.\""},
		{"if": {"flag": "jamCleared"}, "once": "millerThanks",
			"line": "\"The bubbles are back! Take some Glow Juice from the vat, and this.\"",
			"ops": [{"set": "millDone"}, {"set": "hasOil"}, {"bol": 8}]},
		{"line": "\"Rubber ducks have jammed the stream to the west. Dozens of them. They won't move for me.\"", "ops": [{"learn": "mill"}]},
	],
	"merchant": [
		{"greeting": "\"Buying or selling, dearie?\"",
			"choices": [
				{"id": "oil", "text": "Buy Glow Juice (12 Crumbs)", "needs": {"bol": 12, "not": "hasOil"},
					"win": "\"There you go. Don't drink it.\"", "win_ops": [{"bol": -12}, {"set": "hasOil"}], "lose": "\"Twelve Crumbs, dearie.\""},
				{"id": "salve", "text": "Buy a plaster (5 Crumbs)", "needs": {"bol": 5},
					"win": "\"There you go.\"", "win_ops": [{"bol": -5}, {"give": "salve"}], "lose": "\"Five Crumbs.\""},
				{"id": "bread", "text": "Buy a crust sandwich (4 Crumbs)", "needs": {"bol": 4},
					"win": "\"There you go.\"", "win_ops": [{"bol": -4}, {"give": "bread"}], "lose": "\"Four Crumbs.\""},
				{"id": "antidote", "text": "Buy tummy syrup (4 Crumbs)", "needs": {"bol": 4},
					"win": "\"There you go.\"", "win_ops": [{"bol": -4}, {"give": "antidote"}], "lose": "\"Four Crumbs.\""},
				{"id": "sell", "text": "Sell your shiny things",
					"win": "Auntie Teapot counts out Crumbs.", "win_ops": [{"sell": "valuables"}]},
				{"id": "gossip", "text": "Ask for gossip",
					"win": "\"A crow to the east has a music box from the Toybox Hills. Bandit, that one.\"",
					"win_ops": [{"set": "heardThief"}, {"learn": "graves"}]},
			]},
	],
	"thief": [
		{"greeting": "The crow has a little music box under one wing. \"Finders keepers.\"",
			"choices": [
				{"id": "curse", "text": "\"That box keeps the old toys asleep.\"", "needs": {"flag": "stoneRead"},
					"win": "The crow drops it like it's hot. \"Keep it, then. KEEP IT.\"", "win_ops": [{"set": "hasLantern"}, {"set": "thiefDone"}],
					"lose": "\"Sure it does.\""},
				{"id": "buy", "text": "Buy it (15 Crumbs)", "needs": {"bol": 15},
					"win": "\"Pleasure doing crime with you.\"", "win_ops": [{"bol": -15}, {"set": "hasLantern"}, {"set": "thiefDone"}],
					"lose": "\"Fifteen. Crows can count.\""},
			]},
	],
}

## Scenes: short scripted moments, run by the host (see core/scene.gd).
## Speech markup: {s:N} letters per second, {w:N} pause N frames, ▼ wait for
## a press, ■ clear the balloon, ★ keep it up afterwards. "$lead" is the
## character who set the scene off.
const SCENES := {
	"welcome": [
		{"music": "event"},
		{"camera": "elder", "ticks": 30},
		{"say": "elder", "text": "Ah, there you are.{w:20} Come here.▼The Great Night-Light on the Bedtime Road has gone {s:12}out{s:45}.▼Without it, the bedtime things get... {s:12}ideas{s:45}. Take this."},
		{"camera": "board", "ticks": 30},
		{"say": "elder", "text": "The board has the news.{w:15} The Friend Hall can lend you company."},
		{"camera": "reset", "ticks": 20},
		{"music": "field"},
		{"ops": [{"give": "salve"}, {"news": "Grandpa Bulb gave you a plaster."}]},
	],
	"altar_lit": [
		{"music": "jingle", "track": "fanfare"},
		{"camera": "altarstone", "ticks": 40},
		{"wait": 30},
		{"say": "$lead", "text": "{s:20}It's glowing.{w:30}{s:45}"},
		{"camera": "reset", "ticks": 30},
	],
	"hills_first": [
		{"camera": "bones1", "ticks": 30},
		{"say": "$lead", "text": "Is that teddy {s:15}breathing?{s:45}★"},
		{"wait": 20},
		{"camera": "reset", "ticks": 20},
	],
}


## A new character of a class, at level 1.
static func new_character(id: String, name: String, cls: String) -> Dictionary:
	return {"id": id, "name": name, "class": cls, "bag": [], "gear": {"weapon": "", "shield": "", "charm": ""}}


## The world's endings, reached when every incident has resolved.
static func ending(outcomes: Dictionary) -> Dictionary:
	var done: int = outcomes.values().filter(func(s): return s == "done").size()
	if outcomes.get("altar") != "done":
		return {"title": "The End: Lights Out", "text": "The Great Night-Light never glowed again. Everyone sleeps with the big light on. Nobody sleeps well."}
	if done == outcomes.size():
		return {"title": "The End: Happily Ever After", "text": "Every trouble was put to bed. Even the teddies."}
	if done == 1:
		return {"title": "The End: One Little Light", "text": "The Night-Light glows, but little else went right. It's still a bedtime story. Technically."}
	return {"title": "The End: Mostly Cozy", "text": "Most of the troubles were tucked in. A few are still under the bed."}
