/**
 * Seeded, serializable PRNG (mulberry32).
 *
 * The whole RNG state is one u32 so it lives inside the session state and
 * travels with it: replaying a session's intents from the same seed reproduces
 * every die. That determinism is what lets a host prove its dice were fair
 * later (commit to the seed, reveal it after the session).
 */
export interface Rng {
  state: number;
}

export function createRng(seed: number): Rng {
  return { state: seed >>> 0 };
}

/** Advances the generator and returns a u32. Mutates `rng`. */
export function nextU32(rng: Rng): number {
  rng.state = (rng.state + 0x6d2b79f5) >>> 0;
  let t = rng.state;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return (t ^ (t >>> 14)) >>> 0;
}

/** Uniform integer in [0, n). */
export function nextInt(rng: Rng, n: number): number {
  if (n <= 0) throw new Error(`nextInt: n must be positive, got ${n}`);
  return nextU32(rng) % n;
}

export function rollD6(rng: Rng): number {
  return nextInt(rng, 6) + 1;
}

export function pick<T>(rng: Rng, items: readonly T[]): T {
  if (items.length === 0) throw new Error("pick: empty list");
  return items[nextInt(rng, items.length)]!;
}

/** Picks by integer weights. */
export function pickWeighted<T>(rng: Rng, items: readonly (readonly [T, number])[]): T {
  const total = items.reduce((s, [, w]) => s + w, 0);
  let r = nextInt(rng, total);
  for (const [item, w] of items) {
    if (r < w) return item;
    r -= w;
  }
  throw new Error("pickWeighted: unreachable");
}
