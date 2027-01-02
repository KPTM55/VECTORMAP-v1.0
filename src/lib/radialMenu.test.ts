import test from 'node:test';
import assert from 'node:assert/strict';
import {
  addPreset,
  buildRadialSlices,
  createDefaultRadialWheels,
  getNextWheelIndex,
  getRadialSliceIndexFromVector,
  getSliceAngleDeg,
  normalizeAngleDeg,
  normalizeRadialWheels,
  RADIAL_WHEEL_COUNT,
  removePreset,
} from './radialMenu';
import { getDefaultPresets } from './presets';

test('getSliceAngleDeg divides 360 evenly for any preset count', () => {
  assert.equal(getSliceAngleDeg(1), 360);
  assert.equal(getSliceAngleDeg(2), 180);
  assert.equal(getSliceAngleDeg(4), 90);
  assert.equal(getSliceAngleDeg(8), 45);
  assert.equal(getSliceAngleDeg(12), 30);
  assert.ok(Math.abs(getSliceAngleDeg(19) - 360 / 19) < 0.0001);
});

test('buildRadialSlices generates equal centered wedges with valid SVG paths for 1, 2, 4, 8, 12+ presets', () => {
  for (const count of [1, 2, 4, 8, 12, 19]) {
    const items = Array.from({ length: count }, (_, i) => ({
      id: `p_${i}`,
      name: `Preset ${i + 1}`,
      dotCount: i + 3,
      mode: 'Dot Graph',
      speed: 30,
    }));
    const slices = buildRadialSlices(items);
    assert.equal(slices.length, count);
    const totalAngle = slices.reduce((sum, s) => sum + s.sliceAngleDeg, 0);
    assert.ok(Math.abs(totalAngle - 360) < 0.001, `Total angle should be 360 for count=${count}`);

    for (const slice of slices) {
      assert.ok(slice.pathD.startsWith('M '));
      assert.ok(slice.pathD.endsWith('Z'));
      assert.ok(!slice.pathD.includes('NaN'));
      assert.ok(!Number.isNaN(slice.labelX) && !Number.isNaN(slice.labelY));
      // Ensure rotated radial labels never render upside down (angle in [-90, 90])
      assert.ok(
        slice.labelRotationDeg >= -90.01 && slice.labelRotationDeg <= 90.01,
        `Upside-down label angle ${slice.labelRotationDeg} for count=${count}`,
      );
    }
    // Slice 0 is always centered at 12 o'clock (-90°)
    assert.ok(Math.abs(normalizeAngleDeg(slices[0].midAngleDeg) - 270) < 0.01);
  }
});

test('getRadialSliceIndexFromVector respects center deadzone and atan2 slice boundaries', () => {
  // Inside inner deadzone cancels selection
  assert.equal(getRadialSliceIndexFromVector(0, 0, 8, 90), null);
  assert.equal(getRadialSliceIndexFromVector(50, -40, 8, 90), null);
  assert.equal(getRadialSliceIndexFromVector(0, -89.9, 4, 90), null);

  // 4 slices: 0=Top(N), 1=Right(E), 2=Bottom(S), 3=Left(W)
  assert.equal(getRadialSliceIndexFromVector(0, -150, 4, 90), 0);
  assert.equal(getRadialSliceIndexFromVector(150, 0, 4, 90), 1);
  assert.equal(getRadialSliceIndexFromVector(0, 150, 4, 90), 2);
  assert.equal(getRadialSliceIndexFromVector(-150, 0, 4, 90), 3);

  // 8 slices: verify diagonals map cleanly
  assert.equal(getRadialSliceIndexFromVector(0, -150, 8, 90), 0);    // N
  assert.equal(getRadialSliceIndexFromVector(120, -120, 8, 90), 1);  // NE
  assert.equal(getRadialSliceIndexFromVector(150, 0, 8, 90), 2);     // E
  assert.equal(getRadialSliceIndexFromVector(120, 120, 8, 90), 3);   // SE
  assert.equal(getRadialSliceIndexFromVector(0, 150, 8, 90), 4);     // S
  assert.equal(getRadialSliceIndexFromVector(-120, 120, 8, 90), 5);  // SW
  assert.equal(getRadialSliceIndexFromVector(-150, 0, 8, 90), 6);    // W
  assert.equal(getRadialSliceIndexFromVector(-120, -120, 8, 90), 7); // NW

  // 2 slices: 0=Top, 1=Bottom
  assert.equal(getRadialSliceIndexFromVector(0, -120, 2, 50), 0);
  assert.equal(getRadialSliceIndexFromVector(0, 120, 2, 50), 1);

  // 1 slice: anywhere outside deadzone selects 0
  assert.equal(getRadialSliceIndexFromVector(120, 50, 1, 50), 0);
  assert.equal(getRadialSliceIndexFromVector(10, 10, 1, 50), null);
});

