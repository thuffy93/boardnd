/**
 * Conflicts: extended contests (fights, chases, arguments) fought in volleys.
 *
 * Each side secretly scripts three actions, then they are revealed and
 * resolved pairwise. Secret simultaneous scripting is deliberate: it is a
 * good table moment, and over a network it hides latency, since nobody waits
 * on anyone's reflexes.
 *
 * Each side has a disposition (its staying power). Strikes and feints lower
 * the other side's; guards restore your own; a press wins position (bonus
 * dice on your side's next action). A side at 0 loses. The winner pays a
 * compromise based on how much disposition it lost.
 */
import type { PoolRoll } from "./dice.js";
import { rollPool } from "./dice.js";
import { type Quester, type Skill, hasCondition } from "./quester.js";
import { buildPool, governingAbility, rollVersus } from "./resolve.js";
import { type Rng, pickWeighted } from "./rng.js";

export const ACTIONS = ["strike", "guard", "feint", "press"] as const;
export type Action = (typeof ACTIONS)[number];
export const VOLLEY_SIZE = 3;
export const MAX_POSITION = 3;

export interface Foe {
  id: string;
  name: string;
  /** Rolled for every action. */
  nature: number;
  /** Added to nature when it starts a conflict. */
  dispositionBonus: number;
  strongAt?: Action;
  weakAt?: Action;
  /** Scripting weights for the auto-DM. */
  prefers: Record<Action, number>;
  description: string;
}

export interface ScriptedAction {
  action: Action;
  actorId: string;
}

export type SideId = "party" | "foes";

export interface ConflictSide {
  name: string;
  disposition: number;
  start: number;
  memberIds: string[];
  /** Bonus dice for this side's next action, won by pressing. */
  position: number;
}

export interface ConflictState {
  kind: string;
  /** The Quester who led the party in; blamed if the conflict is lost. */
  captainId: string;
  /** Skill Questers use for every action in this conflict. */
  skill: Skill;
  party: ConflictSide;
  foes: ConflictSide;
  foeRoster: Record<string, Foe>;
  volley: number;
  scripts: Partial<Record<SideId, ScriptedAction[]>>;
  result: ConflictResult | null;
}

export type Compromise = "none" | "minor" | "major";

export interface ConflictResult {
  winner: SideId | "mutual";
  compromise: Compromise;
}

type Effect = "attack" | "restore" | "position" | "none";
type Kind = "independent" | "versus";

/**
 * How two actions interact. For "versus", the effect is what the winner gets;
 * for "independent", each side applies its own effect from its own roll.
 */
interface Interaction {
  kind: Kind;
  a: Effect;
  b: Effect;
}

const TABLE: Record<Action, Record<Action, Interaction>> = {
  strike: {
    strike: { kind: "independent", a: "attack", b: "attack" },
    guard: { kind: "versus", a: "attack", b: "restore" },
    feint: { kind: "independent", a: "attack", b: "none" },
    press: { kind: "versus", a: "attack", b: "position" },
  },
  guard: {
    strike: { kind: "versus", a: "restore", b: "attack" },
    guard: { kind: "independent", a: "restore", b: "restore" },
    feint: { kind: "independent", a: "none", b: "attack" },
    press: { kind: "versus", a: "restore", b: "position" },
  },
  feint: {
    strike: { kind: "independent", a: "none", b: "attack" },
    guard: { kind: "independent", a: "attack", b: "none" },
    feint: { kind: "versus", a: "attack", b: "attack" },
    press: { kind: "independent", a: "attack", b: "none" },
  },
  press: {
    strike: { kind: "versus", a: "position", b: "attack" },
    guard: { kind: "versus", a: "position", b: "restore" },
    feint: { kind: "independent", a: "none", b: "attack" },
    press: { kind: "versus", a: "position", b: "position" },
  },
};

export function interaction(a: Action, b: Action): Interaction {
  return TABLE[a][b];
}

export interface StartConflictArgs {
  kind: string;
  skill: Skill;
  questers: Quester[];
  foes: Foe[];
  /** Quester who rolls disposition; others help. */
  captainId: string;
}

export interface DispositionRoll {
  side: SideId;
  dice: number;
  roll: PoolRoll;
  base: number;
  penalty: number;
  total: number;
}

