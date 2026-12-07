class_name WorldDef
## The placeholder test world, as data, shaped after Homeland's systems
## (structure only: no Homeland names, text or content). Every name here is
## a neutral stand-in until the game's own design replaces it.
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
## many others in the chain stand with it here. Rank raises the maximums:
## Life by CHAIN_LIFE * rank^0.6 (diminishing), POW by CHAIN_POW * rank.
## While linked, a plain attack drains POW (more at higher levels); with
## none left it's free, so the cost is your techniques, never your turn.
const CHAIN_MAX := 8
const LINK_RANGE := 2.6  # how close to reach out a hand
const LINK_FOLLOW := 3.2  # how far a member may trail the one ahead
const CHAIN_LIFE := 0.25
const CHAIN_POW := 0.1
const OFFER_TICKS := 300  # a hand held out waits this long

const PARTY_MAX := 3  # you plus two hirelings
const HIRE_COST := 10
const LEVEL_MAX := 50
const INCIDENT_EXP := 40
const POW_REGEN_EVERY := 90  # ticks, out of a fight
## A pack left on a dungeon floor waits this long for a rescue (host ticks).
const RESCUE_TICKS := 30 * 60 * 20

## Classes: fixed level-1 stats, growth per level, and techniques by level.
## stat(level) = base + floor(rate * (level - 1)). `mult` scales the Exp table.
## `lends`: the technique this class lends whoever holds hands with it.
const CLASSES := {
	"fighter": {"name": "Fighter", "look": "Knight", "gear": ["1H_Sword", "Round_Shield"], "attack": "1H_Melee_Attack_Chop",
		"move": 5.8, "mult": 1.0,
		"base": {"life": 44, "pow": 12, "power": 12, "speed": 8, "wisdom": 6},
		"rate": {"life": 6.0, "pow": 1.5, "power": 1.6, "speed": 0.6, "wisdom": 0.4},
		"techniques": {"double": 1, "breaker": 3, "sweep": 5}, "lends": "breaker"},
	"scout": {"name": "Scout", "look": "Rogue_Hooded", "gear": ["Knife", "Knife_Offhand"], "attack": "Dualwield_Melee_Attack_Stab",
		"move": 6.6, "mult": 0.9,
		"base": {"life": 36, "pow": 14, "power": 10, "speed": 12, "wisdom": 8},
		"rate": {"life": 4.5, "pow": 1.8, "power": 1.3, "speed": 1.2, "wisdom": 0.6},
		"techniques": {"flurry": 1, "venom": 2, "lull": 4}, "lends": "venom"},
	"mage": {"name": "Mage", "look": "Mage", "gear": ["2H_Staff"], "attack": "1H_Melee_Attack_Chop",
		"move": 6.0, "mult": 1.1,
		"base": {"life": 30, "pow": 24, "power": 7, "speed": 9, "wisdom": 13},
		"rate": {"life": 3.5, "pow": 3.0, "power": 0.8, "speed": 0.8, "wisdom": 1.6},
		"techniques": {"heal": 1, "fire": 1, "raise": 4, "blaze": 6}, "lends": "heal"},
}

## Techniques. Timing fields drive the action: dur, hits (ticks), scale
## (of a normal hit), beat + bonus_hit (press attack in the beat window for
## one more hit), sure (always lands), no_reply (the foe doesn't answer).
## spell: damage from Wisdom. area: also hits every foe within that radius
## of the target, rippling across them. status + chance: inflicts a status.
## heal_at / revive_at: a supporting technique on an ally.
const TECHNIQUES := {
	"double": {"name": "Double Strike", "pow": 4, "dur": 30, "hits": [8, 17], "scale": 0.75, "beat": [12, 17], "bonus_hit": 25},
	"breaker": {"name": "Breaker", "pow": 6, "dur": 22, "hits": [10], "scale": 1.2, "sure": true, "stagger": 30},
	"sweep": {"name": "Sweep", "pow": 8, "dur": 28, "hits": [10], "scale": 0.8, "area": 4.0},
	"flurry": {"name": "Flurry", "pow": 5, "dur": 34, "hits": [6, 12, 18], "scale": 0.5, "beat": [20, 25], "bonus_hit": 30},
	"venom": {"name": "Venom Edge", "pow": 5, "dur": 16, "hits": [8], "scale": 0.6, "status": "poison", "chance": 0.85},
	"lull": {"name": "Lull", "pow": 6, "dur": 18, "hits": [9], "scale": 0.0, "sure": true, "status": "sleep", "chance": 0.7, "no_reply": true},
	"heal": {"name": "Heal", "pow": 5, "dur": 40, "heal_at": 34, "support": true},
	"fire": {"name": "Fire", "pow": 6, "dur": 30, "hits": [24], "spell": true, "sure": true},
	"raise": {"name": "Raise", "pow": 12, "dur": 50, "revive_at": 44, "support": true},
	"blaze": {"name": "Blaze", "pow": 12, "dur": 36, "hits": [28], "spell": true, "sure": true, "area": 5.0},
}

