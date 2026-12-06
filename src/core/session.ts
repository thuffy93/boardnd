/**
 * The session: the authoritative game state a host runs.
 *
 * Homeland's model: one player's machine *is* the server and that player is
 * the world's god; everyone else joins as a Quester. Here the host runs this
 * module. Clients never change state themselves: they send intents, the
 * host checks the sender's role, applies the intent, and broadcasts the
 * resulting events. Solo play runs host and client in one process, the way
 * Homeland's offline module links the client code with the network stubbed.
 *
 * `apply` never mutates its input: it returns a new state (or an error), so a
 * session is fully described by (seed, initial state, intent log).
 */
import {
  type ConflictResult,
  type ConflictState,
  type DispositionRoll,
  type ExchangeReport,
  type ScriptedAction,
  type SideId,
  resolveVolley,
  startConflict,
  validateScript,
} from "./conflict.js";
import type { PoolRoll } from "./dice.js";
import { type MissionDef, type MissionState, type ObstacleDef, currentObstacle, startMission } from "./mission.js";
import {
  type Condition,
  type Quester,
  CONDITION_RULES,
  addCondition,
  hasCondition,
  logSkillTest,
  removeCondition,
} from "./quester.js";
import {
  type HelpOffer,
  type PoolBuild,
  type Rated,
  type TestDeclaration,
  buildPool,
  canHelp,
  isAbility,
  type TestOutcome,
  rollTest,
} from "./resolve.js";
import { type Rng, createRng } from "./rng.js";

export type Phase = "lobby" | "keepersTurn" | "playersTurn" | "debrief";

/** Who sent an intent. The host stamps this from the connection, never from the payload. */
export type Sender = { role: "keeper" } | { role: "quester"; id: string };

export interface PendingTest {
  obstacleId: string;
  decl: TestDeclaration;
  helpers: HelpOffer[];
}

export interface PendingFailure {
  obstacleId: string;
  actorId: string;
  successes: number;
  ob: number;
}

export interface SessionState {
  id: string;
  seed: number;
  rng: Rng;
  phase: Phase;
  questers: Record<string, Quester>;
  order: string[];
  mission: MissionState | null;
  pendingTest: PendingTest | null;
  pendingFailure: PendingFailure | null;
  /** Conditions the Keeper still owes the party after a costly win. */
  pendingCompromise: number;
  conflict: ConflictState | null;
  /** Players' Turn actions taken per Quester (first is free, more cost a check). */
  actionsTaken: Record<string, number>;
  log: GameEvent[];
}

export type PlayersTurnAction =
  | { kind: "recover"; condition: Condition; with: Rated }
  | { kind: "pursue"; with: Rated; ob: number; note: string };

export type Intent =
  | { type: "join"; quester: Quester }
  | { type: "startMission"; mission: MissionDef }
  | { type: "nextObstacle" }
  | { type: "declareTest"; decl: TestDeclaration }
  | { type: "offerHelp"; help: HelpOffer }
  | { type: "roll" }
  | { type: "resolveFailure"; choice: "twist"; twistId: string }
  | { type: "resolveFailure"; choice: "condition"; condition: Condition }
  | { type: "assignCondition"; questerId: string; condition: Condition }
  | { type: "engage"; captainId: string }
  | { type: "script"; side: SideId; actions: ScriptedAction[] }
  | { type: "endKeepersTurn" }
  | { type: "playersTurnAction"; actorId: string; action: PlayersTurnAction }
  | { type: "endPlayersTurn" }
  | { type: "award"; questerId: string; embers?: number; resolve?: number; reason: string }
  | { type: "returnHome" };

