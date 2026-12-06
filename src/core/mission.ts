/**
 * Missions: an ordered run of obstacles the Keeper (DM) puts in the party's
 * way during the Keeper's Turn, plus a library of twists the Keeper can
 * inject when a test fails.
 */
import type { Foe } from "./conflict.js";
import type { Skill } from "./quester.js";

export type ObstacleKind = "weather" | "wilderness" | "beast" | "folk" | "twist";

export interface ConflictSpec {
  kind: string;
  skill: Skill;
  foes: Foe[];
}

export interface ObstacleDef {
  id: string;
  kind: ObstacleKind;
  title: string;
  text: string;
  /** Obstacle for a plain test. Ignored when `conflict` is set. */
  ob: number;
  /** Skills that fit; the Keeper may allow others if the player argues well. */
  skills: Skill[];
  conflict?: ConflictSpec;
  /** Ids in the mission library this obstacle can twist into. */
  twists: string[];
}

export interface MissionDef {
  id: string;
  title: string;
  brief: string;
  /** The planned path, in order. */
  path: string[];
  library: Record<string, ObstacleDef>;
}

export interface ObstacleRecord {
  id: string;
  result: "passed" | "passed-with-condition" | "twisted" | "conflict-won" | "conflict-lost";
}

export interface MissionState {
  def: MissionDef;
  queue: string[];
  current: string | null;
  done: ObstacleRecord[];
}

export function startMission(def: MissionDef): MissionState {
  for (const id of def.path) {
    if (!def.library[id]) throw new Error(`mission ${def.id}: path names unknown obstacle ${id}`);
  }
  return { def, queue: [...def.path], current: null, done: [] };
}

export function currentObstacle(m: MissionState | null): ObstacleDef | null {
  if (!m || !m.current) return null;
  return m.def.library[m.current] ?? null;
}
