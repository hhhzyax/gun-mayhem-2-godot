import {
  copyFile,
  mkdir,
  readFile,
  readdir,
  writeFile
} from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export interface WeaponMapEntry {
  id: number;
  symbol: string;
}

export interface WeaponConfig extends WeaponMapEntry {
  spriteCharacterId: number;
  assetPath: string;
  category: string;
  displayName: string;
  muzzle: {
    shootX: number | null;
    shootY: number | null;
    shellX: number | null;
    flashX: number | null;
  };
  hand: {
    x: number | null;
    y: number | null;
  };
  rateOfFireFrames: number | null;
  firepower: number | null;
  recoil: number | null;
  blowback: number | null;
  magazineSize: number | null;
  reloadFrames: number | null;
  reloadMagazineSize: number | null;
  idleRotation: number | null;
  pushback: number | null;
  weight: number | null;
  pelletCount: number;
  fireSound: string | null;
  projectileType: "normal" | "pellet" | "instagib" | "minigun";
}

export interface WeaponReloadConfig {
  reloadFrames: number;
  reloadMagazineSize: number;
}

export function parseWeaponReload(
  frameScripts: Array<{ frame: number; source: string }>
): WeaponReloadConfig | null {
  for (const entry of [...frameScripts].sort((left, right) => left.frame - right.frame)) {
    if (entry.frame < 10 || !entry.source.includes("gotoAndPlay(2)")) continue;
    const matches = [...entry.source.matchAll(
      /_parent\._parent\.bullets\s*=\s*(\d+)\s*;/g
    )];
    if (matches.length === 0) continue;
    return {
      reloadFrames: entry.frame - 10,
      reloadMagazineSize: Number(matches.at(-1)![1])
    };
  }
  return null;
}

export interface PhysicsConfig {
  gravity: number;
  groundFriction: number;
  airFriction: number;
  acceleration: number;
  jumpPower: number;
}

export interface PerkDefinition {
  id: number;
  description: string;
}

export function parsePerkDefinitions(sources: string[]): PerkDefinition[] {
  return sources.map((source, index) => {
    const match = /(?:^|\n)\s*id\s*=\s*"([^"]+)"\s*;/m.exec(source);
    if (match === null) throw new Error("Missing perk description " + (index + 1));
    return { id: index + 1, description: match[1]! };
  });
}

export function parseDefaultControls(source: string): number[][] {
  const controls = Array.from({ length: 4 }, () => Array<number>(6).fill(0));
  for (const match of source.matchAll(
    /savedata2\.data\.controlarray\[(\d+)\]\[(\d+)\]\s*=\s*(\d+)\s*;/g
  )) {
    const player = Number(match[1]);
    const action = Number(match[2]);
    if (player < 4 && action < 6) controls[player]![action] = Number(match[3]);
  }
  if (controls.some((row) => row.some((key) => key === 0))) {
    throw new Error("Incomplete default control array");
  }
  return controls;
}

function escapeRegExp(value: string): string {
  return value.replace(/[.*+?^$()|[\]\\{}]/g, "\\$&");
}

function numberAssignment(
  source: string,
  name: string,
  scope = ""
): number | null {
  const expression = new RegExp(
    "(?:^|\\n)\\s*" +
      escapeRegExp(scope + name) +
      "\\s*=\\s*(-?\\d+(?:\\.\\d+)?)\\s*;",
    "m"
  );
  const match = expression.exec(source);
  return match === null ? null : Number(match[1]);
}

export function parseWeaponMap(source: string): WeaponMapEntry[] {
  const entries: WeaponMapEntry[] = [];
  const expression =
    /case\s+(\d+):\s*[\s\S]*?hand1\.attachMovie\("([^"]+)","gun",1\);/g;
  for (const match of source.matchAll(expression)) {
    entries.push({ id: Number(match[1]), symbol: match[2]! });
  }
  return entries;
}