export function startConflict(
  rng: Rng,
  args: StartConflictArgs,
): { state: ConflictState; rolls: DispositionRoll[] } {
  const captain = args.questers.find((q) => q.id === args.captainId);
  if (!captain) throw new Error(`captain ${args.captainId} not in party`);
  const standing = args.questers.filter((q) => !q.downed);
  const helpers = standing
    .filter((q) => q.id !== captain.id)
    .map((q) => ({ helper: q, with: args.skill }))
    .filter((h) => !hasCondition(h.helper, "angry"));
  const pool = buildPool(captain, { actorId: captain.id, with: args.skill }, helpers.filter((h) => (h.helper.skills[args.skill] ?? 0) > 0));
  const partyRoll = rollPool(rng, pool.dice);
  const hungry = standing.filter((q) => hasCondition(q, "hungry")).length;
  const partyBase = Math.max(...standing.map((q) => q.abilities.brawn), 1);
  const partyTotal = Math.max(1, partyRoll.successes + partyBase - hungry);

  const foeDice = Math.max(...args.foes.map((f) => f.nature));
  const foeRoll = rollPool(rng, foeDice);
  const foeBase = Math.max(...args.foes.map((f) => f.nature + f.dispositionBonus)) + (args.foes.length - 1);
  const foeTotal = Math.max(1, foeRoll.successes + foeBase);

  const state: ConflictState = {
    kind: args.kind,
    captainId: captain.id,
    skill: args.skill,
    party: { name: "Questers", disposition: partyTotal, start: partyTotal, memberIds: standing.map((q) => q.id), position: 0 },
    foes: {
      name: args.foes.map((f) => f.name).join(" & "),
      disposition: foeTotal,
      start: foeTotal,
      memberIds: args.foes.map((f) => f.id),
      position: 0,
    },
    foeRoster: Object.fromEntries(args.foes.map((f) => [f.id, f])),
    volley: 1,
    scripts: {},
    result: null,
  };
  return {
    state,
    rolls: [
      { side: "party", dice: pool.dice, roll: partyRoll, base: partyBase, penalty: hungry, total: partyTotal },
      { side: "foes", dice: foeDice, roll: foeRoll, base: foeBase, penalty: 0, total: foeTotal },
    ],
  };
}

export function validateScript(state: ConflictState, side: SideId, script: readonly ScriptedAction[], questers: Record<string, Quester>): string | null {
  if (state.result) return "the conflict is over";
  if (script.length !== VOLLEY_SIZE) return `a volley needs exactly ${VOLLEY_SIZE} actions`;
  const members = state[side].memberIds;
  for (const s of script) {
    if (!ACTIONS.includes(s.action)) return `unknown action ${s.action}`;
    if (!members.includes(s.actorId)) return `${s.actorId} is not on the ${side} side`;
    if (side === "party" && questers[s.actorId]?.downed) return `${s.actorId} is downed`;
  }
  // Everyone standing must act once before anyone acts twice.
  const standing = side === "party" ? members.filter((id) => !questers[id]?.downed) : members;
  const firstN = script.slice(0, Math.min(standing.length, VOLLEY_SIZE)).map((s) => s.actorId);
  if (new Set(firstN).size !== firstN.length) return "everyone on a side must act once before anyone acts twice";
  return null;
}

export function autoScript(rng: Rng, state: ConflictState, side: SideId, actorIds?: string[]): ScriptedAction[] {
  const ids = actorIds ?? state[side].memberIds;
  const out: ScriptedAction[] = [];
  for (let i = 0; i < VOLLEY_SIZE; i++) {
    const actorId = ids[i % ids.length]!;
    const foe = state.foeRoster[actorId];
    const weights: Record<Action, number> = foe?.prefers ?? { strike: 3, guard: 2, feint: 1, press: 2 };
    // Hurt sides guard more.
    const sideState = state[side];
    const w = { ...weights };
    if (sideState.disposition * 2 < sideState.start) w.guard += 2;
    out.push({ action: pickWeighted(rng, ACTIONS.map((a) => [a, w[a]] as const)), actorId });
  }
  return out;
}

export interface ExchangeReport {
  index: number;
  party: ScriptedAction & { dice: number; roll: PoolRoll };
  foes: ScriptedAction & { dice: number; roll: PoolRoll };
  kind: Kind;
  /** For versus: who won. */
  winner?: SideId;
  changes: { side: SideId; effect: Effect; amount: number }[];
  dispositions: { party: number; foes: number };
}

