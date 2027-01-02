import test from 'node:test';
import assert from 'node:assert/strict';
import zlib from 'node:zlib';
import {
  buildEffectiveDotPolyline,
  combineOffsets,
  DEFAULT_KEYBINDS,
  distanceToSegment,
  evaluateDirectPathAt,
  codeToWinVirtualKey,
  evaluateDotGraphAt,
  formatKeyLabel,
  generateAutoHotkeyScript,
  generateLauncherBatScript,
  generateWindowsBatScript,
  getTimedClickState,
  getTotalDotDurationMs,
  MAX_AUTO_DOTS,
  mirrorDirectSamples,
  normalizeTapTiming,
  reverseDirectSamples,
  sampleRandomDotsFromTrack,
  smoothDirectSamples,
  syncSegmentsWithDots,
} from './mapping';
import {
  createBlankPreset,
  duplicatePreset,
  getDefaultPresets,
  getNextPresetId,
  parseImportedPreset,
  parseImportedPresets,
  serializeAllPresets,
  serializePreset,
} from './presets';

test('syncSegmentsWithDots creates connected segments and preserves existing sensitivity', () => {
  const dots = [
    { id: 'a', x: 0, y: 0 },
    { id: 'b', x: 0, y: 0.5 },
    { id: 'c', x: 0.25, y: 1.0 },
  ];
  const initial = [
    { id: 's1', fromId: 'a', toId: 'b', sensitivity: 2.4, durationMs: 400 },
  ];
  const synced = syncSegmentsWithDots(dots, initial);
  assert.equal(synced.length, 2);
  assert.equal(synced[0].sensitivity, 2.4);
  assert.equal(synced[0].durationMs, 400);
  assert.equal(synced[1].fromId, 'b');
  assert.equal(synced[1].toId, 'c');
  assert.equal(synced[1].sensitivity, 1.0);
});

test('evaluateDotGraphAt applies per-segment sensitivity independently', () => {
  const dots = [
    { id: 'd1', x: 0, y: 0 },
    { id: 'd2', x: 0, y: 0.2 },
    { id: 'd3', x: 0, y: 0.4 },
  ];
  const segments = [
    { id: 's1', fromId: 'd1', toId: 'd2', sensitivity: 1.0, durationMs: 200 },
    { id: 's2', fromId: 'd2', toId: 'd3', sensitivity: 3.0, durationMs: 200 },
  ];
  const opts = {
    speed: 1,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: false,
    loopWhileHeld: false,
    pixelScale: 100,
  };

  // End of segment 1: dy = 0.2 * 1.0 * 100 = 20
  const mid = evaluateDotGraphAt(dots, segments, 200, opts);
  assert.equal(Math.round(mid.offset.y), 20);
  assert.equal(mid.activeSegmentSensitivity, 1.0);

  // End of segment 2: 20 + (0.2 * 3.0 * 100) = 80
  const end = evaluateDotGraphAt(dots, segments, 400, opts);
  assert.equal(Math.round(end.offset.y), 80);
  assert.equal(end.activeSegmentIndex, 1);
  assert.equal(end.activeSegmentSensitivity, 3.0);
  assert.equal(end.finished, true);
});

test('evaluateDotGraphAt respects loopWhileHeld and invertY', () => {
  const dots = [
    { id: 'd1', x: 0, y: 0 },
    { id: 'd2', x: 0.5, y: 0.5 },
  ];
  const segments = [
    { id: 's1', fromId: 'd1', toId: 'd2', sensitivity: 1.0, durationMs: 200 },
  ];
  const res = evaluateDotGraphAt(dots, segments, 250, {
    speed: 1,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: true,
    loopWhileHeld: true,
    pixelScale: 100,
  });
  // 250ms loops to 50ms -> 25% of 50px = 12.5px
  assert.equal(Math.round(res.offset.x * 10) / 10, 12.5);
  assert.equal(Math.round(res.offset.y * 10) / 10, -12.5);
  assert.equal(res.finished, false);
});

test('combineOffsets blends map and manual hand offsets without cancelling either', () => {
  const combined = combineOffsets({ x: -18, y: 42 }, { x: 10, y: -12 });
  assert.deepEqual(combined, { x: -8, y: 30 });
});

test('evaluateDirectPathAt interpolates recorded samples accurately', () => {
  const samples = [
    { t: 0, x: 0, y: 0 },
    { t: 100, x: 0.4, y: 0.2 },
    { t: 300, x: 0.8, y: 1.0 },
  ];
  const res = evaluateDirectPathAt(samples, 200, {
    speed: 1,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: false,
    loopWhileHeld: false,
    pixelScale: 100,
  });
  // Halfway between t=100 (0.4,0.2) and t=300 (0.8,1.0) -> (0.6, 0.6) -> (60, 60)
  assert.equal(Math.round(res.offset.x), 60);
  assert.equal(Math.round(res.offset.y), 60);
});

test('direct path transforms smooth, mirror, and reverse properly', () => {
  const raw = [
    { t: 0, x: 0, y: 0 },
    { t: 100, x: 0.2, y: 1.0 },
    { t: 200, x: 0.4, y: 0 },
  ];
  const smoothed = smoothDirectSamples(raw, 1);
  assert.equal(smoothed[0].y, 0);
  assert.equal(smoothed[2].y, 0);
  assert.ok(smoothed[1].y < 1.0 && smoothed[1].y > 0.2);

  const mirrored = mirrorDirectSamples(raw, 'x');
  assert.equal(mirrored[1].x, -0.2);

  const reversed = reverseDirectSamples(raw);
  assert.equal(reversed[0].x, 0.4);
  assert.equal(reversed[0].t, 0);
  assert.equal(reversed[2].x, 0);
  assert.equal(reversed[2].t, 200);
});

test('distanceToSegment computes perpendicular hit-test distance', () => {
  assert.equal(distanceToSegment({ x: 5, y: 3 }, { x: 0, y: 0 }, { x: 10, y: 0 }), 3);
  assert.equal(distanceToSegment({ x: -3, y: 4 }, { x: 0, y: 0 }, { x: 10, y: 0 }), 5);
});

test('buildEffectiveDotPolyline reflects per-segment sensitivity accumulation', () => {
  const dots = [
    { id: '1', x: 0, y: 0 },
    { id: '2', x: 0, y: 0.2 },
    { id: '3', x: 0.2, y: 0.2 },
  ];
  const segments = [
    { id: 's1', fromId: '1', toId: '2', sensitivity: 2.0, durationMs: 200 },
    { id: 's2', fromId: '2', toId: '3', sensitivity: 0.5, durationMs: 200 },
  ];
  const poly = buildEffectiveDotPolyline(dots, segments);
  assert.equal(poly.length, 3);
  assert.equal(Math.round(poly[1].y * 100) / 100, 0.4);
  assert.equal(Math.round(poly[2].x * 100) / 100, 0.1);
});

