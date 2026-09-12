import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export interface CampaignOpponent {
  slot: number;
  name: string;
  weaponId: number;
  color: number;
  hat: number;
  eyes: number;
  shirt: number;
  perk: number;
  team: number;
}

export interface CampaignMission {
  id: number;
  mapId: number;
  lives: number;
  playerMultiplier: number;
  missionMultiplier: number;
  crates: boolean;
  powerups: boolean;
  coopAllowed: boolean;
  briefing: string;
  opponents: CampaignOpponent[];
}

export interface ChallengeDefinition {
  id: number;
  mapId: number;
  weaponId: number;
  starThresholdSeconds: [number, number, number];
  infiniteOffhand: boolean;
  targetMode: "shoot" | "touch";
  targetHealth: number;
  waves: ChallengeTargetPoint[][];
}

export interface ChallengeTargetPoint {
  x: number;
  y: number;
}

export interface SurvivalEnemy {
  name: string;
  weaponId: number;
  damageMultiplier: number;
}

export interface SurvivalWave {
  id: number;
  playerMultiplier: number;
  enemies: SurvivalEnemy[];
}

export interface MapPlatformRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface MapDropArea {
  mapId: number;
  x: number;
  width: number;
}

export type MapSpawnArea = MapDropArea;

export interface CustomModeDefinition {
  id: number;
  sourceButton: string;
  displayName: string;
}

export function visibleCustomModes(): CustomModeDefinition[] {
  const labels = new Map<number, string>([
    [1, "个人自由战"],
    [3, "最后的组队战"],
    [5, "生存模式"],
    [2, "单挑模式 II"],
    [4, "枪械游戏"],
    [10, "枪械游戏反向版"],
    [11, "喷气背包战"]
  ]);
  return [1, 3, 5, 2, 4, 10, 11].map((id) => ({
    id,
    sourceButton: "modebtn" + id,
    displayName: labels.get(id)!
  }));
}

function balancedBody(source: string, marker: string): string {
  const markerIndex = source.indexOf(marker);
  if (markerIndex < 0) throw new Error("Missing marker: " + marker);
  const open = source.indexOf("{", markerIndex + marker.length);
  if (open < 0) throw new Error("Missing block after: " + marker);
  let depth = 0;
  for (let index = open; index < source.length; index += 1) {
    if (source[index] === "{") depth += 1;
    if (source[index] === "}") {
      depth -= 1;
      if (depth === 0) return source.slice(open + 1, index);
    }
  }
  throw new Error("Unclosed block after: " + marker);
}

export function switchCases(
  source: string,
  expression: string
): Map<number, string> {
  const body = balancedBody(source, "switch(" + expression + ")");
  const matches = [...body.matchAll(/^\s*case\s+(\d+):/gm)];
  const cases = new Map<number, string>();
  for (let index = 0; index < matches.length; index += 1) {
    const match = matches[index]!;
    const start = match.index! + match[0].length;
    const end = matches[index + 1]?.index ?? body.length;
    cases.set(Number(match[1]), body.slice(start, end));
  }
  return cases;
}

function numberValue(
  source: string,
  name: string,
  fallback: number
): number {
  const escaped = name.replace(/[.*+?^$()|[\]\\{}]/g, "\\$&");
  const match = new RegExp(
    "(?:^|\\n)\\s*" + escaped + "\\s*=\\s*(-?\\d+(?:\\.\\d+)?)\\s*;",
    "m"
  ).exec(source);
  return match === null ? fallback : Number(match[1]);
}

function stringValue(source: string, name: string, fallback: string): string {
  const escaped = name.replace(/[.*+?^$()|[\]\\{}]/g, "\\$&");
  const match = new RegExp(
    "(?:^|\\n)\\s*" + escaped + '\\s*=\\s*"([^"]*)"\\s*;',
    "m"
  ).exec(source);
  return match?.[1] ?? fallback;
}