export type GameEvent =
  | { t: "joined"; questerId: string }
  | { t: "missionStarted"; missionId: string; title: string; brief: string }
  | { t: "obstaclePresented"; obstacleId: string }
  | { t: "pathCleared" }
  | { t: "testDeclared"; actorId: string; with: Rated; obstacleId: string | null }
  | { t: "helpOffered"; helperId: string; with: Rated }
  | {
      t: "tested";
      actorId: string;
      with: Rated;
      pool: PoolBuild;
      roll: PoolRoll;
      ob: number;
      passed: boolean;
      context: "obstacle" | "playersTurn";
      /** What the test was for, e.g. "recover hurt". */
      purpose: string;
    }
  | { t: "skillAdvanced"; questerId: string; skill: Rated; rating: number }
  | { t: "wildTaxed"; questerId: string; wild: number }
  | { t: "checkEarned"; questerId: string; trait: string }
  | { t: "failurePending"; actorId: string; obstacleId: string }
  | { t: "twisted"; fromId: string; toId: string }
  | { t: "conditionGained"; questerId: string; condition: Condition; result: "added" | "already" | "downed" }
  | { t: "conditionRecovered"; questerId: string; condition: Condition }
  | { t: "obstacleCleared"; obstacleId: string; how: string }
  | { t: "conflictStarted"; obstacleId: string; kind: string; rolls: DispositionRoll[] }
  | { t: "scripted"; side: SideId }
  | { t: "volley"; volley: number; exchanges: ExchangeReport[] }
  | { t: "conflictEnded"; result: ConflictResult }
  | { t: "compromiseOwed"; count: number }
  | { t: "phase"; phase: Phase }
  | { t: "checkSpent"; questerId: string; left: number }
  | { t: "awarded"; questerId: string; embers: number; resolve: number; reason: string }
  | { t: "wildRestored"; questerId: string };

export type ApplyResult = { ok: true; state: SessionState; events: GameEvent[] } | { ok: false; error: string };

export function createSession(id: string, seed: number): SessionState {
  return {
    id,
    seed,
    rng: createRng(seed),
    phase: "lobby",
    questers: {},
    order: [],
    mission: null,
    pendingTest: null,
    pendingFailure: null,
    pendingCompromise: 0,
    conflict: null,
    actionsTaken: {},
    log: [],
  };
}

class Reject extends Error {}
function reject(msg: string): never {
  throw new Reject(msg);
}
function need(cond: unknown, msg: string): asserts cond {
  if (!cond) reject(msg);
}

function keeperOnly(s: Sender): void {
  need(s.role === "keeper", "only the Keeper can do that");
}
/** The Keeper may act for anyone (hot-seat / AFK); a Quester only for themself. */
function actsFor(s: Sender, questerId: string): void {
  if (s.role === "keeper") return;
  need(s.id === questerId, "you can only act for your own Quester");
}

export function apply(prev: SessionState, sender: Sender, intent: Intent): ApplyResult {
  const state = structuredClone(prev);
  const events: GameEvent[] = [];
  const emit = (e: GameEvent) => {
    events.push(e);
    state.log.push(e);
  };
  try {
    handle(state, sender, intent, emit);
  } catch (e) {
    if (e instanceof Reject) return { ok: false, error: e.message };
    throw e;
  }
  return { ok: true, state, events };
}

function quester(state: SessionState, id: string): Quester {
  const q = state.questers[id];
  need(q, `no Quester ${id}`);
  return q;
}

function noPending(state: SessionState): void {
  need(!state.pendingTest, "a test is already declared");
  need(!state.pendingFailure, "the Keeper must resolve the failed test first");
  need(state.pendingCompromise === 0, "the Keeper must assign the compromise first");
}

