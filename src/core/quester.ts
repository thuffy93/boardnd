/**
 * Questers (player characters): abilities, skills, conditions, rewards and
 * advancement. Pure data plus small helpers; the session is the only place
 * that changes a Quester.
 */

export const ABILITIES = ["brawn", "wits", "heart"] as const;
export type Ability = (typeof ABILITIES)[number];

export const SKILLS = [
  "fighter",
  "scout",
  "pathfinder",
  "healer",
  "lore",
  "hunter",
  "crafter",
  "speaker",
  "weatherwise",
  "survivalist",
  "lamplighter",
] as const;
export type Skill = (typeof SKILLS)[number];

/** The ability a Quester falls back on when untrained in a skill. */
export const SKILL_ABILITY: Record<Skill, Ability> = {
  fighter: "brawn",
  hunter: "brawn",
  pathfinder: "brawn",
  survivalist: "brawn",
  scout: "wits",
  lore: "wits",
  crafter: "wits",
  weatherwise: "wits",
  lamplighter: "wits",
  healer: "heart",
  speaker: "heart",
};

export const CONDITIONS = ["hungry", "tired", "angry", "hurt", "sick"] as const;
export type Condition = (typeof CONDITIONS)[number];

export interface ConditionRule {
  summary: string;
  /** Recovery obstacle during the Players' Turn. */
  recoverOb: number;
  recoverWith: (Skill | Ability)[];
}

export const CONDITION_RULES: Record<Condition, ConditionRule> = {
  hungry: {
    summary: "-1 disposition in conflicts; must recover Hungry before Tired.",
    recoverOb: 1,
    recoverWith: ["survivalist", "hunter", "brawn"],
  },
  tired: { summary: "-1D on every test.", recoverOb: 2, recoverWith: ["heart"] },
  angry: {
    summary: "Cannot help others or spend Embers.",
    recoverOb: 2,
    recoverWith: ["heart", "speaker"],
  },
  hurt: { summary: "-1D on Brawn-based tests.", recoverOb: 3, recoverWith: ["healer", "brawn"] },
  sick: { summary: "-1D on Wits- and Heart-based tests.", recoverOb: 3, recoverWith: ["healer", "brawn"] },
};

export type Kin = "hedgehog" | "shrew" | "vole" | "toad" | "newt";

export interface Quester {
  id: string;
  name: string;
  kin: Kin;
  calling: string;
  abilities: Record<Ability, number>;
  /** Kin-nature. Tapping it adds dice; failing a tapped test lowers it. */
  wild: number;
  wildMax: number;
  skills: Partial<Record<Skill, number>>;
  /** Advancement tally per skill (beginner's-luck attempts count too). */
  skillLog: Partial<Record<Skill, { passes: number; fails: number }>>;
  traits: string[];
  belief: string;
  goal: string;
  instinct: string;
  conditions: Condition[];
  downed: boolean;
  /** Spend one to make 6s explode on a roll. */
  embers: number;
  /** Spend for +1D each (max 3 per test). */
  resolve: number;
  /** Earned by using a trait against yourself; spent for extra Players' Turn actions. */
  checks: number;
}

export function hasCondition(q: Quester, c: Condition): boolean {
  return q.conditions.includes(c);
}

/**
 * Adds a condition. Returns what happened. Taking a condition while both Hurt
 * and Sick downs the Quester.
 */
export function addCondition(q: Quester, c: Condition): "added" | "already" | "downed" {
  if (hasCondition(q, "hurt") && hasCondition(q, "sick")) {
    q.downed = true;
    return "downed";
  }
  if (hasCondition(q, c)) return "already";
  q.conditions.push(c);
  return "added";
}

export function removeCondition(q: Quester, c: Condition): boolean {
  const i = q.conditions.indexOf(c);
  if (i < 0) return false;
  q.conditions.splice(i, 1);
  return true;
}

export function skillRating(q: Quester, s: Skill): number {
  return q.skills[s] ?? 0;
}

/** Passes needed to advance from rating R: R. Fails needed: ceil(R/2). */
export function advancementNeeds(rating: number): { passes: number; fails: number } {
  return { passes: rating, fails: Math.ceil(rating / 2) };
}

/** Beginner's-luck attempts needed to learn a skill at rating 2. */
export const LEARN_ATTEMPTS = 4;
export const SKILL_MAX = 6;

/**
 * Records a test of `skill` and advances it if the tally is met.
 * Returns the new rating if it changed, else null.
 */
export function logSkillTest(q: Quester, skill: Skill, passed: boolean): number | null {
  const log = (q.skillLog[skill] ??= { passes: 0, fails: 0 });
  if (passed) log.passes++;
  else log.fails++;
  const rating = skillRating(q, skill);
  if (rating === 0) {
    if (log.passes + log.fails >= LEARN_ATTEMPTS) {
      q.skills[skill] = 2;
      q.skillLog[skill] = { passes: 0, fails: 0 };
      return 2;
    }
    return null;
  }
  if (rating >= SKILL_MAX) return null;
  const need = advancementNeeds(rating);
  if (log.passes >= need.passes && log.fails >= need.fails) {
    q.skills[skill] = rating + 1;
    q.skillLog[skill] = { passes: 0, fails: 0 };
    return rating + 1;
  }
  return null;
}