function booleanValue(source: string, name: string, fallback: boolean): boolean {
  const escaped = name.replace(/[.*+?^$()|[\]\\{}]/g, "\\$&");
  const match = new RegExp(
    "(?:^|\\n)\\s*" + escaped + "\\s*=\\s*(true|false)\\s*;",
    "m"
  ).exec(source);
  return match === null ? fallback : match[1] === "true";
}

function decodeXmlText(value: string): string {
  return value
    .replaceAll("&#13;", "\n")
    .replaceAll("&quot;", '"')
    .replaceAll("&apos;", "'")
    .replaceAll("&lt;", "<")
    .replaceAll("&gt;", ">")
    .replaceAll("&amp;", "&");
}

export function extractFrameText(xml: string, expectedCount: number): string[] {
  const layers = [...xml.matchAll(/<DOMLayer\b[\s\S]*?<\/DOMLayer>/g)]
    .map((match) => match[0])
    .sort(
      (left, right) =>
        (right.match(/<characters>/g)?.length ?? 0) -
        (left.match(/<characters>/g)?.length ?? 0)
    );
  for (const layer of layers) {
    const texts = new Map<number, string>();
    for (const frame of layer.matchAll(
      /<DOMFrame\b[^>]*index="(\d+)"[^>]*>([\s\S]*?)<\/DOMFrame>/g
    )) {
      const parts = [...frame[2]!.matchAll(/<characters>([\s\S]*?)<\/characters>/g)]
        .map((match) => decodeXmlText(match[1]!));
      if (parts.length > 0) texts.set(Number(frame[1]), parts.join(""));
    }
    const result = Array.from(
      { length: expectedCount },
      (_unused, index) => texts.get(index)?.trim() ?? ""
    );
    if (result.filter(Boolean).length === expectedCount) return result;
  }
  throw new Error("No XFL text layer contains " + expectedCount + " frames");
}

function parseGotoFrame(block: string): number {
  const match = /mapdisplay\.gotoAndStop\((\d+)\)/.exec(block);
  if (match === null) throw new Error("Missing mapdisplay frame");
  return Number(match[1]);
}

export function campaignMapIds(source: string): number[] {
  const cases = switchCases(source, "temp");
  return Array.from({ length: 16 }, (_unused, index) =>
    parseGotoFrame(cases.get(index + 1) ?? "")
  );
}

export function parseCampaign(
  rootSource: string,
  campaignMenuSource: string,
  briefings: string[]
): CampaignMission[] {
  if (briefings.length !== 16) throw new Error("Expected 16 briefings");
  const cases = switchCases(rootSource, "missionnumber");
  const maps = campaignMapIds(campaignMenuSource);
  return Array.from({ length: 16 }, (_unused, index) => {
    const id = index + 1;
    const block = cases.get(id);
    if (block === undefined) throw new Error("Missing mission case " + id);
    const opponents: CampaignOpponent[] = [];
    for (const slot of [2, 3, 4]) {
      if (!block.includes('attachMovie("playerAI","player' + slot + '"')) {
        continue;
      }
      opponents.push({
        slot,
        name: stringValue(block, "p" + slot + "name", "AI " + slot),
        weaponId: numberValue(block, "p" + slot + "gun", 1),
        color: numberValue(block, "p" + slot + "color", 1),
        hat: numberValue(block, "p" + slot + "hat", 1),
        eyes: numberValue(block, "p" + slot + "eyes", 1),
        shirt: numberValue(block, "p" + slot + "shirt", 1),
        perk: numberValue(block, "p" + slot + "perk", 0),
        team: numberValue(block, "p" + slot + "team", 2)
      });
    }
    return {
      id,
      mapId: maps[index]!,
      lives: numberValue(block, "totallives", 5),
      playerMultiplier: numberValue(block, "playermulti", 1),
      missionMultiplier: numberValue(block, "missionmulti", 1),
      crates: booleanValue(block, "_root.toggle_crates", true),
      powerups: booleanValue(block, "_root.toggle_powerups", true),
      coopAllowed: id !== 1 && id !== 16,
      briefing: briefings[index]!,
      opponents
    };
  });
}

