import assert from "node:assert/strict";
import test from "node:test";
import { cropPng, decodeRgbaPng, encodeRgbaPng } from "./png.js";

test("RGBA PNG round trip and crop preserve exact pixels", () => {
  const pixels = Buffer.from([
    255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255,
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12
  ]);
  const encoded = encodeRgbaPng({ width: 3, height: 2, pixels });
  assert.deepEqual(decodeRgbaPng(encoded), { width: 3, height: 2, pixels });
  const cropped = decodeRgbaPng(cropPng(encoded, { x: 1, y: 0, width: 2, height: 2 }));
  assert.equal(cropped.width, 2);
  assert.equal(cropped.height, 2);
  assert.deepEqual(cropped.pixels, Buffer.from([
    0, 255, 0, 255, 0, 0, 255, 255,
    5, 6, 7, 8, 9, 10, 11, 12
  ]));
});

test("PNG crop rejects rectangles outside the source", () => {
  const encoded = encodeRgbaPng({
    width: 1,
    height: 1,
    pixels: Buffer.from([0, 0, 0, 0])
  });
  assert.throws(
    () => cropPng(encoded, { x: 1, y: 0, width: 1, height: 1 }),
    /outside/
  );
});
