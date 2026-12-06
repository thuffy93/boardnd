/**
 * The Keeper's Counsel: assistance for the DM.
 *
 * The human Keeper always decides. Counsel only *suggests* (twist or
 * condition after a failure, who takes a compromise, how foes fight), and
 * can run the Keeper outright when nobody hosts (solo play, an AFK Keeper).
 *
 * `KeeperAdvisor` is the seam for a language-model advisor: an
 * implementation backed by Claude can voice NPCs and write twists, while
 * `HeuristicAdvisor` below is the deterministic, offline default. Whatever an
 * advisor returns is only ever turned into ordinary intents, so the host
 * still validates it like any other move.
 */
import { autoScript } from "./conflict.js";
import type { ObstacleDef, ObstacleKind } from "./mission.js";
import { type Condition, type Quester, CONDITIONS, hasCondition } from "./quester.js";
import { type Rng, createRng, pick } from "./rng.js";
import { type Intent, type SessionState, awaiting } from "./session.js";

export interface FailureAdvice {
  choice: "twist" | "condition";
  twistId?: string;
  condition?: Condition;
  rationale: string;
}

export interface CompromiseAdvice {
  questerId: string;
  condition: Condition;
  rationale: string;
}

/** An advisor may be async (e.g. backed by a language model). */
export interface KeeperAdvisor {
  adviseFailure(state: SessionState): Promise<FailureAdvice> | FailureAdvice;
  adviseCompromise(state: SessionState): Promise<CompromiseAdvice> | CompromiseAdvice;
}

/** An advisor that answers immediately; the auto-Keeper needs one. */
export interface SyncKeeperAdvisor extends KeeperAdvisor {
  adviseFailure(state: SessionState): FailureAdvice;
  adviseCompromise(state: SessionState): CompromiseAdvice;
}

/** Conditions that fit each kind of obstacle, most fitting first. */
const FITTING: Record<ObstacleKind, Condition[]> = {
  weather: ["tired", "sick", "hungry"],
  wilderness: ["tired", "hurt", "hungry"],
  beast: ["hurt", "angry", "tired"],
  folk: ["angry", "tired", "hungry"],
  twist: ["hungry", "tired", "hurt"],
};

/** Twists already used this mission. */
function twistsUsed(state: SessionState): number {
  return state.mission?.done.filter((d) => d.result === "twisted").length ?? 0;
}

function fittingCondition(q: Quester, kind: ObstacleKind): Condition | null {
  for (const c of [...FITTING[kind], ...CONDITIONS]) if (!hasCondition(q, c)) return c;
  return null;
}

/** Would one more condition down this Quester? */
function atRisk(q: Quester): boolean {
  return hasCondition(q, "hurt") && hasCondition(q, "sick");
}

export const HeuristicAdvisor: SyncKeeperAdvisor = {
  adviseFailure(state) {
    const pf = state.pendingFailure;
    if (!pf || !state.mission) throw new Error("no failure pending");
    const ob = state.mission.def.library[pf.obstacleId] as ObstacleDef;
    const q = state.questers[pf.actorId]!;
    const twists = ob.twists.filter((id) => !state.mission!.done.some((d) => d.id === id) && state.mission!.current !== id);
    const cond = fittingCondition(q, ob.kind);

    if (twists.length > 0 && (atRisk(q) || cond === null)) {
      return { choice: "twist", twistId: twists[0], rationale: `${q.name} is one condition from being downed; a twist keeps them in the story.` };
    }
    if (twists.length > 0 && twistsUsed(state) < 2 && state.mission.queue.length <= 2 && q.conditions.length >= 1) {
      return {
        choice: "twist",
        twistId: twists[0],
        rationale: `The path is short and ${q.name} already carries ${q.conditions.join(", ")}: lengthen the adventure instead of piling on.`,
      };
    }
    if (cond) {
      return {
        choice: "condition",
        condition: cond,
        rationale: `They get through, but ${ob.title.toLowerCase()} leaves ${q.name} ${cond}. Keeps the pace up.`,
      };
    }
    return { choice: "twist", twistId: twists[0] ?? ob.id, rationale: "Nothing else fits; repeat the obstacle in a new form." };
  },

  adviseCompromise(state) {
    const standing = state.order.map((id) => state.questers[id]!).filter((q) => !q.downed && !atRisk(q));
    const pool = standing.length > 0 ? standing : state.order.map((id) => state.questers[id]!);
    const q = [...pool].sort((a, b) => a.conditions.length - b.conditions.length)[0]!;
    const kind = currentObstacleKindFromLog(state);
    const condition = fittingCondition(q, kind) ?? "tired";
    return { questerId: q.id, condition, rationale: `Spread the cost: ${q.name} carries the fewest conditions.` };
  },
};

function currentObstacleKindFromLog(state: SessionState): ObstacleKind {
  const last = state.mission?.done[state.mission.done.length - 1];
  return (last && state.mission?.def.library[last.id]?.kind) || "beast";
}

/**
 * Picks the Keeper's next intent for solo / AFK play. Returns null when the
 * Keeper is waiting on the players.
 */
export function autoKeeper(state: SessionState, advisor: SyncKeeperAdvisor = HeuristicAdvisor, rng: Rng = createRng((state.rng.state ^ Math.imul(state.log.length + 1, 0x9e3779b9)) >>> 0)): Intent | null {
  const w = awaiting(state);
  switch (w) {
    case "next-obstacle": {
      const m = state.mission!;
      if (m.queue.length === 0) return { type: "endKeepersTurn" };
      return { type: "nextObstacle" };
    }
    case "resolve-failure": {
      const a = advisor.adviseFailure(state);
      return a.choice === "twist"
        ? { type: "resolveFailure", choice: "twist", twistId: a.twistId! }
        : { type: "resolveFailure", choice: "condition", condition: a.condition! };
    }
    case "assign-compromise": {
      const a = advisor.adviseCompromise(state);
      return { type: "assignCondition", questerId: a.questerId, condition: a.condition };
    }
    case "script":
      if (!state.conflict!.scripts.foes) return { type: "script", side: "foes", actions: autoScript(rng, state.conflict!, "foes") };
      return null;
    case "players-turn": {
      const allActed = state.order.every((id) => (state.actionsTaken[id] ?? 0) >= 1 || state.questers[id]!.downed);
      return allActed ? { type: "endPlayersTurn" } : null;
    }
    case "debrief": {
      // One Ember each for standing Questers. A human Keeper judges Beliefs
      // and Goals properly; this is the stand-in.
      const since = state.log.slice(state.log.findLastIndex((e) => e.t === "phase" && e.phase === "debrief"));
      const next = state.order.find((id) => !state.questers[id]!.downed && !since.some((e) => e.t === "awarded" && e.questerId === id));
      if (!next) return { type: "returnHome" };
      return { type: "award", questerId: next, embers: 1, reason: pick(rng, ["played their Belief", "acted on their Instinct", "worked toward their Goal"]) };
    }
    default:
      return null;
  }
}

