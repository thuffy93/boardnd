class_name ValeDef
## The Lamplit Vale: every place, person, monster and incident, as data.
##
## Structure borrowed from Homeland (ideas only):
## - The world is many maps joined by exits, with a hub (the Hollow).
## - Story is a set of *incidents*, each a chain of steps that can be done in
##   any order you can manage, and each can end Done or Failed.
## - The world moves on by itself. Each night is a day; stages turn over on
##   set days, and whatever you've left alone gets worse. On the morning after
##   the last day the world reaches its ending, shaped by what you solved.
## - Rumours (people's barks) point at real places; a notice board sums up
##   the state of the world for anyone who drops in.
##
## Conditions ("if") and requirements ("needs") are small dictionaries:
##   {"flag": "x"} set, {"not": "x"} unset (either may be an array),
##   {"bol": n} purse, {"brawn": n} / {"scout": n} ability or skill of whoever acts.
## Effects ("ops") are a list: {"set": f}, {"clear": f}, {"learn": incident},
##   {"bol": +-n}, {"cond": c}, {"cure": c} (whole party), {"damage": n},
##   {"fight": thing id} (turns a person into a foe), {"news": text}.

const START_BOL := 12
const LAST_DAY := 7
## A stage begins on each of these days (stage 1 on day 3, ...).
const STAGE_DAYS := [3, 5, 7]

## One technique per calling, bought with Wild.
const TECHNIQUES := {
	"fighter": {"id": "double", "name": "Double Strike", "dur": 30, "hits": [8, 17], "scale": 0.75,
		"beat": [12, 17], "bonus_hit": 25},
	"scout": {"id": "feint", "name": "Feint", "dur": 16, "hits": [8], "scale": 1.0, "sure": true, "no_reply": true},
	"healer": {"id": "mend", "name": "Mend", "dur": 40, "heal_at": 34},
}

## How each foe looks and fights. Moves: windup ticks (the parry cue),
## recovery, damage, how often it's picked, and whether it breaks a guard.
const MONSTERS := {
	"bones": {"name": "Restless Bones", "hpMax": 240, "def": 2, "spd": 9, "speed": 4.6, "aggro": 7.0, "flee_at": 0.3,
		"look": "Skeleton_Warrior", "height": 1.4, "beaten": "collapse",
		"exp": 40, "drops": [["", 5], ["salve", 3], ["silverleaf", 2]],
		"moves": {"slash": {"windup": 18, "recover": 10, "dmg": [5, 8], "weight": 7, "anim": "1H_Melee_Attack_Chop"},
			"leap": {"windup": 30, "recover": 14, "dmg": [10, 13], "weight": 3, "breaks_guard": true, "anim": "1H_Melee_Attack_Jump_Chop"}}},
	"minion": {"name": "Barrow Bones", "hpMax": 150, "def": 1, "spd": 7, "speed": 4.0, "aggro": 6.0, "flee_at": 0.25,
		"look": "Skeleton_Minion", "height": 1.25, "beaten": "collapse",
		"exp": 25, "drops": [["", 6], ["salve", 3], ["tonic", 1]],
		"moves": {"claw": {"windup": 16, "recover": 12, "dmg": [3, 6], "weight": 6, "anim": "Unarmed_Melee_Attack_Punch_A"},
			"lunge": {"windup": 26, "recover": 14, "dmg": [7, 9], "weight": 3, "breaks_guard": true, "anim": "1H_Melee_Attack_Jump_Chop"}}},
	"rook": {"name": "Rook", "hpMax": 200, "def": 3, "spd": 11, "speed": 5.4, "aggro": 0.0, "flee_at": 0.35,
		"look": "Rogue", "gear": ["Knife", "Knife_Offhand"], "height": 1.25, "beaten": "yield",
		"exp": 50, "drops": [["luckyknife", 1]],
		"defeat_ops": [{"set": "hasLantern"}, {"set": "rookBeaten"}],
		"moves": {"stab": {"windup": 14, "recover": 10, "dmg": [4, 7], "weight": 6, "anim": "Dualwield_Melee_Attack_Stab"},
			"kick": {"windup": 26, "recover": 14, "dmg": [8, 10], "weight": 3, "breaks_guard": true, "anim": "Unarmed_Melee_Attack_Kick"}}},
}

