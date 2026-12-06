/**
 * Simple Quester bots for solo play and simulation. They pick the biggest
 * dice pool, help when they can, and recover conditions on the Players' Turn.
 */
import { autoScript } from "./conflict.js";
import { chanceToPass } from "./dice.js";
import { currentObstacle } from "./mission.js";
import { type Quester, CONDITION_RULES, hasCondition, skillRating } from "./quester.js";
import { type Rated, buildPool, canHelp, isAbility } from "./resolve.js";
import { type Rng } from "./rng.js";
import { type Intent, type Sender, type SessionState, awaiting } from "./session.js";

function rating(q: Quester, r: Rated): number {
  return isAbility(r) ? q.abilities[r] : skillRating(q, r);
}

/** Returns one (sender, intent) a bot Quester wants to make, or null. */
export function botMove(state: SessionState, rng: Rng): { sender: Sender; intent: Intent } | null {
  const standing = state.order.map((id) => state.questers[id]!).filter((q) => !q.downed);
  if (standing.length === 0) return null;
  const as = (q: Quester): Sender => ({ role: "quester", id: q.id });

  switch (awaiting(state)) {
    case "declare-or-engage": {
      const ob = currentObstacle(state.mission)!;
      if (ob.conflict) {
        const skill = ob.conflict.skill;
        const captain = [...standing].sort((a, b) => rating(b, skill) - rating(a, skill))[0]!;
        return { sender: as(captain), intent: { type: "engage", captainId: captain.id } };
      }
      let best: { q: Quester; with: Rated; dice: number } | null = null;
      for (const q of standing) {
        for (const s of ob.skills) {
          const dice = buildPool(q, { actorId: q.id, with: s }, []).dice;
          if (!best || dice > best.dice) best = { q, with: s, dice };
        }
      }
      const b = best!;
      const helpers = standing.filter((h) => h.id !== b.q.id && !canHelp(h, b.with)).length;
      const odds = chanceToPass(b.dice + helpers, ob.ob);
      const tapWild = odds < 0.5 && b.q.wild > 0;
      const ember = odds < 0.35 && b.q.embers > 0 && !hasCondition(b.q, "angry");
      // Earn a check when the odds are already good.
      const traitAgainst = odds > 0.85 ? b.q.traits[0] : undefined;
      return {
        sender: as(b.q),
        intent: { type: "declareTest", decl: { actorId: b.q.id, with: b.with, tapWild, ember, ...(traitAgainst ? { traitAgainst } : {}) } },
      };
    }
    case "help-or-roll": {
      const pt = state.pendingTest!;
      const ob = currentObstacle(state.mission)!;
      for (const h of standing) {
        if (h.id === pt.decl.actorId || pt.helpers.some((x) => x.helperId === h.id)) continue;
        const options: Rated[] = [pt.decl.with, ...ob.skills.filter((s) => s !== pt.decl.with)];
        const w = options.find((o) => !canHelp(h, o));
        if (w) return { sender: as(h), intent: { type: "offerHelp", help: { helperId: h.id, with: w } } };
      }
      return { sender: { role: "quester", id: pt.decl.actorId }, intent: { type: "roll" } };
    }
    case "script": {
      const c = state.conflict!;
      if (c.scripts.party) return null;
      const ids = c.party.memberIds.filter((id) => !state.questers[id]!.downed);
      return { sender: as(standing.find((q) => ids.includes(q.id))!), intent: { type: "script", side: "party", actions: autoScript(rng, c, "party", ids) } };
    }
    case "players-turn": {
      for (const q of standing) {
        if ((state.actionsTaken[q.id] ?? 0) >= 1) continue;
        const order = ["hurt", "sick", "hungry", "angry", "tired"] as const;
        const dice = (r: Rated) => buildPool(q, { actorId: q.id, with: r }, []).dice;
        const best = (c: (typeof order)[number]) => [...CONDITION_RULES[c].recoverWith].sort((a, b) => dice(b) - dice(a))[0]!;
        // Only attempt recoveries the dice can actually reach.
        const c = order.find(
          (c) => hasCondition(q, c) && !(c === "tired" && hasCondition(q, "hungry")) && dice(best(c)) >= CONDITION_RULES[c].recoverOb,
        );
        if (c) {
          const w = best(c);
          return { sender: as(q), intent: { type: "playersTurnAction", actorId: q.id, action: { kind: "recover", condition: c, with: w } } };
        }
        return { sender: as(q), intent: { type: "playersTurnAction", actorId: q.id, action: { kind: "pursue", with: "lore", ob: 2, note: `works toward their Goal (${q.goal})` } } };
      }
      return null;
    }
    default:
      return null;
  }
}
