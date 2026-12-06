/**
 * Exports content and golden fixtures for the Godot port.
 *
 *   npm run export
 *
 * Writes game/content/*.json (the data the Godot game loads) and
 * game/test/fixtures/*.json: for each seed, every (sender, intent) the
 * auto-Keeper and bots made, plus the full event log and final Questers.
 * The Godot tests replay these and must reproduce them exactly.
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { botMove } from "../core/bots.js";
import { autoKeeper } from "../core/keeper.js";
import { createRng } from "../core/rng.js";
import { type Intent, type Sender, type SessionState, apply, createSession } from "../core/session.js";
import { FOES, UNLIT_WAYSTONE } from "../content/missions.js";
import { CALLINGS, KIN, sampleParty } from "../content/questers.js";

const root = join(import.meta.dirname, "../../game");
const write = (rel: string, data: unknown) => {
  const p = join(root, rel);
  mkdirSync(join(p, ".."), { recursive: true });
  writeFileSync(p, JSON.stringify(data, null, 1) + "\n");
};

write("content/missions/unlit_waystone.json", UNLIT_WAYSTONE);
write("content/foes.json", FOES);
write("content/callings.json", CALLINGS);
write("content/kin.json", KIN);
write("content/sample_party.json", sampleParty());

const SEEDS = Array.from({ length: 40 }, (_, i) => i + 1).concat([42, 1234, 99999, 2 ** 31 - 1]);
for (const seed of SEEDS) {
  const botSeed = (seed ^ 0x51ed270b) >>> 0;
  let s: SessionState = createSession("fixture", seed);
  const steps: { sender: Sender; intent: Intent }[] = [];
  const send = (sender: Sender, intent: Intent) => {
    const r = apply(s, sender, intent);
    if (!r.ok) throw new Error(`seed ${seed}: ${intent.type}: ${r.error}`);
    s = r.state;
    steps.push({ sender, intent });
  };
  for (const q of sampleParty()) send({ role: "quester", id: q.id }, { type: "join", quester: q });
  send({ role: "keeper" }, { type: "startMission", mission: UNLIT_WAYSTONE });
  const botRng = createRng(botSeed);
  while (s.phase !== "lobby") {
    const k = autoKeeper(s);
    if (k) {
      send({ role: "keeper" }, k);
      continue;
    }
    const b = botMove(s, botRng);
    if (!b) throw new Error(`seed ${seed}: stuck`);
    send(b.sender, b.intent);
  }
  write(`test/fixtures/seed_${seed}.json`, { seed, botSeed, steps, events: s.log, questers: s.questers, rng: s.rng.state });
}
console.log(`wrote content and ${SEEDS.length} fixtures to ${root}`);
