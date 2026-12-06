import { describe, expect, it } from "vitest";
import { botMove } from "../src/core/bots.js";
import { ACTIONS, interaction, validateScript } from "../src/core/conflict.js";
import { chanceToPass, countSuccesses, rollPool } from "../src/core/dice.js";
import { autoKeeper } from "../src/core/keeper.js";
import { addCondition, logSkillTest } from "../src/core/quester.js";
import { buildPool } from "../src/core/resolve.js";
import { createRng, nextU32 } from "../src/core/rng.js";
import { type Intent, type Sender, type SessionState, apply, createSession } from "../src/core/session.js";
import { UNLIT_WAYSTONE } from "../src/content/missions.js";
import { makeQuester, sampleParty } from "../src/content/questers.js";

const KEEPER: Sender = { role: "keeper" };

function ok(s: SessionState, sender: Sender, intent: Intent): SessionState {
  const r = apply(s, sender, intent);
  if (!r.ok) throw new Error(`${intent.type}: ${r.error}`);
  return r.state;
}

function lobby(seed = 1): SessionState {
  let s = createSession("t", seed);
  for (const q of sampleParty()) s = ok(s, { role: "quester", id: q.id }, { type: "join", quester: q });
  return s;
}

/** Runs a session to completion with the auto-Keeper and bots. */
function autoplay(seed: number): SessionState {
  let s = ok(lobby(seed), KEEPER, { type: "startMission", mission: UNLIT_WAYSTONE });
  const botRng = createRng(seed + 99);
  for (let i = 0; i < 500 && s.phase !== "lobby"; i++) {
    const k = autoKeeper(s);
    if (k) {
      s = ok(s, KEEPER, k);
      continue;
    }
    const b = botMove(s, botRng);
    if (!b) throw new Error(`stuck at seed ${seed} in phase ${s.phase}`);
    s = ok(s, b.sender, b.intent);
  }
  return s;
}

describe("rng and dice", () => {
  it("is deterministic per seed", () => {
    const a = createRng(5);
    const b = createRng(5);
    expect([nextU32(a), nextU32(a)]).toEqual([nextU32(b), nextU32(b)]);
  });

  it("counts 4-6 as successes", () => {
    expect(countSuccesses([1, 2, 3, 4, 5, 6])).toBe(3);
  });

  it("explodes 6s into extra dice", () => {
    const rng = createRng(123);
    let sawExplosion = false;
    for (let i = 0; i < 50; i++) {
      const r = rollPool(rng, 4, { explode: true });
      expect(r.faces.length).toBe(4 + r.exploded);
      expect(r.exploded).toBe(r.faces.filter((f) => f === 6).length);
      if (r.exploded) sawExplosion = true;
    }
    expect(sawExplosion).toBe(true);
  });

  it("computes pass odds", () => {
    expect(chanceToPass(1, 1)).toBeCloseTo(0.5);
    expect(chanceToPass(2, 3)).toBe(0);
    expect(chanceToPass(4, 2)).toBeCloseTo(11 / 16);
  });
});

describe("pools", () => {
  const warden = () => makeQuester({ id: "w", name: "W", calling: "warden", kin: "hedgehog" });
  const herb = () => makeQuester({ id: "h", name: "H", calling: "herbalist", kin: "vole" });

  it("uses beginner's luck for untrained skills", () => {
    const p = buildPool(warden(), { actorId: "w", with: "lore" }, []);
    expect(p.beginnersLuck).toBe(true);
    expect(p.dice).toBe(1); // ceil(wits 2 / 2)
  });

  it("applies condition penalties by governing ability", () => {
    const q = warden();
    q.conditions = ["tired", "hurt"];
    expect(buildPool(q, { actorId: "w", with: "fighter" }, []).dice).toBe(1); // 3 - 1 - 1
    expect(buildPool(q, { actorId: "w", with: "heart" }, []).dice).toBe(2); // 3 - 1 (hurt is brawn only)
  });

  it("rejects Angry helpers and Embers you lack", () => {
    const h = herb();
    h.conditions = ["angry"];
    const q = warden();
    q.embers = 0;
    const p = buildPool(q, { actorId: "w", with: "survivalist", ember: true }, [{ helper: h, with: "survivalist" }]);
    expect(p.problems).toHaveLength(2);
  });
});

describe("questers", () => {
  it("advances after enough passes and fails", () => {
    const q = makeQuester({ id: "q", name: "Q", calling: "scout", kin: "shrew" }); // scout 3
    expect(logSkillTest(q, "scout", true)).toBeNull();
    expect(logSkillTest(q, "scout", true)).toBeNull();
    expect(logSkillTest(q, "scout", false)).toBeNull();
    expect(logSkillTest(q, "scout", true)).toBeNull(); // 3 passes, 1 fail: needs 2 fails
    expect(logSkillTest(q, "scout", false)).toBe(4);
  });

  it("learns a skill through beginner's luck", () => {
    const q = makeQuester({ id: "q", name: "Q", calling: "warden", kin: "toad" });
    for (let i = 0; i < 3; i++) expect(logSkillTest(q, "lore", i % 2 === 0)).toBeNull();
    expect(logSkillTest(q, "lore", false)).toBe(2);
  });

  it("downs a Quester who is already Hurt and Sick", () => {
    const q = makeQuester({ id: "q", name: "Q", calling: "warden", kin: "toad" });
    expect(addCondition(q, "hurt")).toBe("added");
    expect(addCondition(q, "sick")).toBe("added");
    expect(addCondition(q, "angry")).toBe("downed");
    expect(q.downed).toBe(true);
  });
});

