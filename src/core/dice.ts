import { type Rng, rollD6 } from "./rng.js";

/** A die showing this or higher is a success ("lit"). */
export const SUCCESS_MIN = 4;

export interface PoolRoll {
  /** Every face rolled, including dice added by explosions. */
  faces: number[];
  /** How many extra dice explosions added. */
  exploded: number;
  successes: number;
}

export interface PoolOptions {
  /** Each 6 adds another die (chains). Bought with an Ember. */
  explode?: boolean;
}

export function rollPool(rng: Rng, dice: number, opts: PoolOptions = {}): PoolRoll {
  const faces: number[] = [];
  let exploded = 0;
  let toRoll = Math.max(0, dice);
  while (toRoll > 0) {
    toRoll--;
    const f = rollD6(rng);
    faces.push(f);
    if (opts.explode && f === 6) {
      toRoll++;
      exploded++;
    }
  }
  return { faces, exploded, successes: countSuccesses(faces) };
}

export function countSuccesses(faces: readonly number[]): number {
  return faces.filter((f) => f >= SUCCESS_MIN).length;
}

/** Probability that `dice` d6 produce at least `ob` successes (no explosions). */
export function chanceToPass(dice: number, ob: number): number {
  if (ob <= 0) return 1;
  if (dice < ob) return 0;
  // Binomial with p = 1/2.
  let p = 0;
  for (let k = ob; k <= dice; k++) p += binom(dice, k);
  return p / 2 ** dice;
}

function binom(n: number, k: number): number {
  let r = 1;
  for (let i = 1; i <= k; i++) r = (r * (n - k + i)) / i;
  return r;
}
