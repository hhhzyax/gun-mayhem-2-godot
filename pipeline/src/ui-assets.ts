import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { cropPng, decodeRgbaPng, type CropRectangle } from "./png.js";

interface UiPage extends CropRectangle {
  id: string;
  output: string;
}

const sourceRelative = "reverse/raw/sprites/DefineSprite_1574/1.png";
const pages: UiPage[] = [
  { id: "custom_mode", x: 824, y: 743, width: 900, height: 600, output: "godot/assets/generated/screens/custom_game.png" },
  { id: "custom_map", x: 1724, y: 743, width: 900, height: 600, output: "godot/assets/generated/screens/custom_map.png" },
  { id: "player_setup", x: 2624, y: 743, width: 900, height: 600, output: "godot/assets/generated/screens/player_setup.png" }
];

function sha256(data: Uint8Array): string {
  return createHash("sha256").update(data).digest("hex");
}

async function main(): Promise<void> {
  const moduleDirectory = dirname(fileURLToPath(import.meta.url));
  const projectRoot = resolve(moduleDirectory, "..", "..");
  const sourcePath = resolve(projectRoot, sourceRelative);
  const source = await readFile(sourcePath);
  const decoded = decodeRgbaPng(source);
  if (decoded.width !== 5046 || decoded.height !== 1493) {
    throw new Error(`Unexpected custom menu sprite size: ${decoded.width}x${decoded.height}`);
  }
  const generated = [];
  for (const page of pages) {
    const output = cropPng(source, page);
    const outputPath = resolve(projectRoot, page.output);
    await mkdir(dirname(outputPath), { recursive: true });
    await writeFile(outputPath, output);
    generated.push({ ...page, sha256: sha256(output) });
  }
  const report = {
    schemaVersion: 1,
    source: {
      path: sourceRelative,
      symbolId: 1574,
      width: decoded.width,
      height: decoded.height,
      sha256: sha256(source)
    },
    pages: generated,
    validation: {
      passed: generated.length === 3 && generated.every((page) => page.width === 900 && page.height === 600),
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