function handle(state: SessionState, sender: Sender, intent: Intent, emit: (e: GameEvent) => void): void {
  switch (intent.type) {
    case "join": {
      need(state.phase === "lobby", "Questers join in the Hollow, between missions");
      actsFor(sender, intent.quester.id);
      need(!state.questers[intent.quester.id], `${intent.quester.id} already joined`);
      state.questers[intent.quester.id] = structuredClone(intent.quester);
      state.order.push(intent.quester.id);
      emit({ t: "joined", questerId: intent.quester.id });
      return;
    }

    case "startMission": {
      keeperOnly(sender);
      need(state.phase === "lobby", "a mission is already under way");
      need(state.order.length > 0, "no Questers have joined");
      state.mission = startMission(intent.mission);
      emit({ t: "missionStarted", missionId: intent.mission.id, title: intent.mission.title, brief: intent.mission.brief });
      setPhase(state, "keepersTurn", emit);
      return;
    }

    case "nextObstacle": {
      keeperOnly(sender);
      need(state.phase === "keepersTurn" && state.mission, "not the Keeper's Turn");
      need(!state.mission.current, "the current obstacle is not cleared");
      need(!state.conflict, "a conflict is under way");
      noPending(state);
      const id = state.mission.queue.shift();
      if (!id) {
        emit({ t: "pathCleared" });
        return;
      }
      state.mission.current = id;
      emit({ t: "obstaclePresented", obstacleId: id });
      return;
    }

    case "declareTest": {
      const ob = requireTestableObstacle(state);
      actsFor(sender, intent.decl.actorId);
      noPending(state);
      const actor = quester(state, intent.decl.actorId);
      const pool = buildPool(actor, intent.decl, []);
      need(pool.problems.length === 0, pool.problems.join("; "));
      state.pendingTest = { obstacleId: ob.id, decl: structuredClone(intent.decl), helpers: [] };
      emit({ t: "testDeclared", actorId: actor.id, with: intent.decl.with, obstacleId: ob.id });
      return;
    }

    case "offerHelp": {
      const pt = state.pendingTest;
      need(pt, "no test to help with");
      actsFor(sender, intent.help.helperId);
      need(intent.help.helperId !== pt.decl.actorId, "you cannot help yourself");
      need(!pt.helpers.some((h) => h.helperId === intent.help.helperId), "already helping");
      const helpOb = currentObstacle(state.mission);
      need(
        intent.help.with === pt.decl.with || (!isAbility(intent.help.with) && !!helpOb?.skills.includes(intent.help.with)),
        "help with the same skill or ability, or another skill that fits this obstacle",
      );
      const why = canHelp(quester(state, intent.help.helperId), intent.help.with);
      need(!why, why ?? "");
      pt.helpers.push(structuredClone(intent.help));
      emit({ t: "helpOffered", helperId: intent.help.helperId, with: intent.help.with });
      return;
    }

    case "roll": {
      const pt = state.pendingTest;
      need(pt, "no test declared");
      actsFor(sender, pt.decl.actorId);
      const ob = currentObstacle(state.mission);
      need(ob && ob.id === pt.obstacleId, "the obstacle changed");
      const out = runTest(state, pt.decl, pt.helpers, ob.ob, "obstacle", ob.title, emit);
      state.pendingTest = null;
      if (out.passed) {
        clearObstacle(state, "passed", `${quester(state, pt.decl.actorId).name} passed`, emit);
      } else {
        state.pendingFailure = { obstacleId: ob.id, actorId: pt.decl.actorId, successes: out.roll.successes, ob: ob.ob };
        emit({ t: "failurePending", actorId: pt.decl.actorId, obstacleId: ob.id });
      }
      return;
    }

    case "resolveFailure": {
      keeperOnly(sender);
      const pf = state.pendingFailure;
      need(pf && state.mission, "no failed test to resolve");
      if (intent.choice === "twist") {
        need(state.mission.def.library[intent.twistId], `unknown twist ${intent.twistId}`);
        state.mission.done.push({ id: pf.obstacleId, result: "twisted" });
        state.mission.current = intent.twistId;
        state.pendingFailure = null;
        emit({ t: "twisted", fromId: pf.obstacleId, toId: intent.twistId });
        emit({ t: "obstaclePresented", obstacleId: intent.twistId });
      } else {
        const q = quester(state, pf.actorId);
        const result = addCondition(q, intent.condition);
        emit({ t: "conditionGained", questerId: q.id, condition: intent.condition, result });
        state.pendingFailure = null;
        clearObstacle(state, "passed-with-condition", `${q.name} got through, at a cost`, emit);
      }
      return;
    }

    case "assignCondition": {
      keeperOnly(sender);
      need(state.pendingCompromise > 0, "no compromise is owed");
      const q = quester(state, intent.questerId);
      const result = addCondition(q, intent.condition);
      emit({ t: "conditionGained", questerId: q.id, condition: intent.condition, result });
      state.pendingCompromise--;
      return;
    }

    case "engage": {
      need(state.phase === "keepersTurn", "not the Keeper's Turn");
      const ob = currentObstacle(state.mission);
      need(ob && ob.conflict, "this obstacle is not a conflict");
      need(!state.conflict, "already in conflict");
      noPending(state);
      actsFor(sender, intent.captainId);
      const party = state.order.map((id) => state.questers[id]!).filter((q) => !q.downed);
      need(party.some((q) => q.id === intent.captainId), "the captain must be a standing Quester");
      const { state: cs, rolls } = startConflict(state.rng, {
        kind: ob.conflict.kind,
        skill: ob.conflict.skill,
        questers: party,
        foes: ob.conflict.foes,
        captainId: intent.captainId,
      });
      state.conflict = cs;
      emit({ t: "conflictStarted", obstacleId: ob.id, kind: ob.conflict.kind, rolls });
      return;
    }

    case "script": {
      const c = state.conflict;
      need(c && !c.result, "no conflict under way");
      if (intent.side === "foes") keeperOnly(sender);
      else if (sender.role === "quester") need(c.party.memberIds.includes(sender.id), "you are not in this conflict");
      need(!c.scripts[intent.side], `${intent.side} already scripted this volley`);
      const why = validateScript(c, intent.side, intent.actions, state.questers);
      need(!why, why ?? "");
      c.scripts[intent.side] = structuredClone(intent.actions);
      emit({ t: "scripted", side: intent.side });
      if (c.scripts.party && c.scripts.foes) {
        const volley = c.volley;
        const exchanges = resolveVolley(state.rng, c, state.questers);
        emit({ t: "volley", volley, exchanges });
        if (c.result) finishConflict(state, c.result, emit);
      }
      return;
    }

    case "endKeepersTurn": {
      keeperOnly(sender);
      need(state.phase === "keepersTurn", "not the Keeper's Turn");
      need(!state.conflict, "finish the conflict first");
      noPending(state);
      if (state.mission?.current) {
        // Abandoning an obstacle mid-mission is allowed; it is simply not cleared.
        state.mission.current = null;
      }
      state.actionsTaken = Object.fromEntries(state.order.map((id) => [id, 0]));
      setPhase(state, "playersTurn", emit);
      return;
    }

    case "playersTurnAction": {
      need(state.phase === "playersTurn", "not the Players' Turn");
      actsFor(sender, intent.actorId);
      const q = quester(state, intent.actorId);
      need(!q.downed, `${q.name} is downed`);
      const taken = state.actionsTaken[q.id] ?? 0;
      if (taken >= 1) {
        need(q.checks > 0, `${q.name} has no checks left`);
      }
      const a = intent.action;
      if (a.kind === "recover") {
        need(hasCondition(q, a.condition), `${q.name} is not ${a.condition}`);
        if (a.condition === "tired") need(!hasCondition(q, "hungry"), "recover from Hungry before Tired");
        const rule = CONDITION_RULES[a.condition];
        need(rule.recoverWith.includes(a.with), `recover ${a.condition} with ${rule.recoverWith.join(" or ")}`);
        spendAction(state, q, taken, emit);
        if (runTest(state, { actorId: q.id, with: a.with }, [], rule.recoverOb, "playersTurn", `recover from ${a.condition}`, emit).passed) {
          removeCondition(q, a.condition);
          emit({ t: "conditionRecovered", questerId: q.id, condition: a.condition });
        }
      } else {
        need(a.ob >= 1 && a.ob <= 6, "Ob must be 1-6");
        spendAction(state, q, taken, emit);
        runTest(state, { actorId: q.id, with: a.with }, [], a.ob, "playersTurn", a.note, emit);
      }
      return;
    }

    case "endPlayersTurn": {
      keeperOnly(sender);
      need(state.phase === "playersTurn", "not the Players' Turn");
      setPhase(state, "debrief", emit);
      return;
    }

    case "award": {
      keeperOnly(sender);
      need(state.phase === "debrief", "rewards are given at the debrief");
      const q = quester(state, intent.questerId);
      const embers = intent.embers ?? 0;
      const resolve = intent.resolve ?? 0;
      need(embers >= 0 && resolve >= 0 && embers + resolve > 0, "award at least one Ember or Resolve");
      q.embers += embers;
      q.resolve += resolve;
      emit({ t: "awarded", questerId: q.id, embers, resolve, reason: intent.reason });
      return;
    }

    case "returnHome": {
      keeperOnly(sender);
      need(state.phase === "debrief", "finish the debrief first");
      for (const id of state.order) {
        const q = state.questers[id]!;
        q.downed = false;
        if (q.wild < q.wildMax) {
          q.wild = q.wildMax;
          emit({ t: "wildRestored", questerId: id });
        }
      }
      state.mission = null;
      setPhase(state, "lobby", emit);
      return;
    }
  }
}

