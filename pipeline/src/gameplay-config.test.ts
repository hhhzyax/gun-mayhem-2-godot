import assert from "node:assert/strict";
import test from "node:test";
import {
  parsePhysics,
  parseDefaultControls,
  parsePerkDefinitions,
  parseWeaponMap,
  parseWeaponReload,
  parseWeaponScript,
  parseWeaponSounds,
  weaponCategory
} from "./gameplay-config.js";

test("parseWeaponReload recovers the pistol timeline reset", () => {
  assert.deepEqual(parseWeaponReload([
    { frame: 2, source: "stop();" },
    { frame: 60, source: "gotoAndPlay(2);\n_parent._parent.bullets = 9;" }
  ]), {
    reloadFrames: 50,
    reloadMagazineSize: 9
  });
  assert.equal(parseWeaponReload([{ frame: 8, source: "gotoAndPlay(2);" }]), null);
});

test("parsePerkDefinitions keeps display-frame order", () => {
  assert.deepEqual(parsePerkDefinitions([
    'stop();\nid = "我不需要特殊技能";',
    'id = "重量将不影响移动速度";'
  ]), [
    { id: 1, description: "我不需要特殊技能" },
    { id: 2, description: "重量将不影响移动速度" }
  ]);
});

test("parseDefaultControls restores all four six-key layouts", () => {
  const source = [
    [38, 37, 40, 39, 90, 88],
    [87, 65, 83, 68, 84, 89],
    [111, 103, 104, 105, 106, 109],
    [101, 97, 98, 99, 96, 110]
  ].flatMap((row, player) => row.map((key, action) =>
    `savedata2.data.controlarray[${player}][${action}] = ${key};`
  )).join("\n");
  assert.deepEqual(parseDefaultControls(source), [
    [38, 37, 40, 39, 90, 88],
    [87, 65, 83, 68, 84, 89],
    [111, 103, 104, 105, 106, 109],
    [101, 97, 98, 99, 96, 110]
  ]);
});

test("parseWeaponSounds preserves the original 1-based weapon mapping", () => {
  const source = [
    "function gunsound(wepnum)",
    "{ switch(wepnum) {",
    'case 1: _root.playsound("pistol3.wav"); break;',
    'case 2: _root.playsound("rifle1.wav"); break;',
    "} }",
    "function dropsound() {}"
  ].join("\n");
  assert.deepEqual([...parseWeaponSounds(source)], [
    [1, "pistol3.wav"],
    [2, "rifle1.wav"]
  ]);
});

test("parseWeaponScript tags the two hard-coded special projectiles", () => {
  const source = [
    'Name = "SPECIAL";',
    "_parent._parent.rof = 2;",
    "_parent._parent.firepower = 20;",
    "_parent._parent.recoil = 1;",
    "_parent._parent.blowback = 1;",
    "_parent._parent.bullets = 5;",
    "_parent._parent.idlerotate = 1;",
    "_parent._parent.pushback = 0;"
  ].join("\n");
  assert.equal(parseWeaponScript({ id: 9, symbol: "gun_instagib" }, 1, source).projectileType, "instagib");
  assert.equal(parseWeaponScript({ id: 55, symbol: "gun_mini" }, 2, source).projectileType, "minigun");
});

test("parseWeaponMap keeps the original numeric order", () => {
  const source = [
    "case 1:",
    '  hand1.attachMovie("gun_m1911","gun",1);',
    "  break;",
    "case 2:",
    '  hand1.attachMovie("gun_deagle","gun",1);'
  ].join("\n");
  assert.deepEqual(parseWeaponMap(source), [
    { id: 1, symbol: "gun_m1911" },
    { id: 2, symbol: "gun_deagle" }
  ]);
});

test("parseWeaponScript uses the first base magazine assignment", () => {
  const source = [
    "shootx = 25;",
    "shooty = 2;",
    "handx = 30;",
    "handy = -5;",
    "shellX = 25;",
    "flashX = 45;",
    'Name = "COOL PISTOL";',
    "_parent._parent.rof = 10;",
    "_parent._parent.firepower = 20;",
    "_parent._parent.recoil = 1;",
    "_parent._parent.blowback = 30;",
    "_parent._parent.bullets = 9;",
    "_parent._parent.bullets = 9999;",
    "_parent._parent.idlerotate = 40;",
    "_parent._parent.pushback = 0;",
    "_parent._parent.weight = 1;"
  ].join("\n");
  const parsed = parseWeaponScript(
    { id: 1, symbol: "gun_m1911" },
    373,
    source
  );
  assert.equal(parsed.magazineSize, 9);
  assert.equal(parsed.firepower, 20);
  assert.equal(parsed.displayName, "COOL PISTOL");
  assert.equal(parsed.pelletCount, 1);
  assert.equal(
    parsed.assetPath,
    "res://assets/generated/weapons/01_gun_m1911.png"
  );
});

test("parsePhysics maps original Flash names to runtime names", () => {
  const parsed = parsePhysics(
    "gravity = 0.88;\nfriction = 0.93;\nairfriction = 0.88;\n" +
      "speed = 0.7;\npower = 13.5;\n"
  );
  assert.deepEqual(parsed, {
    gravity: 0.88,
    groundFriction: 0.93,
    airFriction: 0.88,
    acceleration: 0.7,
    jumpPower: 13.5
  });
});

test("weapon categories cover all original id bands", () => {
  assert.equal(weaponCategory(1), "pistol");
  assert.equal(weaponCategory(10), "rifle");
  assert.equal(weaponCategory(19), "smg");
  assert.equal(weaponCategory(33), "sniper");
  assert.equal(weaponCategory(44), "shotgun");
  assert.equal(weaponCategory(55), "automatic");
  assert.equal(weaponCategory(67), "challenge");
});