## Things you carry (Homeland's item kinds: weapon, shield, accessory,
## consumable, valuable). Gear changes how you play, not only numbers:
## `parry` widens the parry window, `exp` scales Exp earned, `shelter`
## slows weather exposure, `life` raises max health.
const BAG_SIZE := 12
const SLOTS := ["weapon", "shield", "charm"]
const ITEMS := {
	"salve": {"name": "Hearth Salve", "kind": "use", "heal": 12, "text": "Heals 12."},
	"tonic": {"name": "Wild Tonic", "kind": "use", "wild": 1, "text": "Restores 1 Wild."},
	"cordial": {"name": "Warm Cordial", "kind": "use", "cure": ["tired", "sick"], "text": "Cures Tired and Sick."},
	"cudgel": {"name": "Oak Cudgel", "kind": "weapon", "atk": 1, "dmg": 1, "text": "A solid stick. +1 attack, +1 damage."},
	"thornblade": {"name": "Thornblade", "kind": "weapon", "atk": 2, "dmg": 2, "text": "+2 attack, +2 damage."},
	"luckyknife": {"name": "Lucky Knife", "kind": "weapon", "atk": 1, "exp": 1.5, "text": "+1 attack. Earn half again as much Exp."},
	"barkshield": {"name": "Bark Shield", "kind": "shield", "def": 1, "text": "+1 defence."},
	"buckler": {"name": "Spring Buckler", "kind": "shield", "parry": 2.0, "text": "Doubles your parry window."},
	"hearthstone": {"name": "Hearthstone", "kind": "charm", "life": 6, "text": "+6 max health."},
	"windcharm": {"name": "Wind Charm", "kind": "charm", "spd": 2, "shelter": 0.5, "text": "+2 speed. Weather wears you half as fast."},
	"silverleaf": {"name": "Silverleaf", "kind": "valuable", "worth": 6, "text": "Worth 6 Bol to the right buyer."},
	"moonstone": {"name": "Moonstone", "kind": "valuable", "worth": 15, "text": "Worth 15 Bol to the right buyer."},
}

## Growth (Homeland: fixed rows per class, no points to spend; Exp can be
## lost and a level with it). exp_for(level) = round(mult * 12 * (level-1)^1.7).
const LEVEL_MAX := 20
const GROWTH := {
	"warden": {"mult": 1.0, "life": 4, "atk_every": 3, "def_every": 3, "spd_every": 6, "wild_every": 6},
	"scout": {"mult": 0.9, "life": 3, "atk_every": 2, "def_every": 6, "spd_every": 2, "wild_every": 5},
	"herbalist": {"mult": 1.1, "life": 3, "atk_every": 4, "def_every": 5, "spd_every": 4, "wild_every": 3},
}
const DEFAULT_GROWTH := {"mult": 1.0, "life": 3, "atk_every": 3, "def_every": 4, "spd_every": 4, "wild_every": 5}
const INCIDENT_EXP := 30

## Scenes: short scripted moments, run by the host (see core/scene.gd).
## Speech markup: {s:N} chars per second, {w:N} pause N frames,
## ▼ wait for a press, ■ clear the balloon, ★ keep it up afterwards.
## "$lead" is the Quester who set the scene off.
const SCENES := {
	"welcome": [
		{"music": "event"},
		{"camera": "wick", "ticks": 30},
		{"say": "wick", "text": "There you are.{w:20} Come here, come here.▼The Waystone up the Old Root Road has gone {s:12}dark{s:45}.▼Seven days to the Festival of Lamps,{w:10} and not a lamp lit."},
		{"say": "$lead", "text": "We'll see to it, Mother Wick."},
		{"camera": "board", "ticks": 30},
		{"say": "wick", "text": "Read the board. Talk to folk.{w:15} Trouble's never just one thing."},
		{"camera": "reset", "ticks": 20},
		{"music": "field"},
		{"ops": [{"give": "salve"}, {"news": "Mother Wick pressed a salve into your hands."}]},
	],
	"waystone_lit": [
		{"music": "jingle", "track": "fanfare"},
		{"camera": "waystone", "ticks": 40},
		{"wait": 30},
		{"say": "$lead", "text": "{s:20}It's lit.{w:30}{s:45} You can see it from the Hollow, I'll bet."},
		{"camera": "reset", "ticks": 30},
	],
	"barrows_first": [
		{"camera": "bones1", "ticks": 30},
		{"say": "$lead", "text": "Those bones...{w:20} are they {s:15}moving?{s:45}★"},
		{"wait": 20},
		{"camera": "reset", "ticks": 20},
	],
}

