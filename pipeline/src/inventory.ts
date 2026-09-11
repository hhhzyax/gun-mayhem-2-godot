import { createHash } from "node:crypto";
import { createReadStream } from "node:fs";
import { mkdir, readFile, readdir, stat, writeFile } from "node:fs/promises";
import { dirname, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { inflateSync } from "node:zlib";

export interface FileRecord {
  id: string;
  path: string;
  bytes: number;
  sha256: string;
}

export interface SwfMetadata {
  signature: string;
  version: number;
  diskBytes: number;
  declaredUncompressedBytes: number;
  stageWidth: number;
  stageHeight: number;
  frameRate: number;
  rootFrameCount: number;
  recursiveTagCount: number;
  actionBlockCount: number;
  tagCounts: Record<string, number>;
}

interface ExportGroup {
  root: string;
  fileCount: number;
  totalBytes: number;
  extensions: Record<string, number>;
  files: FileRecord[];
}

interface ValidationResult {
  passed: boolean;
  checks: Array<{
    name: string;
    passed: boolean;
    expected: number | boolean;
    actual: number | boolean;
  }>;
}

const tagNames: Record<number, string> = {
  0: "End",
  1: "ShowFrame",
  2: "DefineShape",
  6: "DefineBits",
  7: "DefineButton",
  10: "DefineFont",
  11: "DefineText",
  12: "DoAction",
  14: "DefineSound",
  20: "DefineBitsLossless",
  21: "DefineBitsJPEG2",
  22: "DefineShape2",
  32: "DefineShape3",
  33: "DefineText2",
  34: "DefineButton2",
  35: "DefineBitsJPEG3",
  36: "DefineBitsLossless2",
  37: "DefineEditText",
  39: "DefineSprite",
  46: "DefineMorphShape",
  48: "DefineFont2",
  59: "DoInitAction",
  60: "DefineVideoStream",
  61: "VideoFrame",
  69: "FileAttributes",
  74: "CSMTextSettings",
  75: "DefineFont3",
  82: "DoABC",
  83: "DefineShape4",
  84: "DefineMorphShape2",
  87: "DefineBinaryData",
  88: "DefineFontName",
  90: "DefineBitsJPEG4"
};

export function stableId(relativePath: string): string {
  return createHash("sha256")
    .update(relativePath.replaceAll("\\", "/"))
    .digest("hex")
    .slice(0, 16);
}

export function extensionOf(relativePath: string): string {
  const fileName = relativePath.replaceAll("\\", "/").split("/").at(-1) ?? "";
  const dot = fileName.lastIndexOf(".");
  return dot > 0 ? fileName.slice(dot).toLowerCase() : "(none)";
}

async function hashFile(path: string): Promise<string> {
  return await new Promise((resolveHash, reject) => {
    const hash = createHash("sha256");
    const stream = createReadStream(path);
    stream.on("error", reject);
    stream.on("data", (chunk) => hash.update(chunk));
    stream.on("end", () => resolveHash(hash.digest("hex")));
  });
}

async function walkFiles(root: string): Promise<string[]> {
  const found: string[] = [];

  async function visit(directory: string): Promise<void> {
    const entries = await readdir(directory, { withFileTypes: true });
    entries.sort((left, right) => left.name.localeCompare(right.name, "en"));
    for (const entry of entries) {
      const path = resolve(directory, entry.name);
      if (entry.isDirectory()) {
        await visit(path);
      } else if (entry.isFile()) {
        found.push(path);
      }
    }
  }

  await visit(root);
  return found;
}

async function collectExport(projectRoot: string, root: string): Promise<ExportGroup> {
  const absoluteRoot = resolve(projectRoot, root);
  const paths = await walkFiles(absoluteRoot);
  const files: FileRecord[] = [];
  const extensions: Record<string, number> = {};
  let totalBytes = 0;

  for (const absolutePath of paths) {
    const info = await stat(absolutePath);
    const relativePath = relative(projectRoot, absolutePath).split(sep).join("/");
    const extension = extensionOf(relativePath);
    extensions[extension] = (extensions[extension] ?? 0) + 1;
    totalBytes += info.size;
    files.push({
      id: stableId(relativePath),
      path: relativePath,
      bytes: info.size,
      sha256: await hashFile(absolutePath)
    });
  }

  return { root, fileCount: files.length, totalBytes, extensions, files };
}

function readSignedBits(bytes: Uint8Array, bitOffset: number, bitCount: number): number {
  let value = 0;
  for (let index = 0; index < bitCount; index += 1) {
    const absolute = bitOffset + index;
    const bit = (bytes[Math.floor(absolute / 8)]! >> (7 - (absolute % 8))) & 1;
    value = value * 2 + bit;
  }
  const signBit = 2 ** (bitCount - 1);
  return value >= signBit ? value - 2 ** bitCount : value;
}

function parseSwfRect(bytes: Uint8Array): {
  byteLength: number;
  xMin: number;
  xMax: number;
  yMin: number;
  yMax: number;
} {
  const bitBase = 8 * 8;
  let bitCount = 0;
  for (let index = 0; index < 5; index += 1) {
    const absolute = bitBase + index;
    bitCount = bitCount * 2 +
      ((bytes[Math.floor(absolute / 8)]! >> (7 - (absolute % 8))) & 1);
  }
  let cursor = bitBase + 5;
  const values: number[] = [];
  for (let index = 0; index < 4; index += 1) {
    values.push(readSignedBits(bytes, cursor, bitCount));
    cursor += bitCount;
  }
  return {
    byteLength: Math.ceil((5 + 4 * bitCount) / 8),
    xMin: values[0]!,
    xMax: values[1]!,
    yMin: values[2]!,
    yMax: values[3]!
  };
}

export function parseSwf(input: Buffer): SwfMetadata {
  if (input.length < 12) {
    throw new Error("SWF is too short");
  }
  const signature = input.subarray(0, 3).toString("ascii");
  const version = input[3]!;
  const declaredUncompressedBytes = input.readUInt32LE(4);
  let bytes: Buffer;
  if (signature === "FWS") {
    bytes = input;
  } else if (signature === "CWS") {
    bytes = Buffer.concat([input.subarray(0, 8), inflateSync(input.subarray(8))]);
  } else {
    throw new Error("Unsupported SWF signature: " + signature);
  }

  const rect = parseSwfRect(bytes);
  let position = 8 + rect.byteLength;
  const frameRate = bytes[position]! / 256 + bytes[position + 1]!;
  const rootFrameCount = bytes.readUInt16LE(position + 2);
  position += 4;

  const counts = new Map<number, number>();
  let recursiveTagCount = 0;
  let actionBlockCount = 0;

  function parseTagStream(start: number, end: number): void {
    let cursor = start;
    while (cursor + 2 <= end) {
      const header = bytes.readUInt16LE(cursor);
      cursor += 2;
      const code = header >>> 6;
      let length = header & 0x3f;
      if (length === 0x3f) {
        if (cursor + 4 > end) {
          throw new Error("Truncated long tag header");
        }
        length = bytes.readUInt32LE(cursor);
        cursor += 4;
      }
      const payloadEnd = cursor + length;
      if (payloadEnd > end) {
        throw new Error("Tag " + code + " exceeds its containing stream");
      }
      counts.set(code, (counts.get(code) ?? 0) + 1);
      recursiveTagCount += 1;
      if (code === 12 || code === 59) {
        actionBlockCount += 1;
      }
      if (code === 39) {
        if (length < 4) {
          throw new Error("DefineSprite payload is too short");
        }
        parseTagStream(cursor + 4, payloadEnd);
      }
      cursor = payloadEnd;
      if (code === 0) {
        return;
      }
    }
  }

  parseTagStream(position, bytes.length);
  const tagCounts = Object.fromEntries(
    [...counts.entries()]
      .sort(([left], [right]) => left - right)
      .map(([code, count]) => [tagNames[code] ?? "Tag" + code, count])
  );

  return {
    signature,
    version,
    diskBytes: input.length,
    declaredUncompressedBytes,
    stageWidth: (rect.xMax - rect.xMin) / 20,
    stageHeight: (rect.yMax - rect.yMin) / 20,
    frameRate,
    rootFrameCount,
    recursiveTagCount,
    actionBlockCount,
    tagCounts
  };
}

async function main(): Promise<void> {
  const moduleDirectory = dirname(fileURLToPath(import.meta.url));
  const projectRoot = resolve(moduleDirectory, "..", "..");
  const sourcePath = resolve(
    projectRoot,
    "2b81cea0cd08d34bdce51b2e63900118ec18f1e870cce86d479ff3a1046de3b3.swf"
  );
  const sourceBytes = await readFile(sourcePath);
  const metadata = parseSwf(sourceBytes);
  const groups = await Promise.all([
    collectExport(projectRoot, "reverse/raw/scripts-as"),
    collectExport(projectRoot, "reverse/raw/scripts-pcode"),
    collectExport(projectRoot, "reverse/raw/assets"),
    collectExport(projectRoot, "reverse/raw/frames"),
    collectExport(projectRoot, "reverse/raw/sprites"),
    collectExport(projectRoot, "reverse/raw/xfl")
  ]);
  const byRoot = Object.fromEntries(groups.map((group) => [group.root, group]));
  const asCount = byRoot["reverse/raw/scripts-as"]!.extensions[".as"] ?? 0;
  const pcodeCount = byRoot["reverse/raw/scripts-pcode"]!.extensions[".pcode"] ?? 0;
  const frameCount = byRoot["reverse/raw/frames"]!.extensions[".png"] ?? 0;
  const xflCount = byRoot["reverse/raw/xfl"]!.extensions[".xfl"] ?? 0;
  const checks: ValidationResult["checks"] = [
    { name: "stage width", passed: metadata.stageWidth === 900, expected: 900, actual: metadata.stageWidth },
    { name: "stage height", passed: metadata.stageHeight === 600, expected: 600, actual: metadata.stageHeight },
    { name: "frame rate", passed: metadata.frameRate === 35, expected: 35, actual: metadata.frameRate },
    { name: "root frames exported", passed: frameCount === metadata.rootFrameCount, expected: metadata.rootFrameCount, actual: frameCount },
    { name: "AS scripts exported", passed: asCount === metadata.actionBlockCount, expected: metadata.actionBlockCount, actual: asCount },
    { name: "P-code scripts exported", passed: pcodeCount === metadata.actionBlockCount, expected: metadata.actionBlockCount, actual: pcodeCount },
    { name: "XFL marker exported", passed: xflCount === 1, expected: 1, actual: xflCount }
  ];
  const validation: ValidationResult = {
    passed: checks.every((check) => check.passed),
    checks
  };
  const report = {
    schemaVersion: 1,
    game: "Gun Mayhem 2: More Mayhem",
    source: {
      path: relative(projectRoot, sourcePath).split(sep).join("/"),
      sha256: createHash("sha256").update(sourceBytes).digest("hex"),
      ...metadata
    },
    exports: byRoot,
    validation
  };
  const outputPath = resolve(projectRoot, "reverse", "reports", "inventory.json");
  await mkdir(dirname(outputPath), { recursive: true });
  await writeFile(outputPath, JSON.stringify(report, null, 2) + "\n", "utf8");
  const runtimeManifestPath = resolve(
    projectRoot,
    "godot",
    "data",
    "generated",
    "reconstruction_manifest.json"
  );
  const runtimeManifest = {
    schemaVersion: 1,
    game: report.game,
    source: report.source,
    exports: Object.fromEntries(groups.map((group) => [
      group.root,
      {
        fileCount: group.fileCount,
        totalBytes: group.totalBytes,
        extensions: group.extensions
      }
    ])),
    validation
  };
  await mkdir(dirname(runtimeManifestPath), { recursive: true });
  await writeFile(
    runtimeManifestPath,
    JSON.stringify(runtimeManifest, null, 2) + "\n",
    "utf8"
  );
  console.log(JSON.stringify({
    output: relative(projectRoot, outputPath).split(sep).join("/"),
    runtimeManifest: relative(projectRoot, runtimeManifestPath).split(sep).join("/"),
    validation,
    exportCounts: Object.fromEntries(groups.map((group) => [group.root, group.fileCount]))
  }, null, 2));
  if (!validation.passed) {
    process.exitCode = 1;
  }
}

const isEntryPoint = process.argv[1] !== undefined &&
  resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntryPoint) {
  await main();
}
