import {
  DirectSample,
  DotNode,
  KeybindConfig,
  MappingPreset,
  PlaybackEvaluation,
  Point2D,
  SegmentConfig,
} from '../types';

export const DEFAULT_SEGMENT_SENSITIVITY = 1.0;
export const DEFAULT_SEGMENT_DURATION_MS = 100;
export const MIN_SENSITIVITY = 0.1;
export const MAX_SENSITIVITY = 5.0;
export const MIN_DURATION_MS = 15;
export const MAX_DURATION_MS = 2500;
export const MIN_MOVEMENT_SCALE = 0.1;
export const MAX_MOVEMENT_SCALE = 4.0;
export const MIN_AUTO_DOTS = 2;
export const MAX_AUTO_DOTS = 70;
export const DEFAULT_AUTO_DOTS = 6;
export const MIN_TAP_INTERVAL_MS = 20;
export const MAX_TAP_INTERVAL_MS = 2000;
export const DEFAULT_TAP_INTERVAL_MS = 120;
export const MIN_TAP_HOLD_MS = 5;
export const MAX_TAP_HOLD_MS = 200;
export const DEFAULT_TAP_HOLD_MS = 25;

/**
 * Clamps repeated left-click timing so press duration always leaves a clear
 * release gap inside each interval.
 */
export function normalizeTapTiming(
  intervalMs?: number,
  holdMs?: number,
): { intervalMs: number; holdMs: number; cps: number } {
  const safeInterval = Math.round(
    clamp(intervalMs ?? DEFAULT_TAP_INTERVAL_MS, MIN_TAP_INTERVAL_MS, MAX_TAP_INTERVAL_MS),
  );
  const maxHold = Math.max(MIN_TAP_HOLD_MS, Math.min(MAX_TAP_HOLD_MS, safeInterval - 5));
  const safeHold = Math.round(clamp(holdMs ?? DEFAULT_TAP_HOLD_MS, MIN_TAP_HOLD_MS, maxHold));
  return {
    intervalMs: safeInterval,
    holdMs: safeHold,
    cps: roundTo(1000 / safeInterval, 1),
  };
}

/**
 * Computes dot-synced left-click state: every dot in the path represents 1 click.
 * Click #1 fires at t=0 (Dot 1), Click #2 when reaching Dot 2, ..., Click #N at Dot N.
 */
export function getDotClickState(
  segments: SegmentConfig[],
  speed: number,
  loopWhileHeld: boolean,
  elapsedMs: number,
  holdMs = DEFAULT_TAP_HOLD_MS,
): { tapCount: number; tapDown: boolean; activeDotIndex: number; totalDots: number } {
  const totalDots = segments.length > 0 ? segments.length + 1 : 0;
  if (totalDots === 0) {
    return { tapCount: 0, tapDown: false, activeDotIndex: -1, totalDots: 0 };
  }
  const safeSpeed = clamp(speed, 0.1, 15);
  const safeHold = Math.round(clamp(holdMs, MIN_TAP_HOLD_MS, MAX_TAP_HOLD_MS));
  const segDurations = segments.map(
    (s) => clamp(s.durationMs, MIN_DURATION_MS, MAX_DURATION_MS) / safeSpeed,
  );
  const totalDurationMs = segDurations.reduce((sum, d) => sum + d, 0);
  const safeElapsed = Math.max(0, elapsedMs);

  let completedCycles = 0;
  let cycleTime = safeElapsed;
  if (totalDurationMs > 0 && safeElapsed >= totalDurationMs) {
    if (loopWhileHeld) {
      completedCycles = Math.floor(safeElapsed / totalDurationMs);
      cycleTime = safeElapsed % totalDurationMs;
    } else {
      const msSinceLastDot = safeElapsed - totalDurationMs;
      return {
        tapCount: totalDots,
        tapDown: msSinceLastDot < safeHold,
        activeDotIndex: totalDots - 1,
        totalDots,
      };
    }
  }

  let cursor = 0;
  let activeDotIndex = 0;
  let msSinceDot = cycleTime;
  for (let i = 0; i < segDurations.length; i++) {
    const nextCursor = cursor + segDurations[i];
    if (cycleTime >= nextCursor) {
      cursor = nextCursor;
      activeDotIndex = i + 1;
      msSinceDot = cycleTime - cursor;
    } else {
      break;
    }
  }

  return {
    tapCount: completedCycles * totalDots + activeDotIndex + 1,
    tapDown: msSinceDot < safeHold,
    activeDotIndex,
    totalDots,
  };
}

export const DEFAULT_KEYBINDS: KeybindConfig = {
  toggleAppEnabled: 'KeyP',
  toggleAutoTap: 'KeyT',
  prevPreset: 'BracketLeft',
  nextPreset: 'BracketRight',
  toggleMode: 'KeyM',
  resetLive: 'KeyR',
  sizeUp: 'Equal',
  sizeDown: 'Minus',
  speedUp: 'PageUp',
  speedDown: 'PageDown',
  openOfflineEditor: 'KeyE',
  exitRunner: 'Escape',
};

export function clamp(value: number, min: number, max: number): number {
  if (!Number.isFinite(value)) return min;
  return Math.min(max, Math.max(min, value));
}

export function roundTo(value: number, decimals = 2): number {
  const factor = 10 ** decimals;
  return Math.round(value * factor) / factor;
}

/**
 * Generates a short stable ID for dots, segments, and presets.
 */
export function makeId(prefix: string): string {
  const rand = Math.random().toString(36).slice(2, 8);
  return `${prefix}_${Date.now().toString(36)}_${rand}`;
}

/**
 * Keeps segment configurations strictly synced with the ordered list of dots.
 * Existing sensitivity & duration values are preserved for matching (fromId, toId) pairs.
 */
export function syncSegmentsWithDots(
  dots: DotNode[],
  existingSegments: SegmentConfig[],
): SegmentConfig[] {
  if (dots.length < 2) return [];
  const existingByPair = new Map<string, SegmentConfig>();
  for (const seg of existingSegments) {
    existingByPair.set(`${seg.fromId}->${seg.toId}`, seg);
  }

  const next: SegmentConfig[] = [];
  for (let i = 0; i < dots.length - 1; i++) {
    const from = dots[i];
    const to = dots[i + 1];
    const pairKey = `${from.id}->${to.id}`;
    const prev = existingByPair.get(pairKey);
    if (prev) {
      next.push(prev);
    } else {
      next.push({
        id: `seg_${from.id}_${to.id}`,
        fromId: from.id,
        toId: to.id,
        sensitivity: DEFAULT_SEGMENT_SENSITIVITY,
        durationMs: DEFAULT_SEGMENT_DURATION_MS,
      });
    }
  }
  return next;
}

/**
 * Computes the shortest distance from point P to line segment AB.
 */
export function distanceToSegment(p: Point2D, a: Point2D, b: Point2D): number {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const lenSq = abx * abx + aby * aby;
  if (lenSq <= 1e-9) {
    return Math.hypot(p.x - a.x, p.y - a.y);
  }
  const t = clamp(((p.x - a.x) * abx + (p.y - a.y) * aby) / lenSq, 0, 1);
  const projX = a.x + t * abx;
  const projY = a.y + t * aby;
  return Math.hypot(p.x - projX, p.y - projY);
}

