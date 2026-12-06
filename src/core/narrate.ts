/** Turns events into plain-text lines for logs, the CLI and chat feeds. */
import type { ExchangeReport } from "./conflict.js";
import { SUCCESS_MIN } from "./dice.js";
import type { GameEvent, SessionState } from "./session.js";

function faces(fs: readonly number[]): string {
  return fs.map((f) => (f >= SUCCESS_MIN ? `[${f}]` : ` ${f} `)).join("");
}

export function narrate(e: GameEvent, s: SessionState): string {
  const name = (id: string) => s.questers[id]?.name ?? s.conflict?.foeRoster[id]?.name ?? id;
  const obs = (id: string) => s.mission?.def.library[id];
  switch (e.t) {
    case "joined":
      return `${name(e.questerId)} joins the Hollow.`;
    case "missionStarted":
      return `\n=== ${e.title} ===\n${e.brief}`;
    case "obstaclePresented": {
      const o = obs(e.obstacleId);
      if (!o) return `Obstacle: ${e.obstacleId}`;
      const req = o.conflict ? `CONFLICT (${o.conflict.kind}, ${o.conflict.skill})` : `Ob ${o.ob}: ${o.skills.join(" / ")}`;
      return `\n-- ${o.title} [${o.kind}] --\n${o.text}\n   ${req}`;
    }
    case "pathCleared":
      return "The path ahead is clear.";
    case "testDeclared":
      return `${name(e.actorId)} steps up with ${e.with}.`;
    case "helpOffered":
      return `  ${name(e.helperId)} helps (${e.with}).`;
    case "tested": {
      const parts = e.pool.parts.map((p) => `${p.label} ${p.dice >= 0 ? "+" : ""}${p.dice}`).join(", ");
      const verdict = e.passed ? "PASS" : "FAIL";
      const why = e.context === "playersTurn" ? `${name(e.actorId)}: ${e.purpose}\n` : "";
      return `${why}  ${name(e.actorId)} rolls ${e.pool.dice}D (${parts}${e.pool.explode ? ", 6s explode" : ""}) vs Ob ${e.ob}: ${faces(e.roll.faces)} = ${e.roll.successes} -> ${verdict}`;
    }
    case "skillAdvanced":
      return `  * ${name(e.questerId)}'s ${e.skill} rises to ${e.rating}!`;
    case "wildTaxed":
      return `  ${name(e.questerId)}'s Wild is taxed (now ${e.wild}).`;
    case "checkEarned":
      return `  ${name(e.questerId)} earns a check, hindered by being ${e.trait}.`;
    case "failurePending":
      return `  The Keeper decides the cost of failure...`;
    case "twisted":
      return `  TWIST: things get worse.`;
    case "conditionGained":
      return e.result === "downed"
        ? `  ${name(e.questerId)} collapses: DOWNED for the rest of the mission.`
        : e.result === "already"
          ? `  ${name(e.questerId)} is already ${e.condition}.`
          : `  ${name(e.questerId)} is now ${e.condition.toUpperCase()}.`;
    case "conditionRecovered":
      return `  ${name(e.questerId)} is no longer ${e.condition}.`;
    case "obstacleCleared":
      return `  Cleared: ${e.how}.`;
    case "conflictStarted": {
      const [p, f] = e.rolls;
      return `  ${e.kind.toUpperCase()}! Questers' disposition ${p!.total} (${faces(p!.roll.faces)} + ${p!.base}${p!.penalty ? ` - ${p!.penalty} hungry` : ""}); foes' ${f!.total}.`;
    }
    case "scripted":
      return e.side === "party" ? "  The Questers script their volley." : "  The Keeper scripts the foes' volley.";
    case "volley":
      return [`  Volley ${e.volley}:`, ...e.exchanges.map((x) => exchange(x, name))].join("\n");
    case "conflictEnded":
      return e.result.winner === "party"
        ? `  The Questers win${e.result.compromise === "none" ? " cleanly" : `, with a ${e.result.compromise} compromise`}.`
        : e.result.winner === "foes"
          ? "  The Questers are driven off!"
          : "  Both sides break at once.";
    case "compromiseOwed":
      return `  The victory costs ${e.count} condition${e.count > 1 ? "s" : ""}.`;
    case "phase":
      return {
        lobby: "\n== Back in the Hollow ==",
        keepersTurn: "\n== The Keeper's Turn ==",
        playersTurn: "\n== The Players' Turn ==",
        debrief: "\n== Debrief ==",
      }[e.phase];
    case "checkSpent":
      return `  (${name(e.questerId)} spends a check; ${e.left} left)`;
    case "awarded":
      return `  ${name(e.questerId)} receives ${[e.embers && `${e.embers} Ember`, e.resolve && `${e.resolve} Resolve`].filter(Boolean).join(" and ")}: ${e.reason}.`;
    case "wildRestored":
      return `  ${name(e.questerId)}'s Wild returns in the safety of home.`;
  }
}

function exchange(x: ExchangeReport, name: (id: string) => string): string {
  const p = `${name(x.party.actorId)} ${x.party.action} ${faces(x.party.roll.faces)}`;
  const f = `${name(x.foes.actorId)} ${x.foes.action} ${faces(x.foes.roll.faces)}`;
  const ch = x.changes
    .filter((c) => c.effect !== "none" && c.amount > 0)
    .map((c) => `${c.side} ${c.effect} ${c.amount}`)
    .join(", ") || "no effect";
  return `    ${p}  vs  ${f}  => ${ch}  [Questers ${x.dispositions.party} | foes ${x.dispositions.foes}]`;
}