export function weaponCategory(id: number): string {
  if (id <= 9) return "pistol";
  if (id <= 18) return "rifle";
  if (id <= 32) return "smg";
  if (id <= 43) return "sniper";
  if (id <= 54) return "shotgun";
  if (id <= 66) return "automatic";
  return "challenge";
}

export function parseWeaponSounds(source: string): Map<number, string> {
  const start = source.indexOf("function gunsound(wepnum)");
  const end = source.indexOf("function dropsound()", start);
  if (start < 0 || end < 0) throw new Error("Missing gunsound function");
  const entries = new Map<number, string>();
  for (const match of source.slice(start, end).matchAll(
    /case\s+(\d+):[\s\S]*?_root\.playsound\("([^"]+)"\)/g
  )) {
    entries.set(Number(match[1]), match[2]!);
  }
  return entries;
}

export function parseWeaponScript(
  entry: WeaponMapEntry,
  spriteCharacterId: number,
  source: string,
  fireSound: string | null = null,
  reload: WeaponReloadConfig | null = null
): WeaponConfig {
  const nameMatch = /(?:^|\n)\s*Name\s*=\s*"([^"]*)"\s*;/m.exec(source);
  const player = "_parent._parent.";
  const pelletCount = numberAssignment(source, "shotgun") ?? 1;
  return {
    ...entry,
    spriteCharacterId,
    assetPath:
      "res://assets/generated/weapons/" +
      String(entry.id).padStart(2, "0") +
      "_" +
      entry.symbol +
      ".png",
    category: weaponCategory(entry.id),
    displayName: nameMatch?.[1] ?? entry.symbol.replace(/^gun_/, ""),
    muzzle: {
      shootX: numberAssignment(source, "shootx"),
      shootY: numberAssignment(source, "shooty"),
      shellX: numberAssignment(source, "shellX"),
      flashX: numberAssignment(source, "flashX")
    },
    hand: {
      x: numberAssignment(source, "handx"),
      y: numberAssignment(source, "handy")
    },
    rateOfFireFrames: numberAssignment(source, "rof", player),
    firepower: numberAssignment(source, "firepower", player),
    recoil: numberAssignment(source, "recoil", player),
    blowback: numberAssignment(source, "blowback", player),
    magazineSize: numberAssignment(source, "bullets", player),
    reloadFrames: reload?.reloadFrames ?? null,
    reloadMagazineSize: reload?.reloadMagazineSize ?? null,
    idleRotation: numberAssignment(source, "idlerotate", player),
    pushback: numberAssignment(source, "pushback", player),
    weight: numberAssignment(source, "weight", player),
    pelletCount,
    fireSound,
    projectileType:
      entry.id === 9
        ? "instagib"
        : entry.id === 55
          ? "minigun"
          : pelletCount > 1
            ? "pellet"
            : "normal"
  };
}