export function parseChallenges(
  rootSource: string,
  challengeMenuSource: string,
  routineXmlByChallenge: string[] = []
): ChallengeDefinition[] {
  const cases = switchCases(rootSource, "challengenumber");
  const thresholds = new Map<number, number[]>();
  for (const match of challengeMenuSource.matchAll(
    /challenge\[(\d+)\]\[1\]\s*<=\s*(\d+)/g
  )) {
    const id = Number(match[1]) + 1;
    const values = thresholds.get(id) ?? [];
    values.push(Number(match[2]) / 1000);
    thresholds.set(id, values);
  }
  return Array.from({ length: 7 }, (_unused, index) => {
    const id = index + 1;
    const block = cases.get(id);
    if (block === undefined) throw new Error("Missing challenge case " + id);
    const times = thresholds.get(id);
    if (times === undefined || times.length !== 3) {
      throw new Error("Missing star thresholds for challenge " + id);
    }
    return {
      id,
      mapId: numberValue(block, "mapnumber", 1),
      weaponId: id === 1 ? numberValue(block, "p1gun", 4) : 8,
      starThresholdSeconds: [times[0]!, times[1]!, times[2]!],
      infiniteOffhand: id === 6 || id === 7,
      targetMode: id === 7 ? "touch" : "shoot",
      targetHealth: id === 7 ? 0 : 50,
      waves: routineXmlByChallenge[index] === undefined
        ? []
        : parseChallengeWaves(routineXmlByChallenge[index]!)
    };
  });
}

function xmlNumberAttribute(attributes: string, name: string): number {
  const match = new RegExp('(?:^|\\s)' + name + '="(-?\\d+(?:\\.\\d+)?)"').exec(
    attributes
  );
  return match === null ? 0 : Number(match[1]);
}

export function parseChallengeWaves(xml: string): ChallengeTargetPoint[][] {
  const byFrame = new Map<number, ChallengeTargetPoint[]>();
  for (const layerMatch of xml.matchAll(/<DOMLayer\b[\s\S]*?<\/DOMLayer>/g)) {
    for (const frameMatch of layerMatch[0].matchAll(
      /<DOMFrame\b[^>]*index="(\d+)"[^>]*>([\s\S]*?)<\/DOMFrame>/g
    )) {
      const frameIndex = Number(frameMatch[1]);
      for (const targetMatch of frameMatch[2]!.matchAll(
        /<DOMSymbolInstance\b[^>]*libraryItemName="Symbol (?:1869|1880)"[^>]*>[\s\S]*?<Matrix\b([^>]*)\/>[\s\S]*?<\/DOMSymbolInstance>/g
      )) {
        const points = byFrame.get(frameIndex) ?? [];
        points.push({
          x: xmlNumberAttribute(targetMatch[1]!, "tx"),
          y: xmlNumberAttribute(targetMatch[1]!, "ty")
        });
        byFrame.set(frameIndex, points);
      }
    }
  }
  return [...byFrame.entries()]
    .sort(([left], [right]) => left - right)
    .map(([_frame, points]) => points);
}

export function parseSurvivalWaves(source: string): SurvivalWave[] {
  const cases = switchCases(source, "wave");
  const waves: SurvivalWave[] = [];
  for (let id = 1; cases.has(id); id += 1) {
    const block = cases.get(id)!;
    const enemies: SurvivalEnemy[] = [];
    for (const enemyMatch of block.matchAll(
      /newmc = _root\.attachMovie\("playerAI","zombie\d+",\d+\);([\s\S]*?)(?=newmc = _root\.attachMovie|break;|$)/g
    )) {
      const enemyBlock = enemyMatch[1]!;
      enemies.push({
        name: stringValue(enemyBlock, "newmc.displayname", "Robot"),
        weaponId: numberValue(enemyBlock, "newmc.defaultgun", 1),
        damageMultiplier: numberValue(enemyBlock, "newmc.damagemulti", 1)
      });
    }
    if (enemies.length === 0) throw new Error("Missing enemies for wave " + id);
    waves.push({
      id,
      playerMultiplier: numberValue(block, "playermulti", 1),
      enemies
    });
  }
  return waves;
}

