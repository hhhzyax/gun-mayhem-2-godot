import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
  compositeRgbaPng,
  cropRgbaPng,
  decodeRgbaPng,
  encodeRgbaPng,
  type RgbaPng
} from "./png.js";

interface MapLayer {
  name: string;
  symbolId: number;
  sourceWidth: number;
  sourceHeight: number;
  stageX: number;
  stageY: number;
  parallax: number;
}

// Stage origins were registered against the root gameplay frame and the
// parent Symbol 1836 display list. XFL layers render bottom to top here.
const layers: MapLayer[] = [
  { name: "scene1", symbolId: 1642, sourceWidth: 1810, sourceHeight: 1147, stageX: 458, stageY: 293, parallax: 0.9 },
  { name: "scene2", symbolId: 1690, sourceWidth: 2127, sourceHeight: 1284, stageX: 597, stageY: 280, parallax: 0.5 },
  { name: "foreground", symbolId: 1835, sourceWidth: 2382, sourceHeight: 1606, stageX: 742, stageY: 257, parallax: 1.0 }
];
const marginX = 300;
const marginY = 200;
const stageWidth = 900;
const stageHeight = 600;

function sha256(bytes: Uint8Array): string {
  return createHash("sha256").update(bytes).digest("hex");
}

function meanAbsoluteError(actual: RgbaPng, expected: RgbaPng): number {
  let sum = 0;
  for (let offset = 0; offset < actual.pixels.length; offset += 4) {
    for (let channel = 0; channel < 3; channel += 1) {
      sum += Math.abs(actual.pixels[offset + channel]! - expected.pixels[offset + channel]!);
    }
  }
  return sum / (actual.width * actual.height * 3);
}

async function main(): Promise<void> {
  const projectRoot = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
  const generated = [];
  const firstFrameLayers: RgbaPng[] = [];
  const finalFrameLayers: RgbaPng[] = [];
  for (let mapId = 1; mapId <= 21; mapId += 1) {
    for (const layer of layers) {
      const sourcePath = resolve(
        projectRoot, "reverse", "raw", "sprites",
        `DefineSprite_${layer.symbolId}`, `${mapId}.png`
      );
      const sourceBytes = await readFile(sourcePath);
      const source = decodeRgbaPng(sourceBytes);
      if (source.width !== layer.sourceWidth || source.height !== layer.sourceHeight) {
        throw new Error(`Unexpected ${layer.name} map ${mapId} dimensions: ${source.width}x${source.height}`);
      }
      if (mapId === 1) firstFrameLayers.push(source);
      if (mapId === 21) finalFrameLayers.push(source);
      const crop = {
        x: layer.stageX - marginX,
        y: layer.stageY - marginY,
        width: stageWidth + marginX * 2,
        height: stageHeight + marginY * 2
      };
      const output = encodeRgbaPng(cropRgbaPng(source, crop));
      const outputPath = `godot/assets/generated/map_layers/${layer.name}/${String(mapId).padStart(2, "0")}.png`;
      const absoluteOutputPath = resolve(projectRoot, outputPath);
      await mkdir(dirname(absoluteOutputPath), { recursive: true });
      await writeFile(absoluteOutputPath, output);
      generated.push({ mapId, layer: layer.name, sourcePath: `reverse/raw/sprites/DefineSprite_${layer.symbolId}/${mapId}.png`, sourceSha256: sha256(sourceBytes), crop, outputPath, outputSha256: sha256(output) });
    }
  }
  const reconstructed: RgbaPng = {
    width: stageWidth,
    height: stageHeight,
    pixels: Buffer.alloc(stageWidth * stageHeight * 4)
  };
  for (let index = 0; index < layers.length; index += 1) {
    compositeRgbaPng(reconstructed, cropRgbaPng(firstFrameLayers[index]!, {
      x: layers[index]!.stageX,
      y: layers[index]!.stageY,
      width: stageWidth,
      height: stageHeight
    }));
  }
  const exactMapScene = decodeRgbaPng(await readFile(resolve(
    projectRoot, "reverse/raw/sprites/DefineSprite_1836/1.png"
  )));
  const exactStage = cropRgbaPng(exactMapScene, {
    x: 822, y: 360, width: stageWidth, height: stageHeight
  });
  const alignmentMae = meanAbsoluteError(reconstructed, exactStage);
  const previewPath = resolve(projectRoot, "reverse/reports/map-scene-01-preview.png");
  await writeFile(previewPath, encodeRgbaPng(reconstructed));
  const finalPreview: RgbaPng = {
    width: stageWidth,
    height: stageHeight,
    pixels: Buffer.alloc(stageWidth * stageHeight * 4)
  };
  for (let index = 0; index < layers.length; index += 1) {
    compositeRgbaPng(finalPreview, cropRgbaPng(finalFrameLayers[index]!, {
      x: layers[index]!.stageX,
      y: layers[index]!.stageY,
      width: stageWidth,
      height: stageHeight
    }));
  }
  await writeFile(
    resolve(projectRoot, "reverse/reports/map-scene-21-preview.png"),
    encodeRgbaPng(finalPreview)
  );
  const report = {
    schemaVersion: 1,
    parentSymbolId: 1836,
    stageWidth,
    stageHeight,
    marginX,
    marginY,
    layers,
    maps: generated,
    validation: {
      passed: generated.length === 63 && alignmentMae < 40,
      outputCount: generated.length,
      expectedOutputCount: 63,
      firstMapMeanAbsoluteError: alignmentMae
    }
  };
  const reportPath = resolve(projectRoot, "godot/data/generated/map_assets.json");
  await writeFile(reportPath, JSON.stringify(report, null, 2) + "\n", "utf8");
  console.log(JSON.stringify(report.validation));
  if (!report.validation.passed) process.exitCode = 1;
}

const isEntryPoint = process.argv[1] !== undefined && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntryPoint) await main();