## Statuses (Homeland's are mechanical, not flavour). Durations in ticks.
## poison: lose `dmg` every `every` ticks. sleep: can't act, a hit wakes.
## paralysis: can't act. blind: attacks often miss. silence: no techniques.
const STATUSES := {
	"poison": {"name": "Poisoned", "dur": 600, "every": 60, "dmg": 3, "bad": true},
	"sleep": {"name": "Asleep", "dur": 150, "bad": true},
	"paralysis": {"name": "Paralysed", "dur": 90, "bad": true},
	"blind": {"name": "Blind", "dur": 300, "miss": 0.5, "bad": true},
	"silence": {"name": "Silenced", "dur": 300, "bad": true},
}

## Monsters. Moves: windup (the parry cue), recover, damage, weight, and
## maybe breaks_guard or a status with a chance. `coin` is shared in full by
## everyone near (Homeland's rule); Exp is split by sqrt(party).
## Behaviour (Homeland's movement modes, see Zone._tick_monster): `move` is
## its resting mode (lurk, wander, watch, run); `aggro` how far it sees;
## `roam` how far it wanders from home; `keep` the distance a watcher holds;
## `call` the radius it calls allies from when it joins a fight; `leash`
## how far it chases before giving up and walking home.
const MONSTERS := {
	"skeleton": {"name": "Skeleton", "hpMax": 60, "def": 2, "spd": 9, "speed": 4.6, "aggro": 7.0, "flee_at": 0.25,
		"move": "lurk", "leash": 14.0,
		"look": "Skeleton_Warrior", "height": 1.4, "beaten": "collapse", "exp": 30, "coin": [3, 6],
		"drops": [["", 5], ["salve", 3], ["silver", 2]],
		"moves": {"slash": {"windup": 18, "recover": 10, "dmg": [5, 8], "weight": 7, "anim": "1H_Melee_Attack_Chop"},
			"leap": {"windup": 30, "recover": 14, "dmg": [10, 13], "weight": 3, "breaks_guard": true, "anim": "1H_Melee_Attack_Jump_Chop"}}},
	"minion": {"name": "Small Skeleton", "hpMax": 40, "def": 1, "spd": 7, "speed": 4.0, "aggro": 6.0, "flee_at": 0.25,
		"move": "wander", "roam": 4.0, "call": 8.0, "leash": 12.0,
		"look": "Skeleton_Minion", "height": 1.25, "beaten": "collapse", "exp": 18, "coin": [1, 4],
		"drops": [["", 6], ["salve", 2], ["antidote", 2]],
		"moves": {"claw": {"windup": 16, "recover": 12, "dmg": [3, 6], "weight": 6, "anim": "Unarmed_Melee_Attack_Punch_A", "status": "poison", "chance": 0.25},
			"lunge": {"windup": 26, "recover": 14, "dmg": [7, 9], "weight": 3, "breaks_guard": true, "anim": "1H_Melee_Attack_Jump_Chop"}}},
	"caller": {"name": "Skeleton Caller", "hpMax": 45, "def": 1, "spd": 8, "speed": 4.2, "aggro": 10.0, "flee_at": 0.3,
		"move": "watch", "keep": 6.5, "roam": 3.0, "call": 14.0, "leash": 16.0,
		"look": "Skeleton_Mage", "height": 1.4, "beaten": "collapse", "exp": 34, "coin": [4, 8],
		"drops": [["", 4], ["tonic", 3], ["herb", 1]],
		"moves": {"hex": {"windup": 24, "recover": 14, "dmg": [4, 6], "weight": 5, "anim": "Spellcast_Shoot", "status": "silence", "chance": 0.4},
			"rap": {"windup": 16, "recover": 12, "dmg": [3, 5], "weight": 4, "anim": "1H_Melee_Attack_Chop"}}},
	"skulker": {"name": "Skulker", "hpMax": 30, "def": 2, "spd": 13, "speed": 6.4, "aggro": 8.0, "flee_at": 0.4,
		"move": "run", "roam": 5.0, "leash": 10.0,
		"look": "Skeleton_Rogue", "height": 1.3, "beaten": "collapse", "exp": 22, "coin": [6, 12],
		"drops": [["silver", 3], ["moonstone", 1], ["swiftcharm", 1]],
		"moves": {"jab": {"windup": 12, "recover": 10, "dmg": [3, 5], "weight": 6, "anim": "1H_Melee_Attack_Stab"}}},
	"thief": {"name": "Thief", "hpMax": 55, "def": 3, "spd": 11, "speed": 5.4, "aggro": 0.0, "flee_at": 0.35,
		"look": "Rogue", "gear": ["Knife", "Knife_Offhand"], "height": 1.25, "beaten": "yield", "exp": 40, "coin": [8, 12],
		"drops": [["luckyknife", 1]], "defeat_ops": [{"set": "hasLantern"}, {"set": "thiefBeaten"}],
		"moves": {"stab": {"windup": 14, "recover": 10, "dmg": [4, 7], "weight": 6, "anim": "Dualwield_Melee_Attack_Stab"},
			"dust": {"windup": 22, "recover": 12, "dmg": [2, 3], "weight": 2, "anim": "Unarmed_Melee_Attack_Kick", "status": "blind", "chance": 0.6}}},
	"gatekeeper": {"name": "Gatekeeper", "hpMax": 70, "def": 3, "spd": 6, "speed": 4.2, "aggro": 0.0, "flee_at": 0.3,
		"look": "Barbarian", "gear": ["Mug"], "height": 1.3, "beaten": "yield", "exp": 35, "coin": [0, 0],
		"defeat_ops": [{"set": "gateOpen"}],
		"moves": {"shove": {"windup": 20, "recover": 12, "dmg": [6, 9], "weight": 5, "anim": "Unarmed_Melee_Attack_Punch_A"},
			"slam": {"windup": 32, "recover": 16, "dmg": [11, 14], "weight": 3, "breaks_guard": true, "anim": "Unarmed_Melee_Attack_Kick", "status": "paralysis", "chance": 0.3}}},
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
const BAG_SIZE := 12
const SLOTS := ["weapon", "shield", "charm"]
const ITEMS := {
	"salve": {"name": "Salve", "kind": "use", "heal": 30, "text": "Restores 30 Life."},
	"tonic": {"name": "Tonic", "kind": "use", "pow": 12, "text": "Restores 12 POW."},
	"antidote": {"name": "Antidote", "kind": "use", "cure": ["poison"], "text": "Cures poison."},
	"herb": {"name": "Clearing Herb", "kind": "use", "cure": ["poison", "blind", "silence", "paralysis", "sleep"], "text": "Cures every status."},
	"bread": {"name": "Trail Bread", "kind": "use", "pow": 20, "text": "Restores 20 POW. Worth packing for the caves."},
	"revivestone": {"name": "Revive Stone", "kind": "use", "revive": 0.5, "text": "Gets a fallen ally back up with half their Life."},
	"club": {"name": "Club", "kind": "weapon", "power": 2, "text": "+2 Power."},
	"blade": {"name": "Blade", "kind": "weapon", "power": 4, "text": "+4 Power."},
	"luckyknife": {"name": "Lucky Knife", "kind": "weapon", "power": 1, "exp": 1.5, "text": "+1 Power. Earn half again as much Exp."},
	"wand": {"name": "Wand", "kind": "weapon", "wisdom": 4, "text": "+4 Wisdom."},
	"shield": {"name": "Shield", "kind": "shield", "def": 2, "text": "+2 defence."},
	"buckler": {"name": "Buckler", "kind": "shield", "parry": 2.0, "text": "Doubles your parry window."},
	"lifestone": {"name": "Life Stone", "kind": "charm", "life": 15, "text": "+15 max Life."},
	"swiftcharm": {"name": "Swift Charm", "kind": "charm", "speed": 3, "text": "+3 Speed."},
	"ward": {"name": "Ward", "kind": "charm", "ward": ["poison", "blind"], "text": "You can't be poisoned or blinded."},
	"silver": {"name": "Silver", "kind": "valuable", "worth": 8, "text": "Worth 8 Bol to a merchant."},
	"moonstone": {"name": "Moonstone", "kind": "valuable", "worth": 20, "text": "Worth 20 Bol to a merchant."},
}

## Incidents. `fail_stage`: fails if the world reaches that stage first.
const INCIDENTS := {
	"altar": {
		"title": "The Unlit Altar", "kind": "main", "known": true,
		"summary": "The altar at the end of the north road has gone dark.",
		"steps": [
			{"text": "Find lamp oil.", "when": "hasOil"},
			{"text": "Light the altar at the end of the north road.", "when": "altarLit"},
		],
		"board": {"open": "The north road is dark past the thicket.", "done": "The altar burns; its lamp in town is lit.",
			"failed": "The altar stayed dark."},
	},
	"mill": {
		"title": "The Stopped Mill", "kind": "other", "fail_stage": 2,
		"summary": "The farm's waterwheel has stopped.",
		"steps": [
			{"text": "Find what stopped the wheel.", "when": "weirSeen"},
			{"text": "Clear the logjam on the stream.", "when": "jamCleared"},
			{"text": "Tell the miller.", "when": "millDone"},
		],
		"fail_ops": [{"set": "millFailed"}],
		"board": {"open": "No flour from the farm.", "done": "The mill turns again.", "failed": "The miller gave up and left."},
	},
	"graves": {
		"title": "Restless Graves", "kind": "other", "fail_stage": 3,
		"summary": "The dead are walking in the hills.",
		"steps": [
			{"text": "Find out why the dead are restless.", "when": "stoneRead"},
			{"text": "Recover the stolen lantern.", "when": "hasLantern"},
			{"text": "Return it to the tomb door.", "when": "gravesDone"},
		],
		"board": {"open": "Rattling in the hills.", "done": "The hills are quiet.", "failed": "The dead walk the roads."},
	},
	# A job-board request (the hybrid prototype): someone lost on a floor.
	"farmhand": {
		"title": "Lost in the Hollow Cave", "kind": "request", "known": true,
		"summary": "The farmhand went into the cave under the hills and hasn't come back.",
		"steps": [
			{"text": "Find the farmhand on the third floor of the Hollow Cave.", "when": "farmhandFound"},
			{"text": "Tell the elder the farmhand is safe.", "when": "farmhandHome"},
		],
		"board": {"open": "WANTED: someone to find the farmhand, lost in the Hollow Cave (3F).",
			"done": "The farmhand is home safe.", "failed": "Nobody went after the farmhand."},
	},
}

## Places. `bounds` is the walkable rectangle (x, z, width, depth); exits sit
## on its edges. `things` are people, foes, obstacles and objects to use.
## `spawns`: each point rolls one group from its weighted `table` when the
## zone opens ("" = nothing this time), so a place can be different each
## visit (Homeland's weighted spawn events).
const MAPS := {
	"town": {
		"name": "Town", "palette": "town", "bounds": [-20, -20, 40, 40], "arrive": [0, 3], "home": true,
		"paths": [[0, 0, 0, -20], [0, 0, 20, 0], [0, 0, -20, 0], [0, 0, 0, 20]], "clearing": [0, 0, 9.5],
		"scenes": [{"on": "enter", "scene": "welcome", "once": "welcomed"}],
		"exits": [
			{"id": "north", "to": "road", "pos": [0, -19.5], "arrive": [0, 3.5], "label": "North Road"},
			{"id": "east", "to": "marsh", "pos": [19.5, 0], "arrive": [-18, 0], "label": "Marsh"},
			{"id": "west", "to": "hills", "pos": [-19.5, 0], "arrive": [12, 0], "label": "Grave Hills"},
			{"id": "south", "to": "farm", "pos": [0, 19.5], "arrive": [0, -10], "label": "Mill Farm"},
			{"id": "pit", "to": "cave1", "pos": [11, 11], "label": "The Pit", "stairs": true},
		],
		"things": [
			{"id": "elder", "kind": "npc", "name": "Elder", "pos": [-4.5, -2.5], "look": "Mage", "gear": ["2H_Staff"], "talk": "elder"},
			{"id": "villager", "kind": "npc", "name": "Villager", "pos": [5.0, 3.5], "look": "Rogue_Hooded", "gear": [], "talk": "villager"},
			{"id": "hiring", "kind": "npc", "name": "Hiring Hall", "pos": [6.5, -3.5], "look": "Barbarian", "gear": [], "talk": "hiring"},
			{"id": "keeper", "kind": "npc", "name": "Lost Property", "pos": [-4.0, 8.0], "look": "Barbarian", "gear": [], "talk": "keeper"},
			{"id": "healer", "kind": "use", "name": "Healer", "pos": [-7.0, -2.8], "action": "rest", "prompt": "Rest at the healer (restores Life and POW)"},
			{"id": "board", "kind": "use", "name": "Notice board", "pos": [3.0, -6.0], "action": "board", "prompt": "Read the notice board"},
			{"id": "lamp", "kind": "use", "name": "Town lamp", "pos": [-2.5, 4.5], "reach": 2.2, "action": "warp",
				"to": "altar", "arrive": [0, 2.5], "needs": {"flag": "altarLit"}, "prompt": "Travel by lamp to the altar",
				"refuse": "The lamp is cold. It lights when the altar does."},
		],
	},
	"road": {
		"name": "North Road", "palette": "road", "bounds": [-14, -104, 28, 114], "arrive": [0, 4],
		"paths": [[0, 10, 0, -104]], "dark_from": -45.0, "lit_by": "altarLit", "lanterns": [6, -100, 10],
		"exits": [
			{"id": "south", "to": "town", "pos": [0, 9.5], "arrive": [0, -14], "label": "Town"},
			{"id": "north", "to": "altar", "pos": [0, -103.5], "arrive": [0, 10], "label": "Altar Hill"},
		],
		"things": [
			{"id": "thicket", "kind": "obstacle", "name": "Thicket", "pos": [0, -38], "hp": 30, "width": 9.0, "block": true,
				"if": {"not": "thicketCut"}, "sets": "thicketCut", "prompt": "Cut through the thicket",
				"hack_text": "cuts the last of the thicket away."},
			{"id": "pack", "kind": "use", "name": "Dropped pack", "pos": [-9, -52], "action": "loot", "items": ["club", "silver"],
				"if": {"not": "packLooted"}, "once": "packLooted", "prompt": "Search the dropped pack"},
			{"id": "gatekeeper", "kind": "npc", "name": "Gatekeeper", "pos": [0, -64], "look": "Barbarian", "gear": ["Mug"],
				"talk": "gatekeeper", "block": 8.0, "aside_if": "gateOpen", "aside_pos": [3.2, -63.4], "reach": 3.9},
			{"id": "roadbones", "kind": "monster", "type": "minion", "pos": [1.5, -6], "if": {"flag": "stage1", "not": "gravesDone"}},
		],
		"spawns": [
			{"at": [0, -20], "table": [["minions", 3], ["skulker", 2], ["", 2]]},
			{"at": [-4, -82], "table": [["caller_pack", 3], ["skulkers", 2], ["", 1]]},
		],
	},
	"altar": {
		"name": "Altar Hill", "palette": "altar", "bounds": [-16, -16, 32, 32], "arrive": [0, 10],
		"paths": [[0, 16, 0, -2]], "clearing": [0, -3, 5.0],
		"exits": [{"id": "south", "to": "road", "pos": [0, 15.5], "arrive": [0, -98], "label": "North Road"}],
		"things": [
			{"id": "altarstone", "kind": "use", "name": "The altar", "pos": [0, -4], "action": "use", "ticks": 60, "reach": 2.6, "scene": "altar_lit",
				"ops": [{"clear": "hasOil"}, {"set": "altarLit"}],
				"needs": {"flag": "hasOil"}, "if": {"not": "altarLit"}, "prompt": "Light the altar",
				"refuse": "The altar's bowl is dry. It needs lamp oil."},
			{"id": "altarwarp", "kind": "use", "name": "The altar", "pos": [0, -4], "reach": 2.6, "action": "warp", "to": "town",
				"arrive": [0, 2.5], "if": {"flag": "altarLit"}, "prompt": "Travel by lamp to town"},
		],
	},
	"farm": {
		"name": "Mill Farm", "palette": "farm", "bounds": [-24, -16, 48, 40], "arrive": [0, -10],
		"paths": [[0, -16, 0, 5], [0, 5, 8, 8]], "brook": 11.0,
		"exits": [{"id": "north", "to": "town", "pos": [0, -15.5], "arrive": [0, 14], "label": "Town"}],
		"things": [
			{"id": "miller", "kind": "npc", "name": "Miller", "pos": [4.5, 6.0], "look": "Barbarian", "gear": ["Mug"],
				"talk": "miller", "if": {"not": "millFailed"}},
			{"id": "logjam", "kind": "obstacle", "name": "Logjam", "pos": [-15, 10.5], "hp": 45, "width": 4.0,
				"if": {"not": "jamCleared"}, "sets": "jamCleared", "seen": "weirSeen",
				"prompt": "Break up the logjam", "hack_text": "splits the last log. The stream runs free!"},
		],
		"spawns": [
			{"at": [14, -6], "table": [["minions", 1], ["", 3]]},
		],
	},
	"hills": {
		"name": "Grave Hills", "palette": "hills", "bounds": [-28, -18, 46, 36], "arrive": [12, 0], "seen": "hillsSeen",
		"paths": [[18, 0, -6, -2], [-6, -2, -13, -4]],
		"scenes": [{"on": "enter", "scene": "hills_first", "once": "hillsScene", "if": {"not": "gravesDone"}}],
		"exits": [{"id": "east", "to": "town", "pos": [17.5, 0], "arrive": [-14, 0], "label": "Town"}],
		"things": [
			{"id": "stone", "kind": "use", "name": "Gravestone", "pos": [-4, -8], "action": "read", "prompt": "Read the gravestone",
				"text": "\"While the lantern burns at the door, the dead sleep.\" The hook by the tomb door is empty.",
				"ops": [{"set": "stoneRead"}, {"learn": "graves"}]},
			{"id": "tomb", "kind": "use", "name": "Tomb door", "pos": [-13, -4], "action": "use", "reach": 2.8,
				"needs": {"flag": "hasLantern"}, "if": {"not": "gravesDone"}, "prompt": "Hang the lantern back on its hook",
				"refuse": "An empty hook by the door.",
				"text": "The lantern lights with a cold flame. Across the hills, the dead lie down.",
				"ops": [{"clear": "hasLantern"}, {"set": "gravesDone"}]},
			{"id": "cairn", "kind": "use", "name": "Cairn", "pos": [-20, -10], "action": "loot", "items": ["moonstone", "buckler"],
				"if": {"not": "cairnLooted"}, "once": "cairnLooted", "prompt": "Search the cairn"},
			{"id": "bones1", "kind": "monster", "type": "skeleton", "pos": [-5, 2], "if": {"not": "gravesDone"}},
			{"id": "bones2", "kind": "monster", "type": "minion", "pos": [-15, 7], "if": {"flag": "stage1", "not": "gravesDone"}},
		],
		"spawns": [
			{"at": [-20, 8], "if": {"not": "gravesDone"}, "table": [["caller_pack", 3], ["minions", 2]]},
		],
	},
	"marsh": {
		"name": "Marsh", "palette": "marsh", "bounds": [-24, -20, 48, 40], "arrive": [-18, 0],
		"paths": [[-24, 0, -6, 2], [-6, 2, -8, 8], [-6, 2, 10, -7]],
		"exits": [{"id": "west", "to": "town", "pos": [-23.5, 0], "arrive": [14, 0], "label": "Town"}],
		"things": [
			{"id": "merchant", "kind": "npc", "name": "Merchant", "pos": [-8, 8], "look": "Mage", "gear": ["Spellbook"], "talk": "merchant"},
			{"id": "stump", "kind": "use", "name": "Hollow stump", "pos": [6, 10], "action": "loot", "items": ["ward"],
				"if": {"not": "stumpLooted"}, "once": "stumpLooted", "prompt": "Reach into the hollow stump"},
			{"id": "thief", "kind": "npc", "name": "Thief", "pos": [10, -7.5], "look": "Rogue", "gear": ["Knife", "Knife_Offhand"],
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
			"junk": {"count": 9, "mult": 1.0},
			"spawn": [["minions", 3], ["skulker", 2], ["", 3]], "house": [["caller_pack", 1]],
			"cache": {"count": 2, "table": [["salve", 3], ["bread", 3], ["antidote", 1], ["silver", 2]]},
			"clock": {"warn": 180, "every": 60}}},
	"cave2": {
		"name": "The Pit 2F", "palette": "cave", "bounds": [-35, -27.5, 70, 55], "arrive": [0, 0], "exits": [], "things": [],
		"gen": {"floor": 2, "w": 28, "h": 22, "rooms": 7, "next": "cave3",
			"back": "town", "back_arrive": [9, 9], "back_label": "Climb out",
			"junk": {"count": 10, "mult": 1.6},
			"spawn": [["minions", 3], ["caller_pack", 2], ["skulkers", 1], ["", 2]], "house": [["crowd", 1]],
			"cache": {"count": 2, "table": [["salve", 3], ["bread", 2], ["tonic", 2], ["moonstone", 1], ["revivestone", 1]]},
			"clock": {"warn": 180, "every": 50}}},
	"cave3": {
		"name": "The Pit 3F", "palette": "cave", "bounds": [-35, -27.5, 70, 55], "arrive": [0, 0], "exits": [], "things": [],
		"gen": {"floor": 3, "w": 28, "h": 22, "rooms": 7,
			"back": "town", "back_arrive": [9, 9], "back_label": "Climb out",
			"junk": {"count": 11, "mult": 2.5},
			"spawn": [["caller_pack", 3], ["skulkers", 2], ["bones", 1], ["", 1]], "house": [["crowd", 1]], "guard": [["bones", 1]],
			"cache": {"count": 3, "table": [["salve", 2], ["bread", 2], ["herb", 1], ["moonstone", 2], ["lifestone", 1]]},
			"goal": [{"id": "farmhand", "kind": "npc", "name": "Farmhand", "look": "Rogue_Hooded", "gear": [], "talk": "farmhand",
				"if": {"not": "farmhandFound"}}],
			"clock": {"warn": 180, "every": 40}}},
}

## Junk: what lies around the Pit, picked up by walking over it and worth
## coin once carried out. [name, model, value, weight]; a floor's `mult`
## scales the value. Placeholder props for now.
const JUNK := [
	["Damp Sack of Vibes", "decoration/props/sack.gltf", 4, 10],
	["Rock That Looks Like Dad", "decoration/props/resource_stone.gltf", 3, 10],
	["Emotional Support Bucket", "decoration/props/bucket_water.gltf", 5, 8],
	["Barrel of Mystery Juice", "decoration/props/barrel.gltf", 6, 8],
	["Box (Do Not Open)", "decoration/props/crate_A_small.gltf", 7, 8],
	["Flag of No Country", "decoration/props/flag_red.gltf", 5, 6],
	["Bullseye (Missed)", "decoration/props/target.gltf", 6, 6],
	["Sus Stick", "../gear/staff.gltf", 8, 6],
	["Very Pointy Dagger", "../gear/dagger.gltf", 9, 5],
	["Shield That Has Seen Things", "../gear/shield_round.gltf", 10, 5],
	["Book of Forbidden Recipes", "../gear/spellbook_closed.gltf", 12, 4],
	["Wizard's Lost Wand", "../gear/wand.gltf", 14, 3],
	["Ladder to Nowhere", "decoration/props/ladder.gltf", 18, 2],
	["Wheelbarrow of Destiny", "decoration/props/wheelbarrow.gltf", 25, 2],
	["Golden Axe of Some Guy", "../gear/axe_1handed.gltf", 40, 1],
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
	"wake": {"name": "Wake the Dead", "cost": 15, "aim": "spot", "text": "The floor rattles. Something is coming.",
		"detail": "A pack rises where you point, already hunting."},
	"mark": {"name": "Marked", "cost": 20, "aim": "player", "text": "%s has been MARKED. Everything wants them.",
		"detail": "Every monster on the floor hunts one player."},
	"bless": {"name": "Blessed Junk", "cost": 20, "aim": "", "text": "Blessed junk! Everything here is worth double!",
		"detail": "Doubles the junk on this floor. Lures them deeper."},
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
			"line": "\"The farmhand is safe? Thank you. Take this for your trouble.\"", "ops": [{"bol": 15}, {"give": "revivestone"}]},
		{"if": {"flag": "altarLit", "not": "elderThanks"}, "once": "elderThanks",
			"line": "\"The altar is lit. You can travel there by the lamp here in town now.\"", "ops": [{"bol": 10}]},
		{"once": "elderIntro", "line": "\"The altar at the end of the north road has gone dark. Take it lamp oil.\"",
			"ops": [{"learn": "altar"}]},
		{"if": {"not": "hasOil"}, "line": "\"The gatekeeper on the road has oil. So does the merchant in the marsh, and the miller, when his wheel turns.\""},
		{"line": "\"The notice board has the news.\""},
	],
	"villager": [
		{"once": "villagerMill", "if": {"not": ["millDone", "millFailed"]},
			"line": "\"The mill on the farm stopped. South of here.\"", "ops": [{"learn": "mill"}]},
		{"once": "villagerGraves", "if": {"not": "gravesDone"},
			"line": "\"Something rattles in the hills to the west.\"", "ops": [{"learn": "graves"}]},
		{"once": "villagerFarmhand", "if": {"not": "farmhandFound"},
			"line": "\"The farmhand went into the Hollow Cave, past the graves, and hasn't come back up.\"", "ops": [{"learn": "farmhand"}]},
		{"if": {"flag": "stage1", "not": "gravesDone"}, "line": "\"There's a skeleton on the north road now!\""},
		{"line": "\"Busy day.\""},
	],
	"hiring": [
		{"greeting": "\"Need a hand out there? Ten Bol and they're yours.\"",
			"choices": [
				{"id": "fighter", "text": "Hire a fighter (10 Bol)", "needs": {"bol": 10},
					"win": "A fighter shoulders a shield and falls in behind you.", "win_ops": [{"bol": -10}, {"hire": "fighter"}],
					"lose": "\"Ten Bol.\""},
				{"id": "scout", "text": "Hire a scout (10 Bol)", "needs": {"bol": 10},
					"win": "A scout nods and checks their knives.", "win_ops": [{"bol": -10}, {"hire": "scout"}],
					"lose": "\"Ten Bol.\""},
				{"id": "mage", "text": "Hire a mage (10 Bol)", "needs": {"bol": 10},
					"win": "A mage joins you.", "win_ops": [{"bol": -10}, {"hire": "mage"}],
					"lose": "\"Ten Bol.\""},
			]},
	],
	"gatekeeper": [
		{"if": {"flag": "gateOpen"}, "line": "\"Go on through.\""},
		{"greeting": "The gatekeeper blocks the bridge. \"Toll's fifteen Bol.\"",
			"choices": [
				{"id": "pay", "text": "Pay the toll (15 Bol)", "needs": {"bol": 15},
					"win": "He steps aside and hands you a flask of oil. \"Oil's thrown in.\"",
					"win_ops": [{"bol": -15}, {"set": "gateOpen"}, {"set": "hasOil"}],
					"lose": "\"Fifteen.\""},
				{"id": "flour", "text": "\"The mill's turning again. Flour's coming.\"", "needs": {"flag": "millDone"},
					"win": "\"About time!\" He steps aside and gives you oil.", "win_ops": [{"set": "gateOpen"}, {"set": "hasOil"}],
					"lose": "\"The mill's stopped. Everyone knows that.\""},
				{"id": "fight", "text": "Force your way past",
					"win": "He puts down his mug.", "win_ops": [{"fight": "gatekeeper"}]},
			]},
	],
	"keeper": [
		{"greeting": "\"Things turn up here. Packs from the caves, mostly.\"",
			"choices": [
				{"id": "reclaim", "text": "Collect anything of mine",
					"win": "The keeper checks the shelves.", "win_ops": [{"reclaim": true}]},
			]},
	],
	"farmhand": [
		{"line": "\"You came down for me? I'll find my own way up now. Tell the elder I'm all right.\"",
			"ops": [{"set": "farmhandFound"}, {"give": "bread"}]},
	],
	"miller": [
		{"if": {"flag": "millDone"}, "line": "\"Listen to that wheel.\""},
		{"if": {"flag": "jamCleared"}, "once": "millerThanks",
			"line": "\"The wheel's turning! Take some oil from the press, and this.\"",
			"ops": [{"set": "millDone"}, {"set": "hasOil"}, {"bol": 8}]},
		{"line": "\"Something has dammed the stream to the west. I can't shift it alone.\"", "ops": [{"learn": "mill"}]},
	],
	"merchant": [
		{"greeting": "\"Buying or selling?\"",
			"choices": [
				{"id": "oil", "text": "Buy lamp oil (12 Bol)", "needs": {"bol": 12, "not": "hasOil"},
					"win": "\"Here.\"", "win_ops": [{"bol": -12}, {"set": "hasOil"}], "lose": "\"Twelve Bol.\""},
				{"id": "salve", "text": "Buy a salve (5 Bol)", "needs": {"bol": 5},
					"win": "\"Here.\"", "win_ops": [{"bol": -5}, {"give": "salve"}], "lose": "\"Five Bol.\""},
				{"id": "bread", "text": "Buy trail bread (4 Bol)", "needs": {"bol": 4},
					"win": "\"Here.\"", "win_ops": [{"bol": -4}, {"give": "bread"}], "lose": "\"Four Bol.\""},
				{"id": "antidote", "text": "Buy an antidote (4 Bol)", "needs": {"bol": 4},
					"win": "\"Here.\"", "win_ops": [{"bol": -4}, {"give": "antidote"}], "lose": "\"Four Bol.\""},
				{"id": "sell", "text": "Sell your valuables",
					"win": "The merchant counts out coins.", "win_ops": [{"sell": "valuables"}]},
				{"id": "gossip", "text": "Ask for news",
					"win": "\"A thief to the east has a lantern from the grave hills.\"",
					"win_ops": [{"set": "heardThief"}, {"learn": "graves"}]},
			]},
	],
	"thief": [
		{"greeting": "The thief has an old lantern on their belt. \"Mine now.\"",
			"choices": [
				{"id": "curse", "text": "\"That lantern keeps the dead asleep.\"", "needs": {"flag": "stoneRead"},
					"win": "The thief drops it. \"Keep it, then.\"", "win_ops": [{"set": "hasLantern"}, {"set": "thiefDone"}],
					"lose": "\"Sure it does.\""},
				{"id": "buy", "text": "Buy it (15 Bol)", "needs": {"bol": 15},
					"win": "\"Pleasure.\"", "win_ops": [{"bol": -15}, {"set": "hasLantern"}, {"set": "thiefDone"}],
					"lose": "\"Fifteen.\""},
				{"id": "fight", "text": "Take it",
					"win": "The thief draws two knives.", "win_ops": [{"fight": "thief"}]},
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
		{"say": "elder", "text": "There you are.{w:20} Come here.▼The altar on the north road has gone {s:12}dark{s:45}.▼Take this, and see what you can do."},
		{"camera": "board", "ticks": 30},
		{"say": "elder", "text": "The board has the news.{w:15} The hiring hall can lend you company."},
		{"camera": "reset", "ticks": 20},
		{"music": "field"},
		{"ops": [{"give": "salve"}, {"news": "The elder gave you a salve."}]},
	],
	"altar_lit": [
		{"music": "jingle", "track": "fanfare"},
		{"camera": "altarstone", "ticks": 40},
		{"wait": 30},
		{"say": "$lead", "text": "{s:20}It's lit.{w:30}{s:45}"},
		{"camera": "reset", "ticks": 30},
	],
	"hills_first": [
		{"camera": "bones1", "ticks": 30},
		{"say": "$lead", "text": "Is that skeleton {s:15}moving?{s:45}★"},
		{"wait": 20},
		{"camera": "reset", "ticks": 20},
	],
}


## A new character of a class, at level 1.
static func new_character(id: String, name: String, cls: String) -> Dictionary:
	return {"id": id, "name": name, "class": cls, "level": 1, "exp": 0,
		"bag": [], "gear": {"weapon": "", "shield": "", "charm": ""}}


## The world's endings, reached when every incident has resolved.
static func ending(outcomes: Dictionary) -> Dictionary:
	var done: int = outcomes.values().filter(func(s): return s == "done").size()
	if outcomes.get("altar") != "done":
		return {"title": "Ending: The Dark Altar", "text": "The altar never burned again."}
	if done == outcomes.size():
		return {"title": "Ending: All Set Right", "text": "Every trouble was dealt with."}
	if done == 1:
		return {"title": "Ending: One Light", "text": "The altar burns, but little else went right."}
	return {"title": "Ending: Mostly Well", "text": "Most of the world's troubles were dealt with."}