test('preset cycling, duplication, and JSON round-trip work reliably', () => {
  const presets = getDefaultPresets();
  assert.ok(presets.length >= 3);
  const nextId = getNextPresetId(presets, presets[presets.length - 1].id);
  assert.equal(nextId, presets[0].id);

  const blank = createBlankPreset('Custom Map');
  const dup = duplicatePreset(blank);
  assert.equal(dup.name, 'Custom Map Copy');
  assert.notEqual(dup.id, blank.id);

  const parsed = parseImportedPreset(serializePreset(presets[0]));
  assert.equal(parsed.name, presets[0].name);
  assert.equal(parsed.dots.length, presets[0].dots.length);
  assert.equal(formatKeyLabel('ShiftLeft'), 'Left Shift');
});

test('movementScale shrinks and expands overall movement without mutating dots', () => {
  const dots = [
    { id: 'd1', x: 0, y: 0 },
    { id: 'd2', x: 0.2, y: 0.4 },
  ];
  const segments = [
    { id: 's1', fromId: 'd1', toId: 'd2', sensitivity: 1.5, durationMs: 200 },
  ];
  const base = evaluateDotGraphAt(dots, segments, 200, {
    speed: 1,
    movementScale: 1,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: false,
    loopWhileHeld: false,
    pixelScale: 100,
  });
  const shrunk = evaluateDotGraphAt(dots, segments, 200, {
    speed: 1,
    movementScale: 0.5,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: false,
    loopWhileHeld: false,
    pixelScale: 100,
  });
  const expanded = evaluateDotGraphAt(dots, segments, 200, {
    speed: 1,
    movementScale: 2.0,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: false,
    loopWhileHeld: false,
    pixelScale: 100,
  });

  assert.equal(Math.round(shrunk.offset.y), Math.round(base.offset.y * 0.5));
  assert.equal(Math.round(expanded.offset.y), Math.round(base.offset.y * 2.0));
  // Original dots remain untouched
  assert.equal(dots[1].y, 0.4);
});

test('sampleRandomDotsFromTrack places exact requested dot count randomly along track', () => {
  const track = [
    { t: 0, x: 0, y: 0 },
    { t: 200, x: 0.1, y: 0.25 },
    { t: 500, x: -0.05, y: 0.5 },
    { t: 900, x: 0.15, y: 0.75 },
  ];
  const seq = [0.22, 0.78, 0.45, 0.61, 0.12];
  let idx = 0;
  const rng = () => seq[idx++ % seq.length];

  const { dots, segments } = sampleRandomDotsFromTrack(track, 5, rng, { x: -0.1, y: -0.2 });
  assert.equal(dots.length, 5);
  assert.equal(segments.length, 4);
  assert.equal(dots[0].x, -0.1);
  assert.equal(dots[0].y, -0.2);
  assert.equal(dots[4].x, 0.05);
  assert.equal(dots[4].y, 0.55);

  // Also works when requesting more dots than recorded samples
  const dense = sampleRandomDotsFromTrack(track, 10, rng);
  assert.equal(dense.dots.length, 10);
  assert.equal(dense.segments.length, 9);
});

test('generateAutoHotkeyScript outputs standalone Windows v2 script with relative deltas', () => {
  const preset = getDefaultPresets()[0];
  preset.trigger.movementScale = 1.25;
  const ahk = generateAutoHotkeyScript(preset, 200);
  assert.ok(ahk.includes('#Requires AutoHotkey v2.0'));
  assert.ok(ahk.includes('MoveRelative('));
  assert.ok(ahk.includes(preset.name));
  assert.ok(ahk.includes('~LButton::'));
  assert.ok(ahk.includes('GetKeyState("LButton", "P")'));
  assert.equal(formatKeyLabel('MouseLeft'), 'Left Click');
  assert.equal(formatKeyLabel('MouseRight'), 'Right Click');
  assert.equal(formatKeyLabel('MouseMiddle'), 'Middle Click');
});

test('full preset backup bundle serializes and imports cleanly alongside single presets', () => {
  const presets = getDefaultPresets();
  const bundleJson = serializeAllPresets({
    activePresetId: presets[1].id,
    presets,
  });
  const restored = parseImportedPresets(bundleJson);
  assert.equal(restored.length, presets.length);
  assert.equal(restored[0].name, presets[0].name);

  const single = parseImportedPresets(serializePreset(presets[2]));
  assert.equal(single.length, 1);
  assert.equal(single[0].name, presets[2].name);
});

test('generateWindowsBatScript emits valid CRLF polyglot with all presets and Win32 relative mouse deltas', () => {
  const presets = getDefaultPresets();
  presets[0].name = "Bob's Pull & Snap";
  const bat = generateWindowsBatScript(presets, presets[0].id, 240);
  assert.ok(bat.includes('\r\n'));
  assert.ok(bat.startsWith('@echo off\r\n'));
  assert.ok(bat.includes('::#VM_PS1#'));
  assert.ok(bat.includes("'$tag = '") === false);
  assert.ok(bat.includes('mouse_event(0x0001'));
  assert.ok(bat.includes('GetAsyncKeyState'));
  assert.ok(bat.includes("Bob''s Pull & Snap"));
  assert.ok(bat.includes('FAMAS'));
  assert.equal(codeToWinVirtualKey('MouseLeft'), 0x01);
  assert.equal(codeToWinVirtualKey('MouseRight'), 0x02);
  assert.equal(codeToWinVirtualKey('MouseMiddle'), 0x04);
  assert.equal(codeToWinVirtualKey('ShiftLeft'), 0xa0);
  assert.equal(codeToWinVirtualKey('KeyF'), 0x46);

  const launcher = generateLauncherBatScript('https://example.com');
  assert.ok(launcher.includes('msedge --app='));
  assert.ok(launcher.includes('https://example.com'));
});

