import assert from "node:assert/strict";
import test from "node:test";
import { extensionOf, parseSwf, stableId } from "./inventory.js";

test("stableId normalizes Windows path separators", () => {
  assert.equal(stableId("a\\b\\c.png"), stableId("a/b/c.png"));
  assert.equal(stableId("a/b/c.png").length, 16);
});

test("extensionOf returns normalized extensions", () => {
  assert.equal(extensionOf("Folder/Image.PNG"), ".png");
  assert.equal(extensionOf("Folder/no-extension"), "(none)");
});

test("parseSwf rejects non-SWF input", () => {
  assert.throws(() => parseSwf(Buffer.alloc(12)), /Unsupported SWF signature/);
});