export function getSegmentMidpoint(a: Point2D, b: Point2D): Point2D {
  return { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
}

export function getTotalDotDurationMs(segments: SegmentConfig[], speed = 1): number {
  const safeSpeed = clamp(speed, 0.1, 15);
  const raw = segments.reduce((sum, s) => sum + clamp(s.durationMs, MIN_DURATION_MS, MAX_DURATION_MS), 0);
  return raw / safeSpeed;
}

export interface EvaluateOptions {
  speed: number;
  /** Uniform overall movement resize factor (does not mutate dots) */
  movementScale?: number;
  sensitivityX: number;
  sensitivityY: number;
  invertY: boolean;
  loopWhileHeld: boolean;
  /** When 'toggle', completing a full trace resets progress and continues from the current position */
  behavior?: 'hold' | 'toggle';
  /** Scale factor converting normalized units to screen pixels */
  pixelScale: number;
}

/**
 * Evaluates the Dot Graph mapped movement offset at elapsed time `elapsedMs`.
 * Each segment's displacement is multiplied by that segment's own `sensitivity`
 * so users can dial per-segment strength independently.
 */
export function evaluateDotGraphAt(
  dots: DotNode[],
  segments: SegmentConfig[],
  elapsedMs: number,
  options: EvaluateOptions,
): PlaybackEvaluation {
  if (dots.length < 2 || segments.length === 0) {
    return {
      offset: { x: 0, y: 0 },
      progress: 0,
      activeSegmentIndex: -1,
      activeSegmentSensitivity: 1,
      totalDurationMs: 0,
      finished: true,
    };
  }

  const speed = clamp(options.speed, 0.1, 15);
  const safeElapsed = Math.max(0, elapsedMs);
  const segDurations = segments.map((s) => clamp(s.durationMs, MIN_DURATION_MS, MAX_DURATION_MS) / speed);
  const totalDurationMs = segDurations.reduce((sum, d) => sum + d, 0);

  if (totalDurationMs <= 0) {
    return {
      offset: { x: 0, y: 0 },
      progress: 1,
      activeSegmentIndex: segments.length - 1,
      activeSegmentSensitivity: segments[segments.length - 1].sensitivity,
      totalDurationMs: 0,
      finished: true,
    };
  }

  const isToggleContinue = options.behavior === 'toggle';
  let effectiveTime = safeElapsed;
  let finished = false;
  let completedCycles = 0;
  if (safeElapsed >= totalDurationMs) {
    if (isToggleContinue) {
      completedCycles = Math.floor(safeElapsed / totalDurationMs);
      effectiveTime = safeElapsed % totalDurationMs;
    } else if (options.loopWhileHeld) {
      effectiveTime = safeElapsed % totalDurationMs;
    } else {
      effectiveTime = totalDurationMs;
      finished = true;
    }
  }

  let accX = 0;
  let accY = 0;
  let fullDx = 0;
  let fullDy = 0;
  let cursorTime = 0;
  let activeIndex = 0;
  let activeSens = segments[0].sensitivity;
  let foundActive = false;

  const ySign = options.invertY ? -1 : 1;

  for (let i = 0; i < segments.length; i++) {
    const seg = segments[i];
    const from = dots[i];
    const to = dots[i + 1];
    if (!from || !to) break;

    const segDur = segDurations[i];
    const segSens = clamp(seg.sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY);
    const dx = (to.x - from.x) * segSens;
    const dy = (to.y - from.y) * segSens;
    fullDx += dx;
    fullDy += dy;

    if (foundActive) continue;

    if (effectiveTime > cursorTime + segDur || (effectiveTime === cursorTime + segDur && i === segments.length - 1)) {
      accX += dx;
      accY += dy;
      cursorTime += segDur;
      activeIndex = i;
      activeSens = segSens;
    } else if (effectiveTime === cursorTime + segDur) {
      accX += dx;
      accY += dy;
      activeIndex = i;
      activeSens = segSens;
      foundActive = true;
    } else {
      const localT = segDur > 0 ? clamp((effectiveTime - cursorTime) / segDur, 0, 1) : 1;
      accX += dx * localT;
      accY += dy * localT;
      activeIndex = i;
      activeSens = segSens;
      foundActive = true;
    }
  }

  const moveScale = clamp(options.movementScale ?? 1, MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE);
  const totalNormX = accX + completedCycles * fullDx;
  const totalNormY = accY + completedCycles * fullDy;

  return {
    offset: {
      x: totalNormX * moveScale * options.sensitivityX * options.pixelScale,
      y: totalNormY * moveScale * options.sensitivityY * options.pixelScale * ySign,
    },
    progress: clamp(effectiveTime / totalDurationMs, 0, 1),
    activeSegmentIndex: activeIndex,
    activeSegmentSensitivity: activeSens,
    totalDurationMs,
    finished,
  };
}

/**
 * Computes the static preview polyline of effective displaced coordinates
 * for Dot Graph mode (showing how each segment's sensitivity scales the path).
 */
export function buildEffectiveDotPolyline(
  dots: DotNode[],
  segments: SegmentConfig[],
  sensitivityX = 1,
  sensitivityY = 1,
  invertY = false,
  movementScale = 1,
): Point2D[] {
  if (dots.length === 0) return [];
  const ySign = invertY ? -1 : 1;
  const moveScale = clamp(movementScale, MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE);
  const result: Point2D[] = [{ x: dots[0].x, y: dots[0].y }];
  let curX = dots[0].x;
  let curY = dots[0].y;

  for (let i = 0; i < segments.length; i++) {
    const seg = segments[i];
    const from = dots[i];
    const to = dots[i + 1];
    if (!from || !to) break;
    const sens = clamp(seg.sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY);
    curX += (to.x - from.x) * sens * moveScale * sensitivityX;
    curY += (to.y - from.y) * sens * moveScale * sensitivityY * ySign;
    result.push({ x: curX, y: curY });
  }
  return result;
}

/**
 * Evaluates a Direct Mouse Input recording at elapsed time `elapsedMs`.
 */
export function evaluateDirectPathAt(
  samples: DirectSample[],
  elapsedMs: number,
  options: EvaluateOptions,
): PlaybackEvaluation {
  if (samples.length < 2) {
    return {
      offset: { x: 0, y: 0 },
      progress: 0,
      activeSegmentIndex: -1,
      activeSegmentSensitivity: 1,
      totalDurationMs: 0,
      finished: true,
    };
  }

  const speed = clamp(options.speed, 0.1, 15);
  const last = samples[samples.length - 1];
  const rawDuration = Math.max(0, last.t - samples[0].t);
  const totalDurationMs = rawDuration / speed;
  const ySign = options.invertY ? -1 : 1;

  const moveScale = clamp(options.movementScale ?? 1, MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE);

  if (totalDurationMs <= 0) {
    return {
      offset: {
        x: (last.x - samples[0].x) * moveScale * options.sensitivityX * options.pixelScale,
        y: (last.y - samples[0].y) * moveScale * options.sensitivityY * options.pixelScale * ySign,
      },
      progress: 1,
      activeSegmentIndex: -1,
      activeSegmentSensitivity: 1,
      totalDurationMs: 0,
      finished: true,
    };
  }

  const isToggleContinue = options.behavior === 'toggle';
  let effectiveTime = Math.max(0, elapsedMs);
  let finished = false;
  let completedCycles = 0;
  if (effectiveTime >= totalDurationMs) {
    if (isToggleContinue) {
      completedCycles = Math.floor(effectiveTime / totalDurationMs);
      effectiveTime = effectiveTime % totalDurationMs;
    } else if (options.loopWhileHeld) {
      effectiveTime = effectiveTime % totalDurationMs;
    } else {
      effectiveTime = totalDurationMs;
      finished = true;
    }
  }

  const targetRawT = samples[0].t + effectiveTime * speed;
  let lo = 0;
  let hi = samples.length - 1;
  while (hi - lo > 1) {
    const mid = (lo + hi) >> 1;
    if (samples[mid].t <= targetRawT) lo = mid;
    else hi = mid;
  }

  const s0 = samples[lo];
  const s1 = samples[hi];
  const span = Math.max(1e-6, s1.t - s0.t);
  const alpha = clamp((targetRawT - s0.t) / span, 0, 1);

  const fullDx = last.x - samples[0].x;
  const fullDy = last.y - samples[0].y;
  const relX = s0.x + (s1.x - s0.x) * alpha - samples[0].x + completedCycles * fullDx;
  const relY = s0.y + (s1.y - s0.y) * alpha - samples[0].y + completedCycles * fullDy;

  return {
    offset: {
      x: relX * moveScale * options.sensitivityX * options.pixelScale,
      y: relY * moveScale * options.sensitivityY * options.pixelScale * ySign,
    },
    progress: clamp(effectiveTime / totalDurationMs, 0, 1),
    activeSegmentIndex: lo,
    activeSegmentSensitivity: 1,
    totalDurationMs,
    finished,
  };
}

/**
 * Evaluates whichever mapping mode the preset is configured to use.
 */
export function evaluatePresetAt(
  preset: MappingPreset,
  elapsedMs: number,
  pixelScale: number,
): PlaybackEvaluation {
  const options: EvaluateOptions = {
    speed: preset.trigger.speed,
    movementScale: preset.trigger.movementScale ?? 1,
    sensitivityX: preset.trigger.sensitivityX,
    sensitivityY: preset.trigger.sensitivityY,
    invertY: preset.trigger.invertY,
    loopWhileHeld: preset.trigger.loopWhileHeld,
    behavior: preset.trigger.behavior,
    pixelScale,
  };
  if (preset.mode === 'dots' || (preset.mode === 'direct' && preset.dots.length >= 2 && preset.directSamples.length < 2)) {
    return evaluateDotGraphAt(preset.dots, preset.segments, elapsedMs, options);
  }
  if (preset.mode === 'direct' && preset.dots.length >= 2) {
    // When dots exist along a mouse track, evaluate the connected dot graph so
    // per-segment sensitivity adjustments and resizing immediately affect live playback.
    return evaluateDotGraphAt(preset.dots, preset.segments, elapsedMs, options);
  }
  return evaluateDirectPathAt(preset.directSamples, elapsedMs, options);
}

/**
 * Combines the active map offset and the user's live manual hand offset
 * without cancelling or modifying either vector.
 */
export function combineOffsets(mapOffset: Point2D, handOffset: Point2D): Point2D {
  return {
    x: mapOffset.x + handOffset.x,
    y: mapOffset.y + handOffset.y,
  };
}

/**
 * Applies a moving-average smoothing pass to Direct Input samples while
 * pinning the start and end points so anchors remain exact.
 */
export function smoothDirectSamples(samples: DirectSample[], radius = 2): DirectSample[] {
  if (samples.length <= 2 || radius <= 0) return samples;
  const result: DirectSample[] = [];
  for (let i = 0; i < samples.length; i++) {
    if (i === 0 || i === samples.length - 1) {
      result.push({ ...samples[i] });
      continue;
    }
    let sumX = 0;
    let sumY = 0;
    let count = 0;
    const start = Math.max(0, i - radius);
    const end = Math.min(samples.length - 1, i + radius);
    for (let j = start; j <= end; j++) {
      sumX += samples[j].x;
      sumY += samples[j].y;
      count++;
    }
    result.push({
      t: samples[i].t,
      x: sumX / count,
      y: sumY / count,
    });
  }
  return result;
}

/**
 * Mirrors direct samples around the initial sample along X or Y axis.
 */
export function mirrorDirectSamples(
  samples: DirectSample[],
  axis: 'x' | 'y',
): DirectSample[] {
  if (samples.length === 0) return samples;
  const origin = samples[0];
  return samples.map((s) => ({
    t: s.t,
    x: axis === 'x' ? origin.x - (s.x - origin.x) : s.x,
    y: axis === 'y' ? origin.y - (s.y - origin.y) : s.y,
  }));
}

/**
 * Reverses a direct input path while keeping timestamps monotonically increasing.
 */
export function reverseDirectSamples(samples: DirectSample[]): DirectSample[] {
  if (samples.length <= 1) return samples;
  const totalT = samples[samples.length - 1].t;
  const reversed = [...samples].reverse();
  return reversed.map((s) => ({
    t: Math.max(0, totalT - s.t),
    x: s.x,
    y: s.y,
  }));
}

/**
 * Normalizes a direct input path so it begins at (0, 0) and t = 0.
 */
export function normalizeDirectSamples(samples: DirectSample[]): DirectSample[] {
  if (samples.length === 0) return [];
  const t0 = samples[0].t;
  const x0 = samples[0].x;
  const y0 = samples[0].y;
  return samples.map((s) => ({
    t: Math.max(0, s.t - t0),
    x: s.x - x0,
    y: s.y - y0,
  }));
}

/**
 * Formats a KeyboardEvent.code into a clean human-readable label.
 */
export function formatKeyLabel(code: string): string {
  if (!code) return 'Left Click';
  if (code === 'MouseLeft') return 'Left Click';
  if (code === 'MouseRight') return 'Right Click';
  if (code === 'MouseMiddle') return 'Middle Click';
  if (code === 'Space') return 'Space';
  if (code === 'ShiftLeft') return 'Left Shift';
  if (code === 'ShiftRight') return 'Right Shift';
  if (code === 'ControlLeft') return 'Left Ctrl';
  if (code === 'ControlRight') return 'Right Ctrl';
  if (code === 'AltLeft') return 'Left Alt';
  if (code === 'AltRight') return 'Right Alt';
  if (code === 'Escape') return 'Esc';
  if (code === 'BracketLeft') return '[';
  if (code === 'BracketRight') return ']';
  if (code === 'Equal') return '+';
  if (code === 'Minus') return '-';
  if (code === 'Semicolon') return ';';
  if (code === 'Quote') return "'";
  if (code === 'Comma') return ',';
  if (code === 'Period') return '.';
  if (code === 'Slash') return '/';
  if (code === 'Backslash') return '\\';
  if (code === 'Backquote') return '`';
  if (code === 'ArrowUp') return 'Up';
  if (code === 'ArrowDown') return 'Down';
  if (code === 'ArrowLeft') return 'Left';
  if (code === 'ArrowRight') return 'Right';
  if (code === 'PageUp') return 'PgUp';
  if (code === 'PageDown') return 'PgDn';
  if (code.startsWith('Key')) return code.slice(3);
  if (code.startsWith('Digit')) return code.slice(5);
  if (code.startsWith('Numpad')) return `Num ${code.slice(6)}`;
  return code;
}

/**
 * Interpolates a DirectSample at normalized timestamp ratio u in [0, 1].
 */
export function interpolateSampleAtTimeRatio(
  samples: DirectSample[],
  u: number,
): DirectSample {
  if (samples.length === 0) return { t: 0, x: 0, y: 0 };
  if (samples.length === 1) return { ...samples[0] };
  const clampedU = clamp(u, 0, 1);
  const tStart = samples[0].t;
  const tEnd = samples[samples.length - 1].t;
  const targetT = tStart + (tEnd - tStart) * clampedU;

  let lo = 0;
  let hi = samples.length - 1;
  while (hi - lo > 1) {
    const mid = (lo + hi) >> 1;
    if (samples[mid].t <= targetT) lo = mid;
    else hi = mid;
  }

  const s0 = samples[lo];
  const s1 = samples[hi];
  const span = Math.max(1e-6, s1.t - s0.t);
  const alpha = clamp((targetT - s0.t) / span, 0, 1);
  return {
    t: Math.round(targetT),
    x: roundTo(s0.x + (s1.x - s0.x) * alpha, 4),
    y: roundTo(s0.y + (s1.y - s0.y) * alpha, 4),
  };
}

/**
 * Automatically places `dotCount` connected dots along a tracked mouse path.
 * Start and end dots anchor the track, while intermediate dots are placed at
 * random sorted positions along the path. Segment durations match the recorded cadence.
 */
export function sampleRandomDotsFromTrack(
  samples: DirectSample[],
  dotCount: number,
  rng: () => number = Math.random,
  anchor: Point2D = { x: 0, y: 0 },
): { dots: DotNode[]; segments: SegmentConfig[] } {
  const safeCount = clamp(Math.round(dotCount), MIN_AUTO_DOTS, MAX_AUTO_DOTS);
  if (samples.length < 2) {
    return { dots: [], segments: [] };
  }

  const ratios: number[] = [0, 1];
  const interiorNeeded = Math.max(0, safeCount - 2);
  const picked: number[] = [];
  const minGap = Math.min(0.035, 0.45 / Math.max(2, safeCount));

  let attempts = 0;
  while (picked.length < interiorNeeded && attempts < interiorNeeded * 25 + 60) {
    attempts++;
    const candidate = 0.04 + clamp(rng(), 0, 1) * 0.92;
    const tooClose = picked.some((p) => Math.abs(p - candidate) < minGap);
    if (!tooClose) {
      picked.push(candidate);
    }
  }
  while (picked.length < interiorNeeded) {
    picked.push(0.04 + clamp(rng(), 0, 1) * 0.92);
  }
  picked.sort((a, b) => a - b);

  const orderedRatios = [ratios[0], ...picked, ratios[1]];
  const sampled = orderedRatios.map((u) => interpolateSampleAtTimeRatio(samples, u));

  const dots: DotNode[] = sampled.map((s) => ({
    id: makeId('dot'),
    x: clamp(roundTo(anchor.x + s.x, 4), -1.15, 1.15),
    y: clamp(roundTo(anchor.y + s.y, 4), -1.15, 1.15),
  }));

  const segments: SegmentConfig[] = [];
  for (let i = 0; i < dots.length - 1; i++) {
    const dt = Math.max(MIN_DURATION_MS, Math.min(MAX_DURATION_MS, sampled[i + 1].t - sampled[i].t));
    segments.push({
      id: `seg_${dots[i].id}_${dots[i + 1].id}`,
      fromId: dots[i].id,
      toId: dots[i + 1].id,
      sensitivity: DEFAULT_SEGMENT_SENSITIVITY,
      durationMs: Math.round(dt),
    });
  }

  return { dots, segments };
}

function toAhkKeyName(code: string): string {
  if (code === 'MouseLeft') return 'LButton';
  if (code === 'MouseRight') return 'RButton';
  if (code === 'MouseMiddle') return 'MButton';
  if (code === 'Space') return 'Space';
  if (code === 'ShiftLeft') return 'LShift';
  if (code === 'ShiftRight') return 'RShift';
  if (code === 'ControlLeft') return 'LCtrl';
  if (code === 'ControlRight') return 'RCtrl';
  if (code === 'AltLeft') return 'LAlt';
  if (code === 'AltRight') return 'RAlt';
  if (code.startsWith('Key')) return code.slice(3).toLowerCase();
  if (code.startsWith('Digit')) return code.slice(5);
  return code;
}

/**
 * Generates a standalone Windows AutoHotkey v2 script using relative mouse_event
 * deltas so physical hand movement continues to work simultaneously while holding.
 */
export function generateAutoHotkeyScript(preset: MappingPreset, pixelScale = 260): string {
  const key = toAhkKeyName(preset.trigger.keyCode);
  const moveScale = clamp(preset.trigger.movementScale ?? 1, MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE);
  const speed = clamp(preset.trigger.speed, 0.2, 15);
  const ySign = preset.trigger.invertY ? -1 : 1;
  const autoTap = Boolean(preset.trigger.autoTapEnabled);
  const tapHoldMs = Math.round(clamp(preset.trigger.tapHoldMs ?? DEFAULT_TAP_HOLD_MS, MIN_TAP_HOLD_MS, MAX_TAP_HOLD_MS));

  const lines: string[] = [
    `; VectorMap PC Export — ${preset.name}`,
    `; AutoHotkey v2 script (hold-only, uses relative mouse deltas so hand input keeps working)`,
    `#Requires AutoHotkey v2.0`,
    `#SingleInstance Force`,
    ``,
    `MoveRelative(dx, dy) {`,
    `  DllCall("mouse_event", "UInt", 0x0001, "Int", Round(dx), "Int", Round(dy), "UInt", 0, "UPtr", 0)`,
    `}`,
  ];

  if (autoTap) {
    lines.push(
      ``,
      `; Repeated left-click synced to dots: 1 click per dot (${tapHoldMs}ms press)`,
      `vmTapHold := ${tapHoldMs}`,
      `vmTapDown := false`,
      `vmTapRelease := 0`,
      `TriggerDotClick(isInitialLmb := false) {`,
      `  global vmTapHold, vmTapDown, vmTapRelease`,
      `  if (isInitialLmb) {`,
      `    vmTapDown := true`,
      `    vmTapRelease := A_TickCount + vmTapHold`,
      `    return`,
      `  }`,
      `  if (vmTapDown) {`,
      `    Click "Up"`,
      `    Sleep 2`,
      `  }`,
      `  Click "Down"`,
      `  vmTapDown := true`,
      `  vmTapRelease := A_TickCount + vmTapHold`,
      `}`,
      `UpdateAutoTap() {`,
      `  global vmTapDown, vmTapRelease`,
      `  if (vmTapDown && A_TickCount >= vmTapRelease) {`,
      `    Click "Up"`,
      `    vmTapDown := false`,
      `  }`,
      `}`,
      `ReleaseAutoTap() {`,
      `  global vmTapDown`,
      `  if (vmTapDown) {`,
      `    Click "Up"`,
      `    vmTapDown := false`,
      `  }`,
      `}`,
    );
  }

  lines.push(``, `~${key}:: {`);
  if (autoTap) {
    lines.push(`  vmFirstDot := true`);
  }
  lines.push(`  while GetKeyState("${key}", "P") {`);

  const stopCheck = `if !GetKeyState("${key}", "P")`;
  const stopAction = autoTap
    ? `{\n        ReleaseAutoTap()\n        return\n      }`
    : `return`;

  if (preset.segments.length > 0 && preset.dots.length >= 2) {
    for (let i = 0; i < preset.segments.length; i++) {
      const seg = preset.segments[i];
      const from = preset.dots[i];
      const to = preset.dots[i + 1];
      if (!from || !to) continue;
      const sens = clamp(seg.sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY);
      const totalDx = (to.x - from.x) * sens * moveScale * preset.trigger.sensitivityX * pixelScale;
      const totalDy = (to.y - from.y) * sens * moveScale * preset.trigger.sensitivityY * pixelScale * ySign;
      const durMs = Math.max(MIN_DURATION_MS, Math.round(seg.durationMs / speed));
      const steps = Math.max(2, Math.round(durMs / 16));
      const stepDx = totalDx / steps;
      const stepDy = totalDy / steps;
      const sleepMs = Math.max(4, Math.round(durMs / steps));
      lines.push(`    ; Dot ${i + 1} -> Dot ${i + 2} (${sens.toFixed(2)}x)`);
      if (autoTap) {
        lines.push(`    TriggerDotClick(${key === 'LButton' && i === 0 ? 'vmFirstDot' : 'false'})`);
        if (key === 'LButton' && i === 0) lines.push(`    vmFirstDot := false`);
      }
      lines.push(`    Loop ${steps} {`);
      lines.push(`      ${stopCheck}`);
      lines.push(`        ${stopAction}`);
      if (autoTap) lines.push(`      UpdateAutoTap()`);
      lines.push(`      MoveRelative(${stepDx.toFixed(2)}, ${stepDy.toFixed(2)})`);
      lines.push(`      Sleep ${sleepMs}`);
      lines.push(`    }`);
    }
    if (autoTap) {
      lines.push(`    ; Final dot click (Dot ${preset.dots.length})`);
      lines.push(`    TriggerDotClick(false)`);
    }
  } else if (preset.directSamples.length >= 2) {
    for (let i = 1; i < preset.directSamples.length; i++) {
      const prev = preset.directSamples[i - 1];
      const cur = preset.directSamples[i];
      const dx = (cur.x - prev.x) * moveScale * preset.trigger.sensitivityX * pixelScale;
      const dy = (cur.y - prev.y) * moveScale * preset.trigger.sensitivityY * pixelScale * ySign;
      const sleepMs = Math.max(1, Math.round((cur.t - prev.t) / speed));
      lines.push(`    ${stopCheck}`);
      lines.push(`      ${autoTap ? '{\n      ReleaseAutoTap()\n      return\n    }' : 'return'}`);
      if (autoTap) lines.push(`    UpdateAutoTap()`);
      lines.push(`    MoveRelative(${dx.toFixed(2)}, ${dy.toFixed(2)})`);
      lines.push(`    Sleep ${sleepMs}`);
    }
  }

  if (!preset.trigger.loopWhileHeld) {
    if (autoTap) {
      lines.push(`    while (vmTapDown) {`);
      lines.push(`      UpdateAutoTap()`);
      lines.push(`      Sleep 2`);
      lines.push(`    }`);
    }
    lines.push(`    break`);
  }
  lines.push(`  }`);
  if (autoTap) {
    lines.push(`  ReleaseAutoTap()`);
  }
  lines.push(`}`);
  lines.push(``);
  return lines.join('\n');
}

/**
 * Converts a browser KeyboardEvent.code into a Windows Win32 Virtual-Key code.
 */
export function codeToWinVirtualKey(code: string): number {
  if (code === 'MouseLeft') return 0x01;
  if (code === 'MouseRight') return 0x02;
  if (code === 'MouseMiddle') return 0x04;
  if (code === 'Space') return 0x20;
  if (code === 'ShiftLeft') return 0xa0;
  if (code === 'ShiftRight') return 0xa1;
  if (code === 'ControlLeft') return 0xa2;
  if (code === 'ControlRight') return 0xa3;
  if (code === 'AltLeft') return 0xa4;
  if (code === 'AltRight') return 0xa5;
  if (code === 'Tab') return 0x09;
  if (code === 'CapsLock') return 0x14;
  if (code === 'Enter') return 0x0d;
  if (code === 'Escape') return 0x1b;
  if (code === 'Backspace') return 0x08;
  if (code === 'Insert') return 0x2d;
  if (code === 'Delete') return 0x2e;
  if (code === 'Home') return 0x24;
  if (code === 'End') return 0x23;
  if (code === 'PageUp') return 0x21;
  if (code === 'PageDown') return 0x22;
  if (code === 'ArrowLeft') return 0x25;
  if (code === 'ArrowUp') return 0x26;
  if (code === 'ArrowRight') return 0x27;
  if (code === 'ArrowDown') return 0x28;
  if (code === 'Semicolon') return 0xba;
  if (code === 'Equal') return 0xbb;
  if (code === 'Comma') return 0xbc;
  if (code === 'Minus') return 0xbd;
  if (code === 'Period') return 0xbe;
  if (code === 'Slash') return 0xbf;
  if (code === 'Backquote') return 0xc0;
  if (code === 'BracketLeft') return 0xdb;
  if (code === 'Backslash') return 0xdc;
  if (code === 'BracketRight') return 0xdd;
  if (code === 'Quote') return 0xde;
  if (/^Numpad[0-9]$/.test(code)) return 0x60 + Number(code.slice(6));
  if (/^Key[A-Z]$/.test(code)) return code.charCodeAt(3);
  if (/^Digit[0-9]$/.test(code)) return code.charCodeAt(5);
  if (/^F([1-9]|1[0-2])$/.test(code)) return 0x6f + Number(code.slice(1));
  return 0x01;
}

function escapePsSingleQuoted(value: string): string {
  return value.replace(/'/g, "''");
}

function sanitizeBatchTitle(value: string): string {
  return value.replace(/[&|<>^%"'!]/g, '').trim() || 'VectorMap';
}

/**
 * Generates a self-contained Windows .bat polyglot file (embedded PowerShell + Win32 mouse_event).
 * Works on Windows 10/11 by double-clicking with NO compilation, Node, Python, or AutoHotkey required.
 * Includes all presets, quick preset switching ([ / ]), live overall resize (+ / -),
 * hold-to-run with reset on release, and relative deltas so physical hand movement keeps working.
 */
export function generateWindowsBatScript(
  presets: MappingPreset[],
  activePresetId: string,
  pixelScale = 260,
  offlineEditorGzB64?: string,
  keybinds: KeybindConfig = DEFAULT_KEYBINDS,
): string {
  const kb: KeybindConfig = { ...DEFAULT_KEYBINDS, ...keybinds };
  const vkPower = codeToWinVirtualKey(kb.toggleAppEnabled);
  const vkTapToggle = codeToWinVirtualKey(kb.toggleAutoTap);
  const vkPrev = codeToWinVirtualKey(kb.prevPreset);
  const vkNext = codeToWinVirtualKey(kb.nextPreset);
  const vkSizeUp = codeToWinVirtualKey(kb.sizeUp);
  const vkSizeDown = codeToWinVirtualKey(kb.sizeDown);
  const vkSpeedUp = codeToWinVirtualKey(kb.speedUp);
  const vkSpeedDown = codeToWinVirtualKey(kb.speedDown);
  const vkEditor = codeToWinVirtualKey(kb.openOfflineEditor);
  const vkExit = codeToWinVirtualKey(kb.exitRunner);
  const lblPower = escapePsSingleQuoted(formatKeyLabel(kb.toggleAppEnabled));
  const lblTapToggle = escapePsSingleQuoted(formatKeyLabel(kb.toggleAutoTap));
  const lblPrev = escapePsSingleQuoted(formatKeyLabel(kb.prevPreset));
  const lblNext = escapePsSingleQuoted(formatKeyLabel(kb.nextPreset));
  const lblSizeUp = escapePsSingleQuoted(formatKeyLabel(kb.sizeUp));
  const lblSizeDown = escapePsSingleQuoted(formatKeyLabel(kb.sizeDown));
  const lblSpeedUp = escapePsSingleQuoted(formatKeyLabel(kb.speedUp));
  const lblSpeedDown = escapePsSingleQuoted(formatKeyLabel(kb.speedDown));
  const lblEditor = escapePsSingleQuoted(formatKeyLabel(kb.openOfflineEditor));
  const lblExit = escapePsSingleQuoted(formatKeyLabel(kb.exitRunner));
  const safePresets = presets.length > 0 ? presets : [];
  const startIdx = Math.max(
    0,
    safePresets.findIndex((p) => p.id === activePresetId),
  );
  const titleName = sanitizeBatchTitle(safePresets[startIdx]?.name ?? 'VectorMap');

  const presetPayload = safePresets.map((preset) => {
    const moveScale = clamp(preset.trigger.movementScale ?? 1, MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE);
    const speed = clamp(preset.trigger.speed, 0.2, 15);
    const ySign = preset.trigger.invertY ? -1 : 1;
    const steps: { dx: number; dy: number; ms: number; click?: boolean }[] = [];

    if (preset.segments.length > 0 && preset.dots.length >= 2) {
      for (let i = 0; i < preset.segments.length; i++) {
        const seg = preset.segments[i];
        const from = preset.dots[i];
        const to = preset.dots[i + 1];
        if (!from || !to) continue;
        const sens = clamp(seg.sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY);
        const totalDx = (to.x - from.x) * sens * preset.trigger.sensitivityX * pixelScale;
        const totalDy = (to.y - from.y) * sens * preset.trigger.sensitivityY * pixelScale * ySign;
        const durMs = Math.max(MIN_DURATION_MS, Math.round(seg.durationMs / speed));
        const slices = Math.max(1, Math.round(durMs / 8));
        const sliceMs = Math.max(2, Math.round(durMs / slices));
        for (let s = 0; s < slices; s++) {
          steps.push({
            dx: Number((totalDx / slices).toFixed(3)),
            dy: Number((totalDy / slices).toFixed(3)),
            ms: sliceMs,
            ...(s === 0 ? { click: true } : {}),
          });
        }
      }
      // Final dot click marker so total clicks === exact number of dots
      steps.push({ dx: 0, dy: 0, ms: 1, click: true });
    } else if (preset.directSamples.length >= 2) {
      for (let i = 1; i < preset.directSamples.length; i++) {
        const prev = preset.directSamples[i - 1];
        const cur = preset.directSamples[i];
        const totalDx = (cur.x - prev.x) * preset.trigger.sensitivityX * pixelScale;
        const totalDy = (cur.y - prev.y) * preset.trigger.sensitivityY * pixelScale * ySign;
        const ms = Math.max(2, Math.round((cur.t - prev.t) / speed));
        steps.push({
          dx: Number(totalDx.toFixed(3)),
          dy: Number(totalDy.toFixed(3)),
          ms,
        });
      }
    }

    const tapHoldMs = Math.round(clamp(preset.trigger.tapHoldMs ?? DEFAULT_TAP_HOLD_MS, MIN_TAP_HOLD_MS, MAX_TAP_HOLD_MS));
    const dotCount = preset.dots.length >= 2 ? preset.dots.length : 0;
    return {
      name: preset.name,
      mode: preset.mode === 'dots' ? 'Dot Graph' : 'Mouse Track',
      vk: codeToWinVirtualKey(preset.trigger.keyCode),
      keyLabel: formatKeyLabel(preset.trigger.keyCode),
      behavior: 'hold',
      loop: preset.trigger.loopWhileHeld,
      scale: Number(moveScale.toFixed(2)),
      speed: Number(speed.toFixed(2)),
      autoTap: Boolean(preset.trigger.autoTapEnabled),
      tapHoldMs,
      dotCount,
      steps,
    };
  });

  // Escape single quotes so preset names with special chars stay safe inside PowerShell literal
  const jsonText = JSON.stringify(presetPayload);

  const batLines: string[] = [
    `@echo off`,
    `title VectorMap - ${titleName}`,
    `set "VM_SELF=%~f0"`,
    `powershell -NoProfile -ExecutionPolicy Bypass -Command "$raw = [IO.File]::ReadAllText($env:VM_SELF); $s = '::#' + 'VM_PS1' + '#'; $e = '::#' + 'VM_PS1_END' + '#'; $i = $raw.IndexOf($s); if ($i -ge 0) { $rest = $raw.Substring($i + $s.Length); $j = $rest.IndexOf($e); if ($j -ge 0) { $rest = $rest.Substring(0, $j) }; Invoke-Expression $rest }"`,
    `if errorlevel 1 pause`,
    `exit /b`,
    `::#VM_PS1#`,
    `$ErrorActionPreference = 'Stop'`,
    `Add-Type -TypeDefinition @"`,
    `using System;`,
    `using System.Runtime.InteropServices;`,
    `using System.Threading;`,
    `public static class VectorMapWin32 {`,
    `  private const int WH_MOUSE_LL = 14;`,
    `  private const int WM_LBUTTONDOWN = 0x0201;`,
    `  private const int WM_LBUTTONUP = 0x0202;`,
    `  private const uint WM_QUIT = 0x0012;`,
    `  private const uint LLMHF_INJECTED = 0x00000001;`,
    `  private delegate IntPtr LowLevelMouseProc(int nCode, IntPtr wParam, IntPtr lParam);`,
    `  [StructLayout(LayoutKind.Sequential)] private struct POINT { public int x; public int y; }`,
    `  [StructLayout(LayoutKind.Sequential)] private struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData; public uint flags; public uint time; public IntPtr dwExtraInfo; }`,
    `  [StructLayout(LayoutKind.Sequential)] private struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public POINT pt; }`,
    `  [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vKey);`,
    `  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, int dx, int dy, uint dwData, UIntPtr dwExtraInfo);`,
    `  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);`,
    `  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hWnd, int nIndex);`,
    `  [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);`,
    `  [DllImport("user32.dll", SetLastError = true)] private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelMouseProc lpfn, IntPtr hMod, uint dwThreadId);`,
    `  [DllImport("user32.dll", SetLastError = true)] private static extern bool UnhookWindowsHookEx(IntPtr hhk);`,
    `  [DllImport("user32.dll")] private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);`,
    `  [DllImport("user32.dll")] private static extern int GetMessage(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax);`,
    `  [DllImport("user32.dll")] private static extern bool TranslateMessage(ref MSG lpMsg);`,
    `  [DllImport("user32.dll")] private static extern IntPtr DispatchMessage(ref MSG lpMsg);`,
    `  [DllImport("user32.dll")] private static extern bool PostThreadMessage(uint idThread, uint Msg, IntPtr wParam, IntPtr lParam);`,
    `  [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();`,
    `  [DllImport("kernel32.dll", CharSet = CharSet.Auto)] private static extern IntPtr GetModuleHandle(string lpModuleName);`,
    `  private static LowLevelMouseProc _mouseProc;`,
    `  private static IntPtr _hookId = IntPtr.Zero;`,
    `  private static Thread _hookThread;`,
    `  private static volatile uint _hookThreadId = 0;`,
    `  private static volatile bool _hookReady = false;`,
    `  private static volatile bool _physicalLeftDown = false;`,
    `  private static IntPtr MouseHookCallback(int nCode, IntPtr wParam, IntPtr lParam) {`,
    `    if (nCode >= 0) {`,
    `      int msg = wParam.ToInt32();`,
    `      if (msg == WM_LBUTTONDOWN || msg == WM_LBUTTONUP) {`,
    `        MSLLHOOKSTRUCT info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));`,
    `        if ((info.flags & LLMHF_INJECTED) == 0) {`,
    `          _physicalLeftDown = (msg == WM_LBUTTONDOWN);`,
    `        }`,
    `      }`,
    `    }`,
    `    return CallNextHookEx(_hookId, nCode, wParam, lParam);`,
    `  }`,
    `  public static void StartMouseHook() {`,
    `    if (_hookThread != null) return;`,
    `    _physicalLeftDown = (GetAsyncKeyState(0x01) & 0x8000) != 0;`,
    `    _mouseProc = MouseHookCallback;`,
    `    ManualResetEvent started = new ManualResetEvent(false);`,
    `    _hookThread = new Thread(() => {`,
    `      _hookThreadId = GetCurrentThreadId();`,
    `      _hookId = SetWindowsHookEx(WH_MOUSE_LL, _mouseProc, GetModuleHandle(null), 0);`,
    `      _hookReady = (_hookId != IntPtr.Zero);`,
    `      started.Set();`,
    `      if (_hookReady) {`,
    `        MSG msg;`,
    `        while (GetMessage(out msg, IntPtr.Zero, 0, 0) > 0) {`,
    `          TranslateMessage(ref msg);`,
    `          DispatchMessage(ref msg);`,
    `        }`,
    `        UnhookWindowsHookEx(_hookId);`,
    `        _hookId = IntPtr.Zero;`,
    `      }`,
    `      _hookReady = false;`,
    `    });`,
    `    _hookThread.IsBackground = true;`,
    `    _hookThread.Start();`,
    `    started.WaitOne(1000);`,
    `  }`,
    `  public static void StopMouseHook() {`,
    `    if (_hookThreadId != 0) { PostThreadMessage(_hookThreadId, WM_QUIT, IntPtr.Zero, IntPtr.Zero); }`,
    `    if (_hookThread != null) { _hookThread.Join(500); _hookThread = null; }`,
    `    _hookThreadId = 0; _hookReady = false;`,
    `  }`,
    `  public static void MakeClickThrough(IntPtr hWnd) {`,
    `    int ex = GetWindowLong(hWnd, -20);`,
    `    SetWindowLong(hWnd, -20, ex | 0x08000000 | 0x00000080 | 0x00000020 | 0x00000008);`,
    `  }`,
    `  public static void MoveRel(int dx, int dy) {`,
    `    mouse_event(0x0001, dx, dy, 0, UIntPtr.Zero);`,
    `  }`,
    `  public static void LeftDown() {`,
    `    mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);`,
    `  }`,
    `  public static void LeftUp() {`,
    `    mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);`,
    `  }`,
    `  public static bool IsDown(int vk) {`,
    `    if (vk == 0x01 && _hookReady) return _physicalLeftDown;`,
    `    return (GetAsyncKeyState(vk) & 0x8000) != 0;`,
    `  }`,
    `}`,
    `"@`,
    `[VectorMapWin32]::StartMouseHook()`,
    ``,
    `$payloadJson = '${escapePsSingleQuoted(jsonText)}'`,
    `$presets = $payloadJson | ConvertFrom-Json`,
    `if (-not ($presets -is [System.Array])) { $presets = @($presets) }`,
    `$activeIdx = ${startIdx}`,
    `$scale = [double]$presets[$activeIdx].scale`,
    `$speed = [double]$presets[$activeIdx].speed`,
    `if ($speed -lt 0.25) { $speed = 1.0 }`,
    `$scriptDir = Split-Path -Parent $env:VM_SELF`,
    `$editorPath = Join-Path $scriptDir 'VectorMap_Editor.html'`,
    `$prevPower = $false`,
    `$appEnabled = $true`,
    `$prevTapToggle = $false`,
    `$autoTapEnabled = [bool]$presets[$activeIdx].autoTap`,
    `$prevBracketL = $false`,
    `$prevBracketR = $false`,
    `$prevPlus = $false`,
    `$prevMinus = $false`,
    `$prevSpdUp = $false`,
    `$prevSpdDown = $false`,
    `$prevEditor = $false`,
    `$wasActive = $false`,
    `$prevTrigger = $false`,
    `$stepIdx = 0`,
    `$remX = 0.0`,
    `$remY = 0.0`,
    `$tapSw = [System.Diagnostics.Stopwatch]::new()`,
    `$tapIsDown = $false`,
    `$tapReleaseAtMs = 0.0`,
    `$tapFirstDot = $true`,
    `$hudForm = $null`,
    `$hudLabel = $null`,
    `$hudHideAt = 0`,
    `$hudActive = $false`,
    ``,
    `# Always-on-top click-through HUD popup banner on top of every screen`,
    `try {`,
    `  Add-Type -AssemblyName System.Windows.Forms,System.Drawing`,
    `  $hudForm = New-Object System.Windows.Forms.Form`,
    `  $hudForm.FormBorderStyle = 'None'`,
    `  $hudForm.StartPosition = 'Manual'`,
    `  $hudForm.TopMost = $true`,
    `  $hudForm.ShowInTaskbar = $false`,
    `  $hudForm.BackColor = [System.Drawing.Color]::FromArgb(14, 20, 31)`,
    `  $hudForm.Opacity = 0.92`,
    `  $hudForm.Size = New-Object System.Drawing.Size(340, 36)`,
    `  $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds`,
    `  $hudForm.Location = New-Object System.Drawing.Point([int](($scr.Width - 340) / 2), 18)`,
    `  $hudLabel = New-Object System.Windows.Forms.Label`,
    `  $hudLabel.Dock = 'Fill'`,
    `  $hudLabel.TextAlign = 'MiddleCenter'`,
    `  $hudLabel.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)`,
    `  $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(241, 245, 249)`,
    `  $hudForm.Controls.Add($hudLabel)`,
    `} catch {`,
    `  $hudForm = $null`,
    `}`,
    ``,
    `function Show-HudPopup([string]$msg, [string]$color = 'sky') {`,
    `  if ($null -eq $hudForm -or $null -eq $hudLabel) { return }`,
    `  try {`,
    `    $hudLabel.Text = $msg`,
    `    if ($color -eq 'amber') {`,
    `      $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(252, 211, 77)`,
    `    } elseif ($color -eq 'green') {`,
    `      $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(110, 231, 183)`,
    `    } else {`,
    `      $hudLabel.ForeColor = [System.Drawing.Color]::FromArgb(125, 211, 252)`,
    `    }`,
    `    $hudForm.TopMost = $true`,
    `    if (-not $hudActive) {`,
    `      [VectorMapWin32]::MakeClickThrough($hudForm.Handle)`,
    `      [void][VectorMapWin32]::ShowWindow($hudForm.Handle, 4)`,
    `      $hudActive = $true`,
    `    }`,
    `    $hudHideAt = [Environment]::TickCount + 1800`,
    `    [System.Windows.Forms.Application]::DoEvents()`,
    `  } catch {}`,
    `}`,
    ``,
    `$script:editorSizeKb = 0`,
    `function Extract-OfflineEditor {`,
    `  try {`,
    `    $raw = [IO.File]::ReadAllText($env:VM_SELF)`,
    `    $edTag = '::#' + 'VM_EDITOR_GZB64' + '#'`,
    `    $edIdx = $raw.IndexOf($edTag)`,
    `    if ($edIdx -lt 0) { return (Test-Path -LiteralPath $editorPath) }`,
    `    $b64 = ($raw.Substring($edIdx + $edTag.Length) -replace '\\s+', '')`,
    `    if (-not $b64) { return (Test-Path -LiteralPath $editorPath) }`,
    `    $gzBytes = [Convert]::FromBase64String($b64)`,
    `    $msIn = New-Object System.IO.MemoryStream(,$gzBytes)`,
    `    $gzip = New-Object System.IO.Compression.GZipStream($msIn, [System.IO.Compression.CompressionMode]::Decompress)`,
    `    $msOut = New-Object System.IO.MemoryStream`,
    `    $gzip.CopyTo($msOut)`,
    `    $gzip.Dispose()`,
    `    $msIn.Dispose()`,
    `    $newBytes = $msOut.ToArray()`,
    `    $msOut.Dispose()`,
    `    if (Test-Path -LiteralPath $editorPath) {`,
    `      $existing = Get-Item -LiteralPath $editorPath -Force`,
    `      if ($existing.IsReadOnly) { $existing.IsReadOnly = $false }`,
    `    }`,
    `    [IO.File]::WriteAllBytes($editorPath, $newBytes)`,
    `    $script:editorSizeKb = [int][Math]::Round($newBytes.Length / 1024.0)`,
    `    return $true`,
    `  } catch {`,
    `    Write-Host ("Could not extract offline editor: {0}" -f $_.Exception.Message) -ForegroundColor Yellow`,
    `    return (Test-Path -LiteralPath $editorPath)`,
    `  }`,
    `}`,
    ``,
    `function Open-OfflineEditor {`,
    `  if (-not (Extract-OfflineEditor)) {`,
    `    Write-Host "Offline editor file not found next to this .bat." -ForegroundColor Yellow`,
    `    Show-HudPopup "Offline Editor Not Found" "amber"`,
    `    return`,
    `  }`,
    `  Show-HudPopup "Opening Offline Editor..." "green"`,
    `  $ver = (Get-Item -LiteralPath $editorPath -Force).LastWriteTimeUtc.Ticks`,
    `  $uri = ([Uri]$editorPath).AbsoluteUri`,
    `  $appUri = "\${uri}?v=$ver"`,
    `  $edgePaths = @(`,
    `    "\${env:ProgramFiles(x86)}\\Microsoft\\Edge\\Application\\msedge.exe",`,
    `    "$env:ProgramFiles\\Microsoft\\Edge\\Application\\msedge.exe"`,
    `  )`,
    `  foreach ($ep in $edgePaths) {`,
    `    if (Test-Path -LiteralPath $ep) {`,
    `      Start-Process -FilePath $ep -ArgumentList "--app=$appUri"`,
    `      return`,
    `    }`,
    `  }`,
    `  $chromePaths = @(`,
    `    "$env:ProgramFiles\\Google\\Chrome\\Application\\chrome.exe",`,
    `    "$env:LocalAppData\\Google\\Chrome\\Application\\chrome.exe"`,
    `  )`,
    `  foreach ($cp in $chromePaths) {`,
    `    if (Test-Path -LiteralPath $cp) {`,
    `      Start-Process -FilePath $cp -ArgumentList "--app=$appUri"`,
    `      return`,
    `    }`,
    `  }`,
    `  Start-Process -FilePath $editorPath`,
    `}`,
    ``,
    `$hasEditor = Extract-OfflineEditor`,
    ``,
    `function Show-Header {`,
    `  $p = $presets[$activeIdx]`,
    `  $Host.UI.RawUI.WindowTitle = "VectorMap - $($p.name)"`,
    `  Clear-Host`,
    `  Write-Host ("{0}  ({1}/{2})  |  {3}" -f $p.name, ($activeIdx + 1), $presets.Count, $p.mode) -ForegroundColor Cyan`,
    `  Write-Host "------------------------------------------------------------" -ForegroundColor DarkGray`,
    `  $stateTxt = if ($appEnabled) { "ON" } else { "OFF (PAUSED)" }`,
    `  $stateColor = if ($appEnabled) { "Green" } else { "Yellow" }`,
    `  Write-Host ("App status    : {0}   (press ${lblPower} to turn ON/OFF)" -f $stateTxt) -ForegroundColor $stateColor`,
    `  Write-Host ("Trigger key   : {0} (hold)" -f $p.keyLabel)`,
    `  Write-Host ("Overall size  : {0:N2}x   (press ${lblSizeUp} / ${lblSizeDown} to resize live)" -f $scale)`,
    `  Write-Host ("Playback speed: {0:N2}x   (press ${lblSpeedUp} / ${lblSpeedDown} to adjust live)" -f $speed)`,
    `$tapTxt = if ($autoTapEnabled) { "ON (1 click/dot, {0} dots, {1}ms press)" -f $p.dotCount, $p.tapHoldMs } else { "OFF" }`,
    `  $tapColor = if ($autoTapEnabled) { "Cyan" } else { "DarkGray" }`,
    `  Write-Host ("Auto-tap LMB  : {0}   (press ${lblTapToggle} to toggle)" -f $tapTxt) -ForegroundColor $tapColor`,
    `  Write-Host ("Switch preset : ${lblPrev} / ${lblNext}")`,
    `  if ($hasEditor) {`,
    `    $edInfo = if ($script:editorSizeKb -gt 0) { "VectorMap_Editor.html - $($script:editorSizeKb) KB" } else { "VectorMap_Editor.html" }`,
    `    Write-Host ("Offline editor: ${lblEditor}   ($edInfo)")`,
    `  }`,
    `  Write-Host ("Exit          : ${lblExit}")`,
    `  Write-Host ""`,
    `  Write-Host "Ready. Relative deltas keep your physical mouse working." -ForegroundColor Gray`,
    `}`,
    ``,
    `function Release-AutoTap([bool]$sendUp = $true) {`,
    `  if ($script:tapIsDown -and $sendUp) {`,
    `    [VectorMapWin32]::LeftUp()`,
    `  }`,
    `  $script:tapIsDown = $false`,
    `  $script:tapSw.Reset()`,
    `  $script:tapReleaseAtMs = 0.0`,
    `  $script:tapFirstDot = $true`,
    `}`,
    ``,
    `function Trigger-DotClick($presetObj, [bool]$tapOn) {`,
    `  if (-not $tapOn) { return }`,
    `  $hldMs = [double][Math]::Max(5, [Math]::Min(200, [int]$presetObj.tapHoldMs))`,
    `  if ($script:tapFirstDot -and [int]$presetObj.vk -eq 1) {`,
    `    # Physical left click just started the hold on Dot 1`,
    `    $script:tapFirstDot = $false`,
    `    $script:tapIsDown = $true`,
    `    $script:tapSw.Restart()`,
    `    $script:tapReleaseAtMs = $hldMs`,
    `    return`,
    `  }`,
    `  $script:tapFirstDot = $false`,
    `  if ($script:tapIsDown) {`,
    `    [VectorMapWin32]::LeftUp()`,
    `    [System.Threading.Thread]::Sleep(2)`,
    `  }`,
    `  [VectorMapWin32]::LeftDown()`,
    `  $script:tapIsDown = $true`,
    `  $script:tapSw.Restart()`,
    `  $script:tapReleaseAtMs = $hldMs`,
    `}`,
    ``,
    `function Update-AutoTap($presetObj, [bool]$tapOn) {`,
    `  if (-not $tapOn) { return }`,
    `  if ($script:tapIsDown -and $script:tapSw.Elapsed.TotalMilliseconds -ge $script:tapReleaseAtMs) {`,
    `    [VectorMapWin32]::LeftUp()`,
    `    $script:tapIsDown = $false`,
    `  }`,
    `}`,
    ``,
    `Show-Header`,
    `Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"`,
    ``,
    `try {`,
    `while ($true) {`,
    `  if ($hudActive -and ([Environment]::TickCount - $hudHideAt) -ge 0) {`,
    `    $hudForm.Hide()`,
    `    $hudActive = $false`,
    `  }`,
    `  if ($hudActive) { [System.Windows.Forms.Application]::DoEvents() }`,
    ``,
    `  if ([VectorMapWin32]::IsDown(${vkExit})) { break }`,
    ``,
    `  $bL = [VectorMapWin32]::IsDown(${vkPrev})`,
    `  $bR = [VectorMapWin32]::IsDown(${vkNext})`,
    `  if ($bL -and -not $prevBracketL) {`,
    `    Release-AutoTap $true`,
    `    $activeIdx = ($activeIdx - 1 + $presets.Count) % $presets.Count`,
    `    $scale = [double]$presets[$activeIdx].scale`,
    `    $speed = [double]$presets[$activeIdx].speed`,
    `    $autoTapEnabled = [bool]$presets[$activeIdx].autoTap`,
    `    $stepIdx = 0; $remX = 0.0; $remY = 0.0`,
    `    Show-Header`,
    `    Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"`,
    `  }`,
    `  if ($bR -and -not $prevBracketR) {`,
    `    Release-AutoTap $true`,
    `    $activeIdx = ($activeIdx + 1) % $presets.Count`,
    `    $scale = [double]$presets[$activeIdx].scale`,
    `    $speed = [double]$presets[$activeIdx].speed`,
    `    $autoTapEnabled = [bool]$presets[$activeIdx].autoTap`,
    `    $stepIdx = 0; $remX = 0.0; $remY = 0.0`,
    `    Show-Header`,
    `    Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"`,
    `  }`,
    `  $prevBracketL = $bL; $prevBracketR = $bR`,
    ``,
    `  $p = $presets[$activeIdx]`,
    `  $pKey = [VectorMapWin32]::IsDown(${vkSizeUp})`,
    `  $mKey = [VectorMapWin32]::IsDown(${vkSizeDown})`,
    `  if ($pKey -and -not $prevPlus) {`,
    `    $scale = [Math]::Min(4.0, [Math]::Round($scale + 0.1, 2))`,
    `    Show-Header`,
    `    Show-HudPopup ("Size: {0:N2}x" -f $scale) "sky"`,
    `  }`,
    `  if ($mKey -and -not $prevMinus) {`,
    `    $scale = [Math]::Max(0.1, [Math]::Round($scale - 0.1, 2))`,
    `    Show-Header`,
    `    Show-HudPopup ("Size: {0:N2}x" -f $scale) "sky"`,
    `  }`,
    `  $prevPlus = $pKey; $prevMinus = $mKey`,
    ``,
    `  $suKey = ($p.vk -ne ${vkSpeedUp}) -and [VectorMapWin32]::IsDown(${vkSpeedUp})`,
    `  $sdKey = ($p.vk -ne ${vkSpeedDown}) -and [VectorMapWin32]::IsDown(${vkSpeedDown})`,
    `  if ($suKey -and -not $prevSpdUp) {`,
    `    $spStep = if ($speed -lt 3.0) { 0.25 } elseif ($speed -lt 6.0) { 0.5 } else { 1.0 }`,
    `    $speed = [Math]::Min(15.0, [Math]::Round($speed + $spStep, 2))`,
    `    Show-Header`,
    `    Show-HudPopup ("Speed: {0:N2}x" -f $speed) "sky"`,
    `  }`,
    `  if ($sdKey -and -not $prevSpdDown) {`,
    `    $spStep = if ($speed -le 3.0) { 0.25 } elseif ($speed -le 6.0) { 0.5 } else { 1.0 }`,
    `    $speed = [Math]::Max(0.25, [Math]::Round($speed - $spStep, 2))`,
    `    Show-Header`,
    `    Show-HudPopup ("Speed: {0:N2}x" -f $speed) "sky"`,
    `  }`,
    `  $prevSpdUp = $suKey; $prevSpdDown = $sdKey`,
    ``,
    `  $eKey = ($p.vk -ne ${vkEditor}) -and [VectorMapWin32]::IsDown(${vkEditor})`,
    `  if ($eKey -and -not $prevEditor -and $hasEditor) {`,
    `    Open-OfflineEditor`,
    `  }`,
    `  $prevEditor = $eKey`,
    ``,
    `  $pwKey = ($p.vk -ne ${vkPower}) -and [VectorMapWin32]::IsDown(${vkPower})`,
    `  if ($pwKey -and -not $prevPower) {`,
    `    $appEnabled = -not $appEnabled`,
    `    if (-not $appEnabled) {`,
    `      Release-AutoTap $true`,
    `      $wasActive = $false; $stepIdx = 0; $remX = 0.0; $remY = 0.0`,
    `      Show-HudPopup "App Functioning: OFF (Paused)" "amber"`,
    `    } else {`,
    `      Show-HudPopup ("App Functioning: ON - {0}" -f $p.name) "sky"`,
    `    }`,
    `    Show-Header`,
    `  }`,
    `  $prevPower = $pwKey`,
    ``,
    `  $ttKey = ($p.vk -ne ${vkTapToggle}) -and [VectorMapWin32]::IsDown(${vkTapToggle})`,
    `  if ($ttKey -and -not $prevTapToggle) {`,
    `    $autoTapEnabled = -not $autoTapEnabled`,
    `    $presets[$activeIdx].autoTap = $autoTapEnabled`,
    `    if (-not $autoTapEnabled) {`,
    `      Release-AutoTap $true`,
    `      Show-HudPopup ("Repeated Clicks: OFF - {0}" -f $p.name) "amber"`,
    `    } else {`,
    `      Show-HudPopup ("Repeated Clicks: ON - {0}" -f $p.name) "sky"`,
    `    }`,
    `    Show-Header`,
    `  }`,
    `  $prevTapToggle = $ttKey`,
    ``,
    `  $trigDown = [VectorMapWin32]::IsDown([int]$p.vk)`,
    `  $shouldRun = $false`,
    `  if ($appEnabled) {`,
    `    if ($trigDown -and -not $prevTrigger) {`,
    `      Show-HudPopup ("Active: {0}" -f $p.name) "sky"`,
    `      $script:tapFirstDot = $true`,
    `    }`,
    `    $shouldRun = $trigDown`,
    `  }`,
    `  $prevTrigger = $trigDown`,
    ``,
    `  if ($shouldRun) {`,
    `    $wasActive = $true`,
    `    Update-AutoTap $p $autoTapEnabled`,
    `    if ($stepIdx -lt $p.steps.Count) {`,
    `      $st = $p.steps[$stepIdx]`,
    `      if ($autoTapEnabled -and [bool]$st.click) {`,
    `        Trigger-DotClick $p $autoTapEnabled`,
    `      }`,
    `      $remX += ([double]$st.dx * $scale)`,
    `      $remY += ([double]$st.dy * $scale)`,
    `      $ix = [int][Math]::Round($remX)`,
    `      $iy = [int][Math]::Round($remY)`,
    `      if ($ix -ne 0 -or $iy -ne 0) {`,
    `        [VectorMapWin32]::MoveRel($ix, $iy)`,
    `        $remX -= $ix`,
    `        $remY -= $iy`,
    `      }`,
    `      $stepIdx++`,
    `      $baseSpeed = [double]$p.speed; if ($baseSpeed -lt 0.25) { $baseSpeed = 1.0 }`,
    `      $targetMs = [Math]::Max(1.0, ([double]$st.ms * $baseSpeed) / $speed)`,
    `      $sw = [System.Diagnostics.Stopwatch]::StartNew()`,
    `      while ($sw.Elapsed.TotalMilliseconds -lt $targetMs) {`,
    `        if (-not [VectorMapWin32]::IsDown([int]$p.vk)) { break }`,
    `        Update-AutoTap $p $autoTapEnabled`,
    `        $remWait = $targetMs - $sw.Elapsed.TotalMilliseconds`,
    `        if ($remWait -gt 4) { [System.Threading.Thread]::Sleep(1) } else { [System.Threading.Thread]::SpinWait(150) }`,
    `      }`,
    `      $sw.Stop()`,
    `      if ($stepIdx -ge $p.steps.Count -and $p.loop) {`,
    `        $stepIdx = 0`,
    `        $remX = 0.0`,
    `        $remY = 0.0`,
    `        Show-HudPopup ("Trace Reset - Continuing: {0}" -f $p.name) "sky"`,
    `      }`,
    `      continue`,
    `    } elseif ($autoTapEnabled -and $script:tapIsDown) {`,
    `      Start-Sleep -Milliseconds 1`,
    `      continue`,
    `    }`,
    `  } elseif ($wasActive) {`,
    `    Release-AutoTap $true`,
    `    $wasActive = $false`,
    `    $stepIdx = 0`,
    `    $remX = 0.0`,
    `    $remY = 0.0`,
    `    Show-HudPopup "Reset" "amber"`,
    `  }`,
    ``,
    `  Start-Sleep -Milliseconds 10`,
    `}`,
    `} finally {`,
    `  Release-AutoTap $true`,
    `  [VectorMapWin32]::StopMouseHook()`,
    `  if ($null -ne $hudForm) { $hudForm.Close(); $hudForm.Dispose() }`,
    `}`,
    `Write-Host "VectorMap stopped." -ForegroundColor Gray`,
    `::#VM_PS1_END#`,
  ];

  const cleanEditorB64 = offlineEditorGzB64?.replace(/\s+/g, '') ?? '';
  if (cleanEditorB64.length > 0) {
    batLines.push(`::#VM_EDITOR_GZB64#`);
    for (let i = 0; i < cleanEditorB64.length; i += 120) {
      batLines.push(cleanEditorB64.slice(i, i + 120));
    }
  }
  batLines.push(``);

  return batLines.join('\r\n');
}

/**
 * Generates a lightweight Windows .bat launcher that opens VectorMap in standalone
 * desktop-app mode via Edge or Chrome (falling back to the default browser).
 */
export function generateLauncherBatScript(appUrl: string): string {
  const safeUrl = (appUrl.trim() || 'http://localhost:3000').replace(/"/g, '');
  return [
    `@echo off`,
    `title VectorMap Launcher`,
    `set "VM_URL=${safeUrl}"`,
    `if exist "%ProgramFiles(x86)%\\Microsoft\\Edge\\Application\\msedge.exe" (`,
    `  start "" "%ProgramFiles(x86)%\\Microsoft\\Edge\\Application\\msedge.exe" --app="%VM_URL%"`,
    `  exit /b`,
    `)`,
    `if exist "%ProgramFiles%\\Microsoft\\Edge\\Application\\msedge.exe" (`,
    `  start "" "%ProgramFiles%\\Microsoft\\Edge\\Application\\msedge.exe" --app="%VM_URL%"`,
    `  exit /b`,
    `)`,
    `where msedge >nul 2>nul`,
    `if %errorlevel%==0 (`,
    `  start "" msedge --app="%VM_URL%"`,
    `  exit /b`,
    `)`,
    `if exist "%ProgramFiles%\\Google\\Chrome\\Application\\chrome.exe" (`,
    `  start "" "%ProgramFiles%\\Google\\Chrome\\Application\\chrome.exe" --app="%VM_URL%"`,
    `  exit /b`,
    `)`,
    `if exist "%LocalAppData%\\Google\\Chrome\\Application\\chrome.exe" (`,
    `  start "" "%LocalAppData%\\Google\\Chrome\\Application\\chrome.exe" --app="%VM_URL%"`,
    `  exit /b`,
    `)`,
    `where chrome >nul 2>nul`,
    `if %errorlevel%==0 (`,
    `  start "" chrome --app="%VM_URL%"`,
    `  exit /b`,
    `)`,
    `start "" "%VM_URL%"`,
    `exit /b`,
    ``,
  ].join('\r\n');
}

/**
 * Computes stroke width proportional to a segment's sensitivity multiplier.
 */
export function getSegmentStrokeWidth(sensitivity: number, isSelected: boolean): number {
  const base = 1.6 + clamp(sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY) * 0.9;
  return isSelected ? base + 1.4 : base;
}
