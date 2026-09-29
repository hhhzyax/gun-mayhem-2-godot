import { deflateSync, inflateSync } from "node:zlib";

export interface RgbaPng {
  width: number;
  height: number;
  pixels: Buffer;
}

export interface CropRectangle {
  x: number;
  y: number;
  width: number;
  height: number;
}

const signature = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

function paeth(left: number, up: number, upperLeft: number): number {
  const estimate = left + up - upperLeft;
  const leftDistance = Math.abs(estimate - left);
  const upDistance = Math.abs(estimate - up);
  const upperLeftDistance = Math.abs(estimate - upperLeft);
  if (leftDistance <= upDistance && leftDistance <= upperLeftDistance) return left;
  return upDistance <= upperLeftDistance ? up : upperLeft;
}

export function decodeRgbaPng(input: Uint8Array): RgbaPng {
  const data = Buffer.from(input);
  if (data.length < signature.length || !data.subarray(0, 8).equals(signature)) {
    throw new Error("Invalid PNG signature");
  }
  let width = 0;
  let height = 0;
  const compressed: Buffer[] = [];
  for (let offset = 8; offset + 12 <= data.length;) {
    const length = data.readUInt32BE(offset);
    const end = offset + 12 + length;
    if (end > data.length) throw new Error("Truncated PNG chunk");
    const type = data.toString("ascii", offset + 4, offset + 8);
    const payload = data.subarray(offset + 8, offset + 8 + length);
    if (type === "IHDR") {
      width = payload.readUInt32BE(0);
      height = payload.readUInt32BE(4);
      if (
        payload[8] !== 8 ||
        payload[9] !== 6 ||
        payload[10] !== 0 ||
        payload[11] !== 0 ||
        payload[12] !== 0
      ) {
        throw new Error("Only non-interlaced 8-bit RGBA PNG files are supported");
      }
    } else if (type === "IDAT") {
      compressed.push(payload);
    } else if (type === "IEND") {
      break;
    }
    offset = end;
  }
  if (width <= 0 || height <= 0 || compressed.length === 0) {
    throw new Error("PNG is missing IHDR or IDAT data");
  }
  const bytesPerPixel = 4;
  const stride = width * bytesPerPixel;
  const filtered = inflateSync(Buffer.concat(compressed));
  if (filtered.length !== (stride + 1) * height) {
    throw new Error("Unexpected decompressed PNG size");
  }
  const pixels = Buffer.alloc(stride * height);
  let sourceOffset = 0;
  for (let y = 0; y < height; y += 1) {
    const filter = filtered[sourceOffset++]!;
    const rowOffset = y * stride;
    const previousRowOffset = rowOffset - stride;
    for (let x = 0; x < stride; x += 1) {
      const raw = filtered[sourceOffset++]!;
      const left = x >= bytesPerPixel ? pixels[rowOffset + x - bytesPerPixel]! : 0;
      const up = y > 0 ? pixels[previousRowOffset + x]! : 0;
      const upperLeft = y > 0 && x >= bytesPerPixel
        ? pixels[previousRowOffset + x - bytesPerPixel]!
        : 0;
      let value = raw;
      if (filter === 1) value += left;
      else if (filter === 2) value += up;
      else if (filter === 3) value += Math.floor((left + up) / 2);
      else if (filter === 4) value += paeth(left, up, upperLeft);
      else if (filter !== 0) throw new Error("Unsupported PNG filter: " + filter);
      pixels[rowOffset + x] = value & 0xff;
    }
  }
  return { width, height, pixels };
}

function crc32(data: Uint8Array): number {
  let crc = 0xffffffff;
  for (const byte of data) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit += 1) {
      crc = (crc >>> 1) ^ (0xedb88320 & -(crc & 1));
    }
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function pngChunk(type: string, payload: Uint8Array): Buffer {
  const typeBytes = Buffer.from(type, "ascii");
  const body = Buffer.concat([typeBytes, Buffer.from(payload)]);
  const chunk = Buffer.alloc(12 + payload.length);
  chunk.writeUInt32BE(payload.length, 0);
  body.copy(chunk, 4);
  chunk.writeUInt32BE(crc32(body), chunk.length - 4);
  return chunk;
}

export function encodeRgbaPng(image: RgbaPng): Buffer {
  const { width, height, pixels } = image;
  const stride = width * 4;
  if (width <= 0 || height <= 0 || pixels.length !== stride * height) {
    throw new Error("Invalid RGBA image dimensions");
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header[8] = 8;
  header[9] = 6;
  const rows = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y += 1) {
    const outputOffset = y * (stride + 1);
    rows[outputOffset] = 0;
    pixels.copy(rows, outputOffset + 1, y * stride, (y + 1) * stride);
  }
  return Buffer.concat([
    signature,
    pngChunk("IHDR", header),
    pngChunk("IDAT", deflateSync(rows, { level: 9 })),
    pngChunk("IEND", Buffer.alloc(0))
  ]);
}

export function cropRgbaPng(image: RgbaPng, rectangle: CropRectangle): RgbaPng {
  const { x, y, width, height } = rectangle;
  if (
    x < 0 || y < 0 || width <= 0 || height <= 0 ||
    x + width > image.width || y + height > image.height
  ) {
    throw new Error("Crop rectangle lies outside the PNG");
  }
  const pixels = Buffer.alloc(width * height * 4);
  for (let row = 0; row < height; row += 1) {
    const sourceStart = ((y + row) * image.width + x) * 4;
    const targetStart = row * width * 4;
    image.pixels.copy(pixels, targetStart, sourceStart, sourceStart + width * 4);
  }
  return { width, height, pixels };
}

export function blitRgbaPng(
  destination: RgbaPng,
  source: RgbaPng,
  sourceRectangle: CropRectangle,
  targetX: number,
  targetY: number
): void {
  const { x, y, width, height } = sourceRectangle;
  if (
    x < 0 || y < 0 || width <= 0 || height <= 0 ||
    x + width > source.width || y + height > source.height ||
    targetX < 0 || targetY < 0 ||
    targetX + width > destination.width || targetY + height > destination.height
  ) {
    throw new Error("PNG blit rectangle is outside the source or destination");
  }
  for (let row = 0; row < height; row += 1) {
    const sourceStart = ((y + row) * source.width + x) * 4;
    const targetStart = ((targetY + row) * destination.width + targetX) * 4;
    source.pixels.copy(
      destination.pixels,
      targetStart,
      sourceStart,
      sourceStart + width * 4
    );
  }
}

export function compositeRgbaPng(destination: RgbaPng, source: RgbaPng): void {
  if (destination.width !== source.width || destination.height !== source.height) {
    throw new Error("PNG composite dimensions do not match");
  }
  for (let offset = 0; offset < destination.pixels.length; offset += 4) {
    const sourceAlpha = source.pixels[offset + 3]! / 255;
    if (sourceAlpha === 0) continue;
    const destinationAlpha = destination.pixels[offset + 3]! / 255;
    const outputAlpha = sourceAlpha + destinationAlpha * (1 - sourceAlpha);
    for (let channel = 0; channel < 3; channel += 1) {
      destination.pixels[offset + channel] = Math.round(
        (source.pixels[offset + channel]! * sourceAlpha +
          destination.pixels[offset + channel]! * destinationAlpha * (1 - sourceAlpha)) /
          outputAlpha
      );
    }
    destination.pixels[offset + 3] = Math.round(outputAlpha * 255);
  }
}

export function cropPng(input: Uint8Array, rectangle: CropRectangle): Buffer {
  return encodeRgbaPng(cropRgbaPng(decodeRgbaPng(input), rectangle));
}