## The incidents. Steps are done when their flag is set, in whatever order
## the party manages; the incident is Done when its last step is.
const INCIDENTS := {
	"dark_road": {
		"title": "The Dark Road", "kind": "main", "known": true,
		"summary": "The Waystone on the Rise has gone out, and the Old Root Road with it. Relight it before the Festival of Lamps.",
		"steps": [
			{"text": "Find lamp oil. Old Gravel has some; so might others.", "when": "hasOil"},
			{"text": "Relight the Waystone on the Rise, at the far end of the Old Root Road.", "when": "waystoneLit"},
		],
		"board": {"open": "The road north lies dark. Travellers turn back at the bramble.",
			"done": "The Old Root Road is lit end to end.", "failed": "The Waystone stayed dark."},
	},
	"mill": {
		"title": "The Silent Mill", "kind": "other", "fail_day": 5,
		"summary": "Hob's waterwheel at Brookmill has stopped turning.",
		"steps": [
			{"text": "Find what has stopped the wheel.", "when": "weirSeen"},
			{"text": "Clear the logjam on the brook.", "when": "jamCleared"},
			{"text": "Tell Hob his wheel can turn.", "when": "millDone"},
		],
		"fail_ops": [{"set": "millFailed"}],
		"board": {"open": "No flour from Brookmill this week.", "done": "Brookmill's wheel turns again.",
			"failed": "Hob has shut Brookmill and gone downriver."},
	},
	"bones": {
		"title": "Bones on the Hill", "kind": "other", "fail_day": 8,
		"summary": "The dead won't lie still on the barrow hills.",
		"steps": [
			{"text": "Find out why the dead are restless.", "when": "stoneRead"},
			{"text": "Recover the stolen grave-lantern.", "when": "hasLantern"},
			{"text": "Return it to the barrow mouth.", "when": "bonesDone"},
		],
		"board": {"open": "Rattling heard on the barrow hills at night.", "done": "The barrow hills are quiet.",
			"failed": "The barrow dead walk the Vale's roads."},
	},
}

