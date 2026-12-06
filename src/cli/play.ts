/**
 * Plays a mission in the terminal.
 *
 *   npm run play                    # auto: Counsel runs the Keeper, bots play Questers
 *   npm run play -- --keeper        # you are the Keeper; Counsel suggests, you decide
 *   npm run play -- --seed 7        # replay a specific session
 */
import { createInterface } from "node:readline/promises";
import { botMove } from "../core/bots.js";
import { HeuristicAdvisor, autoKeeper } from "../core/keeper.js";
import { narrate } from "../core/narrate.js";
import { CONDITIONS, type Condition } from "../core/quester.js";
import { createRng } from "../core/rng.js";
import { type Intent, type Sender, type SessionState, apply, awaiting, createSession } from "../core/session.js";
import { UNLIT_WAYSTONE } from "../content/missions.js";
import { sampleParty } from "../content/questers.js";

const args = process.argv.slice(2);
const seedArg = args.indexOf("--seed");
const seed = seedArg >= 0 ? Number(args[seedArg + 1]) : Math.floor(Math.random() * 2 ** 31);
const humanKeeper = args.includes("--keeper");

const rl = humanKeeper ? createInterface({ input: process.stdin, output: process.stdout }) : null;
const botRng = createRng(seed ^ 0x51ed270b);

let state = createSession("cli", seed);
const KEEPER: Sender = { role: "keeper" };

function send(sender: Sender, intent: Intent): void {
  const r = apply(state, sender, intent);
  if (!r.ok) throw new Error(`rejected ${intent.type}: ${r.error}`);
  state = r.state;
  for (const e of r.events) console.log(narrate(e, state));
}

async function ask(prompt: string, options: string[]): Promise<number> {
  options.forEach((o, i) => console.log(`   ${i + 1}) ${o}`));
  for (;;) {
    const a = (await rl!.question(`${prompt} [1]: `)).trim();
    if (a === "") return 0;
    const n = Number(a) - 1;
    if (Number.isInteger(n) && n >= 0 && n < options.length) return n;
  }
}

/** Human Keeper: Counsel's advice is option 1; the alternatives follow. */
async function humanKeeperMove(): Promise<Intent | null> {
  const w = awaiting(state);
  if (w === "resolve-failure") {
    const pf = state.pendingFailure!;
    const ob = state.mission!.def.library[pf.obstacleId]!;
    const advice = HeuristicAdvisor.adviseFailure(state);
    console.log(`\n  [Counsel] ${advice.rationale}`);
    const opts: Intent[] = [];
    const labels: string[] = [];
    const push = (i: Intent, l: string) => {
      opts.push(i);
      labels.push(l);
    };
    if (advice.choice === "twist") push({ type: "resolveFailure", choice: "twist", twistId: advice.twistId! }, `Twist: ${state.mission!.def.library[advice.twistId!]?.title} (Counsel)`);
    else push({ type: "resolveFailure", choice: "condition", condition: advice.condition! }, `Condition: ${advice.condition} (Counsel)`);
    for (const t of ob.twists) if (!(advice.choice === "twist" && advice.twistId === t)) push({ type: "resolveFailure", choice: "twist", twistId: t }, `Twist: ${state.mission!.def.library[t]?.title}`);
    for (const c of CONDITIONS as readonly Condition[]) if (!(advice.choice === "condition" && advice.condition === c)) push({ type: "resolveFailure", choice: "condition", condition: c }, `Condition: ${c}`);
    return opts[await ask("  Keeper, your call", labels)]!;
  }
  if (w === "assign-compromise") {
    const a = HeuristicAdvisor.adviseCompromise(state);
    console.log(`\n  [Counsel] ${a.rationale}`);
    const opts: Intent[] = [{ type: "assignCondition", questerId: a.questerId, condition: a.condition }];
    const labels = [`${state.questers[a.questerId]!.name} becomes ${a.condition} (Counsel)`];
    for (const id of state.order) for (const c of CONDITIONS) {
      if (id === a.questerId && c === a.condition) continue;
      opts.push({ type: "assignCondition", questerId: id, condition: c });
      labels.push(`${state.questers[id]!.name} becomes ${c}`);
    }
    return opts[await ask("  Who pays the price", labels)]!;
  }
  return autoKeeper(state);
}

async function main(): Promise<void> {
  console.log(`Seed ${seed}${humanKeeper ? " (you are the Keeper)" : ""}`);
  for (const q of sampleParty()) send({ role: "quester", id: q.id }, { type: "join", quester: q });
  send(KEEPER, { type: "startMission", mission: UNLIT_WAYSTONE });

  for (let steps = 0; steps < 500; steps++) {
    if (state.phase === "lobby") break;
    const k = humanKeeper ? await humanKeeperMove() : autoKeeper(state);
    if (k) {
      send(KEEPER, k);
      continue;
    }
    const b = botMove(state, botRng);
    if (!b) throw new Error(`stuck: awaiting ${awaiting(state)}`);
    send(b.sender, b.intent);
  }

  summary(state);
  rl?.close();
}

function summary(s: SessionState): void {
  console.log("\n=== The party ===");
  for (const id of s.order) {
    const q = s.questers[id]!;
    const skills = Object.entries(q.skills).map(([k, v]) => `${k} ${v}`).join(", ");
    console.log(
      `${q.name} the ${q.kin} ${q.calling}: wild ${q.wild}/${q.wildMax}, embers ${q.embers}, resolve ${q.resolve}, checks ${q.checks}` +
        `, conditions: ${q.conditions.join(", ") || "none"}\n   ${skills}`,
    );
  }
  console.log(`\nReplay this session with: npm run play -- --seed ${s.seed}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
