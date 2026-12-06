/**
 * Callings (classes) and kin for the Underbough, the placeholder setting:
 * small creatures who keep the lanterns lit along the old root-roads between
 * their burrow-towns. Setting names are working names, all original.
 */
import type { Ability, Kin, Quester, Skill } from "../core/quester.js";

export interface Calling {
  id: string;
  name: string;
  blurb: string;
  abilities: Record<Ability, number>;
  skills: Partial<Record<Skill, number>>;
  trait: string;
}

export const CALLINGS: Record<string, Calling> = {
  warden: {
    id: "warden",
    name: "Warden",
    blurb: "Shield-bearer of the root-roads. Stands between the lantern and the dark.",
    abilities: { brawn: 4, wits: 2, heart: 3 },
    skills: { fighter: 3, pathfinder: 2, survivalist: 2, lamplighter: 1 },
    trait: "Stubborn",
  },
  scout: {
    id: "scout",
    name: "Scout",
    blurb: "Goes ahead, comes back with news, rarely by the same path.",
    abilities: { brawn: 3, wits: 4, heart: 2 },
    skills: { scout: 3, pathfinder: 3, hunter: 2, weatherwise: 1 },
    trait: "Quick",
  },
  herbalist: {
    id: "herbalist",
    name: "Herbalist",
    blurb: "Knows the remedy, the poison, and how thin the line is.",
    abilities: { brawn: 2, wits: 3, heart: 4 },
    skills: { healer: 3, lore: 2, survivalist: 2, speaker: 1 },
    trait: "Gentle",
  },
  tinker: {
    id: "tinker",
    name: "Tinker",
    blurb: "Keeps the lanterns burning and the bridges standing.",
    abilities: { brawn: 3, wits: 4, heart: 2 },
    skills: { crafter: 3, lamplighter: 3, lore: 1, weatherwise: 2 },
    trait: "Tinkering",
  },
  lorekeeper: {
    id: "lorekeeper",
    name: "Lorekeeper",
    blurb: "Remembers what the roots remember. Speaks for the burrows abroad.",
    abilities: { brawn: 2, wits: 4, heart: 3 },
    skills: { lore: 3, speaker: 3, weatherwise: 2, scout: 1 },
    trait: "Curious",
  },
};

export const KIN: Record<Kin, { wild: number; trait: string; blurb: string }> = {
  hedgehog: { wild: 3, trait: "Prickly", blurb: "Curls up, digs in, does not budge." },
  shrew: { wild: 4, trait: "Restless", blurb: "Always hungry, always moving." },
  vole: { wild: 3, trait: "Burrower", blurb: "At home under the grass." },
  toad: { wild: 2, trait: "Patient", blurb: "Waits out the storm, then the enemy." },
  newt: { wild: 3, trait: "Slippery", blurb: "Hard to hold, harder to find." },
};

export function makeQuester(args: {
  id: string;
  name: string;
  calling: keyof typeof CALLINGS;
  kin: Kin;
  belief?: string;
  goal?: string;
  instinct?: string;
}): Quester {
  const c = CALLINGS[args.calling];
  if (!c) throw new Error(`unknown calling ${String(args.calling)}`);
  const k = KIN[args.kin];
  return {
    id: args.id,
    name: args.name,
    kin: args.kin,
    calling: c.id,
    abilities: { ...c.abilities },
    wild: k.wild,
    wildMax: k.wild,
    skills: { ...c.skills },
    skillLog: {},
    traits: [c.trait, k.trait],
    belief: args.belief ?? "A lantern left dark is a promise broken.",
    goal: args.goal ?? "Bring the medicine to Fernhollow before the frost.",
    instinct: args.instinct ?? "Always check the lantern oil before setting out.",
    conditions: [],
    downed: false,
    embers: 1,
    resolve: 1,
    checks: 0,
  };
}

export function sampleParty(): Quester[] {
  return [
    makeQuester({ id: "bramm", name: "Bramm", calling: "warden", kin: "hedgehog", belief: "No one walks the roots alone.", instinct: "Always step in front of danger." }),
    makeQuester({ id: "pip", name: "Pip", calling: "scout", kin: "shrew", goal: "Find the source of the dimming lanterns." }),
    makeQuester({ id: "sorrel", name: "Sorrel", calling: "herbalist", kin: "vole", belief: "Every hurt deserves tending, even an enemy's." }),
  ];
}