## Places. `bounds` is the walkable rectangle (x, z, width, depth); exits sit
## on its edges. `things` are people, foes, obstacles and objects to use.
const MAPS := {
	"hollow": {
		"name": "The Hollow", "palette": "hollow", "bounds": [-20, -20, 40, 40], "arrive": [0, 3],
		"scenes": [{"on": "enter", "scene": "welcome", "once": "welcomed"}],
		"paths": [[0, 0, 0, -20], [0, 0, 20, 0], [0, 0, -20, 0], [0, 0, 0, 20]], "clearing": [0, 0, 9.5],
		"exits": [
			{"id": "north", "to": "road", "pos": [0, -19.5], "arrive": [0, 3.5], "label": "Old Root Road"},
			{"id": "east", "to": "mire", "pos": [19.5, 0], "arrive": [-18, 0], "label": "The Mirewood"},
			{"id": "west", "to": "barrows", "pos": [-19.5, 0], "arrive": [12, 0], "label": "Barrow Hills"},
			{"id": "south", "to": "mill", "pos": [0, 19.5], "arrive": [0, -10], "label": "Brookmill"},
		],
		"things": [
			{"id": "wick", "kind": "npc", "name": "Mother Wick", "pos": [-4.5, -2.5], "look": "Mage", "gear": ["2H_Staff"], "talk": "wick"},
			{"id": "tamsin", "kind": "npc", "name": "Tamsin", "pos": [5.0, 3.5], "look": "Rogue_Hooded", "gear": [], "talk": "tamsin"},
			{"id": "inn", "kind": "use", "name": "The Lantern Inn", "pos": [-7.0, -2.8], "action": "sleep", "prompt": "Sleep at the inn (end the day)"},
			{"id": "board", "kind": "use", "name": "Notice board", "pos": [3.0, -6.0], "action": "board", "prompt": "Read the notice board"},
			{"id": "lamptree", "kind": "use", "name": "The Lantern Tree", "pos": [-1.5, 0.5], "reach": 2.2, "action": "warp",
				"to": "rise", "arrive": [0, 0], "if": {"flag": "waystoneLit"}, "prompt": "Travel by lantern-light to the Waystone"},
		],
	},
	"road": {
		"name": "The Old Root Road", "palette": "road", "bounds": [-14, -104, 28, 114], "arrive": [0, 4],
		"paths": [[0, 10, 0, -104]], "dark_from": -45.0, "lit_by": "waystoneLit", "lanterns": [6, -100, 10],
		"weather": {"kind": "storm", "area": [-14, -30, 28, 22], "shelters": [[-2.6, -13], [2.6, -18.5], [-2.6, -24]],
			"radius": 1.7, "period": 120, "warn": 25, "gust": 30, "rate": 1, "gust_rate": 4},
		"exits": [
			{"id": "south", "to": "hollow", "pos": [0, 9.5], "arrive": [0, -14], "label": "The Hollow"},
			{"id": "north", "to": "rise", "pos": [0, -103.5], "arrive": [0, 10], "label": "Waystone Rise"},
		],
		"things": [
			{"id": "bramble", "kind": "obstacle", "name": "Bramble Tangle", "pos": [0, -38], "hp": 30, "width": 9.0, "block": true,
				"if": {"not": "brambleOpen"}, "find": {"scout": 2, "pathfinder": 3}, "sets": "brambleOpen",
				"prompt": "Look for a way through  ·  J  Hack at it", "find_text": "finds a gap and leads the way through.",
				"hack_text": "hacks the last of the thorns away.", "refuse": "can't see a way through. Hack at it, or let a scout look."},
			{"id": "pack", "kind": "use", "name": "Dropped pack", "pos": [-9, -52], "action": "loot", "items": ["cudgel", "silverleaf"],
				"if": {"not": "packLooted"}, "once": "packLooted", "prompt": "Rummage through the dropped pack"},
			{"id": "gravel", "kind": "npc", "name": "Old Gravel", "pos": [0, -64], "look": "Barbarian", "gear": ["Mug"],
				"talk": "gravel", "block": 8.0, "aside_if": "gravelAside", "aside_pos": [3.2, -63.4], "reach": 3.9},
			{"id": "roadbones", "kind": "monster", "type": "minion", "pos": [1.5, -6],
				"if": {"flag": "stage2", "not": ["bonesDone", "roadbonesDown"]}},
		],
	},
	"rise": {
		"name": "Waystone Rise", "palette": "rise", "bounds": [-16, -16, 32, 32], "arrive": [0, 10],
		"paths": [[0, 16, 0, -2]], "clearing": [0, -3, 5.0],
		"exits": [{"id": "south", "to": "road", "pos": [0, 15.5], "arrive": [0, -98], "label": "Old Root Road"}],
		"things": [
			{"id": "waystone", "kind": "use", "name": "The Waystone", "pos": [0, -4], "action": "relight", "reach": 2.6, "scene": "waystone_lit",
				"needs": {"flag": "hasOil"}, "if": {"not": "waystoneLit"}, "prompt": "Relight the Waystone",
				"refuse": "The lantern is bone dry. You'll need lamp oil."},
			{"id": "camp", "kind": "use", "name": "Camp", "pos": [0, 1.5], "action": "sleep", "if": {"flag": "waystoneLit"},
				"prompt": "Make camp under the Waystone (end the day)"},
			{"id": "waywarp", "kind": "use", "name": "The Waystone", "pos": [0, -4], "reach": 2.6, "action": "warp", "to": "hollow",
				"arrive": [0, 2.5], "if": {"flag": "waystoneLit"}, "prompt": "Travel by lantern-light to the Hollow"},
		],
	},
	"mill": {
		"name": "Brookmill", "palette": "mill", "bounds": [-24, -16, 48, 40], "arrive": [0, -10],
		"paths": [[0, -16, 0, 5], [0, 5, 8, 8]], "brook": 11.0,
		"exits": [{"id": "north", "to": "hollow", "pos": [0, -15.5], "arrive": [0, 14], "label": "The Hollow"}],
		"things": [
			{"id": "hob", "kind": "npc", "name": "Hob the Miller", "pos": [4.5, 6.0], "look": "Barbarian", "gear": ["Mug"],
				"talk": "hob", "if": {"not": "millFailed"}},
			{"id": "logjam", "kind": "obstacle", "name": "Logjam", "pos": [-15, 10.5], "hp": 45, "width": 4.0,
				"if": {"not": "jamCleared"}, "find": {"brawn": 4}, "sets": "jamCleared", "seen": "weirSeen",
				"prompt": "Heave the logs loose  ·  J  Hack at it", "find_text": "heaves the logs loose. The brook rushes free!",
				"hack_text": "splits the last log. The brook rushes free!", "refuse": "isn't strong enough to shift it. Hack at it, or let someone burly try."},
		],
	},
	"barrows": {
		"name": "Barrow Hills", "palette": "barrows", "bounds": [-28, -18, 46, 36], "arrive": [12, 0], "seen": "barrowsSeen",
		"scenes": [{"on": "enter", "scene": "barrows_first", "once": "barrowsScene", "if": {"not": "bonesDone"}}],
		"paths": [[18, 0, -6, -2], [-6, -2, -13, -4]],
		"exits": [{"id": "east", "to": "hollow", "pos": [17.5, 0], "arrive": [-14, 0], "label": "The Hollow"}],
		"things": [
			{"id": "stone", "kind": "use", "name": "Leaning gravestone", "pos": [-4, -8], "action": "read", "prompt": "Read the gravestone",
				"text": "Moss half-hides the words: \"While the grave-lantern burns at the door, the old ones sleep.\" Its hook at the barrow mouth is empty. Someone took it.",
				"ops": [{"set": "stoneRead"}, {"learn": "bones"}]},
			{"id": "mouth", "kind": "use", "name": "Barrow mouth", "pos": [-13, -4], "action": "give", "reach": 2.8,
				"needs": {"flag": "hasLantern"}, "if": {"not": "bonesDone"}, "prompt": "Hang the grave-lantern back on its hook",
				"refuse": "An empty iron hook by the door. Something hung here once.",
				"text": "The grave-lantern catches with a cold blue flame. All across the hills, the bones settle back into the earth.",
				"ops": [{"clear": "hasLantern"}, {"set": "bonesDone"}]},
			{"id": "bones1", "kind": "monster", "type": "bones", "pos": [-5, 2], "if": {"not": ["bonesDone", "bones1Down"]}},
			{"id": "cairn", "kind": "use", "name": "Old cairn", "pos": [-20, -10], "action": "loot", "items": ["moonstone", "buckler"],
				"if": {"not": "cairnLooted"}, "once": "cairnLooted", "prompt": "Search the cairn"},
			{"id": "bones2", "kind": "monster", "type": "minion", "pos": [-15, 7], "if": {"flag": "stage1", "not": ["bonesDone", "bones2Down"]}},
		],
	},
	"mire": {
		"name": "The Mirewood", "palette": "mire", "bounds": [-24, -20, 48, 40], "arrive": [-18, 0],
		"paths": [[-24, 0, -6, 2], [-6, 2, -8, 8], [-6, 2, 10, -7]],
		"weather": {"kind": "mist", "area": [-24, -20, 48, 40], "shelters": [[-18, 0], [-8, 6.5], [9, -5], [0, -1]],
			"radius": 2.8, "rate_every": 3},
		"exits": [{"id": "west", "to": "hollow", "pos": [-23.5, 0], "arrive": [14, 0], "label": "The Hollow"}],
		"things": [
			{"id": "nettle", "kind": "npc", "name": "Nettle", "pos": [-8, 8], "look": "Mage", "gear": ["Spellbook"], "talk": "nettle"},
			{"id": "stump", "kind": "use", "name": "Hollow stump", "pos": [6, 10], "action": "loot", "items": ["windcharm"],
				"if": {"not": "stumpLooted"}, "once": "stumpLooted", "prompt": "Reach into the hollow stump"},
			{"id": "rook", "kind": "npc", "name": "Rook", "pos": [10, -7.5], "look": "Rogue", "gear": ["Knife", "Knife_Offhand"],
				"talk": "rook", "if": {"not": ["rookBeaten", "rookDone"]}, "reach": 3.0},
		],
	},
}

