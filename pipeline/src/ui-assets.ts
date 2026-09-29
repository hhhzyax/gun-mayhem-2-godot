import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
  blitRgbaPng,
  cropPng,
  cropRgbaPng,
  decodeRgbaPng,
  encodeRgbaPng,
  type CropRectangle,
  type RgbaPng
} from "./png.js";

interface UiPage extends CropRectangle {
  id: string;
  sourceId: string;
  output: string;
}

interface UiSource {
  id: string;
  path: string;
  symbolId: number;
  width: number;
  height: number;
}

const sources: UiSource[] = [
  {
    id: "custom_setup",
    path: "reverse/raw/sprites/DefineSprite_1574/1.png",
    symbolId: 1574,
    width: 5046,
    height: 1493
  },
  {
    id: "campaign",
    path: "reverse/raw/sprites/DefineSprite_1301/1.png",
    symbolId: 1301,
    width: 4096,
    height: 1425
  },
  {
    id: "armory",
    path: "reverse/raw/sprites/DefineSprite_1478/1.png",
    symbolId: 1478,
    width: 4415,
    height: 610
  },
  {
    id: "options",
    path: "reverse/raw/sprites/DefineSprite_1347/1.png",
    symbolId: 1347,
    width: 912,
    height: 612
  }
];
const pages: UiPage[] = [
  { id: "custom_mode", sourceId: "custom_setup", x: 824, y: 743, width: 900, height: 600, output: "godot/assets/generated/screens/custom_game.png" },
  { id: "custom_map", sourceId: "custom_setup", x: 1724, y: 743, width: 900, height: 600, output: "godot/assets/generated/screens/custom_map.png" },
  { id: "player_setup", sourceId: "custom_setup", x: 2624, y: 743, width: 900, height: 600, output: "godot/assets/generated/screens/player_setup.png" },
  { id: "campaign_select", sourceId: "campaign", x: 1241, y: 817, width: 900, height: 600, output: "godot/assets/generated/screens/campaign_select.png" },
  { id: "campaign_detail", sourceId: "campaign", x: 2141, y: 817, width: 900, height: 600, output: "godot/assets/generated/screens/campaign.png" }
];

function sha256(data: Uint8Array): string {
  return createHash("sha256").update(data).digest("hex");
}

async function main(): Promise<void> {
  const moduleDirectory = dirname(fileURLToPath(import.meta.url));
  const projectRoot = resolve(moduleDirectory, "..", "..");
  const loadedSources = new Map<string, { definition: UiSource; bytes: Buffer; decoded: RgbaPng }>();
  const sourceReport = [];
  for (const definition of sources) {
    const bytes = await readFile(resolve(projectRoot, definition.path));
    const decoded = decodeRgbaPng(bytes);
    if (decoded.width !== definition.width || decoded.height !== definition.height) {
      throw new Error(`Unexpected ${definition.id} sprite size: ${decoded.width}x${decoded.height}`);
    }
    loadedSources.set(definition.id, { definition, bytes, decoded });
    sourceReport.push({ ...definition, sha256: sha256(bytes) });
  }
  const generated = [];
  for (const page of pages) {
    const source = loadedSources.get(page.sourceId);
    if (source === undefined) throw new Error(`Unknown UI source: ${page.sourceId}`);
    const output = cropPng(source.bytes, page);
    const outputPath = resolve(projectRoot, page.output);
    await mkdir(dirname(outputPath), { recursive: true });
    await writeFile(outputPath, output);
    generated.push({ ...page, sha256: sha256(output) });
  }
  const optionsSource = loadedSources.get("options");
  if (optionsSource === undefined) throw new Error("Missing options UI source");
  const options = cropRgbaPng(optionsSource.decoded, {
    x: 6, y: 6, width: 900, height: 600
  });
  // The exported sprite captured the key-assignment modal and its 60% black
  // scrim. Undo the scrim, erase the modal, then restore the two covered
  // identical player panels from the unobstructed first panel.
  for (let offset = 0; offset < options.pixels.length; offset += 4) {
    for (let channel = 0; channel < 3; channel += 1) {
      options.pixels[offset + channel] = Math.min(
        255, Math.round(options.pixels[offset + channel]! * 2.5)
      );
    }
  }
  for (let y = 215; y < 377; y += 1) {
    const backgroundOffset = (y * options.width + 248) * 4;
    for (let x = 294; x < 607; x += 1) {
      const targetOffset = (y * options.width + x) * 4;
      options.pixels.copy(options.pixels, targetOffset, backgroundOffset, backgroundOffset + 4);
    }
  }
  const firstPanel = cropRgbaPng(options, {
    x: 59, y: 112, width: 178, height: 300
  });
  for (const x of [267, 475]) {
    blitRgbaPng(options, firstPanel, {
      x: 0, y: 0, width: firstPanel.width, height: firstPanel.height
    }, x, 112);
  }
  for (const x of [59, 267, 475, 683]) {
    for (let y = 110; y < 150; y += 1) {
      for (let column = x - 15; column < x + 121; column += 1) {
        const referenceX = y >= 141 && column >= x + 5 ? 200 : 248;
        const referenceOffset = (y * options.width + referenceX) * 4;
        options.pixels.copy(options.pixels, (y * options.width + column) * 4, referenceOffset, referenceOffset + 4);
      }
    }
  }
  const optionsOutput = encodeRgbaPng(options);
  const optionsPath = "godot/assets/generated/screens/options.png";
  await writeFile(resolve(projectRoot, optionsPath), optionsOutput);
  generated.push({
    id: "options", sourceId: "options", x: 6, y: 6, width: 900, height: 600,
    output: optionsPath, sha256: sha256(optionsOutput)
  });
  const armorySource = loadedSources.get("armory");
  if (armorySource === undefined) throw new Error("Missing armory UI source");
  for (let category = 0; category < 5; category += 1) {
    const composed = cropRgbaPng(
      armorySource.decoded,
      { x: 2658, y: 5, width: 900, height: 600 }
    );
    blitRgbaPng(
      composed,
      armorySource.decoded,
      { x: category * 900 + 5, y: 168, width: 808, height: 211 },
      47,
      163
    );
    const output = encodeRgbaPng(composed);
    const outputRelative = `godot/assets/generated/screens/armory_${category + 1}.png`;
    const outputPath = resolve(projectRoot, outputRelative);
    await mkdir(dirname(outputPath), { recursive: true });
    await writeFile(outputPath, output);
    generated.push({
      id: `armory_${category + 1}`,
      sourceId: "armory",
      x: 2658,
      y: 5,
      width: 900,
      height: 600,
      boardSourceX: category * 900 + 5,
      boardSourceY: 168,
      boardTargetX: 47,
      boardTargetY: 163,
      output: outputRelative,
      sha256: sha256(output)
    });
  }
  const report = {
    schemaVersion: 2,
    sources: sourceReport,
    pages: generated,
    validation: {
      passed: generated.length === pages.length + 6 && generated.every((page) => page.width === 900 && page.height === 600),
      pageCount: generated.length
    }
  };
  const reportPath = resolve(projectRoot, "godot/data/generated/ui_assets.json");
  await writeFile(reportPath, JSON.stringify(report, null, 2) + "\n", "utf8");
  console.log(JSON.stringify(report, null, 2));
  if (!report.validation.passed) process.exitCode = 1;
}

const isEntryPoint = process.argv[1] !== undefined && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntryPoint) await main();
