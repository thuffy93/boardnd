/**
 * Test resolution: build a dice pool from a Quester's skill (or ability),
 * helpers, conditions and spent rewards, roll it against an obstacle (Ob).
 */
import { type PoolRoll, rollPool } from "./dice.js";
import {
  type Ability,
  type Quester,
  type Skill,
  ABILITIES,
  SKILL_ABILITY,
  hasCondition,
  skillRating,
} from "./quester.js";
import type { Rng } from "./rng.js";

export type Rated = Skill | Ability;

export function isAbility(r: Rated): r is Ability {
  return (ABILITIES as readonly string[]).includes(r);
}

/** The ability that governs a skill or ability test (for condition penalties). */
export function governingAbility(r: Rated): Ability {
  return isAbility(r) ? r : SKILL_ABILITY[r];
}

export interface HelpOffer {
  helperId: string;
  with: Rated;
}

export interface TestDeclaration {
  actorId: string;
  with: Rated;
  /** Add Wild dice; a failed test lowers Wild by 1. */
  tapWild?: boolean;
  /** +1D each, max 3. */
  resolve?: number;
  /** Spend an Ember: 6s explode. */
  ember?: boolean;
  /** Use a trait against yourself: -1D, earn a check. */
  traitAgainst?: string;
}

export interface PoolPart {
  label: string;
  dice: number;
}

export interface PoolBuild {
  parts: PoolPart[];
  dice: number;
  beginnersLuck: boolean;
  explode: boolean;
  /** Reasons the declaration is illegal; empty if legal. */
  problems: string[];
}

export const MAX_RESOLVE_PER_TEST = 3;

/** Can this Quester help with this rating? */
export function canHelp(helper: Quester, with_: Rated): string | null {
  if (helper.downed) return `${helper.name} is downed`;
  if (hasCondition(helper, "angry")) return `${helper.name} is Angry and cannot help`;
  const rating = isAbility(with_) ? helper.abilities[with_] : skillRating(helper, with_);
  if (rating <= 0) return `${helper.name} has no ${with_} to help with`;
  return null;
}

export function buildPool(
  actor: Quester,
  decl: TestDeclaration,
  helpers: readonly { helper: Quester; with: Rated }[],
): PoolBuild {
  const parts: PoolPart[] = [];
  const problems: string[] = [];
  let beginnersLuck = false;

  if (actor.downed) problems.push(`${actor.name} is downed`);

  if (isAbility(decl.with)) {
    parts.push({ label: decl.with, dice: actor.abilities[decl.with] });
  } else {
    const rating = skillRating(actor, decl.with);
    if (rating > 0) {
      parts.push({ label: decl.with, dice: rating });
    } else {
      const ab = SKILL_ABILITY[decl.with];
      beginnersLuck = true;
      parts.push({ label: `beginner's luck (${ab}/2)`, dice: Math.ceil(actor.abilities[ab] / 2) });
    }
  }

  for (const h of helpers) {
    const why = canHelp(h.helper, h.with);
    if (why) problems.push(why);
    else parts.push({ label: `help: ${h.helper.name}`, dice: 1 });
  }

  if (decl.tapWild) {
    if (actor.wild <= 0) problems.push(`${actor.name} has no Wild left to tap`);
    else parts.push({ label: "wild", dice: actor.wild });
  }

  const resolve = decl.resolve ?? 0;
  if (resolve > 0) {
    if (resolve > MAX_RESOLVE_PER_TEST) problems.push(`at most ${MAX_RESOLVE_PER_TEST} Resolve per test`);
    if (resolve > actor.resolve) problems.push(`${actor.name} has only ${actor.resolve} Resolve`);
    parts.push({ label: "resolve", dice: resolve });
  }

  if (decl.ember) {
    if (actor.embers <= 0) problems.push(`${actor.name} has no Embers`);
    if (hasCondition(actor, "angry")) problems.push(`${actor.name} is Angry and cannot spend Embers`);
  }

  if (decl.traitAgainst) {
    if (!actor.traits.includes(decl.traitAgainst)) {
      problems.push(`${actor.name} lacks the trait "${decl.traitAgainst}"`);
    } else {
      parts.push({ label: `trait against: ${decl.traitAgainst}`, dice: -1 });
    }
  }

  const ab = governingAbility(decl.with);
  if (hasCondition(actor, "tired")) parts.push({ label: "tired", dice: -1 });
  if (hasCondition(actor, "hurt") && ab === "brawn") parts.push({ label: "hurt", dice: -1 });
  if (hasCondition(actor, "sick") && ab !== "brawn") parts.push({ label: "sick", dice: -1 });

  const dice = Math.max(1, parts.reduce((s, p) => s + p.dice, 0));
  return { parts, dice, beginnersLuck, explode: !!decl.ember, problems };
}

export interface TestOutcome {
  pool: PoolBuild;
  roll: PoolRoll;
  ob: number;
  passed: boolean;
  /** successes - ob */
  margin: number;
}

export function rollTest(rng: Rng, pool: PoolBuild, ob: number): TestOutcome {
  const roll = rollPool(rng, pool.dice, { explode: pool.explode });
  return { pool, roll, ob, passed: roll.successes >= ob, margin: roll.successes - ob };
}

export interface VersusOutcome {
  a: PoolRoll;
  b: PoolRoll;
  /** "a", "b"; ties go to the side that rolled fewer dice, then to b (the defender). */
  winner: "a" | "b";
  margin: number;
}

export function rollVersus(rng: Rng, aDice: number, bDice: number, opts?: { aExplode?: boolean; bExplode?: boolean }): VersusOutcome {
  const a = rollPool(rng, aDice, { explode: opts?.aExplode });
  const b = rollPool(rng, bDice, { explode: opts?.bExplode });
  let winner: "a" | "b";
  if (a.successes !== b.successes) winner = a.successes > b.successes ? "a" : "b";
  else winner = aDice < bDice ? "a" : "b";
  return { a, b, winner, margin: Math.abs(a.successes - b.successes) };
}