## What people say. Each entry is either a bark ("line", with optional ops)
## or a conversation ("greeting" + "choices"). The first entry whose "if"
## holds is used; entries with "once" are skipped after they've been heard.
## Choice outcomes come from the speaker's sheet, never from a roll.
const TALKS := {
	"wick": [
		{"if": {"flag": "waystoneLit", "not": "wickThanks"}, "once": "wickThanks",
			"line": "\"I saw it from my window: the whole road, lit again. The Festival will have its lamps.\" She pours you a cup of something hot.",
			"ops": [{"bol": 5}]},
		{"once": "wickIntro", "line": "\"The Waystone's gone out, and every lantern on the Old Root Road with it. Find oil and relight it before the Festival of Lamps. Seven days, Lamplighters.\"",
			"ops": [{"learn": "dark_road"}]},
		{"if": {"not": "hasOil"}, "line": "\"Old Gravel hoards oil at his bridge. Nettle in the Mirewood brews it too. And Hob's press used to make plenty, when his wheel turned.\""},
		{"line": "\"The board by the well has the news, if you need reminding what's what.\""},
	],
	"tamsin": [
		{"once": "tamsinMill", "if": {"not": ["millDone", "millFailed"]},
			"line": "\"Hob's wheel stopped turning. He's down at Brookmill, south of here, kicking it.\"", "ops": [{"learn": "mill"}]},
		{"once": "tamsinBones", "if": {"not": "bonesDone"},
			"line": "\"My gran heard rattling up on the barrow hills, west. Like bones in a sack.\"", "ops": [{"learn": "bones"}]},
		{"if": {"flag": "stage2", "not": "bonesDone"}, "line": "\"There's bones walking on the Old Root Road now. Right by the gate!\""},
		{"line": "\"Are you going to light the lamps for the Festival? You are, right?\""},
	],
	"gravel": [
		{"if": {"flag": "gravelAside"}, "line": "\"Mind the rail, Lamplighter.\""},
		{"greeting": "Old Gravel blocks the only dry bridge. \"Toll's twelve Bol. Or turn around.\"",
			"choices": [
				{"id": "fever", "text": "Tell him about the fever in Fernhollow", "needs": {"heart": 3},
					"win": "Gravel sets down his mug. \"Fever... my sister's down that way.\" He steps aside and presses a flask of lamp oil on you.",
					"win_ops": [{"set": "gravelAside"}, {"set": "hasOil"}],
					"lose": "\"Everyone's got a sad story.\" He doesn't budge."},
				{"id": "flatter", "text": "Admire his bridge", "needs": {"lore": 2},
					"win": "\"Built it myself, you know. Third of its kind.\" Charmed, he waves you through and tosses you his spare lamp oil.",
					"win_ops": [{"set": "gravelAside"}, {"set": "hasOil"}],
					"lose": "\"Don't butter me, Lamplighter.\" He bristles, offended.", "lose_ops": [{"cond": "angry"}]},
				{"id": "pay", "text": "Pay the toll (12 Bol)", "needs": {"bol": 12},
					"win": "He counts every coin twice, then steps aside. \"Oil's thrown in for payers.\" You get a flask.",
					"win_ops": [{"bol": -12}, {"set": "gravelAside"}, {"set": "hasOil"}],
					"lose": "You turn out your pockets. Not enough."},
				{"id": "shove", "text": "Push past him", "needs": {"brawn": 5},
					"win": "You shoulder past. He's too surprised to stop you.", "win_ops": [{"set": "gravelAside"}],
					"lose": "Gravel shoves back with a shoulder like a door. That hurt.", "lose_ops": [{"damage": 4}]},
			]},
	],
	"hob": [
		{"if": {"flag": "millDone"}, "line": "\"Hear that? Best sound in the Vale.\" The wheel groans round and round."},
		{"if": {"flag": "jamCleared"}, "once": "hobThanks",
			"line": "Hob whoops as the wheel lurches into life. \"You did it! Here: oil from the press, and something for your trouble.\"",
			"ops": [{"set": "millDone"}, {"set": "hasOil"}, {"bol": 6}]},
		{"line": "\"Wheel's stuck fast. Something's dammed the brook upstream, west of here. I can't shift it on my own.\"",
			"ops": [{"learn": "mill"}]},
	],
	"nettle": [
		{"greeting": "Nettle stirs something that smells of moss and pennies. \"Buying, or just dripping on my floor?\"",
			"choices": [
				{"id": "oil", "text": "Buy lamp oil (8 Bol)", "needs": {"bol": 8, "not": "hasOil"},
					"win": "She fills a flask from a dark jar. \"Burns slow and bright.\"", "win_ops": [{"bol": -8}, {"set": "hasOil"}],
					"lose": "\"Eight Bol. Not seven, not a smile.\""},
				{"id": "remedy", "text": "Buy a remedy for the party (3 Bol)", "needs": {"bol": 3},
					"win": "Bitter, but the chill leaves your bones.", "win_ops": [{"bol": -3}, {"cure": "sick"}, {"cure": "tired"}],
					"lose": "\"Three Bol.\""},
				{"id": "salve", "text": "Buy a hearth salve (4 Bol)", "needs": {"bol": 4},
					"win": "She wraps a pot of something warm in a leaf.", "win_ops": [{"bol": -4}, {"give": "salve"}],
					"lose": "\"Four Bol.\""},
				{"id": "sell", "text": "Sell your valuables",
					"win": "Nettle peers at each one, sniffs it, and counts out coins.", "win_ops": [{"sell": "valuables"}]},
				{"id": "gossip", "text": "Ask what's new in the mire",
					"win": "\"A thief called Rook is camped east of here, with a lantern that burns cold. Grave-goods, if you ask me.\"",
					"win_ops": [{"set": "heardRook"}, {"learn": "bones"}]},
			]},
	],
	"rook": [
		{"greeting": "A lantern with a cold blue glass swings from Rook's belt. \"Finders keepers, Lamplighter.\"",
			"choices": [
				{"id": "plead", "text": "\"The dead are walking because of that.\"", "needs": {"heart": 4},
					"win": "Rook goes pale and unhooks it. \"Take it. I knew it felt wrong.\"", "win_ops": [{"set": "hasLantern"}, {"set": "rookDone"}],
					"lose": "\"Ghost stories. Nice try.\""},
				{"id": "lore", "text": "\"It's a grave-lantern. It curses whoever carries it off.\"", "needs": {"lore": 2},
					"win": "Rook looks at the lantern, then at you, and drops it like it's hot.", "win_ops": [{"set": "hasLantern"}, {"set": "rookDone"}],
					"lose": "\"Curses. Sure.\""},
				{"id": "buy", "text": "Buy it (10 Bol)", "needs": {"bol": 10},
					"win": "Rook bites a coin. \"Pleasure doing business.\"", "win_ops": [{"bol": -10}, {"set": "hasLantern"}, {"set": "rookDone"}],
					"lose": "\"Ten. Come back when you're richer.\""},
				{"id": "fight", "text": "Take it from him",
					"win": "Rook grins and draws two knives.", "win_ops": [{"fight": "rook"}]},
			]},
	],
}

## The world's endings, chosen on the morning after the last day.
static func ending(outcomes: Dictionary) -> Dictionary:
	var lit: bool = outcomes.get("dark_road") == "done"
	var mill: bool = outcomes.get("mill") == "done"
	var bones: bool = outcomes.get("bones") == "done"
	if not lit:
		return {"title": "The Long Dark", "text": "The Festival came, and no lamps were lit. The Old Root Road stayed dark, and the Vale turned inward for the winter."}
	if mill and bones:
		return {"title": "The Bright Vale", "text": "Every lantern burned for the Festival. The wheel turned, the dead slept, and the Lamplighters were toasted until dawn."}
	if bones:
		return {"title": "Lamps Over Quiet Hills", "text": "The road shone and the dead slept, but Brookmill stood silent. The Festival bread was thin this year."}
	if mill:
		return {"title": "Lamps and Rattling Bones", "text": "The road shone and the mill sang, but something walked the barrow hills all through the Festival night."}
	return {"title": "A Single Road Lit", "text": "The Waystone burned for the Festival, but the Vale around it was colder and quieter than anyone remembered."}