export function parsePhysics(source: string): PhysicsConfig {
  const required = (name: string): number => {
    const value = numberAssignment(source, name);
    if (value === null) {
      throw new Error("Missing physics assignment: " + name);
    }
    return value;
  };
  return {
    gravity: required("gravity"),
    groundFriction: required("friction"),
    airFriction: required("airfriction"),
    acceleration: required("speed"),
    jumpPower: required("power")
  };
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
  const playerScriptPath = resolve(
    scriptsRoot,
    "DefineSprite_823_player",
    "frame_1",
    "DoAction.as"
  );
  const rootGameScriptPath = resolve(scriptsRoot, "frame_10", "DoAction.as");
  const bootstrapSource = await readFile(
    resolve(scriptsRoot, "frame_2", "DoAction.as"),
    "utf8"
  );
  const perks = parsePerkDefinitions(await Promise.all(
    Array.from({ length: 13 }, (_unused, index) => readFile(
      resolve(scriptsRoot, "DefineSprite_969", "frame_" + (index + 1), "DoAction.as"),
      "utf8"
    ))
  ));
  const weaponSounds = parseWeaponSounds(bootstrapSource);
  const weaponMap = parseWeaponMap(await readFile(playerScriptPath, "utf8"));
  const directories = await readdir(scriptsRoot, { withFileTypes: true });
  const symbols = new Map<string, { characterId: number; directory: string }>();
  for (const directory of directories) {
    if (!directory.isDirectory()) continue;
    const match = /^DefineSprite_(\d+)_(gun_.+)$/.exec(directory.name);
    if (match === null) continue;
    symbols.set(match[2]!, {
      characterId: Number(match[1]),
      directory: directory.name
    });
  }

  const weapons: WeaponConfig[] = [];
  const spriteRoot = resolve(projectRoot, "reverse", "raw", "sprites");
  const generatedAssetRoot = resolve(
    projectRoot,
    "godot",
    "assets",
    "generated",
    "gameplay"
  );
  await mkdir(resolve(generatedAssetRoot, "..", "weapons"), {
    recursive: true
  });
  for (const entry of weaponMap) {
    const symbol = symbols.get(entry.symbol);
    if (symbol === undefined) {
      throw new Error("Missing weapon symbol directory: " + entry.symbol);
    }
    const source = await readFile(
      resolve(scriptsRoot, symbol.directory, "frame_1", "DoAction.as"),
      "utf8"
    );
    const frameDirectories = await readdir(
      resolve(scriptsRoot, symbol.directory),
      { withFileTypes: true }
    );
    const reload = parseWeaponReload(await Promise.all(
      frameDirectories
        .filter((directory) => directory.isDirectory() && /^frame_\d+$/.test(directory.name))
        .map(async (directory) => ({
          frame: Number(directory.name.slice("frame_".length)),
          source: await readFile(
            resolve(scriptsRoot, symbol.directory, directory.name, "DoAction.as"),
            "utf8"
          )
        }))
    ));
    const weapon = parseWeaponScript(
      entry,
      symbol.characterId,
      source,
      weaponSounds.get(entry.id) ?? null,
      reload
    );
    weapons.push(weapon);
    await copyFile(
      resolve(
        spriteRoot,
        "DefineSprite_" + symbol.characterId + "_" + entry.symbol,
        "1.png"
      ),
      resolve(
        generatedAssetRoot,
        "..",
        "weapons",
        String(entry.id).padStart(2, "0") + "_" + entry.symbol + ".png"
      )
    );
  }

  const sourceAudioRoot = resolve(projectRoot, "reverse", "raw", "assets", "sounds");
  const generatedAudioRoot = resolve(projectRoot, "godot", "assets", "generated", "audio");
  await mkdir(generatedAudioRoot, { recursive: true });
  const audioFiles = (await readdir(sourceAudioRoot)).filter(
    (name) => name !== "-1.wav"
  );
  const audioEntries = audioFiles.map((sourceName) => {
    const named = /^\d+_(.+)$/.exec(sourceName);
    const logicalName = named?.[1]?.replace(/\.mp3$/, "") ?? sourceName;
    const outputName = logicalName.endsWith(".wav")
      ? logicalName.slice(0, -4) + ".mp3"
      : logicalName;
    return {
      sourceName,
      logicalName,
      outputName,
      resourcePath: "res://assets/generated/audio/" + outputName
    };
  });
  await Promise.all(audioEntries.map((entry) => copyFile(
    resolve(sourceAudioRoot, entry.sourceName),
    resolve(generatedAudioRoot, entry.outputName)
  )));
  const cosmeticRoot = resolve(generatedAssetRoot, "..", "cosmetics");
  const cosmeticDefinitions = [
    { key: "shirts", sourceId: 201, count: 27 },
    { key: "hats", sourceId: 279, count: 48 },
    { key: "eyes", sourceId: 291, count: 12 }
  ] as const;
  const cosmeticAssets: Record<string, string[]> = {};
  for (const definition of cosmeticDefinitions) {
    const outputDirectory = resolve(cosmeticRoot, definition.key);
    await mkdir(outputDirectory, { recursive: true });
    cosmeticAssets[definition.key] = Array.from(
      { length: definition.count },
      (_unused, index) =>
        "res://assets/generated/cosmetics/" +
        definition.key +
        "/" +
        String(index + 1).padStart(2, "0") +
        ".png"
    );
    await Promise.all(cosmeticAssets[definition.key]!.map((outputPath, index) =>
      copyFile(
        resolve(spriteRoot, "DefineSprite_" + definition.sourceId, (index + 1) + ".png"),
        resolve(projectRoot, "godot", outputPath.replace("res://", ""))
      )
    ));
  }
  const baseParts = [
    { key: "head", sourceId: 1275 },
    { key: "body", sourceId: 1274 },
    { key: "leftFoot", sourceId: 292 },
    { key: "rightFoot", sourceId: 149 },
    { key: "hand", sourceId: 807 }
  ] as const;
  const baseAssetRoot = resolve(cosmeticRoot, "base");
  await mkdir(baseAssetRoot, { recursive: true });
  await Promise.all(baseParts.map((part) => copyFile(
    resolve(spriteRoot, "DefineSprite_" + part.sourceId, "1.png"),
    resolve(baseAssetRoot, part.key + ".png")
  )));
  const animationDefinitions = [
    { key: "leftFoot", sourceId: 292, count: 18 },
    { key: "rightFoot", sourceId: 149, count: 19 }
  ] as const;
  const animationAssets: Record<string, string[]> = {};
  for (const definition of animationDefinitions) {
    const outputDirectory = resolve(cosmeticRoot, "animations", definition.key);
    await mkdir(outputDirectory, { recursive: true });
    animationAssets[definition.key] = Array.from(
      { length: definition.count },
      (_unused, index) =>
        "res://assets/generated/cosmetics/animations/" +
        definition.key +
        "/" +
        String(index + 1).padStart(2, "0") +
        ".png"
    );
    await Promise.all(animationAssets[definition.key]!.map((outputPath, index) =>
      copyFile(
        resolve(spriteRoot, "DefineSprite_" + definition.sourceId, (index + 1) + ".png"),
        resolve(projectRoot, "godot", outputPath.replace("res://", ""))
      )
    ));
  }
  const runtimeAssets = {
    player: "res://assets/generated/gameplay/player.png",
    hudCard: "res://assets/generated/gameplay/hud_card_template.png",
    bullets: {
      normal: "res://assets/generated/gameplay/bullet.png",
      pellet: "res://assets/generated/gameplay/bullet_pellet.png",
      instagib: "res://assets/generated/gameplay/bullet_instagib.png",
      minigun: "res://assets/generated/gameplay/bullet_minigun.png"
    },
    audio: Object.fromEntries(
      audioEntries.map((entry) => [entry.logicalName, entry.resourcePath])
    ),
    cosmetics: {
      base: Object.fromEntries(baseParts.map((part) => [
        part.key,
        "res://assets/generated/cosmetics/base/" + part.key + ".png"
      ])),
      animations: animationAssets,
      ...cosmeticAssets
    },
    maps: Array.from(
      { length: 21 },
      (_unused, index) =>
        "res://assets/generated/maps/" +
        String(index + 1).padStart(2, "0") +
        ".png"
    )
  };
  await mkdir(generatedAssetRoot, { recursive: true });
  const generatedMapRoot = resolve(generatedAssetRoot, "..", "maps");
  await mkdir(generatedMapRoot, { recursive: true });
  await Promise.all([
    copyFile(
      resolve(spriteRoot, "DefineSprite_823_player", "1.png"),
      resolve(generatedAssetRoot, "player.png")
    ),
    copyFile(
      resolve(spriteRoot, "DefineSprite_328_bullet", "1.png"),
      resolve(generatedAssetRoot, "bullet.png")
    ),
    copyFile(
      resolve(spriteRoot, "DefineSprite_329_bullet2", "1.png"),
      resolve(generatedAssetRoot, "bullet_pellet.png")
    ),
    copyFile(
      resolve(spriteRoot, "DefineSprite_337_bullet3", "1.png"),
      resolve(generatedAssetRoot, "bullet_instagib.png")
    ),
    copyFile(
      resolve(spriteRoot, "DefineSprite_342_bullet6", "1.png"),
      resolve(generatedAssetRoot, "bullet_minigun.png")
    ),
    ...Array.from({ length: 21 }, (_unused, index) =>
      copyFile(
        resolve(
          spriteRoot,
          "DefineSprite_1940",
          String(index + 1) + ".png"
        ),
        resolve(
          generatedMapRoot,
          String(index + 1).padStart(2, "0") + ".png"
        )
      )
    )
  ]);

  const requiredFields: Array<keyof WeaponConfig> = [
    "rateOfFireFrames",
    "firepower",
    "recoil",
    "blowback",
    "magazineSize",
    "idleRotation",
    "pushback"
  ];
  const incomplete = weapons
    .filter((weapon) => requiredFields.some((field) => weapon[field] === null))
    .map((weapon) => weapon.id);
  const idsAreContiguous = weapons.every(
    (weapon, index) => weapon.id === index + 1
  );
  const validation = {
    passed:
      weapons.length === 86 &&
      idsAreContiguous &&
      incomplete.length === 0,
    weaponCount: weapons.length,
    expectedWeaponCount: 86,
    idsAreContiguous,
    incompleteWeaponIds: incomplete
  };
  const mapCount = runtimeAssets.maps.length;
  validation.passed = validation.passed && mapCount === 21;
  Object.assign(validation, { mapCount, expectedMapCount: 21 });
  const audioCount = audioEntries.length;
  const weaponSoundCount = weapons.filter((weapon) => weapon.fireSound !== null).length;
  validation.passed = validation.passed && audioCount === 62 && weaponSoundCount === 86;
  Object.assign(validation, { audioCount, expectedAudioCount: 62, weaponSoundCount });
  const defaultControls = parseDefaultControls(bootstrapSource);
  const controlBindingCount = defaultControls.flat().length;
  validation.passed = validation.passed && controlBindingCount === 24;
  Object.assign(validation, { controlBindingCount, expectedControlBindingCount: 24 });
  validation.passed = validation.passed && perks.length === 13;
  Object.assign(validation, { perkCount: perks.length, expectedPerkCount: 13 });
  const cosmeticFrameCount = Object.values(cosmeticAssets)
    .reduce((total, entries) => total + entries.length, 0);
  validation.passed = validation.passed && cosmeticFrameCount === 87;
  Object.assign(validation, { cosmeticFrameCount, expectedCosmeticFrameCount: 87 });
  const characterAnimationFrameCount = Object.values(animationAssets)
    .reduce((total, entries) => total + entries.length, 0);
  validation.passed = validation.passed && characterAnimationFrameCount === 37;
  Object.assign(validation, {
    characterAnimationFrameCount,
    expectedCharacterAnimationFrameCount: 37
  });
  const output = {
    schemaVersion: 1,
    source: {
      playerScript: "DefineSprite_823_player/frame_1/DoAction.as",
      rootGameScript: "frame_10/DoAction.as",
      extraction: "FFDec AS1/2 automatic deobfuscation"
    },
    timing: {
      framesPerSecond: 35
    },
    physics: parsePhysics(await readFile(rootGameScriptPath, "utf8")),
    defaultControls,
    perks,
    assets: runtimeAssets,
    weapons,
    validation
  };
  const outputPath = resolve(
    projectRoot,
    "godot",
    "data",
    "generated",
    "gameplay_config.json"
  );
  await mkdir(dirname(outputPath), { recursive: true });
  await writeFile(outputPath, JSON.stringify(output, null, 2) + "\n", "utf8");
  console.log(
    JSON.stringify(
      {
        output: "godot/data/generated/gameplay_config.json",
        validation,
        sample: weapons.slice(0, 3)
      },
      null,
      2
    )
  );
  if (!validation.passed) process.exitCode = 1;
}

const isEntryPoint =
  process.argv[1] !== undefined &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntryPoint) {
  await main();
}
