import assert from 'node:assert/strict';
import test from 'node:test';
import {
  buildScreenDetectAliasPayload,
  buildScreenDetectIconPayload,
  decodeWeaponIconHex,
  DEFAULT_SCREEN_DETECT_REGION,
  formatRegionPercent,
  matchIconToPresetIndex,
  matchOcrTextToPresetIndex,
  normalizeOcrSkeleton,
  normalizeOcrToken,
  normalizeScreenDetectRegion,
} from './screenDetect';
import { WEAPON_ICON_H, WEAPON_ICON_TEMPLATES, WEAPON_ICON_W } from './weaponIcons';
import { DEFAULT_KEYBINDS, generateWindowsBatScript } from './mapping';
import { getDefaultPresets } from './presets';

test('normalizeScreenDetectRegion clamps invalid and out-of-bounds values', () => {
  assert.deepEqual(normalizeScreenDetectRegion(undefined), DEFAULT_SCREEN_DETECT_REGION);
  assert.deepEqual(normalizeScreenDetectRegion({ x: 0.9, y: 0.9, w: 0.5, h: 0.4 }), {
    x: 0.5,
    y: 0.6,
    w: 0.5,
    h: 0.4,
  });
  assert.deepEqual(normalizeScreenDetectRegion({ x: -1, y: -2, w: 0.01, h: 0.01 }), {
    x: 0,
    y: 0,
    w: 0.05,
    h: 0.05,
  });
  assert.equal(formatRegionPercent(DEFAULT_SCREEN_DETECT_REGION), '78%, 54% (22×36%)');
});

test('all 22 weapon silhouette icons uniquely associate and self-match (normal and mirrored)', () => {
  const presets = getDefaultPresets();
  const payload = buildScreenDetectIconPayload(presets);
  assert.equal(payload.length, 22, 'Every preset must have an associated weapon icon');

  const seenIndices = new Set<number>();
  for (const entry of payload) {
    assert.ok(!seenIndices.has(entry.idx), `Duplicate preset index ${entry.idx}`);
    seenIndices.add(entry.idx);
    const bits = decodeWeaponIconHex(entry.hex);
    assert.equal(bits.length, WEAPON_ICON_W * WEAPON_ICON_H);
    const direct = matchIconToPresetIndex(bits, entry.aspect, presets);
    assert.ok(direct, `Direct match failed for ${entry.name}`);
    assert.equal(direct.index, entry.idx, `Direct match wrong for ${entry.name}`);
    assert.ok(direct.score > 0.999);

    // Horizontally mirrored icon (left-facing HUD) must also match identically
    const mirrored = new Uint8Array(bits.length);
    for (let y = 0; y < WEAPON_ICON_H; y++) {
      for (let x = 0; x < WEAPON_ICON_W; x++) {
        mirrored[y * WEAPON_ICON_W + x] = bits[y * WEAPON_ICON_W + (WEAPON_ICON_W - 1 - x)];
      }
    }
    const mirMatch = matchIconToPresetIndex(mirrored, entry.aspect, presets);
    assert.ok(mirMatch, `Mirrored match failed for ${entry.name}`);
    assert.equal(mirMatch.index, entry.idx, `Mirrored match wrong for ${entry.name}`);
    assert.ok(mirMatch.score > 0.999);
  }
  assert.equal(WEAPON_ICON_TEMPLATES.length, 22);
});

test('matchOcrTextToPresetIndex accurately detects all 22 weapons and HUD aliases', () => {
  const presets = getDefaultPresets();
  const cases: Array<[string, string]> = [
    ['M4A4', 'M4A4'],
    ['3\nM4A4\n30 / 90', 'M4A4'],
    ['AK-47', 'AK-47'],
    ['AK47', 'AK-47'],
    ['M4A1-S', 'M4A1-S'],
    ['M4A1', 'M4A1-S'],
    ['FAMAS', 'FAMAS'],
    ['GALIL AR', 'Galil AR'],
    ['Galil', 'Galil AR'],
    ['AUG', 'AUG'],
    ['SG 553', 'SG 553'],
    ['M249', 'M249'],
    ['PP-Bizon', 'PP-Bizon'],
    ['P90', 'P90'],
    ['MP7', 'MP7'],
    ['MP9', 'MP9'],
    ['UMP-45', 'UMP-45'],
    ['MAC-10', 'MAC-10'],
    ['Desert Eagle', 'Desert Eagle'],
    ['DEAGLE', 'Desert Eagle'],
    ['Glock-18', 'Glock-18'],
    ['USP-S', 'USP-S'],
    ['P250', 'P250'],
    ['Five-SeveN', 'Five-SeveN'],
    ['Tec-9', 'Tec-9'],
    ['CZ75-Auto', 'CZ75-Auto'],
    ['Dual Berettas', 'Dual Berettas'],
  ];

  for (const [ocr, expectedName] of cases) {
    const match = matchOcrTextToPresetIndex(ocr, presets);
    assert.ok(match, `Expected match for OCR text "${ocr}"`);
    assert.equal(presets[match.index].name, expectedName, `OCR "${ocr}" matched wrong preset`);
  }
});

