/**
 * Balance simulator: auto-plays many missions with the auto-Keeper and bots
 * and prints rates to tune against.
 *
 *   npm run sim              # 1000 missions
 *   npm run sim -- 5000
 */
import { botMove } from "../core/bots.js";
import { autoKeeper } from "../core/keeper.js";
import { createRng } from "../core/rng.js";
import { type Intent, type Sender, type SessionState, apply, createSession } from "../core/session.js";
import { UNLIT_WAYSTONE } from "../content/missions.js";
import { sampleParty } from "../content/questers.js";

const N = Number(process.argv[2] ?? 1000);
const t = { tests: 0, passes: 0, conflicts: 0, conflictsWon: 0, volleys: 0, twists: 0, conditions: 0, downed: 0, questers: 0 };

for (let seed = 1; seed <= N; seed++) {
  let s: SessionState = createSession("sim", seed);
  const send = (sender: Sender, intent: Intent) => {
    const r = apply(s, sender, intent);
    if (!r.ok) throw new Error(`seed ${seed}: ${intent.type}: ${r.error}`);
    s = r.state;
  };
  for (const q of sampleParty()) send({ role: "quester", id: q.id }, { type: "join", quester: q });
  send({ role: "keeper" }, { type: "startMission", mission: UNLIT_WAYSTONE });
  const rng = createRng(seed + 7);
  let measured = false;
  while (s.phase !== "lobby") {
    if (s.phase === "playersTurn" && !measured) {
      // Measure the toll of the Keeper's Turn before anyone recovers.
      measured = true;
      for (const id of s.order) {
        t.questers++;
        t.conditions += s.questers[id]!.conditions.length;
        if (s.questers[id]!.downed) t.downed++;
      }
    }
    const k = autoKeeper(s);
    if (k) {
      send({ role: "keeper" }, k);
      continue;
    }
    const b = botMove(s, rng);
    if (!b) throw new Error(`seed ${seed}: stuck in ${s.phase}`);
    send(b.sender, b.intent);
  }
  for (const e of s.log) {
    if (e.t === "tested" && e.context === "obstacle") {
      t.tests++;
      if (e.passed) t.passes++;
    } else if (e.t === "conflictStarted") t.conflicts++;
    else if (e.t === "conflictEnded" && e.result.winner === "party") t.conflictsWon++;
    else if (e.t === "volley") t.volleys++;
    else if (e.t === "twisted") t.twists++;
  }
}

const pct = (x: number) => `${(100 * x).toFixed(1)}%`;
console.log(`${N} missions of "${UNLIT_WAYSTONE.title}"`);
console.table({
  "obstacle test pass rate": pct(t.passes / t.tests),
  "conflict win rate": pct(t.conflictsWon / t.conflicts),
  "volleys per conflict": (t.volleys / t.conflicts).toFixed(2),
  "twists per mission": (t.twists / N).toFixed(2),
  "conditions per Quester after the Keeper's Turn": (t.conditions / t.questers).toFixed(2),
  "downed rate": pct(t.downed / t.questers),
});
