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
  getDotClickState,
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
  assert.ok(bat.includes('Precision Sweep'));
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
  assert.ok(bat.includes('$p.vk -ne 69'));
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
  assert.ok(bat.includes('IsDown(33)'));  // PageUp (Speed up)
  assert.ok(bat.includes('IsDown(34)'));  // PageDown (Speed down)
  assert.ok(bat.includes('Playback speed:'));
  assert.ok(bat.includes('Show-HudPopup ("Speed: {0:N2}x" -f $speed)'));
  assert.ok(bat.includes('$targetMs = [Math]::Max(1.0, ([double]$st.ms * $baseSpeed) / $speed)'));
  assert.ok(bat.includes('-ForegroundColor $stateColor'));
  assert.ok(bat.includes('System.Diagnostics.Stopwatch'));
  assert.equal((bat.match(/VectorMap stopped\./g) ?? []).length, 1);
});

test('all 19 traced weapon presets have exact names, dot counts, and fast segments', () => {
  const presets = getDefaultPresets();
  const expected: Record<string, number> = {
    Bizon: 63,
    P90: 49,
    MP7: 29,
    AK47: 29,
    FAMAS: 24,
    'M4A1-S': 19,
    Galil: 34,
    M4A4: 29,
    M4A1: 19,
    AUG: 29,
    'SG 553': 29,
    'UMP-45': 24,
    'MAC-10': 29,
    'TEC-9': 31,
    DEAGLE: 6,
    CZ75A: 11,
    'Dual Berettas': 29,
    Glock: 19,
    'USP-S': 11,
  };
  for (const [name, count] of Object.entries(expected)) {
    const p = presets.find((item) => item.name === name);
    assert.ok(p, `Missing preset ${name}`);
    assert.equal(p.dots.length, count, `${name} dot count mismatch`);
    assert.equal(p.segments.length, count - 1, `${name} segment count mismatch`);
    assert.equal(p.mode, 'dots');
    assert.ok(p.segments.every((s) => s.durationMs <= 100), `${name} should use fast segment timing`);
  }
  assert.ok(presets.every((p) => p.trigger.speed === 0.25), 'Every preset should default to 0.25x speed');
  // Verify re-traced DEAGLE corners match picture exactly
  const deagle = presets.find((item) => item.name === 'DEAGLE')!;
  assert.deepEqual(
    deagle.dots.map((d) => ({ x: d.x, y: d.y })),
    [
      { x: -0.1116, y: -0.53 },
      { x: 0.1286, y: -0.2727 },
      { x: 0.2509, y: 0.0037 },
      { x: -0.2509, y: -0.0335 },
      { x: -0.1297, y: 0.2483 },
      { x: -0.0234, y: 0.53 },
    ],
  );
});

test('dot-synced repeated left click fires exactly 1 click per dot across evaluator, .bat, and .ahk', () => {
  assert.deepEqual(normalizeTapTiming(10, 50), { intervalMs: 20, holdMs: 15, cps: 50 });

  // 4 dots -> 3 segments of 100ms each at 1x speed
  const segs = [
    { id: 's1', fromId: 'd1', toId: 'd2', sensitivity: 1, durationMs: 100 },
    { id: 's2', fromId: 'd2', toId: 'd3', sensitivity: 1, durationMs: 100 },
    { id: 's3', fromId: 'd3', toId: 'd4', sensitivity: 1, durationMs: 100 },
  ];
  assert.deepEqual(getDotClickState(segs, 1, false, 0, 25), {
    tapCount: 1, tapDown: true, activeDotIndex: 0, totalDots: 4,
  });
  assert.deepEqual(getDotClickState(segs, 1, false, 50, 25), {
    tapCount: 1, tapDown: false, activeDotIndex: 0, totalDots: 4,
  });
  assert.deepEqual(getDotClickState(segs, 1, false, 105, 25), {
    tapCount: 2, tapDown: true, activeDotIndex: 1, totalDots: 4,
  });
  assert.deepEqual(getDotClickState(segs, 1, false, 200, 25), {
    tapCount: 3, tapDown: true, activeDotIndex: 2, totalDots: 4,
  });
  assert.deepEqual(getDotClickState(segs, 1, false, 305, 25), {
    tapCount: 4, tapDown: true, activeDotIndex: 3, totalDots: 4,
  });
  assert.deepEqual(getDotClickState(segs, 1, false, 350, 25), {
    tapCount: 4, tapDown: false, activeDotIndex: 3, totalDots: 4,
  });
  // At 2x speed, Dot 2 arrives at 50ms instead of 100ms
  assert.equal(getDotClickState(segs, 2, false, 52, 25).tapCount, 2);
  // With loopWhileHeld, cycle 2 starts at Dot 1 -> tapCount 5
  assert.equal(getDotClickState(segs, 1, true, 302, 25).tapCount, 5);

  const preset = getDefaultPresets().find((p) => p.name === 'DEAGLE')!;
  preset.trigger.autoTapEnabled = true;
  preset.trigger.tapHoldMs = 20;

  const ahkOn = generateAutoHotkeyScript(preset, 220);
  assert.ok(ahkOn.includes('vmTapHold := 20'));
  assert.ok(ahkOn.includes('TriggerDotClick('));
  assert.ok(ahkOn.includes('Final dot click (Dot 6)'));
  assert.ok(ahkOn.includes('UpdateAutoTap()'));
  assert.ok(ahkOn.includes('ReleaseAutoTap()'));

  const preset2 = getDefaultPresets().find((p) => p.name === 'CZ75A')!;
  preset2.trigger.autoTapEnabled = false;
  const bat = generateWindowsBatScript([preset, preset2], preset.id, 220);
  assert.ok(bat.includes('"autoTap":true'));
  assert.ok(bat.includes('"autoTap":false'));
  assert.ok(bat.includes('"dotCount":6'));
  assert.ok(bat.includes('"tapHoldMs":20'));
  assert.equal((bat.match(/"click":true/g) ?? []).length, 6 + 11);
  assert.ok(bat.includes('WH_MOUSE_LL'));
  assert.ok(bat.includes('LLMHF_INJECTED'));
  assert.ok(bat.includes('Trigger-DotClick'));
  assert.ok(bat.includes('Release-AutoTap'));
  assert.ok(bat.includes('1 click/dot'));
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
  assert.ok(!ahkOff.includes('TriggerDotClick('));
});