export function parseMapPlatforms(xml: string): MapPlatformRect[] {
  const rectangles: MapPlatformRect[] = [];
  for (const edgeMatch of xml.matchAll(/<Edge\b[^>]*edges="([^"]+)"/g)) {
    const values = [...edgeMatch[1]!.matchAll(/-?\d+(?:\.\d+)?/g)].map(
      (match) => Number(match[0]) / 20
    );
    const xs = values.filter((_value, index) => index % 2 === 0);
    const ys = values.filter((_value, index) => index % 2 === 1);
    const left = Math.min(...xs);
    const right = Math.max(...xs);
    const top = Math.min(...ys);
    const bottom = Math.max(...ys);
    if (
      !Number.isFinite(left) ||
      !Number.isFinite(top) ||
      right <= left ||
      bottom <= top
    ) {
      throw new Error("Invalid map platform edge");
    }
    rectangles.push({
      x: (left + right) / 2,
      y: (top + bottom) / 2,
      width: right - left,
      height: bottom - top
    });
  }
  return rectangles;
}

function parseMapHorizontalAreas(
  xml: string,
  instanceName: string,
  groundOffsetX = 66,
  sourceWidth = 499.9,
  maximumMapId = 21
): MapDropArea[] {
  const areas = new Map<number, MapDropArea>();
  for (const frameMatch of xml.matchAll(
    /<DOMFrame\b([^>]*)index="(\d+)"([^>]*)>([\s\S]*?)<\/DOMFrame>/g
  )) {
    const instance = new RegExp(
      '<DOMSymbolInstance\\b[^>]*name="' + instanceName + '"[^>]*>[\\s\\S]*?<Matrix\\b([^>]*)\\/>'
    ).exec(
      frameMatch[4]!
    );
    if (instance === null) continue;
    const tx = xmlNumberAttribute(instance[1]!, "tx");
    const scaleX = xmlNumberAttribute(instance[1]!, "a") || 1;
    const frameAttributes = frameMatch[1]! + frameMatch[3]!;
    const duration = xmlNumberAttribute(frameAttributes, "duration") || 1;
    const firstMapId = Number(frameMatch[2]) + 1;
    for (let offset = 0; offset < duration; offset += 1) {
      const mapId = firstMapId + offset;
      if (mapId > maximumMapId) break;
      areas.set(mapId, {
        mapId,
        x: groundOffsetX + tx,
        width: sourceWidth * Math.abs(scaleX)
      });
    }
  }
  return [...areas.values()].sort((left, right) => left.mapId - right.mapId);
}

export function parseMapDropAreas(
  xml: string,
  groundOffsetX = 66,
  sourceWidth = 499.9
): MapDropArea[] {
  return parseMapHorizontalAreas(xml, "cratearea", groundOffsetX, sourceWidth);
}

export function parseMapSpawnAreas(
  xml: string,
  groundOffsetX = 66,
  sourceWidth = 499.9
): MapSpawnArea[] {
  return parseMapHorizontalAreas(xml, "spawnarea", groundOffsetX, sourceWidth);
}