test('generateWindowsBatScript cleanly embeds gzipped offline editor without leaking into PS1 runner', () => {
  const presets = getDefaultPresets();
  const sampleHtml = '<!doctype html><html><body><h1>VectorMap Offline</h1></body></html>';
  const gzB64 = zlib.gzipSync(Buffer.from(sampleHtml, 'utf8'), { level: 9 }).toString('base64');
  const bat = generateWindowsBatScript(presets, presets[0].id, 240, gzB64);

  assert.equal((bat.match(/::#VM_PS1#/g) ?? []).length, 1);
  assert.equal((bat.match(/::#VM_PS1_END#/g) ?? []).length, 1);
  assert.equal((bat.match(/::#VM_EDITOR_GZB64#/g) ?? []).length, 1);
  assert.ok(bat.includes('Extract-OfflineEditor'));
  assert.ok(!bat.includes('if (Test-Path -LiteralPath $editorPath) { return $true }'));
  assert.ok(bat.includes('Open-OfflineEditor'));
  assert.ok(bat.includes('$p.vk -ne 80'));
  assert.ok(bat.includes('${env:ProgramFiles(x86)}'));

  // Simulate exact PowerShell slicing for PS1 script block
  const startIdx = bat.indexOf('::#VM_PS1#') + '::#VM_PS1#'.length;
  const endIdx = bat.indexOf('::#VM_PS1_END#', startIdx);
  const psBlock = bat.slice(startIdx, endIdx);
  assert.ok(!psBlock.includes('::#VM_EDITOR_GZB64#'));

  // Simulate exact PowerShell base64 + gunzip extraction for offline editor
  const edIdx = bat.indexOf('::#VM_EDITOR_GZB64#') + '::#VM_EDITOR_GZB64#'.length;
  const extractedB64 = bat.slice(edIdx).replace(/\s+/g, '');
  const roundTripped = zlib.gunzipSync(Buffer.from(extractedB64, 'base64')).toString('utf8');
  assert.equal(roundTripped, sampleHtml);
});

test('MAX_AUTO_DOTS supports up to 70 connected dots along a recorded track', () => {
  assert.equal(MAX_AUTO_DOTS, 70);
  const track = [
    { t: 0, x: 0, y: 0 },
    { t: 1000, x: 0.4, y: 0.6 },
  ];
  let seed = 1;
  const rng = () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
  const { dots, segments } = sampleRandomDotsFromTrack(track, 70, rng);
  assert.equal(dots.length, 70);
  assert.equal(segments.length, 69);
});

test('toggle mode resets progress and continues tracing from the current position after full trace', () => {
  const dots = [
    { id: 'd1', x: 0, y: 0 },
    { id: 'd2', x: 0.2, y: 0.4 },
  ];
  const segments = [
    { id: 's1', fromId: 'd1', toId: 'd2', sensitivity: 1.0, durationMs: 200 },
  ];
  const opts = {
    speed: 1,
    sensitivityX: 1,
    sensitivityY: 1,
    invertY: false,
    loopWhileHeld: false,
    behavior: 'toggle' as const,
    pixelScale: 100,
  };

  // End of first trace: offset = (20, 40)
  const mid1 = evaluateDotGraphAt(dots, segments, 100, opts);
  assert.equal(mid1.progress, 0.5);
  assert.ok(Math.abs(mid1.offset.x - 10) < 0.001);
  assert.ok(Math.abs(mid1.offset.y - 20) < 0.001);

  // Immediately after cycle 1 completes (t=200ms): progress resets to 0, position stays at (20, 40)
  const cycle2Start = evaluateDotGraphAt(dots, segments, 200, opts);
  assert.equal(cycle2Start.finished, false);
  assert.equal(cycle2Start.progress, 0);
  assert.ok(Math.abs(cycle2Start.offset.x - 20) < 0.001);
  assert.ok(Math.abs(cycle2Start.offset.y - 40) < 0.001);

  // Halfway through cycle 2 (t=300ms): offset continues from (20, 40) to (30, 60)
  const cycle2Mid = evaluateDotGraphAt(dots, segments, 300, opts);
  assert.equal(cycle2Mid.progress, 0.5);
  assert.ok(Math.abs(cycle2Mid.offset.x - 30) < 0.001);
  assert.ok(Math.abs(cycle2Mid.offset.y - 60) < 0.001);

  // Direct track toggle mode behaves identically
  const samples = [
    { t: 0, x: 0, y: 0 },
    { t: 200, x: 0.2, y: 0.4 },
  ];
  const dCycle2Mid = evaluateDirectPathAt(samples, 300, opts);
  assert.equal(dCycle2Mid.finished, false);
  assert.equal(dCycle2Mid.progress, 0.5);
  assert.ok(Math.abs(dCycle2Mid.offset.x - 30) < 0.001);
  assert.ok(Math.abs(dCycle2Mid.offset.y - 60) < 0.001);

  // Windows .bat and AHK scripts both run strictly in Hold & Release mode
  const preset = getDefaultPresets()[0];
  const bat = generateWindowsBatScript([preset], preset.id, 200);
  assert.ok(bat.includes('(hold)'));
  assert.ok(!bat.includes('Toggle Mode:'));
  assert.ok(!bat.includes('$toggledOn'));
  const ahk = generateAutoHotkeyScript(preset, 200);
  assert.ok(ahk.includes('GetKeyState("LButton", "P")'));
  assert.ok(!ahk.includes('vmToggleOn'));
});

test('generateWindowsBatScript embeds remapped keys and always-on-top click-through HUD popup', () => {
  const presets = getDefaultPresets();
  const customKeys = {
    ...DEFAULT_KEYBINDS,
    toggleAppEnabled: 'F8',
    prevPreset: 'F6',
    nextPreset: 'F7',
    sizeUp: 'ArrowUp',
    sizeDown: 'ArrowDown',
    openOfflineEditor: 'F9',
    exitRunner: 'F10',
  };

  assert.equal(codeToWinVirtualKey('BracketLeft'), 0xdb);
  assert.equal(codeToWinVirtualKey('BracketRight'), 0xdd);
  assert.equal(codeToWinVirtualKey('Equal'), 0xbb);
  assert.equal(codeToWinVirtualKey('Minus'), 0xbd);
  assert.equal(codeToWinVirtualKey('ArrowUp'), 0x26);
  assert.equal(codeToWinVirtualKey('F10'), 0x79);

  const bat = generateWindowsBatScript(presets, presets[0].id, 240, undefined, customKeys);
  assert.ok(bat.includes('System.Windows.Forms'));
  assert.ok(bat.includes('MakeClickThrough'));
  assert.ok(bat.includes('ShowWindow($hudForm.Handle, 4)'));
  assert.ok(bat.includes('Show-HudPopup'));
  assert.ok(bat.includes('$appEnabled = $true'));
  assert.ok(bat.includes('App Functioning: OFF (Paused)'));
  assert.ok(bat.includes('IsDown(119)')); // F8 (App ON/OFF)
  assert.ok(bat.includes('IsDown(117)')); // F6
  assert.ok(bat.includes('IsDown(118)')); // F7
  assert.ok(bat.includes('IsDown(38)'));  // ArrowUp
  assert.ok(bat.includes('IsDown(40)'));  // ArrowDown
  assert.ok(bat.includes('IsDown(120)')); // F9
  assert.ok(bat.includes('IsDown(121)')); // F10
  assert.ok(bat.includes('IsDown(222)')); // Quote (Speed up)
  assert.ok(bat.includes('IsDown(186)')); // Semicolon (Speed down)
  assert.ok(bat.includes('Playback speed:'));
  assert.ok(bat.includes('Show-HudPopup ("Speed: {0:N2}x" -f $speed)'));
  assert.ok(bat.includes('$scale = [Math]::Min(4.0, [Math]::Round($scale + 0.05, 2))'));
  assert.ok(bat.includes('$scale = [Math]::Max(0.1, [Math]::Round($scale - 0.05, 2))'));
  assert.ok(bat.includes('$speed = [Math]::Min(30.0, [Math]::Round($speed + 0.05, 2))'));
  assert.ok(bat.includes('$speed = [Math]::Max(0.05, [Math]::Round($speed - 0.05, 2))'));
  assert.ok(bat.includes('if ($speed -lt 0.05) { $speed = 0.6 }'));
  assert.ok(bat.includes('$targetMs = [Math]::Max(0.05, ([double]$st.ms * $baseSpeed) / $speed)'));
  assert.ok(bat.includes('timeBeginPeriod(1)'));
  assert.ok(bat.includes('EndHighResTimer()'));
  assert.ok(bat.includes('$hasHighRes -and $remWait -gt 3.0'));
  assert.ok(!bat.includes('if ($remWait -gt 4)'));
  assert.ok(bat.includes('-ForegroundColor $stateColor'));
  assert.ok(bat.includes('System.Diagnostics.Stopwatch'));
  assert.equal((bat.match(/VectorMap stopped\./g) ?? []).length, 1);
});

test('all 22 synced weapon presets match GIF trace updates', () => {
  const presets = getDefaultPresets();
  assert.equal(presets.length, 22);
  const expected: Record<
    string,
    { dots: number; scale: number; speed: number; baseSpeed?: number; autoTap: boolean }
  > = {
    'PP-Bizon': { dots: 65, scale: 0.35, speed: 1, baseSpeed: 0.95, autoTap: false },
    P90: { dots: 51, scale: 0.4, speed: 1.1, baseSpeed: 0.6, autoTap: false },
    MP7: { dots: 31, scale: 0.3, speed: 0.85, baseSpeed: 0.6, autoTap: false },
    'AK-47': { dots: 30, scale: 0.5, speed: 0.65, baseSpeed: 0.8, autoTap: false },
    FAMAS: { dots: 26, scale: 0.3, speed: 0.6, baseSpeed: 0.6, autoTap: false },
    'M4A1-S': { dots: 20, scale: 0.3, speed: 0.85, baseSpeed: 0.5, autoTap: false },
    'Galil AR': { dots: 36, scale: 0.35, speed: 0.85, baseSpeed: 0.6, autoTap: false },
    'Desert Eagle': { dots: 8, scale: 0.15, speed: 0.15, baseSpeed: 0.1, autoTap: true },
    M4A4: { dots: 31, scale: 0.4, speed: 0.8, baseSpeed: 0.8, autoTap: false },
    AUG: { dots: 31, scale: 0.35, speed: 0.7, baseSpeed: 0.75, autoTap: false },
    'SG 553': { dots: 31, scale: 0.4, speed: 1, baseSpeed: 0.65, autoTap: false },
    M249: { dots: 101, scale: 0.3, speed: 0.6, baseSpeed: 0.6, autoTap: false },
    'UMP-45': { dots: 26, scale: 0.4, speed: 0.7, baseSpeed: 0.6, autoTap: false },
    'MAC-10': { dots: 31, scale: 0.35, speed: 0.6, baseSpeed: 0.6, autoTap: false },
    'Tec-9': { dots: 19, scale: 0.2, speed: 0.15, baseSpeed: 0.15, autoTap: true },
    MP9: { dots: 31, scale: 0.45, speed: 0.7, baseSpeed: 0.6, autoTap: false },
    'Glock-18': { dots: 21, scale: 0.1, speed: 0.05, baseSpeed: 0.1, autoTap: true },
    'USP-S': { dots: 13, scale: 0.1, speed: 0.05, baseSpeed: 0.1, autoTap: true },
    'CZ75-Auto': { dots: 13, scale: 0.45, speed: 0.15, baseSpeed: 0.05, autoTap: true },
    'Dual Berettas': { dots: 31, scale: 0.4, speed: 0.3, baseSpeed: 0.05, autoTap: true },
    P250: { dots: 14, scale: 0.15, speed: 0.2, baseSpeed: 0.1, autoTap: true },
    'Five-SeveN': { dots: 21, scale: 0.2, speed: 0.35, baseSpeed: 0.1, autoTap: true },
  };
  for (const [name, exp] of Object.entries(expected)) {
    const p = presets.find((item) => item.name === name);
    assert.ok(p, `Missing preset ${name}`);
    assert.equal(p.dots.length, exp.dots, `${name} dot count mismatch`);
    assert.equal(p.segments.length, exp.dots - 1, `${name} segment count mismatch`);
    assert.equal(p.mode, 'dots');
    assert.equal(p.trigger.movementScale, exp.scale, `${name} movementScale mismatch`);
    assert.equal(p.trigger.speed, exp.speed, `${name} speed mismatch`);
    assert.equal(p.trigger.baseSpeed, exp.baseSpeed, `${name} baseSpeed mismatch`);
    assert.equal(p.trigger.autoTapEnabled, exp.autoTap, `${name} autoTap mismatch`);
    assert.ok(p.segments.every((s) => s.durationMs <= 120), `${name} should use fast segment timing`);
  }
  // Verify default keybinds match vectormap_053edf01.bat
  assert.equal(DEFAULT_KEYBINDS.toggleAppEnabled, 'CapsLock');
  assert.equal(DEFAULT_KEYBINDS.toggleAutoTap, 'KeyT');
  assert.equal(DEFAULT_KEYBINDS.prevPreset, 'KeyZ');
  assert.equal(DEFAULT_KEYBINDS.nextPreset, 'KeyX');
  assert.equal(DEFAULT_KEYBINDS.sizeUp, 'Period');
  assert.equal(DEFAULT_KEYBINDS.sizeDown, 'Comma');
  assert.equal(DEFAULT_KEYBINDS.speedUp, 'Quote');
  assert.equal(DEFAULT_KEYBINDS.speedDown, 'Semicolon');
  assert.equal(DEFAULT_KEYBINDS.openOfflineEditor, 'KeyP');
  assert.equal(DEFAULT_KEYBINDS.exitRunner, 'Home');
  // Verify FAMAS GIF trace timing: 0.09s (90ms) per dot segment, 2.25s (2250ms) total at 0.60x speed
  const famas = presets.find((item) => item.name === 'FAMAS')!;
  assert.equal(famas.dots.length, 26);
  assert.equal(famas.segments.length, 25);
  assert.ok(famas.segments.every((s) => Math.abs(s.durationMs / famas.trigger.speed - 90) < 0.001));
  assert.equal(Math.round(getTotalDotDurationMs(famas.segments, famas.trigger.speed)), 2250);
  // Verify Galil GIF trace timing: 36 dots, 35 segments, 0.09s (90ms) per segment, 3.15s (3150ms) total at 0.85x speed
  const galil = presets.find((item) => item.name === 'Galil AR')!;
  assert.equal(galil.dots.length, 36);
  assert.equal(galil.segments.length, 35);
  assert.ok(galil.segments.every((s) => Math.abs(s.durationMs / galil.trigger.speed - 90) < 0.001));
  assert.equal(Math.round(getTotalDotDurationMs(galil.segments, galil.trigger.speed)), 3150);
  const galilBat = generateWindowsBatScript([galil], galil.id, 226.463);
  const galilPayload = JSON.parse(
    galilBat.match(/\$payloadJson = '([^']*)'/)![1].replace(/''/g, "'"),
  ) as Array<{ speed: number; baseSpeed: number; steps: Array<{ ms: number }> }>;
  const galilBatTotalMs = galilPayload[0].steps.reduce(
    (sum, st) => sum + Math.max(0.05, (st.ms * galilPayload[0].baseSpeed) / galilPayload[0].speed),
    0,
  );
  assert.ok(Math.abs(galilBatTotalMs - 3150) < 0.1, `Expected Galil .bat total ~3150ms, got ${galilBatTotalMs}`);
  // Verify exact per-dot and total timing for all 11 updated/added GIF presets in both app and .bat
  const gifTimings: Array<{ name: string; segs: number; perSegMs: number; totalMs: number }> = [
    { name: 'SG 553', segs: 30, perSegMs: 110, totalMs: 3300 },
    { name: 'AUG', segs: 30, perSegMs: 100, totalMs: 3000 },
    { name: 'M249', segs: 100, perSegMs: 80, totalMs: 8000 },
    { name: 'M4A4', segs: 30, perSegMs: 90, totalMs: 2700 },
    { name: 'UMP-45', segs: 25, perSegMs: 90, totalMs: 2250 },
    { name: 'PP-Bizon', segs: 64, perSegMs: 80, totalMs: 5120 },
    { name: 'MAC-10', segs: 30, perSegMs: 75, totalMs: 2250 },
    { name: 'MP7', segs: 30, perSegMs: 64 / 0.85, totalMs: 2259 },
    { name: 'MP9', segs: 30, perSegMs: 70, totalMs: 2100 },
  ];
  for (const gt of gifTimings) {
    const p = presets.find((item) => item.name === gt.name)!;
    assert.equal(p.dots.length, gt.segs + 1, `${gt.name} dot count`);
    assert.equal(p.segments.length, gt.segs, `${gt.name} segment count`);
    assert.ok(
      p.segments.every((s) => Math.abs(s.durationMs / p.trigger.speed - gt.perSegMs) < 0.001),
      `${gt.name} per-segment duration mismatch`,
    );
    assert.equal(Math.round(getTotalDotDurationMs(p.segments, p.trigger.speed)), gt.totalMs, `${gt.name} total`);
    const bat = generateWindowsBatScript([p], p.id, 226.464);
    const pl = JSON.parse(bat.match(/\$payloadJson = '([^']*)'/)![1].replace(/''/g, "'")) as Array<{
      speed: number;
      baseSpeed?: number;
      steps: Array<{ ms: number }>;
    }>;
    const bs = pl[0].baseSpeed ?? pl[0].speed;
    const batTotalMs = pl[0].steps.reduce(
      (sum, st) => sum + Math.max(0.05, (st.ms * bs) / pl[0].speed),
      0,
    );
    assert.ok(Math.abs(batTotalMs - gt.totalMs) < 0.2, `${gt.name} .bat total ${batTotalMs} != ${gt.totalMs}`);
  }
  // Verify P90 matches VectorMap_Runner_46e0048d.bat (51 dots, 50 segments, 80.5ms base dur at 1.1x speed)
  const p90 = presets.find((item) => item.name === 'P90')!;
  assert.equal(p90.dots.length, 51);
  assert.equal(p90.segments.length, 50);
  assert.equal(p90.trigger.speed, 1.1);
  assert.ok(p90.segments.every((s) => Math.abs(s.durationMs - 80.5) < 0.001));
  assert.equal(Math.round(getTotalDotDurationMs(p90.segments, p90.trigger.speed)), 3659);
  // Verify AK47 matches VectorMap_Runner_46e0048d.bat (30 dots, 29 segments, seg 27 = 100ms, 324 steps)
  const ak47 = presets.find((item) => item.name === 'AK-47')!;
  assert.equal(ak47.dots.length, 30);
  assert.equal(ak47.segments.length, 29);
  assert.equal(ak47.segments[27].durationMs, 100);
  assert.equal(Math.round(getTotalDotDurationMs(ak47.segments, ak47.trigger.speed)), 3169);
  // Verify exact per-dot and total timing for all 8 updated/added pistol GIF presets in both app and .bat
  const pistolGifTimings: Array<{ name: string; segs: number; perSegMs: number; totalMs: number }> = [
    { name: 'Glock-18', segs: 20, perSegMs: 300, totalMs: 6000 },
    { name: 'USP-S', segs: 12, perSegMs: 340, totalMs: 4080 },
    { name: 'P250', segs: 13, perSegMs: 75, totalMs: 975 },
    { name: 'Dual Berettas', segs: 30, perSegMs: 60, totalMs: 1800 },
    { name: 'Five-SeveN', segs: 20, perSegMs: 15 / 0.35, totalMs: Math.round(300 / 0.35) },
    { name: 'Tec-9', segs: 18, perSegMs: 120, totalMs: 2160 },
    { name: 'CZ75-Auto', segs: 12, perSegMs: 40 / 0.15, totalMs: 3200 },
    { name: 'Desert Eagle', segs: 7, perSegMs: 150, totalMs: 1050 },
  ];
  for (const pt of pistolGifTimings) {
    const p = presets.find((item) => item.name === pt.name)!;
    assert.equal(p.dots.length, pt.segs + 1, `${pt.name} dot count`);
    assert.equal(p.segments.length, pt.segs, `${pt.name} segment count`);
    assert.ok(
      p.segments.every((s) => Math.abs(s.durationMs / p.trigger.speed - pt.perSegMs) < 0.001),
      `${pt.name} per-segment duration mismatch`,
    );
    assert.equal(Math.round(getTotalDotDurationMs(p.segments, p.trigger.speed)), pt.totalMs, `${pt.name} total`);
    const bat = generateWindowsBatScript([p], p.id, 226.464);
    const pl = JSON.parse(bat.match(/\$payloadJson = '([^']*)'/)![1].replace(/''/g, "'")) as Array<{
      speed: number;
      baseSpeed?: number;
      steps: Array<{ ms: number }>;
    }>;
    const bs = pl[0].baseSpeed ?? pl[0].speed;
    const batTotalMs = pl[0].steps.reduce(
      (sum, st) => sum + Math.max(0.05, (st.ms * bs) / pl[0].speed),
      0,
    );
    assert.ok(Math.abs(batTotalMs - pt.totalMs) < 0.25, `${pt.name} .bat total ${batTotalMs} != ${pt.totalMs}`);
  }
  const expectedTapIntervals: Record<string, number> = {
    'Glock-18': 150,
    P250: 150,
    'Five-SeveN': 150,
    'USP-S': 170,
    'Desert Eagle': 225,
    'Tec-9': 120,
    'CZ75-Auto': 120,
    'Dual Berettas': 120,
  };
  for (const [name, expMs] of Object.entries(expectedTapIntervals)) {
    const p = presets.find((item) => item.name === name)!;
    assert.equal(p.trigger.tapIntervalMs, expMs, `${name} tapIntervalMs mismatch`);
    const bat = generateWindowsBatScript([p], p.id, 226.464);
    const pl = JSON.parse(bat.match(/\$payloadJson = '([^']*)'/)![1].replace(/''/g, "'")) as Array<{
      tapIntervalMs: number;
      tapHoldMs: number;
    }>;
    assert.equal(pl[0].tapIntervalMs, expMs, `${name} .bat tapIntervalMs mismatch`);
    assert.equal(pl[0].tapHoldMs, 25, `${name} .bat tapHoldMs mismatch`);
  }
});

test('time-based repeated left click fires on fixed interval across evaluator, .bat, and .ahk', () => {
  assert.deepEqual(normalizeTapTiming(10, 50), { intervalMs: 20, holdMs: 15, cps: 50 });

  assert.deepEqual(getTimedClickState(0, 100, 25), {
    tapCount: 1, tapDown: true, intervalMs: 100, holdMs: 25, cps: 10,
  });
  assert.deepEqual(getTimedClickState(30, 100, 25), {
    tapCount: 1, tapDown: false, intervalMs: 100, holdMs: 25, cps: 10,
  });
  assert.deepEqual(getTimedClickState(105, 100, 25), {
    tapCount: 2, tapDown: true, intervalMs: 100, holdMs: 25, cps: 10,
  });
  assert.deepEqual(getTimedClickState(250, 100, 25), {
    tapCount: 3, tapDown: false, intervalMs: 100, holdMs: 25, cps: 10,
  });
  // Hold duration is clamped below interval - 5ms
  assert.deepEqual(getTimedClickState(18, 20, 80), {
    tapCount: 1, tapDown: false, intervalMs: 20, holdMs: 15, cps: 50,
  });

  const preset = getDefaultPresets().find((p) => p.name === 'Desert Eagle')!;
  preset.trigger.autoTapEnabled = true;
  preset.trigger.tapIntervalMs = 85;
  preset.trigger.tapHoldMs = 20;

  const ahkOn = generateAutoHotkeyScript(preset, 220);
  assert.ok(ahkOn.includes('vmTapInterval := 85'));
  assert.ok(ahkOn.includes('vmTapHold := 20'));
  assert.ok(ahkOn.includes('StartAutoTap('));
  assert.ok(ahkOn.includes('UpdateAutoTap()'));
  assert.ok(ahkOn.includes('ReleaseAutoTap()'));
  assert.ok(!ahkOn.includes('TriggerDotClick('));

  const preset2 = getDefaultPresets().find((p) => p.name === 'AUG')!;
  preset2.trigger.autoTapEnabled = false;
  const bat = generateWindowsBatScript([preset, preset2], preset.id, 220);
  assert.ok(bat.includes('"autoTap":true'));
  assert.ok(bat.includes('"autoTap":false'));
  assert.ok(bat.includes('"speed":0.15,"baseSpeed":0.1'));
  assert.ok(bat.includes('"speed":0.7,"baseSpeed":0.75'));
  assert.ok(bat.includes('"tapIntervalMs":85'));
  assert.ok(bat.includes('"tapHoldMs":20'));
  assert.ok(!bat.includes('"click":true'));
  assert.ok(bat.includes('WH_MOUSE_LL'));
  assert.ok(bat.includes('LLMHF_INJECTED'));
  assert.ok(bat.includes('Update-AutoTap'));
  assert.ok(!bat.includes('Trigger-DotClick'));
  assert.ok(bat.includes('Release-AutoTap'));
  assert.ok(bat.includes('ms interval'));
  assert.ok(bat.includes('$autoTapEnabled = [bool]$presets[$activeIdx].autoTap'));
  assert.ok(bat.includes('IsDown(84)')); // KeyT default toggleAutoTap
  assert.ok(bat.includes('Repeated Clicks: ON'));
  assert.ok(bat.includes('Repeated Clicks: OFF'));

  const batRemapped = generateWindowsBatScript([preset], preset.id, 220, undefined, {
    ...DEFAULT_KEYBINDS,
    toggleAutoTap: 'KeyG',
  });
  assert.ok(batRemapped.includes('IsDown(71)')); // KeyG

  preset.trigger.autoTapEnabled = false;
  const ahkOff = generateAutoHotkeyScript(preset, 220);
  assert.ok(!ahkOff.includes('StartAutoTap('));
});

test('generateWindowsBatScript embeds 3 customizable GTA-style radial wheels with Alt hold, scroll switch, atan2, deadzone, and live Add/Remove', () => {
  const presets = getDefaultPresets();
  const bat = generateWindowsBatScript(presets, presets[0].id, 260);
  assert.ok(bat.includes('class VectorMapRadialOverlay : Form'));
  assert.ok(bat.includes('double sliceDeg = 360.0 / count;'));
  assert.ok(bat.includes('Math.Atan2(dy, dx) * (180.0 / Math.PI)'));
  assert.ok(bat.includes('NormalizeLabelDeg('));
  assert.ok(bat.includes('if (norm > 90f && norm <= 270f) return norm - 180f;'));
  assert.ok(bat.includes('if (norm > 270f) return norm - 360f;'));
  assert.ok(bat.includes('UpdateLayeredWindow'));
  assert.ok(bat.includes('GetCursorPos'));
  assert.ok(bat.includes('XInputGetState'));
  assert.ok(bat.includes('GetStick([ref]$sx, [ref]$sy)'));
  assert.ok(bat.includes('GetMousePos([ref]$mx, [ref]$my)'));
  assert.ok(bat.includes('[float]$sx = 0; [float]$sy = 0'));
  assert.ok(bat.includes('[int]$mx = 0; [int]$my = 0'));
  assert.ok(bat.includes('IsDown(18)')); // VK_MENU (Alt)
  assert.ok(bat.includes('Inner deadzone'));
  assert.ok(bat.includes('CANCEL'));
  assert.ok(bat.includes('function Add-Preset('));
  assert.ok(bat.includes('function Remove-Preset('));
  assert.ok(bat.includes('System.Collections.Generic.List[object]'));
  assert.ok(bat.includes('hold 1-6 or Alt for 7 radials, scroll to cycle'));
  assert.ok(bat.includes('WM_MOUSEWHEEL = 0x020A'));
  assert.ok(bat.includes('ConsumeRadialWheelDelta()'));
  assert.ok(bat.includes('$radialWheels = New-Object System.Collections.Generic.List[object]'));
  assert.ok(bat.includes('$radialWheelIdx = 0'));
  assert.ok(bat.includes('$radialTriggerVk = 18'));
  assert.ok(bat.includes('WHEEL {0}/{1}{2}'));
  assert.ok(bat.includes('Keys 1-6/Alt or Scroll'));
  assert.ok(bat.includes('ResetSmoothAim()'));
  assert.ok(bat.includes('_cacheBmp'));
  assert.ok(bat.includes('"key":"1","vk":49'));
  assert.ok(bat.includes('"key":"6","vk":54'));
  assert.ok(bat.includes('"key":"Alt","vk":18'));
  const wheelsJsonMatch = bat.match(/\$wheelsJson = '([^']*)'/);
  assert.ok(wheelsJsonMatch);
  const parsedWheels = JSON.parse(wheelsJsonMatch[1].replace(/''/g, "'")) as Array<{ key: string; vk: number; indices: number[] }>;
  assert.equal(parsedWheels.length, 7);
  // Game cursor & focus handoff assertions
  assert.ok(bat.includes('EnterRadialMode('));
  assert.ok(bat.includes('ExitRadialMode()'));
  assert.ok(bat.includes('ForceForeground('));
  assert.ok(bat.includes('ClipCursor(IntPtr.Zero)'));
  assert.ok(bat.includes('SetCursorPos(cx, cy)'));
  assert.ok(bat.includes('AttachThreadInput('));
  assert.ok(bat.includes('WM_MOUSEMOVE'));
  assert.ok(bat.includes('GetRadialHookAim([ref]$hx, [ref]$hy)'));
  assert.ok(bat.includes('[float]$hx = 0; [float]$hy = 0'));
  assert.ok(bat.includes('IsRadialFocused()'));
  assert.ok(bat.includes('KeepRadialCursorFree()'));
  assert.ok(bat.includes('ShowWindow($radialForm.Handle, 5)'));
  assert.ok(bat.includes('protected override bool ShowWithoutActivation { get { return false; } }'));
  assert.ok(bat.includes('Cursor = Cursors.Default;'));
  assert.ok(bat.includes('cp.ExStyle |= 0x00080000 | 0x00000080 | 0x00000008;'));
  assert.ok(!bat.includes('cp.ExStyle |= 0x00080000 | 0x00000020 | 0x00000080 | 0x08000000 | 0x00000008;'));
  assert.ok(bat.includes('Cursor active on wheel'));
  assert.equal((bat.match(/\[VectorMapWin32\]::ExitRadialMode\(\)/g) ?? []).length, 3);
  // Verify balanced braces inside all three embedded C# Add-Type blocks
  const csharpBlocks = [...bat.matchAll(/Add-Type[^\r\n]*@"\r\n([\s\S]*?)\r\n"@/g)];
  assert.equal(csharpBlocks.length, 3, 'Expected Win32 core, RadialOverlay, and ScreenDetect C# blocks');
  for (const m of csharpBlocks) {
    let depth = 0;
    for (const ch of m[1]) {
      if (ch === '{') depth++;
      else if (ch === '}') depth--;
      assert.ok(depth >= 0, 'Unmatched closing brace in embedded C#');
    }
    assert.equal(depth, 0, 'Unclosed brace in embedded C#');
  }
});

test('generateWindowsBatScript registers every 0.05x speed step smoothly without 1.15x->1.20x cliff', () => {
  const presets = getDefaultPresets();
  const famas = presets.find((p) => p.name === 'FAMAS');
  assert.ok(famas);
  const bat = generateWindowsBatScript([famas], famas.id, 240);

  // Extract embedded JSON payload and verify fractional step durations sum to exact 2250.00ms
  const payloadMatch = bat.match(/\$payloadJson = '([^']*)'/);
  assert.ok(payloadMatch);
  const payload = JSON.parse(payloadMatch[1].replace(/''/g, "'")) as Array<{
    name: string;
    speed: number;
    steps: Array<{ dx: number; dy: number; ms: number }>;
  }>;
  const p = payload[0];
  const baseTotalMs = p.steps.reduce((acc, s) => acc + s.ms, 0);
  assert.ok(Math.abs(baseTotalMs - 2250) < 0.05, `Expected FAMAS steps sum 2250ms, got ${baseTotalMs}`);

  // Simulate the exact .bat step formula across every 0.05x increment from 0.05x to 5.00x
  const simTotalMs = (runtimeSpeed: number): number => {
    const baseSpeed = p.speed < 0.05 ? 0.6 : p.speed;
    return p.steps.reduce((sum, st) => sum + Math.max(0.05, (st.ms * baseSpeed) / runtimeSpeed), 0);
  };

  for (let i = 1; i < 100; i++) {
    const s1 = Number((i * 0.05).toFixed(2));
    const s2 = Number(((i + 1) * 0.05).toFixed(2));
    const t1 = simTotalMs(s1);
    const t2 = simTotalMs(s2);
    assert.ok(t2 < t1, `Expected ${s2}x (${t2.toFixed(2)}ms) to be faster than ${s1}x (${t1.toFixed(2)}ms)`);
    const actualRatio = t1 / t2;
    const expectedRatio = s2 / s1;
    assert.ok(
      Math.abs(actualRatio - expectedRatio) < 0.002,
      `Step ratio cliff between ${s1}x and ${s2}x: actual=${actualRatio.toFixed(5)} expected=${expectedRatio.toFixed(5)}`,
    );
  }

  // Specifically confirm 1.15x -> 1.20x is smooth (~4.35% change, no 3.9x jump)
  const t115 = simTotalMs(1.15);
  const t120 = simTotalMs(1.20);
  assert.ok(Math.abs(t115 / t120 - 1.20 / 1.15) < 0.0005);
  assert.ok(bat.includes('$nextStepAtMs += $targetMs'));
  assert.ok(bat.includes('$playSw = [System.Diagnostics.Stopwatch]::new()'));
});

test('generateWindowsBatScript immediately persists scale, speed, baseSpeed, and autoTap for active preset only', () => {
  const presets = getDefaultPresets();
  presets[0].name = "Bob's {Pull}, [Snap]";
  const mp9Idx = presets.findIndex((p) => p.name === 'MP9');
  assert.ok(mp9Idx > 0);
  const bat = generateWindowsBatScript(presets, presets[mp9Idx].id, 260);

  // Unique $payloadJson marker so self-patch never matches itself
  assert.equal((bat.match(/\$payloadJson = '/g) ?? []).length, 1);

  // Check immediate self-save wiring and safe write/locale rules
  assert.ok(bat.includes('function Save-ActivePresetToBat([int]$idx)'));
  assert.ok(bat.includes('PatchPresetInPayloadJson('));
  assert.ok(bat.includes('CultureInfo.InvariantCulture'));
  assert.ok(bat.includes('[System.IO.File]::Replace($tmpPath, $batPath, $null)'));
  assert.equal((bat.match(/\[void\]\(Save-ActivePresetToBat \$activeIdx\)/g) ?? []).length, 5);
  assert.ok(bat.includes("PSObject.Properties['baseSpeed']"));
  assert.ok(bat.includes('Saved to .bat :'));

  // Ensure no raw control characters slipped into C# char literals
  const csharpBlocks = [...bat.matchAll(/Add-Type[^\r\n]*@"\r\n([\s\S]*?)\r\n"@/g)];
  assert.equal(csharpBlocks.length, 3);
  for (const m of csharpBlocks) {
    assert.ok(!/[\x00-\x08\x0b\x0c\x0e-\x1f]/.test(m[1]), 'Unexpected control char in C# block');
    assert.ok(!m[1].includes("'\t'"), 'Unescaped tab char literal in C# block');
    assert.ok(!m[1].includes("'\r'"), 'Unescaped CR char literal in C# block');
    assert.ok(!m[1].includes("'\n'"), 'Unescaped LF char literal in C# block');
  }

  // Extract raw JSON objects and verify patching active preset leaves every other preset byte-for-byte intact
  const payloadMatch = bat.match(/\$payloadJson = '([^\r\n]*)'\r\n/);
  assert.ok(payloadMatch);
  const rawEscJson = payloadMatch[1];
  const oldJson = rawEscJson.replace(/''/g, "'");

  const splitTopLevelObjects = (json: string): string[] => {
    const out: string[] = [];
    let i = json.indexOf('[') + 1;
    while (i < json.length) {
      while (i < json.length && /[\s,]/.test(json[i])) i++;
      if (json[i] === ']') break;
      const start = i;
      let depth = 0;
      let inStr = false;
      while (i < json.length) {
        const c = json[i++];
        if (inStr) {
          if (c === '\\') i++;
          else if (c === '"') inStr = false;
        } else if (c === '"') inStr = true;
        else if (c === '{') depth++;
        else if (c === '}') {
          depth--;
          if (depth === 0) break;
        }
      }
      out.push(json.slice(start, i));
    }
    return out;
  };

  // Exact JS equivalent of SetTopLevelJsonField + PatchPresetInPayloadJson
  const patchPreset = (
    json: string,
    targetIdx: number,
    newScale: number,
    newSpeed: number,
    origBaseSpeed: number,
    newAutoTap: boolean,
  ): string => {
    const objs = splitTopLevelObjects(json);
    const fmt = (n: number, dec: number) => String(Number(n.toFixed(dec)));
    const safeBase = origBaseSpeed >= 0.05 ? origBaseSpeed : 0.6;
    const setField = (obj: string, key: string, rawVal: string, preserve: boolean, afterKey: string): string => {
      const re = new RegExp(`"${key}":(-?\\d+(?:\\.\\d+)?|true|false)`);
      // Only inspect top-level prefix before "steps":[
      const stepsPos = obj.indexOf('"steps":[');
      const head = stepsPos >= 0 ? obj.slice(0, stepsPos) : obj;
      const tail = stepsPos >= 0 ? obj.slice(stepsPos) : '';
      if (re.test(head)) {
        return preserve ? obj : head.replace(re, `"${key}":${rawVal}`) + tail;
      }
      const afterRe = new RegExp(`("${afterKey}":(?:-?\\d+(?:\\.\\d+)?|true|false))`);
      assert.ok(afterRe.test(head), `Missing anchor key ${afterKey}`);
      return head.replace(afterRe, `$1,"${key}":${rawVal}`) + tail;
    };
    let patched = objs[targetIdx];
    patched = setField(patched, 'scale', fmt(newScale, 2), false, 'loop');
    patched = setField(patched, 'speed', fmt(newSpeed, 2), false, 'scale');
    patched = setField(patched, 'baseSpeed', fmt(safeBase, 4), true, 'speed');
    patched = setField(patched, 'autoTap', newAutoTap ? 'true' : 'false', false, 'baseSpeed');
    objs[targetIdx] = patched;
    return `[${objs.join(',')}]`;
  };

  const beforeObjs = splitTopLevelObjects(oldJson);
  assert.equal(beforeObjs.length, 22);

  // Edit MP9 twice (scale 0.5 -> 0.8, speed 0.6 -> 1.15 -> 0.90)
  const after1 = patchPreset(oldJson, mp9Idx, 0.8, 1.15, 0.6, true);
  const after2 = patchPreset(after1, mp9Idx, 0.8, 0.9, 1.15, true);
  const afterObjs = splitTopLevelObjects(after2);

  for (let i = 0; i < beforeObjs.length; i++) {
    if (i === mp9Idx) continue;
    assert.equal(afterObjs[i], beforeObjs[i], `Preset index ${i} must stay byte-for-byte identical`);
  }

  const parsedAfter = JSON.parse(after2) as Array<{
    name: string;
    scale: number;
    speed: number;
    baseSpeed?: number;
    autoTap: boolean;
  }>;
  assert.equal(parsedAfter[0].name, "Bob's {Pull}, [Snap]");
  assert.equal(parsedAfter[mp9Idx].scale, 0.8);
  assert.equal(parsedAfter[mp9Idx].speed, 0.9);
  assert.equal(parsedAfter[mp9Idx].baseSpeed, 0.6); // preserved across 2nd speed edit!
  assert.equal(parsedAfter[mp9Idx].autoTap, true);
});