test('matchOcrTextToPresetIndex handles OCR lookalikes and rejects HUD noise', () => {
  const presets = getDefaultPresets();
  assert.equal(normalizeOcrToken('M4A1-S '), 'M4A1S');
  assert.equal(normalizeOcrSkeleton('P25O'), 'P250');

  const skelP250 = matchOcrTextToPresetIndex('P25O', presets);
  assert.ok(skelP250);
  assert.equal(presets[skelP250.index].name, 'P250');

  const skelM4a1s = matchOcrTextToPresetIndex('M4A1-5', presets);
  assert.ok(skelM4a1s);
  assert.equal(presets[skelM4a1s.index].name, 'M4A1-S');

  assert.equal(matchOcrTextToPresetIndex('1\n2\n3\n30 / 90', presets), null);
  assert.equal(matchOcrTextToPresetIndex('100 CT', presets), null);
  assert.equal(matchOcrTextToPresetIndex('', presets), null);

  const customPresets = [...presets, { id: 'preset_custom_1', name: 'SCAR-20' }];
  const customMatch = matchOcrTextToPresetIndex('SCAR-20', customPresets);
  assert.ok(customMatch);
  assert.equal(customPresets[customMatch.index].name, 'SCAR-20');

  // AK-47 & Tec-9 OCR lookalikes over textured walls must resolve cleanly with no collisions
  for (const noisyAk of ['AK-4T', 'AX-47', '4K-47', 'AK41', 'AK4I', 'AK4L']) {
    const m = matchOcrTextToPresetIndex(noisyAk, presets);
    assert.ok(m, `Expected AK-47 match for OCR "${noisyAk}"`);
    assert.equal(presets[m.index].name, 'AK-47', `Wrong match for "${noisyAk}"`);
  }
  for (const noisyTec of ['TFC-9', 'TEG-9', 'TEC6']) {
    const m = matchOcrTextToPresetIndex(noisyTec, presets);
    assert.ok(m, `Expected Tec-9 match for OCR "${noisyTec}"`);
    assert.equal(presets[m.index].name, 'Tec-9', `Wrong match for "${noisyTec}"`);
  }

  // Spelling-first fuzzy matching (1 typo for 4-6 chars, 2 typos for 7+ chars)
  const fuzzyCases: Array<[string, string]> = [
    ['M4AT-S', 'M4A1-S'],
    ['M4AI-S', 'M4A1-S'],
    ['FANAS', 'FAMAS'],
    ['PP-Bison', 'PP-Bizon'],
    ['Deser1 Eag1e', 'Desert Eagle'],
    ['Dua1 Beretta', 'Dual Berettas'],
    ['CZ75-Aut', 'CZ75-Auto'],
    ['G1ock-1B', 'Glock-18'],
    ['USP-5', 'USP-S'],
    ['Tcc-9', 'Tec-9'],
    ['M444', 'M4A4'],
    ['3\nAK-47\n28 / 90', 'AK-47'],
    ['2\nGalil AR\n35 / 90', 'Galil AR'],
    ['1\nSG 553\n30 / 90', 'SG 553'],
  ];
  for (const [ocr, expectedName] of fuzzyCases) {
    const m = matchOcrTextToPresetIndex(ocr, presets);
    assert.ok(m, `Expected fuzzy spelling match for "${ocr}"`);
    assert.equal(presets[m.index].name, expectedName, `Wrong fuzzy match for "${ocr}"`);
  }

  // Wall/UI words must never falsely match any weapon
  for (const junk of ['RECO', 'SHOVA', 'DUMN', 'RECOIL CROSSHAIR', 'SHOW IMPACTS', 'DUMMY TARGET']) {
    assert.equal(matchOcrTextToPresetIndex(junk, presets), null, `Junk "${junk}" must not match`);
  }
});