async function main(): Promise<void> {
  const moduleDirectory = dirname(fileURLToPath(import.meta.url));
  const projectRoot = resolve(moduleDirectory, "..", "..");
  const scriptsRoot = resolve(
    projectRoot,
    "reverse",
    "raw",
    "scripts-as-deobf",
    "scripts"
  );
  const xflLibrary = resolve(
    projectRoot,
    "reverse",
    "raw",
    "xfl",
    "2b81cea0cd08d34bdce51b2e63900118ec18f1e870cce86d479ff3a1046de3b3",
    "LIBRARY"
  );
  const routineIds = [1906, 1870, 1912, 1873, 1901, 1909, 1881];
  const platformIds = [
    1838, 1872, 1875, 1877, 1879, 1900, 1903, 1908, 1911, 1914, 1916,
    1918, 1920, 1922, 1924, 1926, 1928, 1930, 1932, 1934, 1936
  ];
  const [
    rootSource,
    campaignMenu,
    challengeMenu,
    briefingXml,
    survivalSource,
    mapMasterXml,
    ...routineXml
  ] =
    await Promise.all([
      readFile(resolve(scriptsRoot, "frame_10", "DoAction.as"), "utf8"),
      readFile(
        resolve(scriptsRoot, "DefineSprite_1301", "frame_1", "DoAction.as"),
        "utf8"
      ),
      readFile(
        resolve(scriptsRoot, "DefineSprite_1131", "frame_1", "DoAction.as"),
        "utf8"
      ),
      readFile(resolve(xflLibrary, "Symbol 1255.xml"), "utf8"),
      readFile(
        resolve(scriptsRoot, "DefineSprite_857_sr", "frame_1", "DoAction.as"),
        "utf8"
      ),
      readFile(resolve(xflLibrary, "Symbol 1940.xml"), "utf8"),
      ...routineIds.map((id) =>
        readFile(resolve(xflLibrary, "Symbol " + id + ".xml"), "utf8")
      )
    ]);
  const missions = parseCampaign(
    rootSource,
    campaignMenu,
    extractFrameText(briefingXml, 16)
  );
  const challenges = parseChallenges(rootSource, challengeMenu, routineXml);
  const survivalWaves = parseSurvivalWaves(survivalSource);
  const platformXml = await Promise.all(
    platformIds.map((id) =>
      readFile(resolve(xflLibrary, "Symbol " + id + ".xml"), "utf8")
    )
  );
  const mapPlatforms = platformXml.map((xml, index) => ({
    mapId: index + 1,
    sourceSymbolId: platformIds[index],
    rectangles: parseMapPlatforms(xml)
  }));
  const mapDropAreas = parseMapDropAreas(mapMasterXml);
  const mapSpawnAreas = parseMapSpawnAreas(mapMasterXml);
  const modes = visibleCustomModes();
  const validation = {
    passed:
      missions.length === 16 &&
      missions.every((mission, index) => mission.id === index + 1) &&
      challenges.length === 7 &&
      challenges.every((challenge, index) => challenge.id === index + 1) &&
      challenges.every((challenge) => challenge.waves.length > 0) &&
      survivalWaves.length === 70 &&
      survivalWaves.every((wave) => wave.enemies.length > 0) &&
      mapPlatforms.length === 21 &&
      mapPlatforms.every((map) => map.rectangles.length > 0) &&
      mapDropAreas.length === 21 &&
      mapDropAreas.every((area, index) => area.mapId === index + 1) &&
      mapSpawnAreas.length === 21 &&
      mapSpawnAreas.every((area, index) => area.mapId === index + 1) &&
      modes.length === 7,
    missionCount: missions.length,
    challengeCount: challenges.length,
    customModeCount: modes.length,
    survivalWaveCount: survivalWaves.length,
    mapPlatformCount: mapPlatforms.length,
    mapDropAreaCount: mapDropAreas.length,
    mapSpawnAreaCount: mapSpawnAreas.length
  };
  const output = {
    schemaVersion: 1,
    campaign: missions,
    challenges,
    survivalWaves,
    mapPlatforms,
    mapDropAreas,
    mapSpawnAreas,
    customModes: modes,
    validation
  };
  const outputPath = resolve(
    projectRoot,
    "godot",
    "data",
    "generated",
    "content_config.json"
  );
  await mkdir(dirname(outputPath), { recursive: true });
  await writeFile(outputPath, JSON.stringify(output, null, 2) + "\n", "utf8");
  console.log(JSON.stringify({ output: "godot/data/generated/content_config.json", validation }, null, 2));
  if (!validation.passed) process.exitCode = 1;
}

const isEntryPoint =
  process.argv[1] !== undefined &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntryPoint) await main();