test('addPreset and removePreset dynamically update wheel array and slice angles', () => {
  const initial = [
    { id: 'a', name: 'A', dotCount: 4, mode: 'Dot Graph', speed: 30 },
    { id: 'b', name: 'B', dotCount: 6, mode: 'Dot Graph', speed: 30 },
  ];
  assert.equal(getSliceAngleDeg(initial.length), 180);

  const grown = addPreset(initial, { id: 'c', name: 'C', dotCount: 8, mode: 'Dot Graph', speed: 30 });
  assert.equal(grown.length, 3);
  assert.equal(getSliceAngleDeg(grown.length), 120);
  // Duplicate id ignored
  assert.equal(addPreset(grown, { id: 'c', name: 'C2', dotCount: 2, mode: 'Dot Graph', speed: 30 }).length, 3);

  const shrunk = removePreset(grown, 'b');
  assert.equal(shrunk.length, 2);
  assert.equal(getSliceAngleDeg(shrunk.length), 180);

  // Keeps at least one preset by default
  const lastOne = removePreset(shrunk, 'a');
  assert.equal(lastOne.length, 1);
  assert.equal(removePreset(lastOne, 'c').length, 1);
});

test('7 customizable radial wheels assign requested weapon subsets, keep Alt wheel intact, and wrap on scroll', () => {
  assert.equal(RADIAL_WHEEL_COUNT, 7);
  const presets = getDefaultPresets();
  assert.equal(presets.length, 22);

  const wheels = createDefaultRadialWheels(presets);
  assert.equal(wheels.length, 7);
  assert.deepEqual(
    wheels.map((w) => w.openKey),
    ['Digit1', 'Digit2', 'Digit3', 'Digit4', 'Digit5', 'Digit6', 'Alt'],
  );
  const namesOf = (idx: number) =>
    wheels[idx].presetIds.map((id) => presets.find((p) => p.id === id)?.name);

  // 1st: m4a4, aug, m4a1, famas
  assert.deepEqual(namesOf(0), ['M4A4', 'AUG', 'M4A1-S', 'FAMAS']);
  // 2nd: all smg except mp9
  assert.deepEqual(namesOf(1), ['PP-Bizon', 'P90', 'MP7', 'UMP-45', 'MAC-10']);
  // 3rd: all pistols except tec9, usp
  assert.deepEqual(namesOf(2), ['Desert Eagle', 'Glock-18', 'CZ75-Auto', 'Dual Berettas', 'P250', 'Five-SeveN']);
  // 4th: ak, galil, sg553
  assert.deepEqual(namesOf(3), ['AK-47', 'Galil AR', 'SG 553']);
  // 5th: all smg except mp5, mp9 (mp5 not present yet)
  assert.deepEqual(namesOf(4), ['PP-Bizon', 'P90', 'MP7', 'UMP-45', 'MAC-10']);
  // 6th: all pistols except five seven, glock
  assert.deepEqual(namesOf(5), ['Desert Eagle', 'Tec-9', 'USP-S', 'CZ75-Auto', 'Dual Berettas', 'P250']);
  // 7th: Alt wheel kept intact (original 8 rifles/LMG)
  assert.deepEqual(namesOf(6), ['AK-47', 'M4A4', 'M4A1-S', 'FAMAS', 'Galil AR', 'AUG', 'SG 553', 'M249']);

  // MP9 is intentionally excluded from SMG wheels 2 & 5 and not forced into Alt wheel 7
  const allAssigned = new Set(wheels.flatMap((w) => w.presetIds));
  assert.equal(allAssigned.size, 21);
  for (const p of presets) {
    if (p.name === 'MP9') {
      assert.ok(!allAssigned.has(p.id), 'MP9 should remain excluded from default wheels');
    } else {
      assert.ok(allAssigned.has(p.id), `Default preset ${p.name} missing from radial wheels`);
    }
  }

  // normalizeRadialWheels always returns 7 wheels, deduplicates, drops unknown IDs, preserves openKey
  const custom = normalizeRadialWheels(
    [
      { id: 'w1', name: 'Favorites', openKey: 'Digit1', presetIds: [presets[0].id, presets[0].id, 'deleted_id'] },
    ],
    presets,
  );
  assert.equal(custom.length, 7);
  assert.equal(custom[0].name, 'Favorites');
  assert.equal(custom[0].openKey, 'Digit1');
  assert.deepEqual(custom[0].presetIds, [presets[0].id]);
  assert.equal(custom[6].openKey, 'Alt');

  // getNextWheelIndex wraps cleanly across 0 <-> 6
  assert.equal(getNextWheelIndex(0, 120, 7), 1);
  assert.equal(getNextWheelIndex(6, 120, 7), 0);
  assert.equal(getNextWheelIndex(0, -120, 7), 6);
  assert.equal(getNextWheelIndex(3, -120, 7), 2);
  assert.equal(getNextWheelIndex(1, 0, 7), 1);
});