test('generateWindowsBatScript embeds key-gated in-hand icon detector (22 icons) + OCR fallback', () => {
  const presets = getDefaultPresets();
  const customRegion = { x: 0.72, y: 0.58, w: 0.25, h: 0.30 };
  const bat = generateWindowsBatScript(
    presets,
    presets[0].id,
    226.464,
    undefined,
    { ...DEFAULT_KEYBINDS, detectPreset: 'KeyV' },
    undefined,
    customRegion,
  );

  // Strictly CRLF
  assert.equal(/(?<!\r)\n/.test(bat), false, '.bat output must use CRLF line endings');
  assert.equal(DEFAULT_KEYBINDS.detectPreset, 'F8');
  // Remapped KeyV (VK 86) edge-triggered guard (runs only when key is pressed)
  assert.ok(bat.includes('$detKey = (-not $radialOpen) -and ($p.vk -ne 86) -and [VectorMapWin32]::IsDown(86)'));
  assert.ok(bat.includes('if ($detKey -and -not $prevDetect)'));
  assert.ok(bat.includes('ScoreLabelBand('));
  assert.ok(bat.includes('FindActiveLabelRect('));
  assert.ok(bat.includes('CaptureLabelBandPng('));
  assert.ok(bat.includes('CaptureRegionPngMode('));
  assert.ok(bat.includes('VectorMap_DetectLog.txt'));
  assert.ok(bat.includes('DetectInHandIcon('));
  assert.ok(bat.includes('double labelBoost = hasLabel == 1'));
  assert.ok(bat.includes('Invoke-ScreenPresetDetect'));
  assert.ok(bat.includes('Calibrate-ScreenDetectRegion'));
  assert.ok(bat.includes('Screen detect : V'));
  assert.ok(bat.includes('VectorMap_ScreenRegion.txt'));
  assert.ok(bat.includes('$detectDefaultRegion = @{ x = 0.72; y = 0.58; w = 0.25; h = 0.3 }'));

  // Embedded alias JSON matches pure builder
  const aliasesLine = bat.match(/\$detectAliasesJson = '([^']*)'/);
  assert.ok(aliasesLine, 'Missing $detectAliasesJson');
  assert.deepEqual(
    JSON.parse(aliasesLine[1].replace(/''/g, "'")),
    buildScreenDetectAliasPayload(presets),
  );

  // Embedded 22-weapon silhouette JSON matches pure builder
  const iconsLine = bat.match(/\$detectIconsJson = '([^']*)'/);
  assert.ok(iconsLine, 'Missing $detectIconsJson');
  const parsedIcons = JSON.parse(iconsLine[1].replace(/''/g, "'"));
  assert.equal(parsedIcons.length, 22);
  assert.deepEqual(parsedIcons, buildScreenDetectIconPayload(presets));

  // Preserves exact 3 ExitRadialMode() calls and 3 C# Add-Type blocks
  assert.equal((bat.match(/\[VectorMapWin32\]::ExitRadialMode\(\)/g) ?? []).length, 3);
  assert.equal((bat.match(/Add-Type[^\r\n]*-TypeDefinition/g) ?? []).length, 3);

  assert.ok(bat.includes('if (chosenHasLabel == 1 && hasLabel == 0) continue;'));
  assert.ok(bat.includes('if ($found -lt 0 -and $hasLabel -eq 0 -and $iconIdx -ge 0'));
  // Multi-weapon active slot switching safeguards (AK-47 + Tec-9 over bright walls)
  assert.ok(bat.includes('if (neutralBright > (int)(w * 0.68))'));
  assert.ok(bat.includes('if (searchY1 > nextBandLimit) searchY1 = nextBandLimit;'));
  assert.ok(bat.includes('double labelBoost = hasLabel == 1 ? 1000.0 : 0.0;'));
  assert.ok(bat.includes('if ($ip.Length -ge 7) { $candRectsStr = $ip[6] }'));
  assert.ok(bat.includes('("ocr_c{0}l{1}" -f $ri, $lmode)'));
  // Spelling-first fuzzy matching & exception-safe WinRT OCR
  assert.ok(bat.includes('function Get-EditDistance([string]$a, [string]$b, [int]$maxDist = 2)'));
  assert.ok(bat.includes('$nameBonus = if ($tok -eq $presetNorm) { 50 } else { 0 }'));
  assert.ok(bat.includes('double scale = Math.Min(2.0, Math.Min(1600.0 / Math.Max(1, w), 1200.0 / Math.Max(1, h)));'));
  // DPI-aware physical capture, black-frame diagnostic, 4x white-bordered labels & empty-box rescue
  assert.ok(bat.includes('[VectorMapWin32]::EnableDpiAware()'));
  assert.ok(bat.includes('public static string GetFrameStats(int x, int y, int w, int h)'));
  assert.ok(bat.includes('Black frame (use Borderless)'));
  assert.ok(bat.includes('int targetScale = (cw <= 220 && ch <= 48) ? 4 : 3;'));
  assert.ok(bat.includes("tag = 'hud'"));
  // Partial Desert Eagle OCR read ("Eagle") over bright concrete still resolves to Desert Eagle
  const eagleMatch = matchOcrTextToPresetIndex('Eagle', presets);
  assert.ok(eagleMatch);
  assert.equal(presets[eagleMatch.index].name, 'Desert Eagle');

  // Regression: Find-PresetFromOcrText must never update $bestIdx when $sc is -1
  // (otherwise non-matching OCR text falls through to the longest token: DUALBERETTAS)
  assert.ok(
    bat.includes('if ($sc -ge 0 -and ($sc -gt $bestScore -or ($sc -eq $bestScore -and $tok.Length -gt $bestLen)))'),
    'Find-PresetFromOcrText must guard candidate updates with $sc -ge 0',
  );

  // C# 5 safety & brace balance inside VectorMapScreenDetect
  const csBlock = bat.slice(
    bat.indexOf('public static class VectorMapScreenDetect'),
    bat.indexOf('$script:screenDetectClassReady = $true', bat.indexOf('public static class VectorMapScreenDetect')),
  );
  assert.ok(csBlock.length > 500);
  assert.equal(csBlock.includes('$"'), false, 'C# 5 block must not use string interpolation');
  assert.equal(csBlock.includes('?.'), false, 'C# 5 block must not use null-conditional');
  assert.equal(csBlock.includes('out var '), false, 'C# 5 block must not use out var');
  const openBraces = (csBlock.match(/\{/g) ?? []).length;
  const closeBraces = (csBlock.match(/\}/g) ?? []).length;
  assert.equal(openBraces, closeBraces, 'C# VectorMapScreenDetect braces must be balanced');
});