function setPhase(state: SessionState, phase: Phase, emit: (e: GameEvent) => void): void {
  state.phase = phase;
  emit({ t: "phase", phase });
}

function requireTestableObstacle(state: SessionState): ObstacleDef {
  need(state.phase === "keepersTurn", "not the Keeper's Turn");
  const ob = currentObstacle(state.mission);
  need(ob, "no obstacle in play");
  need(!ob.conflict, "this obstacle is a conflict: engage it");
  return ob;
}

function spendAction(state: SessionState, q: Quester, taken: number, emit: (e: GameEvent) => void): void {
  if (taken >= 1) {
    q.checks--;
    emit({ t: "checkSpent", questerId: q.id, left: q.checks });
  }
  state.actionsTaken[q.id] = taken + 1;
}

/** Builds, validates and rolls a test; applies spends, Wild tax, checks and advancement. */
function runTest(
  state: SessionState,
  decl: TestDeclaration,
  helps: HelpOffer[],
  ob: number,
  context: "obstacle" | "playersTurn",
  purpose: string,
  emit: (e: GameEvent) => void,
): TestOutcome {
  const actor = quester(state, decl.actorId);
  const helpers = helps.map((h) => ({ helper: quester(state, h.helperId), with: h.with }));
  const pool = buildPool(actor, decl, helpers);
  need(pool.problems.length === 0, pool.problems.join("; "));
  const out = rollTest(state.rng, pool, ob);

  if (decl.ember) actor.embers--;
  if (decl.resolve) actor.resolve -= decl.resolve;
  emit({ t: "tested", actorId: actor.id, with: decl.with, pool, roll: out.roll, ob, passed: out.passed, context, purpose });

  if (decl.traitAgainst) {
    actor.checks++;
    emit({ t: "checkEarned", questerId: actor.id, trait: decl.traitAgainst });
  }
  if (decl.tapWild && !out.passed) {
    actor.wild = Math.max(0, actor.wild - 1);
    emit({ t: "wildTaxed", questerId: actor.id, wild: actor.wild });
  }
  if (!isAbility(decl.with)) {
    const r = logSkillTest(actor, decl.with, out.passed);
    if (r !== null) emit({ t: "skillAdvanced", questerId: actor.id, skill: decl.with, rating: r });
  }
  return out;
}

