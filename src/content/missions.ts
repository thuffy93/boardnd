import type { Foe } from "../core/conflict.js";
import type { MissionDef } from "../core/mission.js";

export const FOES: Record<string, Foe> = {
  stoat: {
    id: "stoat",
    name: "Hungry Stoat",
    nature: 3,
    dispositionBonus: 1,
    strongAt: "strike",
    weakAt: "feint",
    prefers: { strike: 4, guard: 1, feint: 1, press: 2 },
    description: "Long, low and starving. It has been following the lantern-light for a mile.",
  },
  tollkeeper: {
    id: "tollkeeper",
    name: "Old Gravel, Toll-Toad",
    nature: 4,
    dispositionBonus: 1,
    strongAt: "guard",
    weakAt: "press",
    prefers: { strike: 2, guard: 3, feint: 2, press: 1 },
    description: "Holds the only dry bridge and knows it.",
  },
};

/** The first sample mission: escort medicine down a dimming root-road. */
export const UNLIT_WAYSTONE: MissionDef = {
  id: "unlit-waystone",
  title: "The Unlit Waystone",
  brief:
    "Fever has come to Fernhollow. Carry the willow-bark tincture down the Old Root Road, two days' walk, before the first frost. The lanterns along the road have been going dark, and nobody knows why.",
  path: ["storm", "bramble", "stoat", "bridge", "waystone"],
  library: {
    storm: {
      id: "storm",
      kind: "weather",
      title: "Autumn Squall",
      text: "Wind tears at the lantern hoods and rain turns the road to soup. Read the sky and find shelter before the tincture's wax seal softens.",
      ob: 3,
      skills: ["weatherwise", "survivalist", "pathfinder"],
      twists: ["flood"],
    },
    flood: {
      id: "flood",
      kind: "twist",
      title: "The Road Floods",
      text: "The squall breaks a beaver-dam upstream. The road is underwater; a narrow ridge of roots is the only way across.",
      ob: 3,
      skills: ["pathfinder", "scout"],
      twists: [],
    },
    bramble: {
      id: "bramble",
      kind: "wilderness",
      title: "The Bramble Tangle",
      text: "A thicket has swallowed the next stretch of road. Somewhere inside, the path continues.",
      ob: 3,
      skills: ["pathfinder", "scout"],
      twists: ["lost"],
    },
    lost: {
      id: "lost",
      kind: "twist",
      title: "Lost Among the Thorns",
      text: "The thicket closes behind the party. Every way looks the same, and something large is breathing nearby.",
      ob: 4,
      skills: ["scout", "pathfinder", "lore"],
      twists: [],
    },
    stoat: {
      id: "stoat",
      kind: "beast",
      title: "Eyes in the Dark",
      text: "Two green eyes at the edge of the lantern-light. The stoat has decided the party is supper.",
      ob: 0,
      skills: ["fighter", "hunter"],
      conflict: { kind: "fight", skill: "fighter", foes: [FOES.stoat!] },
      twists: ["scattered"],
    },
    scattered: {
      id: "scattered",
      kind: "twist",
      title: "Scattered",
      text: "The party flees in three directions. Regroup before nightfall, and hope the tincture didn't break.",
      ob: 3,
      skills: ["scout", "survivalist", "lamplighter"],
      twists: [],
    },
    bridge: {
      id: "bridge",
      kind: "folk",
      title: "The Toll Bridge",
      text: "Old Gravel wants a toll no Lamplighter can pay. Talk your way across, or find another way over the ditch.",
      ob: 3,
      skills: ["speaker", "lore", "crafter"],
      twists: ["detour"],
    },
    detour: {
      id: "detour",
      kind: "twist",
      title: "The Long Way Round",
      text: "Gravel won't budge. The ford is a half-day downstream, and the frost is coming.",
      ob: 2,
      skills: ["pathfinder", "survivalist"],
      twists: [],
    },
    waystone: {
      id: "waystone",
      kind: "wilderness",
      title: "The Unlit Waystone",
      text: "The great lantern at the crossroads is dark: its wick is cut, its oil drained. Relight it so the road home stays safe.",
      ob: 3,
      skills: ["lamplighter", "crafter"],
      twists: ["sabotage"],
    },
    sabotage: {
      id: "sabotage",
      kind: "twist",
      title: "Not an Accident",
      text: "Fresh claw-marks on the lantern housing. Someone is putting out the lights on purpose, and they left tracks.",
      ob: 3,
      skills: ["scout", "hunter", "lore"],
      twists: [],
    },
  },
};

export const MISSIONS: Record<string, MissionDef> = { [UNLIT_WAYSTONE.id]: UNLIT_WAYSTONE };