test('generateWindowsBatScript embeds background auto-switch with live toggle key and silent polling safeguards', () => {
  const presets = getDefaultPresets();
  assert.equal(DEFAULT_KEYBINDS.autoDetectToggle, 'F9');

  const batOff = generateWindowsBatScript(presets, presets[0].id, 226.464);
  assert.ok(batOff.includes('$autoDetectEnabled = $false'));
  assert.ok(batOff.includes('$autoDetectIntervalMs = 550'));
  assert.ok(batOff.includes('function Invoke-ScreenPresetDetect([bool]$silent = $false)'));
  assert.ok(batOff.includes('if ($silent -and $found -eq $script:activeIdx) { return }'));
  assert.ok(batOff.includes('if (-not $silent) {'));
  assert.ok(batOff.includes("Auto-switch   : {0}   (press F9 to turn ON/OFF)"));
  // F9 = VK 120
  assert.ok(
    batOff.includes('$adKey = (-not $radialOpen) -and ($p.vk -ne 120) -and [VectorMapWin32]::IsDown(120)'),
  );
  assert.ok(batOff.includes('if ($adKey -and -not $prevAutoDetect)'));
  // Never poll while shooting or inside radial menu
  assert.ok(
    batOff.includes(
      'if ($autoDetectEnabled -and $appEnabled -and -not $radialOpen -and -not $trigDown -and $autoDetSw.Elapsed.TotalMilliseconds -ge $autoDetectIntervalMs)',
    ),
  );
  assert.ok(batOff.includes('Invoke-ScreenPresetDetect $true'));
  assert.equal(/(?<!\r)\n/.test(batOff), false, '.bat output must remain CRLF');
  assert.equal((batOff.match(/\[VectorMapWin32\]::ExitRadialMode\(\)/g) ?? []).length, 3);
  assert.equal((batOff.match(/Add-Type[^\r\n]*-TypeDefinition/g) ?? []).length, 3);

  const batOn = generateWindowsBatScript(
    presets,
    presets[0].id,
    226.464,
    undefined,
    { ...DEFAULT_KEYBINDS, autoDetectToggle: 'F10' },
    undefined,
    undefined,
    true,
  );
  assert.ok(batOn.includes('$autoDetectEnabled = $true'));
  assert.ok(batOn.includes('Auto-switch   : {0}   (press F10 to turn ON/OFF)'));
  // F10 = VK 121
  assert.ok(
    batOn.includes('$adKey = (-not $radialOpen) -and ($p.vk -ne 121) -and [VectorMapWin32]::IsDown(121)'),
  );
});