function clearObstacle(state: SessionState, result: "passed" | "passed-with-condition" | "conflict-won" | "conflict-lost", how: string, emit: (e: GameEvent) => void): void {
  const m = state.mission!;
  const id = m.current!;
  m.done.push({ id, result });
  m.current = null;
  emit({ t: "obstacleCleared", obstacleId: id, how });
}

function finishConflict(state: SessionState, result: ConflictResult, emit: (e: GameEvent) => void): void {
  const c = state.conflict!;
  emit({ t: "conflictEnded", result });
  const captain = c.captainId;
  state.conflict = null;
  if (result.winner === "party") {
    clearObstacle(state, "conflict-won", "the Questers won the conflict", emit);
    const owed = result.compromise === "none" ? 0 : result.compromise === "minor" ? 1 : 2;
    if (owed > 0) {
      state.pendingCompromise = owed;
      emit({ t: "compromiseOwed", count: owed });
    }
  } else {
    // A lost (or mutual) conflict is a failed test: the Keeper picks twist or condition.
    const ob = currentObstacle(state.mission)!;
    state.pendingFailure = { obstacleId: ob.id, actorId: captain, successes: 0, ob: 0 };
    emit({ t: "failurePending", actorId: captain, obstacleId: ob.id });
  }
}

/** Convenience: what is the session waiting for? Used by clients and the auto-Keeper. */
export function awaiting(state: SessionState):
  | "join-or-start"
  | "next-obstacle"
  | "declare-or-engage"
  | "help-or-roll"
  | "resolve-failure"
  | "assign-compromise"
  | "script"
  | "players-turn"
  | "debrief" {
  switch (state.phase) {
    case "lobby":
      return "join-or-start";
    case "playersTurn":
      return "players-turn";
    case "debrief":
      return "debrief";
    case "keepersTurn":
      if (state.pendingFailure) return "resolve-failure";
      if (state.pendingCompromise > 0) return "assign-compromise";
      if (state.conflict) return "script";
      if (state.pendingTest) return "help-or-roll";
      if (state.mission?.current) return "declare-or-engage";
      return "next-obstacle";
  }
}

export type { MissionState };
