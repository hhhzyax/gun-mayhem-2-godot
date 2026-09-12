import assert from "node:assert/strict";
import test from "node:test";
import {
  campaignMapIds,
  extractFrameText,
  parseChallengeWaves,
  parseChallenges,
  parseMapDropAreas,
  parseMapSpawnAreas,
  parseMapPlatforms,
  parseSurvivalWaves,
  switchCases,
  visibleCustomModes
} from "./content-config.js";

test("visibleCustomModes matches the seven buttons rendered by the original menu", () => {
  assert.deepEqual(visibleCustomModes().map((mode) => mode.id), [1, 3, 5, 2, 4, 10, 11]);
  assert.equal(visibleCustomModes()[5]!.displayName, "枪械游戏反向版");
});

test("switchCases isolates nested case bodies", () => {
  const source = [
    "switch(value)",
    "{",
    " case 1:",
    "   if(ok) { run(); }",
    "   break;",
    " case 2:",
    "   done();",
    "}"
  ].join("\n");
  const cases = switchCases(source, "value");
  assert.match(cases.get(1)!, /run/);
  assert.match(cases.get(2)!, /done/);
});

test("parseMapPlatforms converts Flash twips to rectangle geometry", () => {
  const xml = [
    "<edges>",
    '<Edge edges="! 0 4000| 2000 4000| 2000 4480| 0 4480| 0 4000"/>',
    "</edges>"
  ].join("");
  assert.deepEqual(parseMapPlatforms(xml), [
    { x: 50, y: 212, width: 100, height: 24 }
  ]);
});

test("parseMapDropAreas applies the original ground container offset", () => {
  const xml = [
    '<DOMFrame index="0" duration="2"><DOMSymbolInstance name="cratearea">',
    '<matrix><Matrix tx="-23.9" a="1.62"/></matrix>',
    '</DOMSymbolInstance></DOMFrame>',
    '<DOMFrame index="2"><DOMSymbolInstance name="cratearea">',
    '<matrix><Matrix tx="8.1" a="1.55"/></matrix>',
    '</DOMSymbolInstance></DOMFrame>'
  ].join("");
  assert.deepEqual(parseMapDropAreas(xml, 66, 500), [
    { mapId: 1, x: 42.1, width: 810 },
    { mapId: 2, x: 42.1, width: 810 },
    { mapId: 3, x: 74.1, width: 775 }
  ]);
  assert.deepEqual(parseMapSpawnAreas(xml.replaceAll("cratearea", "spawnarea"), 66, 500), [
    { mapId: 1, x: 42.1, width: 810 },
    { mapId: 2, x: 42.1, width: 810 },
    { mapId: 3, x: 74.1, width: 775 }
  ]);
});

test("parseSurvivalWaves keeps enemy loadouts and multipliers", () => {
  const source = [
    "switch(wave)",
    "{",
    " case 1:",
    "   playermulti = 0.6;",
    '   newmc = _root.attachMovie("playerAI","zombie1",10001);',
    "   newmc.defaultgun = 71;",
    '   newmc.displayname = "SMG Bot";',
    "   newmc.damagemulti = 1.4;",
    "   break;",
    " case 2:",
    "   playermulti = 0.7;",
    '   newmc = _root.attachMovie("playerAI","zombie1",10001);',
    "   newmc.defaultgun = 84;",
    '   newmc.displayname = "Shotgun Bot";',
    "   newmc.damagemulti = 1.2;",
    "}"
  ].join("\n");
  const waves = parseSurvivalWaves(source);
  assert.equal(waves.length, 2);
  assert.deepEqual(waves[0], {
    id: 1,
    playerMultiplier: 0.6,
    enemies: [{ name: "SMG Bot", weaponId: 71, damageMultiplier: 1.4 }]
  });
});

test("parseChallengeWaves groups target coordinates by timeline frame", () => {
  const xml = [
    "<DOMLayer><frames>",
    '<DOMFrame index="0"><DOMSymbolInstance libraryItemName="Symbol 1869">',
    '<matrix><Matrix tx="10.5" ty="20"/></matrix></DOMSymbolInstance></DOMFrame>',
    '<DOMFrame index="3"><DOMSymbolInstance libraryItemName="Symbol 1869">',
    '<matrix><Matrix tx="30" ty="40.25"/></matrix></DOMSymbolInstance></DOMFrame>',
    "</frames></DOMLayer>",
    "<DOMLayer><frames>",
    '<DOMFrame index="0"><DOMSymbolInstance libraryItemName="Symbol 1869">',
    '<matrix><Matrix tx="50" ty="60"/></matrix></DOMSymbolInstance></DOMFrame>',
    "</frames></DOMLayer>"
  ].join("");
  assert.deepEqual(parseChallengeWaves(xml), [
    [{ x: 10.5, y: 20 }, { x: 50, y: 60 }],
    [{ x: 30, y: 40.25 }]
  ]);
});

test("campaignMapIds preserves mission order", () => {
  const source = [
    "switch(temp)",
    "{",
    " case 1: mapdisplay.gotoAndStop(5); break;",
    " case 2: mapdisplay.gotoAndStop(9); break;",
    ...Array.from(
      { length: 14 },
      (_unused, index) =>
        " case " +
        (index + 3) +
        ": mapdisplay.gotoAndStop(" +
        (index + 1) +
        "); break;"
    ),
    "}"
  ].join("\n");
  const maps = campaignMapIds(source);
  assert.equal(maps.length, 16);
  assert.deepEqual(maps.slice(0, 3), [5, 9, 1]);
});

test("extractFrameText reads one complete XFL text layer", () => {
  const xml = [
    "<DOMLayer><frames>",
    '<DOMFrame index="0"><characters>One</characters></DOMFrame>',
    '<DOMFrame index="1"><characters>Two&#13;Lines</characters></DOMFrame>',
    "</frames></DOMLayer>"
  ].join("");
  assert.deepEqual(extractFrameText(xml, 2), ["One", "Two\nLines"]);
});

test("parseChallenges applies the original forced weak pistol rule", () => {
  const root = [
    "switch(challengenumber)",
    "{",
    " case 1: mapnumber = 7; p1gun = 4; break;",
    " case 2: mapnumber = 1; p1gun = 12; break;",
    ...Array.from(
      { length: 5 },
      (_unused, index) =>
        " case " + (index + 3) + ": mapnumber = " + (index + 2) + "; p1gun = 13; break;"
    ),
    "}"
  ].join("\n");
  const menu = Array.from(
    { length: 7 },
    (_unused, index) =>
      [37, 30, 23]
        .map(
          (seconds) =>
            "challenge[" + index + "][1] <= " + seconds * 1000
        )
        .join("\n")
  ).join("\n");
  const challenges = parseChallenges(root, menu);
  assert.equal(challenges[0]!.weaponId, 4);
  assert.equal(challenges[1]!.weaponId, 8);
  assert.equal(challenges[5]!.infiniteOffhand, true);
});