describe("session authority", () => {
  it("only the Keeper starts missions", () => {
    const r = apply(lobby(), { role: "quester", id: "pip" }, { type: "startMission", mission: UNLIT_WAYSTONE });
    expect(r.ok).toBe(false);
  });

  it("a Quester cannot act for another", () => {
    let s = ok(lobby(), KEEPER, { type: "startMission", mission: UNLIT_WAYSTONE });
    s = ok(s, KEEPER, { type: "nextObstacle" });
    const r = apply(s, { role: "quester", id: "pip" }, { type: "declareTest", decl: { actorId: "bramm", with: "survivalist" } });
    expect(r).toMatchObject({ ok: false, error: expect.stringContaining("your own") });
  });

  it("never mutates the previous state", () => {
    const s0 = lobby();
    const frozen = JSON.stringify(s0);
    apply(s0, KEEPER, { type: "startMission", mission: UNLIT_WAYSTONE });
    expect(JSON.stringify(s0)).toBe(frozen);
  });

  it("twists replace the failed obstacle; conditions clear it", () => {
    let s = ok(lobby(3), KEEPER, { type: "startMission", mission: UNLIT_WAYSTONE });
    s = ok(s, KEEPER, { type: "nextObstacle" });
    s.pendingFailure = { obstacleId: "storm", actorId: "pip", successes: 0, ob: 3 }; // force a failure
    const twisted = ok(s, KEEPER, { type: "resolveFailure", choice: "twist", twistId: "flood" });
    expect(twisted.mission!.current).toBe("flood");
    const cost = ok(s, KEEPER, { type: "resolveFailure", choice: "condition", condition: "tired" });
    expect(cost.mission!.current).toBeNull();
    expect(cost.questers.pip!.conditions).toContain("tired");
  });

  it("extra Players' Turn actions cost checks; Hungry before Tired", () => {
    let s = lobby();
    s.phase = "playersTurn";
    s.actionsTaken = { bramm: 1, pip: 0, sorrel: 0 };
    s.questers.bramm!.conditions = ["hurt"];
    let r = apply(s, { role: "quester", id: "bramm" }, { type: "playersTurnAction", actorId: "bramm", action: { kind: "recover", condition: "hurt", with: "brawn" } });
    expect(r).toMatchObject({ ok: false, error: expect.stringContaining("no checks") });
    s.questers.bramm!.checks = 1;
    r = apply(s, { role: "quester", id: "bramm" }, { type: "playersTurnAction", actorId: "bramm", action: { kind: "recover", condition: "hurt", with: "brawn" } });
    expect(r.ok && r.state.questers.bramm!.checks).toBe(0);

    s.questers.pip!.conditions = ["hungry", "tired"];
    r = apply(s, { role: "quester", id: "pip" }, { type: "playersTurnAction", actorId: "pip", action: { kind: "recover", condition: "tired", with: "heart" } });
    expect(r).toMatchObject({ ok: false, error: expect.stringContaining("Hungry before Tired") });
  });
});

describe("conflict rules", () => {
  it("the action table is consistent from both sides", () => {
    for (const a of ACTIONS)
      for (const b of ACTIONS) {
        const ab = interaction(a, b);
        const ba = interaction(b, a);
        expect(ab.kind).toBe(ba.kind);
        expect([ab.a, ab.b]).toEqual([ba.b, ba.a]);
      }
  });

  it("everyone acts once before anyone acts twice", () => {
    let s = ok(lobby(4), KEEPER, { type: "startMission", mission: { ...UNLIT_WAYSTONE, path: ["stoat"] } });
    s = ok(s, KEEPER, { type: "nextObstacle" });
    s = ok(s, { role: "quester", id: "bramm" }, { type: "engage", captainId: "bramm" });
    const bad = [
      { action: "strike", actorId: "bramm" },
      { action: "guard", actorId: "bramm" },
      { action: "feint", actorId: "pip" },
    ] as const;
    expect(validateScript(s.conflict!, "party", [...bad], s.questers)).toMatch(/once/);
  });
});

describe("full sessions", () => {
  it("replays identically from the same seed", () => {
    expect(JSON.stringify(autoplay(42).log)).toBe(JSON.stringify(autoplay(42).log));
  });

  it("200 auto-played missions all reach home without getting stuck", () => {
    let cleanRuns = 0;
    for (let seed = 1; seed <= 200; seed++) {
      const s = autoplay(seed);
      expect(s.phase).toBe("lobby");
      if (!s.log.some((e) => e.t === "twisted")) cleanRuns++;
    }
    // Sanity: failure should be common enough that twists happen, but not always.
    expect(cleanRuns).toBeGreaterThan(0);
    expect(cleanRuns).toBeLessThan(200);
  });
});