function actionDice(state: ConflictState, side: SideId, s: ScriptedAction, questers: Record<string, Quester>): number {
  let dice: number;
  if (side === "party") {
    const q = questers[s.actorId];
    if (!q) throw new Error(`unknown quester ${s.actorId}`);
    // Teammates who are standing and not Angry back the actor up: +1D each.
    const backers = state.party.memberIds
      .filter((id) => id !== q.id)
      .map((id) => questers[id])
      .filter((h): h is Quester => !!h && !h.downed && !hasCondition(h, "angry"))
      .map((helper) => ({ helper, with: governingAbility(state.skill) }));
    dice = buildPool(q, { actorId: q.id, with: state.skill }, backers).dice;
  } else {
    const f = state.foeRoster[s.actorId];
    if (!f) throw new Error(`unknown foe ${s.actorId}`);
    dice = f.nature + (f.strongAt === s.action ? 1 : 0) - (f.weakAt === s.action ? 1 : 0);
  }
  dice += state[side].position;
  state[side].position = 0;
  return Math.max(1, dice);
}

function apply(state: ConflictState, side: SideId, effect: Effect, amount: number): void {
  if (amount <= 0 || effect === "none") return;
  const other: SideId = side === "party" ? "foes" : "party";
  if (effect === "attack") state[other].disposition = Math.max(0, state[other].disposition - amount);
  else if (effect === "restore") state[side].disposition = Math.min(state[side].start, state[side].disposition + amount);
  else if (effect === "position") state[side].position = Math.min(MAX_POSITION, amount);
}

/**
 * Resolves the scripted volley in place. Both scripts must be set.
 * Returns one report per exchange played (stops early when a side breaks).
 */
export function resolveVolley(rng: Rng, state: ConflictState, questers: Record<string, Quester>): ExchangeReport[] {
  const ps = state.scripts.party;
  const fs = state.scripts.foes;
  if (!ps || !fs) throw new Error("both sides must script before resolving");
  const reports: ExchangeReport[] = [];
  for (let i = 0; i < VOLLEY_SIZE && !state.result; i++) {
    const pa = ps[i]!;
    const fa = fs[i]!;
    const ix = interaction(pa.action, fa.action);
    const pDice = actionDice(state, "party", pa, questers);
    const fDice = actionDice(state, "foes", fa, questers);
    const changes: ExchangeReport["changes"] = [];
    let pRoll: PoolRoll;
    let fRoll: PoolRoll;
    let winner: SideId | undefined;
    if (ix.kind === "independent") {
      pRoll = rollPool(rng, pDice);
      fRoll = rollPool(rng, fDice);
      // Effects land simultaneously.
      apply(state, "party", ix.a, pRoll.successes);
      apply(state, "foes", ix.b, fRoll.successes);
      changes.push({ side: "party", effect: ix.a, amount: ix.a === "none" ? 0 : pRoll.successes });
      changes.push({ side: "foes", effect: ix.b, amount: ix.b === "none" ? 0 : fRoll.successes });
    } else {
      const v = rollVersus(rng, pDice, fDice);
      pRoll = v.a;
      fRoll = v.b;
      winner = v.winner === "a" ? "party" : "foes";
      const effect = winner === "party" ? ix.a : ix.b;
      apply(state, winner, effect, v.margin);
      changes.push({ side: winner, effect, amount: v.margin });
    }
    reports.push({
      index: i,
      party: { ...pa, dice: pDice, roll: pRoll },
      foes: { ...fa, dice: fDice, roll: fRoll },
      kind: ix.kind,
      ...(winner ? { winner } : {}),
      changes,
      dispositions: { party: state.party.disposition, foes: state.foes.disposition },
    });
    state.result = checkEnd(state);
  }
  state.scripts = {};
  if (!state.result) state.volley++;
  return reports;
}

function checkEnd(state: ConflictState): ConflictResult | null {
  const pDown = state.party.disposition <= 0;
  const fDown = state.foes.disposition <= 0;
  if (!pDown && !fDown) return null;
  if (pDown && fDown) return { winner: "mutual", compromise: "major" };
  const winner: SideId = pDown ? "foes" : "party";
  const w = state[winner];
  const frac = w.disposition / w.start;
  const compromise: Compromise = frac >= 0.75 ? "none" : frac >= 0.25 ? "minor" : "major";
  return { winner, compromise };
}
