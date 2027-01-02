import {
  DirectSample,
  DotNode,
  KeybindConfig,
  MappingPreset,
  PlaybackEvaluation,
  Point2D,
  RadialWheelConfig,
  ScreenDetectRegion,
  SegmentConfig,
} from '../types';
import {
  DEFAULT_WHEEL_ASSIGNMENTS,
  formatWheelKeyLabel,
  wheelOpenKeyToWinVk,
} from './radialMenu';
import {
  buildScreenDetectAliasPayload,
  buildScreenDetectIconPayload,
  normalizeScreenDetectRegion,
} from './screenDetect';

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
 * Computes time-based repeated left-click state: fires click #1 at t=0,
 * then repeats strictly every `intervalMs` milliseconds while held.
 */
export function getTimedClickState(
  elapsedMs: number,
  intervalMs?: number,
  holdMs?: number,
): { tapCount: number; tapDown: boolean; intervalMs: number; holdMs: number; cps: number } {
  const { intervalMs: safeInterval, holdMs: safeHold, cps } = normalizeTapTiming(intervalMs, holdMs);
  const safeElapsed = Math.max(0, elapsedMs);
  const tapCount = Math.floor(safeElapsed / safeInterval) + 1;
  const phaseMs = safeElapsed % safeInterval;
  return {
    tapCount,
    tapDown: phaseMs < safeHold,
    intervalMs: safeInterval,
    holdMs: safeHold,
    cps,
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
  const safeSpeed = clamp(speed, 0.05, 30);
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
  toggleAppEnabled: 'CapsLock',
  toggleAutoTap: 'KeyT',
  prevPreset: 'KeyZ',
  nextPreset: 'KeyX',
  toggleMode: 'KeyM',
  resetLive: 'KeyR',
  sizeUp: 'Period',
  sizeDown: 'Comma',
  speedUp: 'Quote',
  speedDown: 'Semicolon',
  detectPreset: 'F8',
  autoDetectToggle: 'F9',
  openOfflineEditor: 'KeyP',
  exitRunner: 'Home',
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
  const safeSpeed = clamp(speed, 0.05, 30);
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

  const speed = clamp(options.speed, 0.05, 30);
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

  const speed = clamp(options.speed, 0.05, 30);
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
  const speed = clamp(preset.trigger.speed, 0.05, 30);
  const ySign = preset.trigger.invertY ? -1 : 1;
  const autoTap = Boolean(preset.trigger.autoTapEnabled);
  const { intervalMs: tapIntervalMs, holdMs: tapHoldMs } = normalizeTapTiming(
    preset.trigger.tapIntervalMs,
    preset.trigger.tapHoldMs,
  );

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
      `; Time-based repeated left-click: every ${tapIntervalMs}ms (${tapHoldMs}ms press)`,
      `vmTapInterval := ${tapIntervalMs}`,
      `vmTapHold := ${tapHoldMs}`,
      `vmTapDown := false`,
      `vmTapRelease := 0`,
      `vmNextTap := 0`,
      `StartAutoTap(isInitialLmb := false) {`,
      `  global vmTapInterval, vmTapHold, vmTapDown, vmTapRelease, vmNextTap`,
      `  now := A_TickCount`,
      `  if (!isInitialLmb) {`,
      `    Click "Down"`,
      `  }`,
      `  vmTapDown := true`,
      `  vmTapRelease := now + vmTapHold`,
      `  vmNextTap := now + vmTapInterval`,
      `}`,
      `UpdateAutoTap() {`,
      `  global vmTapInterval, vmTapHold, vmTapDown, vmTapRelease, vmNextTap`,
      `  now := A_TickCount`,
      `  if (vmTapDown && now >= vmTapRelease) {`,
      `    Click "Up"`,
      `    vmTapDown := false`,
      `  }`,
      `  if (!vmTapDown && now >= vmNextTap) {`,
      `    Click "Down"`,
      `    vmTapDown := true`,
      `    vmTapRelease := now + vmTapHold`,
      `    vmNextTap := now + vmTapInterval`,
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
    lines.push(`  StartAutoTap(${key === 'LButton' ? 'true' : 'false'})`);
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
      const durMs = Math.max(1, Math.round(seg.durationMs / speed));
      const steps = Math.max(2, Math.round(durMs / 16));
      const stepDx = totalDx / steps;
      const stepDy = totalDy / steps;
      const sleepMs = Math.max(4, Math.round(durMs / steps));
      lines.push(`    ; Dot ${i + 1} -> Dot ${i + 2} (${sens.toFixed(2)}x)`);
      lines.push(`    Loop ${steps} {`);
      lines.push(`      ${stopCheck}`);
      lines.push(`        ${stopAction}`);
      if (autoTap) lines.push(`      UpdateAutoTap()`);
      lines.push(`      MoveRelative(${stepDx.toFixed(2)}, ${stepDy.toFixed(2)})`);
      lines.push(`      Sleep ${sleepMs}`);
      lines.push(`    }`);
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
      lines.push(`    while GetKeyState("${key}", "P") {`);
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
  pixelScale = 226.464,
  offlineEditorGzB64?: string,
  keybinds: KeybindConfig = DEFAULT_KEYBINDS,
  radialWheels?: RadialWheelConfig[],
  screenDetectRegion?: ScreenDetectRegion,
  autoDetectDefault = false,
): string {
  const kb: KeybindConfig = { ...DEFAULT_KEYBINDS, ...keybinds };
  const detectRegion = normalizeScreenDetectRegion(screenDetectRegion);
  const vkPower = codeToWinVirtualKey(kb.toggleAppEnabled);
  const vkTapToggle = codeToWinVirtualKey(kb.toggleAutoTap);
  const vkPrev = codeToWinVirtualKey(kb.prevPreset);
  const vkNext = codeToWinVirtualKey(kb.nextPreset);
  const vkSizeUp = codeToWinVirtualKey(kb.sizeUp);
  const vkSizeDown = codeToWinVirtualKey(kb.sizeDown);
  const vkSpeedUp = codeToWinVirtualKey(kb.speedUp);
  const vkSpeedDown = codeToWinVirtualKey(kb.speedDown);
  const vkDetect = codeToWinVirtualKey(kb.detectPreset);
  const vkAutoDetect = codeToWinVirtualKey(kb.autoDetectToggle);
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
  const lblDetect = escapePsSingleQuoted(formatKeyLabel(kb.detectPreset));
  const lblAutoDetect = escapePsSingleQuoted(formatKeyLabel(kb.autoDetectToggle));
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
    const speed = clamp(preset.trigger.speed, 0.05, 30);
    const baseSpeed =
      preset.trigger.baseSpeed !== undefined ? clamp(preset.trigger.baseSpeed, 0.05, 30) : undefined;
    const stepSpeed = baseSpeed ?? speed;
    const ySign = preset.trigger.invertY ? -1 : 1;
    const steps: { dx: number; dy: number; ms: number }[] = [];

    if (preset.segments.length > 0 && preset.dots.length >= 2) {
      for (let i = 0; i < preset.segments.length; i++) {
        const seg = preset.segments[i];
        const from = preset.dots[i];
        const to = preset.dots[i + 1];
        if (!from || !to) continue;
        const sens = clamp(seg.sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY);
        const totalDx = (to.x - from.x) * sens * preset.trigger.sensitivityX * pixelScale;
        const totalDy = (to.y - from.y) * sens * preset.trigger.sensitivityY * pixelScale * ySign;
        const exactDurMs = Math.max(0.5, seg.durationMs / stepSpeed);
        const slices = Math.max(1, Math.round(exactDurMs / 8));
        const sliceMs = Number((exactDurMs / slices).toFixed(4));
        for (let s = 0; s < slices; s++) {
          steps.push({
            dx: Number((totalDx / slices).toFixed(3)),
            dy: Number((totalDy / slices).toFixed(3)),
            ms: sliceMs,
          });
        }
      }
    } else if (preset.directSamples.length >= 2) {
      for (let i = 1; i < preset.directSamples.length; i++) {
        const prev = preset.directSamples[i - 1];
        const cur = preset.directSamples[i];
        const totalDx = (cur.x - prev.x) * preset.trigger.sensitivityX * pixelScale;
        const totalDy = (cur.y - prev.y) * preset.trigger.sensitivityY * pixelScale * ySign;
        const ms = Number(Math.max(0.25, (cur.t - prev.t) / stepSpeed).toFixed(4));
        steps.push({
          dx: Number(totalDx.toFixed(3)),
          dy: Number(totalDy.toFixed(3)),
          ms,
        });
      }
    }

    const { intervalMs: tapIntervalMs, holdMs: tapHoldMs } = normalizeTapTiming(
      preset.trigger.tapIntervalMs,
      preset.trigger.tapHoldMs,
    );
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
      ...(baseSpeed !== undefined ? { baseSpeed: Number(baseSpeed.toFixed(4)) } : {}),
      autoTap: Boolean(preset.trigger.autoTapEnabled),
      tapIntervalMs,
      tapHoldMs,
      dotCount,
      steps,
    };
  });

  // Build 7 radial wheels mapped to preset indices and trigger keys (1-6 + intact Alt wheel)
  const presetIdToIndex = new Map<string, number>();
  safePresets.forEach((p, idx) => presetIdToIndex.set(p.id, idx));
  const wheelsPayload =
    Array.isArray(radialWheels) && radialWheels.length > 0
      ? DEFAULT_WHEEL_ASSIGNMENTS.map((def, i) => {
          const w = radialWheels[i];
          const name = (w?.name ?? '').trim() || def.name;
          const openKey = (w?.openKey ?? '').trim() || def.openKey;
          const seen = new Set<number>();
          const indices: number[] = [];
          const sourceIds = w ? w.presetIds ?? [] : def.ids;
          for (const pid of sourceIds) {
            const idx = presetIdToIndex.get(pid);
            if (idx !== undefined && !seen.has(idx)) {
              seen.add(idx);
              indices.push(idx);
            }
          }
          return {
            name,
            openKey,
            key: formatWheelKeyLabel(openKey),
            vk: wheelOpenKeyToWinVk(openKey),
            indices,
          };
        })
      : (() => {
          const assigned = new Set<number>();
          const built = DEFAULT_WHEEL_ASSIGNMENTS.map((def) => {
            const indices: number[] = [];
            for (const pid of def.ids) {
              const idx = presetIdToIndex.get(pid);
              if (idx !== undefined) {
                assigned.add(idx);
                indices.push(idx);
              }
            }
            return {
              name: def.name,
              openKey: def.openKey,
              key: formatWheelKeyLabel(def.openKey),
              vk: wheelOpenKeyToWinVk(def.openKey),
              indices,
            };
          });
          const altIdx = built.length - 1;
          safePresets.forEach((p, idx) => {
            if (!assigned.has(idx) && p.id !== 'preset_mp9' && built[altIdx]) {
              built[altIdx].indices.push(idx);
            }
          });
          return built;
        })();

  // Escape single quotes so preset names with special chars stay safe inside PowerShell literal
  const jsonText = JSON.stringify(presetPayload);
  const wheelsJsonText = JSON.stringify(wheelsPayload);
  const detectAliasesJsonText = JSON.stringify(buildScreenDetectAliasPayload(safePresets));
  const detectIconsJsonText = JSON.stringify(buildScreenDetectIconPayload(safePresets));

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
    `using System.Globalization;`,
    `using System.Runtime.InteropServices;`,
    `using System.Threading;`,
    `public static class VectorMapWin32 {`,
    `  private const int WH_MOUSE_LL = 14;`,
    `  private const int WM_MOUSEMOVE = 0x0200;`,
    `  private const int WM_LBUTTONDOWN = 0x0201;`,
    `  private const int WM_LBUTTONUP = 0x0202;`,
    `  private const int WM_MOUSEWHEEL = 0x020A;`,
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
    `  [DllImport("user32.dll")] private static extern bool GetCursorPos(out POINT lpPoint);`,
    `  [DllImport("user32.dll")] private static extern bool SetCursorPos(int X, int Y);`,
    `  [DllImport("user32.dll")] private static extern bool ClipCursor(IntPtr lpRect);`,
    `  [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();`,
    `  [DllImport("user32.dll")] private static extern bool SetForegroundWindow(IntPtr hWnd);`,
    `  [DllImport("user32.dll")] private static extern bool BringWindowToTop(IntPtr hWnd);`,
    `  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);`,
    `  [DllImport("user32.dll")] private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);`,
    `  [StructLayout(LayoutKind.Sequential)] private struct XINPUT_GAMEPAD { public ushort wButtons; public byte bLeftTrigger; public byte bRightTrigger; public short sThumbLX; public short sThumbLY; public short sThumbRX; public short sThumbRY; }`,
    `  [StructLayout(LayoutKind.Sequential)] private struct XINPUT_STATE { public uint dwPacketNumber; public XINPUT_GAMEPAD Gamepad; }`,
    `  [DllImport("xinput1_4.dll", EntryPoint = "XInputGetState")] private static extern uint XInputGetState14(uint dwUserIndex, out XINPUT_STATE pState);`,
    `  [DllImport("xinput9_1_0.dll", EntryPoint = "XInputGetState")] private static extern uint XInputGetState91(uint dwUserIndex, out XINPUT_STATE pState);`,
  `  [DllImport("winmm.dll")] private static extern uint timeBeginPeriod(uint uPeriod);`,
  `  [DllImport("winmm.dll")] private static extern uint timeEndPeriod(uint uPeriod);`,
  `  [DllImport("user32.dll")] private static extern bool SetProcessDPIAware();`,
  `  [DllImport("shcore.dll")] private static extern int SetProcessDpiAwareness(int awareness);`,
  `  public static void EnableDpiAware() {`,
  `    try { if (SetProcessDpiAwareness(2) == 0) return; } catch {}`,
  `    try { SetProcessDPIAware(); } catch {}`,
  `  }`,
  `  private static volatile bool _highResTimer = false;`,
  `  public static bool HasHighResTimer() { return _highResTimer; }`,
  `  public static void BeginHighResTimer() {`,
  `    if (_highResTimer) return;`,
  `    try { if (timeBeginPeriod(1) == 0) { _highResTimer = true; } } catch {}`,
  `  }`,
  `  public static void EndHighResTimer() {`,
  `    if (!_highResTimer) return;`,
  `    try { timeEndPeriod(1); } catch {}`,
  `    _highResTimer = false;`,
  `  }`,
    `  public static void GetMousePos(out int x, out int y) { POINT pt; GetCursorPos(out pt); x = pt.x; y = pt.y; }`,
    `  public static bool GetStick(out float sx, out float sy) {`,
    `    sx = 0f; sy = 0f;`,
    `    for (uint i = 0; i < 4; i++) {`,
    `      XINPUT_STATE st = new XINPUT_STATE();`,
    `      uint res = 1;`,
    `      try { res = XInputGetState14(i, out st); } catch { try { res = XInputGetState91(i, out st); } catch { return false; } }`,
    `      if (res == 0) {`,
    `        float lx = st.Gamepad.sThumbLX / 32768f;`,
    `        float ly = -st.Gamepad.sThumbLY / 32768f;`,
    `        if (Math.Sqrt(lx * lx + ly * ly) >= 0.25) { sx = lx; sy = ly; return true; }`,
    `        float rx = st.Gamepad.sThumbRX / 32768f;`,
    `        float ry = -st.Gamepad.sThumbRY / 32768f;`,
    `        if (Math.Sqrt(rx * rx + ry * ry) >= 0.25) { sx = rx; sy = ry; return true; }`,
    `      }`,
    `    }`,
    `    return false;`,
    `  }`,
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
    `  private static volatile bool _radialActive = false;`,
    `  private static volatile bool _skipNextJump = false;`,
    `  private static IntPtr _radialHwnd = IntPtr.Zero;`,
    `  private static IntPtr _savedGameHwnd = IntPtr.Zero;`,
    `  private static int _savedCurX = 0;`,
    `  private static int _savedCurY = 0;`,
    `  private static int _radialLastX = 0;`,
    `  private static int _radialLastY = 0;`,
    `  private static float _radialAimX = 0f;`,
    `  private static float _radialAimY = 0f;`,
    `  private static volatile int _radialWheelDelta = 0;`,
    `  public static void ForceForeground(IntPtr hWnd) {`,
    `    if (hWnd == IntPtr.Zero) return;`,
    `    IntPtr fg = GetForegroundWindow();`,
    `    if (fg == hWnd) return;`,
    `    uint dummy;`,
    `    uint fgTid = (fg != IntPtr.Zero) ? GetWindowThreadProcessId(fg, out dummy) : 0;`,
    `    uint myTid = GetCurrentThreadId();`,
    `    bool attached = false;`,
    `    try {`,
    `      if (fgTid != 0 && fgTid != myTid) { attached = AttachThreadInput(fgTid, myTid, true); }`,
    `      BringWindowToTop(hWnd);`,
    `      SetForegroundWindow(hWnd);`,
    `    } finally {`,
    `      if (attached) { AttachThreadInput(fgTid, myTid, false); }`,
    `    }`,
    `  }`,
    `  public static void EnterRadialMode(IntPtr radialHwnd, int cx, int cy) {`,
    `    IntPtr fg = GetForegroundWindow();`,
    `    _radialHwnd = radialHwnd;`,
    `    _savedGameHwnd = (fg != IntPtr.Zero && fg != radialHwnd) ? fg : IntPtr.Zero;`,
    `    POINT pt;`,
    `    if (GetCursorPos(out pt)) { _savedCurX = pt.x; _savedCurY = pt.y; } else { _savedCurX = cx; _savedCurY = cy; }`,
    `    _radialAimX = 0f; _radialAimY = 0f;`,
    `    _radialWheelDelta = 0;`,
    `    _radialLastX = cx; _radialLastY = cy;`,
    `    _skipNextJump = true;`,
    `    _radialActive = true;`,
    `    ClipCursor(IntPtr.Zero);`,
    `    ForceForeground(radialHwnd);`,
    `    SetCursorPos(cx, cy);`,
    `    POINT checkPt;`,
    `    if (GetCursorPos(out checkPt) && (Math.Abs(checkPt.x - cx) > 2 || Math.Abs(checkPt.y - cy) > 2)) {`,
    `      ClipCursor(IntPtr.Zero);`,
    `      SetCursorPos(cx, cy);`,
    `    }`,
    `    _radialLastX = cx; _radialLastY = cy;`,
    `    _skipNextJump = true;`,
    `  }`,
    `  public static void ExitRadialMode() {`,
    `    if (!_radialActive) return;`,
    `    _radialActive = false;`,
    `    _skipNextJump = false;`,
    `    _radialAimX = 0f; _radialAimY = 0f;`,
    `    _radialWheelDelta = 0;`,
    `    IntPtr gameHwnd = _savedGameHwnd;`,
    `    _savedGameHwnd = IntPtr.Zero;`,
    `    _radialHwnd = IntPtr.Zero;`,
    `    SetCursorPos(_savedCurX, _savedCurY);`,
    `    if (gameHwnd != IntPtr.Zero) { ForceForeground(gameHwnd); }`,
    `  }`,
    `  public static bool IsRadialFocused() {`,
    `    return _radialHwnd != IntPtr.Zero && GetForegroundWindow() == _radialHwnd;`,
    `  }`,
    `  public static void KeepRadialCursorFree() {`,
    `    if (_radialActive && !IsRadialFocused()) { ClipCursor(IntPtr.Zero); }`,
    `  }`,
    `  public static void GetRadialHookAim(out float ax, out float ay) {`,
    `    ax = _radialAimX; ay = _radialAimY;`,
    `  }`,
    `  public static int ConsumeRadialWheelDelta() {`,
    `    int d = _radialWheelDelta; _radialWheelDelta = 0; return d;`,
    `  }`,
    `  private static IntPtr MouseHookCallback(int nCode, IntPtr wParam, IntPtr lParam) {`,
    `    if (nCode >= 0) {`,
    `      int msg = wParam.ToInt32();`,
    `      if (msg == WM_MOUSEWHEEL && _radialActive) {`,
    `        MSLLHOOKSTRUCT info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));`,
    `        short wheelDelta = (short)((info.mouseData >> 16) & 0xFFFF);`,
    `        if (wheelDelta > 0) { _radialWheelDelta--; }`,
    `        else if (wheelDelta < 0) { _radialWheelDelta++; }`,
    `        return (IntPtr)1;`,
    `      } else if (msg == WM_MOUSEMOVE && _radialActive) {`,
    `        MSLLHOOKSTRUCT info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));`,
    `        if ((info.flags & LLMHF_INJECTED) == 0) {`,
    `          if (_skipNextJump) {`,
    `            _radialLastX = info.pt.x; _radialLastY = info.pt.y;`,
    `            _skipNextJump = false;`,
    `          } else {`,
    `            int dx = info.pt.x - _radialLastX;`,
    `            int dy = info.pt.y - _radialLastY;`,
    `            _radialLastX = info.pt.x; _radialLastY = info.pt.y;`,
    `            if (Math.Abs(dx) < 220 && Math.Abs(dy) < 220) {`,
    `              float nx = _radialAimX + dx;`,
    `              float ny = _radialAimY + dy;`,
    `              float mag = (float)Math.Sqrt(nx * nx + ny * ny);`,
    `              if (mag > 264f) { nx = nx / mag * 264f; ny = ny / mag * 264f; }`,
    `              _radialAimX = nx; _radialAimY = ny;`,
    `            }`,
    `          }`,
    `          if (_savedGameHwnd != IntPtr.Zero && GetForegroundWindow() == _savedGameHwnd) {`,
    `            return (IntPtr)1;`,
    `          }`,
    `        }`,
    `      } else if (msg == WM_LBUTTONDOWN || msg == WM_LBUTTONUP) {`,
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
    `  private static int SkipJsonWs(string s, int i, int end) {`,
    `    while (i < end && (s[i] == ' ' || s[i] == '\\t' || s[i] == '\\r' || s[i] == '\\n')) i++;`,
    `    return i;`,
    `  }`,
    `  private static int SkipJsonString(string s, int start, int end, out string decoded) {`,
    `    System.Text.StringBuilder sb = new System.Text.StringBuilder();`,
    `    int i = start + 1;`,
    `    while (i < end) {`,
    `      char c = s[i++];`,
    `      if (c == '\\\\' && i < end) {`,
    `        char e = s[i++];`,
    `        if (e == '"' || e == '\\\\' || e == '/') sb.Append(e);`,
    `        else if (e == 'b') sb.Append('\\b');`,
    `        else if (e == 'f') sb.Append('\\f');`,
    `        else if (e == 'n') sb.Append('\\n');`,
    `        else if (e == 'r') sb.Append('\\r');`,
    `        else if (e == 't') sb.Append('\\t');`,
    `        else if (e == 'u' && i + 3 < end) {`,
    `          sb.Append((char)Convert.ToInt32(s.Substring(i, 4), 16));`,
    `          i += 4;`,
    `        } else { sb.Append(e); }`,
    `      } else if (c == '"') {`,
    `        decoded = sb.ToString();`,
    `        return i;`,
    `      } else {`,
    `        sb.Append(c);`,
    `      }`,
    `    }`,
    `    decoded = null;`,
    `    return -1;`,
    `  }`,
    `  private static int FindJsonValueEnd(string s, int start, int end) {`,
    `    int i = start;`,
    `    int depth = 0;`,
    `    while (i < end) {`,
    `      char c = s[i];`,
    `      if (c == '"') {`,
    `        string dummy;`,
    `        int next = SkipJsonString(s, i, end, out dummy);`,
    `        if (next < 0) return -1;`,
    `        i = next;`,
    `        continue;`,
    `      }`,
    `      if (c == '{' || c == '[') depth++;`,
    `      else if (c == '}' || c == ']') {`,
    `        if (depth == 0) return i;`,
    `        depth--;`,
    `      } else if (c == ',' && depth == 0) {`,
    `        return i;`,
    `      }`,
    `      i++;`,
    `    }`,
    `    return end;`,
    `  }`,
    `  private static string SetTopLevelJsonField(string obj, string key, string rawValue, bool preserveExisting, string insertAfterKey) {`,
    `    int len = obj.Length;`,
    `    int i = SkipJsonWs(obj, 0, len);`,
    `    if (i >= len || obj[i] != '{') return null;`,
    `    i = SkipJsonWs(obj, i + 1, len);`,
    `    int insertPos = -1;`,
    `    int closeBracePos = -1;`,
    `    while (i < len) {`,
    `      if (obj[i] == '}') { closeBracePos = i; break; }`,
    `      if (obj[i] != '"') return null;`,
    `      string curKey;`,
    `      int afterKey = SkipJsonString(obj, i, len, out curKey);`,
    `      if (afterKey < 0) return null;`,
    `      int colon = SkipJsonWs(obj, afterKey, len);`,
    `      if (colon >= len || obj[colon] != ':') return null;`,
    `      int valStart = SkipJsonWs(obj, colon + 1, len);`,
    `      int valEnd = FindJsonValueEnd(obj, valStart, len);`,
    `      if (valEnd < 0) return null;`,
    `      int trimEnd = valEnd;`,
    `      while (trimEnd > valStart && (obj[trimEnd - 1] == ' ' || obj[trimEnd - 1] == '\\t' || obj[trimEnd - 1] == '\\r' || obj[trimEnd - 1] == '\\n')) trimEnd--;`,
    `      if (curKey == key) {`,
    `        if (preserveExisting) return obj;`,
    `        return obj.Substring(0, valStart) + rawValue + obj.Substring(trimEnd);`,
    `      }`,
    `      if (!string.IsNullOrEmpty(insertAfterKey) && curKey == insertAfterKey) {`,
    `        insertPos = trimEnd;`,
    `      }`,
    `      i = SkipJsonWs(obj, valEnd, len);`,
    `      if (i < len && obj[i] == ',') {`,
    `        i = SkipJsonWs(obj, i + 1, len);`,
    `        continue;`,
    `      }`,
    `      if (i < len && obj[i] == '}') { closeBracePos = i; break; }`,
    `      return null;`,
    `    }`,
    `    string propText = "\\"" + key + "\\":" + rawValue;`,
    `    if (insertPos >= 0) {`,
    `      return obj.Substring(0, insertPos) + "," + propText + obj.Substring(insertPos);`,
    `    }`,
    `    if (closeBracePos >= 0) {`,
    `      string prefix = (SkipJsonWs(obj, 1, closeBracePos) < closeBracePos) ? "," : "";`,
    `      return obj.Substring(0, closeBracePos) + prefix + propText + obj.Substring(closeBracePos);`,
    `    }`,
    `    return null;`,
    `  }`,
    `  public static string PatchPresetInPayloadJson(string json, int targetIdx, double newScale, double newSpeed, double origBaseSpeed, bool newAutoTap) {`,
    `    if (string.IsNullOrEmpty(json) || targetIdx < 0) return null;`,
    `    int len = json.Length;`,
    `    int i = SkipJsonWs(json, 0, len);`,
    `    if (i >= len || json[i] != '[') return null;`,
    `    i = SkipJsonWs(json, i + 1, len);`,
    `    int curIdx = 0;`,
    `    while (i < len && json[i] != ']') {`,
    `      if (json[i] != '{') return null;`,
    `      int objStart = i;`,
    `      int depth = 0;`,
    `      int objEnd = -1;`,
    `      while (i < len) {`,
    `        char c = json[i];`,
    `        if (c == '"') {`,
    `          string dummy;`,
    `          int next = SkipJsonString(json, i, len, out dummy);`,
    `          if (next < 0) return null;`,
    `          i = next;`,
    `          continue;`,
    `        }`,
    `        if (c == '{') depth++;`,
    `        else if (c == '}') {`,
    `          depth--;`,
    `          if (depth == 0) { objEnd = i; i++; break; }`,
    `        }`,
    `        i++;`,
    `      }`,
    `      if (objEnd < 0) return null;`,
    `      if (curIdx == targetIdx) {`,
    `        string origObj = json.Substring(objStart, objEnd - objStart + 1);`,
    `        double safeBase = (origBaseSpeed >= 0.05) ? origBaseSpeed : 0.6;`,
    `        string scaleStr = newScale.ToString("0.##", CultureInfo.InvariantCulture);`,
    `        string speedStr = newSpeed.ToString("0.##", CultureInfo.InvariantCulture);`,
    `        string baseStr = safeBase.ToString("0.####", CultureInfo.InvariantCulture);`,
    `        string tapStr = newAutoTap ? "true" : "false";`,
    `        string patched = SetTopLevelJsonField(origObj, "scale", scaleStr, false, "loop");`,
    `        if (patched == null) return null;`,
    `        patched = SetTopLevelJsonField(patched, "speed", speedStr, false, "scale");`,
    `        if (patched == null) return null;`,
    `        patched = SetTopLevelJsonField(patched, "baseSpeed", baseStr, true, "speed");`,
    `        if (patched == null) return null;`,
    `        patched = SetTopLevelJsonField(patched, "autoTap", tapStr, false, "baseSpeed");`,
    `        if (patched == null) return null;`,
    `        return json.Substring(0, objStart) + patched + json.Substring(objEnd + 1);`,
    `      }`,
    `      curIdx++;`,
    `      i = SkipJsonWs(json, i, len);`,
    `      if (i < len && json[i] == ',') {`,
    `        i = SkipJsonWs(json, i + 1, len);`,
    `      }`,
    `    }`,
    `    return null;`,
    `  }`,
    `}`,
    `"@`,
    `[VectorMapWin32]::EnableDpiAware()`,
    `[VectorMapWin32]::BeginHighResTimer()`,
    `[VectorMapWin32]::StartMouseHook()`,
    ``,
    `$payloadJson = '${escapePsSingleQuoted(jsonText)}'`,
    `$parsedPresets = $payloadJson | ConvertFrom-Json`,
    `$presets = New-Object System.Collections.Generic.List[object]`,
    `if ($parsedPresets -is [System.Array]) {`,
    `  foreach ($item in $parsedPresets) { [void]$presets.Add($item) }`,
    `} elseif ($null -ne $parsedPresets) {`,
    `  [void]$presets.Add($parsedPresets)`,
    `}`,
    `$wheelsJson = '${escapePsSingleQuoted(wheelsJsonText)}'`,
    `$parsedWheels = $wheelsJson | ConvertFrom-Json`,
    `$radialWheels = New-Object System.Collections.Generic.List[object]`,
    `if ($parsedWheels -is [System.Array]) {`,
    `  foreach ($wItem in $parsedWheels) { [void]$radialWheels.Add($wItem) }`,
    `} elseif ($null -ne $parsedWheels) {`,
    `  [void]$radialWheels.Add($parsedWheels)`,
    `}`,
    `$radialWheelIdx = 0`,
    `$radialTriggerVk = 18`,
    `$activeIdx = ${startIdx}`,
    `$scale = [double]$presets[$activeIdx].scale`,
    `$speed = [double]$presets[$activeIdx].speed`,
    `if ($speed -lt 0.05) { $speed = 0.6 }`,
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
    `$prevDetect = $false`,
    `$prevAutoDetect = $false`,
    `$autoDetectEnabled = ${autoDetectDefault ? '$true' : '$false'}`,
    `$autoDetectIntervalMs = 550`,
    `$autoDetSw = [System.Diagnostics.Stopwatch]::StartNew()`,
    `$prevEditor = $false`,
    `$wasActive = $false`,
    `$prevTrigger = $false`,
    `$detectAliasesJson = '${escapePsSingleQuoted(detectAliasesJsonText)}'`,
    `$parsedDetectAliases = $detectAliasesJson | ConvertFrom-Json`,
    `$detectAliases = New-Object System.Collections.Generic.List[object]`,
    `if ($parsedDetectAliases -is [System.Array]) {`,
    `  foreach ($daItem in $parsedDetectAliases) { [void]$detectAliases.Add($daItem) }`,
    `} elseif ($null -ne $parsedDetectAliases) {`,
    `  [void]$detectAliases.Add($parsedDetectAliases)`,
    `}`,
    `$detectIconsJson = '${escapePsSingleQuoted(detectIconsJsonText)}'`,
    `$parsedDetectIcons = $detectIconsJson | ConvertFrom-Json`,
    `$detectIconIdxList = New-Object System.Collections.Generic.List[int]`,
    `$detectIconAspList = New-Object System.Collections.Generic.List[double]`,
    `$detectIconHexList = New-Object System.Collections.Generic.List[string]`,
    `if ($parsedDetectIcons -is [System.Array]) {`,
    `  foreach ($diItem in $parsedDetectIcons) {`,
    `    [void]$detectIconIdxList.Add([int]$diItem.idx)`,
    `    [void]$detectIconAspList.Add([double]$diItem.aspect)`,
    `    [void]$detectIconHexList.Add([string]$diItem.hex)`,
    `  }`,
    `} elseif ($null -ne $parsedDetectIcons) {`,
    `  [void]$detectIconIdxList.Add([int]$parsedDetectIcons.idx)`,
    `  [void]$detectIconAspList.Add([double]$parsedDetectIcons.aspect)`,
    `  [void]$detectIconHexList.Add([string]$parsedDetectIcons.hex)`,
    `}`,
    `$detectIconIdxArr = $detectIconIdxList.ToArray()`,
    `$detectIconAspArr = $detectIconAspList.ToArray()`,
    `$detectIconHexArr = $detectIconHexList.ToArray()`,
    `$detectRegionPath = Join-Path $scriptDir 'VectorMap_ScreenRegion.txt'`,
    `$detectDefaultRegion = @{ x = ${detectRegion.x}; y = ${detectRegion.y}; w = ${detectRegion.w}; h = ${detectRegion.h} }`,
    `$detectRegion = @{ x = ${detectRegion.x}; y = ${detectRegion.y}; w = ${detectRegion.w}; h = ${detectRegion.h} }`,
    `if (Test-Path -LiteralPath $detectRegionPath) {`,
    `  try {`,
    `    $rRaw = ([IO.File]::ReadAllText($detectRegionPath)).Trim()`,
    `    $rParts = $rRaw.Split(',')`,
    `    if ($rParts.Length -eq 4) {`,
    `      $rx = [double]::Parse($rParts[0], [System.Globalization.CultureInfo]::InvariantCulture)`,
    `      $ry = [double]::Parse($rParts[1], [System.Globalization.CultureInfo]::InvariantCulture)`,
    `      $rw = [double]::Parse($rParts[2], [System.Globalization.CultureInfo]::InvariantCulture)`,
    `      $rh = [double]::Parse($rParts[3], [System.Globalization.CultureInfo]::InvariantCulture)`,
    `      if ($rw -ge 0.05 -and $rh -ge 0.05 -and $rw -le 1.0 -and $rh -le 1.0 -and $rx -ge 0.0 -and $ry -ge 0.0 -and ($rx + $rw) -le 1.01 -and ($ry + $rh) -le 1.01) {`,
    `        $detectRegion = @{ x = $rx; y = $ry; w = [Math]::Min(1.0 - $rx, $rw); h = [Math]::Min(1.0 - $ry, $rh) }`,
    `      }`,
    `    }`,
    `  } catch {}`,
    `}`,
    `$stepIdx = 0`,
    `$remX = 0.0`,
    `$remY = 0.0`,
    `$playSw = [System.Diagnostics.Stopwatch]::new()`,
    `$nextStepAtMs = 0.0`,
    `$hasHighRes = [VectorMapWin32]::HasHighResTimer()`,
    `$tapSw = [System.Diagnostics.Stopwatch]::new()`,
    `$tapIsDown = $false`,
    `$tapStarted = $false`,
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
    `# Dynamic GTA-style 7 Radial Preset Menus (cached smooth per-pixel alpha overlay + click-through dimmed backdrop)`,
    `$radialOpen = $false`,
    `$radialHovered = -1`,
    `$radialPrevAlt = $false`,
    `$radialPrevWheelKeys = New-Object bool[] ([Math]::Max(1, $radialWheels.Count))`,
    `$radialBackdrop = $null`,
    `$radialForm = $null`,
    `$radialReady = $false`,
    `$radialLastDrawKey = ''`,
    `try {`,
    `  Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @"`,
    `using System;`,
    `using System.Drawing;`,
    `using System.Drawing.Drawing2D;`,
    `using System.Drawing.Imaging;`,
    `using System.Drawing.Text;`,
    `using System.Runtime.InteropServices;`,
    `using System.Windows.Forms;`,
    `public class VectorMapRadialOverlay : Form {`,
    `  [StructLayout(LayoutKind.Sequential)] private struct Pt { public int X; public int Y; public Pt(int x, int y) { X = x; Y = y; } }`,
    `  [StructLayout(LayoutKind.Sequential)] private struct Sz { public int W; public int H; public Sz(int w, int h) { W = w; H = h; } }`,
    `  [StructLayout(LayoutKind.Sequential, Pack = 1)] private struct Blend { public byte Op; public byte Flags; public byte Alpha; public byte Format; }`,
    `  [DllImport("user32.dll", SetLastError = true)] private static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst, ref Pt pptDst, ref Sz psize, IntPtr hdcSrc, ref Pt pprSrc, int crKey, ref Blend pblend, int dwFlags);`,
    `  [DllImport("user32.dll")] private static extern IntPtr GetDC(IntPtr hWnd);`,
    `  [DllImport("user32.dll")] private static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);`,
    `  [DllImport("gdi32.dll")] private static extern IntPtr CreateCompatibleDC(IntPtr hDC);`,
    `  [DllImport("gdi32.dll")] private static extern bool DeleteDC(IntPtr hdc);`,
    `  [DllImport("gdi32.dll")] private static extern IntPtr SelectObject(IntPtr hDC, IntPtr hObject);`,
    `  [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr hObject);`,
    `  public const int WheelSize = 620;`,
    `  public const float OuterR = 264f;`,
    `  public const float InnerR = 96f;`,
    `  private Bitmap _cacheBmp;`,
    `  private Bitmap _frameBmp;`,
    `  private Graphics _frameGfx;`,
    `  private string _cacheKey = "";`,
    `  private float _smoothAimX = 0f;`,
    `  private float _smoothAimY = 0f;`,
    `  private bool _smoothInitialized = false;`,
    `  private Font _hdrFont;`,
    `  private Font _ftrFont;`,
    `  private Font _tabFont;`,
    `  private Font _tagFont;`,
    `  private Font _nameFont;`,
    `  private Font _metaFont;`,
    `  private Font _subFont;`,
    `  private StringFormat _sfCenter;`,
    `  public VectorMapRadialOverlay() {`,
    `    FormBorderStyle = FormBorderStyle.None;`,
    `    ShowInTaskbar = false;`,
    `    StartPosition = FormStartPosition.Manual;`,
    `    TopMost = true;`,
    `    Cursor = Cursors.Default;`,
    `    Size = new Size(WheelSize, WheelSize);`,
    `    _cacheBmp = new Bitmap(WheelSize, WheelSize, PixelFormat.Format32bppArgb);`,
    `    _frameBmp = new Bitmap(WheelSize, WheelSize, PixelFormat.Format32bppArgb);`,
    `    _frameGfx = Graphics.FromImage(_frameBmp);`,
    `    _frameGfx.SmoothingMode = SmoothingMode.AntiAlias;`,
    `    _frameGfx.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;`,
    `    _frameGfx.CompositingQuality = CompositingQuality.HighSpeed;`,
    `    _hdrFont = new Font("Segoe UI", 9.5f, FontStyle.Bold);`,
    `    _ftrFont = new Font("Segoe UI", 8.2f, FontStyle.Regular);`,
    `    _tabFont = new Font("Segoe UI", 8f, FontStyle.Bold);`,
    `    _tagFont = new Font("Segoe UI", 8f, FontStyle.Bold);`,
    `    _nameFont = new Font("Segoe UI", 10.5f, FontStyle.Bold);`,
    `    _metaFont = new Font("Segoe UI", 8f, FontStyle.Regular);`,
    `    _subFont = new Font("Segoe UI", 7.8f, FontStyle.Regular);`,
    `    _sfCenter = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };`,
    `  }`,
    `  protected override void Dispose(bool disposing) {`,
    `    if (disposing) {`,
    `      if (_frameGfx != null) { _frameGfx.Dispose(); _frameGfx = null; }`,
    `      if (_frameBmp != null) { _frameBmp.Dispose(); _frameBmp = null; }`,
    `      if (_cacheBmp != null) { _cacheBmp.Dispose(); _cacheBmp = null; }`,
    `      if (_hdrFont != null) { _hdrFont.Dispose(); _hdrFont = null; }`,
    `      if (_ftrFont != null) { _ftrFont.Dispose(); _ftrFont = null; }`,
    `      if (_tabFont != null) { _tabFont.Dispose(); _tabFont = null; }`,
    `      if (_tagFont != null) { _tagFont.Dispose(); _tagFont = null; }`,
    `      if (_nameFont != null) { _nameFont.Dispose(); _nameFont = null; }`,
    `      if (_metaFont != null) { _metaFont.Dispose(); _metaFont = null; }`,
    `      if (_subFont != null) { _subFont.Dispose(); _subFont = null; }`,
    `      if (_sfCenter != null) { _sfCenter.Dispose(); _sfCenter = null; }`,
    `    }`,
    `    base.Dispose(disposing);`,
    `  }`,
    `  public void ResetSmoothAim() {`,
    `    _smoothAimX = 0f;`,
    `    _smoothAimY = 0f;`,
    `    _smoothInitialized = false;`,
    `  }`,
    `  protected override CreateParams CreateParams {`,
    `    get {`,
    `      CreateParams cp = base.CreateParams;`,
    `      cp.ExStyle |= 0x00080000 | 0x00000080 | 0x00000008;`,
    `      return cp;`,
    `    }`,
    `  }`,
    `  protected override bool ShowWithoutActivation { get { return false; } }`,
    `  private static string TruncateLabel(string text, int maxChars) {`,
    `    if (string.IsNullOrEmpty(text)) return "";`,
    `    if (text.Length <= maxChars) return text;`,
    `    return text.Substring(0, Math.Max(2, maxChars - 1)) + "..";`,
    `  }`,
    `  public static float NormalizeLabelDeg(float angleDeg) {`,
    `    float norm = angleDeg % 360f;`,
    `    if (norm < 0f) norm += 360f;`,
    `    if (norm > 90f && norm <= 270f) return norm - 180f;`,
    `    if (norm > 270f) return norm - 360f;`,
    `    return norm;`,
    `  }`,
    `  public static int GetSliceIndex(double dx, double dy, int count, double deadzonePx) {`,
    `    if (count <= 0) return -1;`,
    `    if (Math.Sqrt(dx * dx + dy * dy) < deadzonePx) return -1;`,
    `    double deg = Math.Atan2(dy, dx) * (180.0 / Math.PI);`,
    `    double sliceDeg = 360.0 / count;`,
    `    double shifted = (deg + 90.0 + sliceDeg * 0.5) % 360.0;`,
    `    if (shifted < 0.0) shifted += 360.0;`,
    `    int idx = (int)Math.Floor(shifted / sliceDeg);`,
    `    if (idx < 0) return 0;`,
    `    if (idx >= count) return count - 1;`,
    `    return idx;`,
    `  }`,
    `  private void RebuildWheelCache(string[] names, int activeIdx, int hoveredIdx, string wheelTitle, int wheelIdx, int wheelTotal, string[] wheelKeys) {`,
    `    int count = (names == null) ? 0 : names.Length;`,
    `    double sliceDeg = (count > 0) ? (360.0 / count) : 360.0;`,
    `    float cx = WheelSize * 0.5f;`,
    `    float cy = WheelSize * 0.5f;`,
    `    RectangleF outerRect = new RectangleF(cx - OuterR, cy - OuterR, OuterR * 2f, OuterR * 2f);`,
    `    RectangleF innerRect = new RectangleF(cx - InnerR, cy - InnerR, InnerR * 2f, InnerR * 2f);`,
    `    using (Graphics g = Graphics.FromImage(_cacheBmp)) {`,
    `      g.SmoothingMode = SmoothingMode.AntiAlias;`,
    `      g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;`,
    `      g.Clear(Color.Transparent);`,
    `      string wName = string.IsNullOrEmpty(wheelTitle) ? ("Wheel " + (wheelIdx + 1)) : wheelTitle;`,
    `      string curKey = (wheelKeys != null && wheelIdx >= 0 && wheelIdx < wheelKeys.Length) ? wheelKeys[wheelIdx] : "";`,
    `      string keyTag = string.IsNullOrEmpty(curKey) ? "" : (" [" + curKey + "]");`,
    `      string hdr = (count > 0) ? string.Format("WHEEL {0}/{1}{2}  -  {3}  ({4} slices)", wheelIdx + 1, Math.Max(1, wheelTotal), keyTag, wName, count) : string.Format("WHEEL {0}/{1}{2}  -  {3}  (Empty)", wheelIdx + 1, Math.Max(1, wheelTotal), keyTag, wName);`,
    `      using (SolidBrush hdrBg = new SolidBrush(Color.FromArgb(222, 11, 15, 23)))`,
    `      using (SolidBrush hdrFg = new SolidBrush(Color.FromArgb(236, 242, 250))) {`,
    `        SizeF hs = g.MeasureString(hdr, _hdrFont);`,
    `        float hw = Math.Max(230f, hs.Width + 28f);`,
    `        RectangleF hRect = new RectangleF(cx - hw * 0.5f, 2f, hw, 22f);`,
    `        g.FillRectangle(hdrBg, hRect);`,
    `        g.DrawString(hdr, _hdrFont, hdrFg, hRect, _sfCenter);`,
    `      }`,
    `      if (wheelTotal > 1) {`,
    `        float pillGap = 6f;`,
    `        float totalW = 0f;`,
    `        float[] pillWs = new float[wheelTotal];`,
    `        for (int wd = 0; wd < wheelTotal; wd++) {`,
    `          string kLbl = (wheelKeys != null && wd < wheelKeys.Length && !string.IsNullOrEmpty(wheelKeys[wd])) ? wheelKeys[wd] : (wd + 1).ToString();`,
    `          pillWs[wd] = Math.Max(22f, kLbl.Length * 7.5f + 12f);`,
    `          totalW += pillWs[wd];`,
    `        }`,
    `        totalW += pillGap * (wheelTotal - 1);`,
    `        float pxCur = cx - totalW * 0.5f;`,
    `        for (int wd = 0; wd < wheelTotal; wd++) {`,
    `          string kLbl = (wheelKeys != null && wd < wheelKeys.Length && !string.IsNullOrEmpty(wheelKeys[wd])) ? wheelKeys[wd] : (wd + 1).ToString();`,
    `          bool isW = (wd == wheelIdx);`,
    `          RectangleF pRect = new RectangleF(pxCur, 28f, pillWs[wd], 18f);`,
    `          using (SolidBrush pb = new SolidBrush(isW ? Color.FromArgb(240, 14, 116, 168) : Color.FromArgb(190, 15, 22, 34)))`,
    `          using (Pen pp = new Pen(isW ? Color.FromArgb(255, 125, 211, 252) : Color.FromArgb(160, 51, 65, 85), 1f))`,
    `          using (SolidBrush pf = new SolidBrush(isW ? Color.FromArgb(255, 248, 250, 252) : Color.FromArgb(210, 148, 163, 184))) {`,
    `            g.FillRectangle(pb, pRect);`,
    `            g.DrawRectangle(pp, pRect.X, pRect.Y, pRect.Width, pRect.Height);`,
    `            g.DrawString(kLbl, _tabFont, pf, pRect, _sfCenter);`,
    `          }`,
    `          pxCur += pillWs[wd] + pillGap;`,
    `        }`,
    `      }`,
    `      if (count == 0) {`,
    `        using (SolidBrush eFill = new SolidBrush(Color.FromArgb(230, 16, 21, 31)))`,
    `        using (Pen ePen = new Pen(Color.FromArgb(175, 51, 65, 85), 2f)) {`,
    `          g.FillEllipse(eFill, outerRect);`,
    `          g.DrawEllipse(ePen, outerRect);`,
    `        }`,
    `      }`,
    `      float fontSize = count <= 4 ? 12f : count <= 6 ? 11f : count <= 12 ? 9.5f : 8f;`,
    `      int maxChars = count <= 6 ? 16 : count <= 12 ? 14 : 11;`,
    `      using (Font lblFont = new Font("Segoe UI", fontSize, FontStyle.Bold)) {`,
    `        for (int i = 0; i < count; i++) {`,
    `          float midDeg = (float)(-90.0 + i * sliceDeg);`,
    `          float startDeg = (float)(midDeg - sliceDeg * 0.5);`,
    `          float sweepDeg = (float)sliceDeg;`,
    `          bool isHover = (i == hoveredIdx);`,
    `          bool isActive = (i == activeIdx);`,
    `          using (GraphicsPath gp = new GraphicsPath()) {`,
    `            if (count == 1) {`,
    `              gp.AddEllipse(outerRect);`,
    `              gp.AddEllipse(innerRect);`,
    `            } else {`,
    `              gp.AddArc(outerRect, startDeg, sweepDeg);`,
    `              gp.AddArc(innerRect, startDeg + sweepDeg, -sweepDeg);`,
    `              gp.CloseFigure();`,
    `            }`,
    `            Color fillCol = isHover ? Color.FromArgb(244, 22, 72, 108) : isActive ? Color.FromArgb(238, 22, 34, 52) : Color.FromArgb(230, 16, 21, 31);`,
    `            Color borderCol = isHover ? Color.FromArgb(255, 56, 189, 248) : isActive ? Color.FromArgb(220, 56, 189, 248) : Color.FromArgb(170, 44, 56, 76);`,
    `            using (SolidBrush br = new SolidBrush(fillCol)) { g.FillPath(br, gp); }`,
    `            using (Pen pn = new Pen(borderCol, isHover ? 2.5f : isActive ? 1.8f : 1.1f)) { g.DrawPath(pn, gp); }`,
    `          }`,
    `          if (isHover && count > 1) {`,
    `            using (Pen rim = new Pen(Color.FromArgb(255, 125, 211, 252), 4.2f)) { g.DrawArc(rim, outerRect, startDeg + 0.4f, Math.Max(1f, sweepDeg - 0.8f)); }`,
    `          }`,
    `          double rad = midDeg * Math.PI / 180.0;`,
    `          float labelR = count <= 6 ? (InnerR + OuterR) * 0.5f : InnerR + (OuterR - InnerR) * 0.54f;`,
    `          float lx = cx + (float)Math.Cos(rad) * labelR;`,
    `          float ly = cy + (float)Math.Sin(rad) * labelR;`,
    `          float rot = count <= 6 ? 0f : NormalizeLabelDeg(midDeg);`,
    `          GraphicsState gs = g.Save();`,
    `          g.TranslateTransform(lx, ly);`,
    `          if (Math.Abs(rot) > 0.01f) g.RotateTransform(rot);`,
    `          string txt = TruncateLabel(names[i], maxChars);`,
    `          Color txtCol = isHover ? Color.FromArgb(255, 248, 250, 252) : isActive ? Color.FromArgb(255, 125, 211, 252) : Color.FromArgb(235, 203, 213, 225);`,
    `          using (SolidBrush tb = new SolidBrush(txtCol)) { g.DrawString(txt, lblFont, tb, 0f, 0f, _sfCenter); }`,
    `          g.Restore(gs);`,
    `        }`,
    `      }`,
    `      using (SolidBrush cFill = new SolidBrush(Color.FromArgb(246, 11, 15, 23)))`,
    `      using (Pen cRing = new Pen(hoveredIdx >= 0 ? Color.FromArgb(255, 56, 189, 248) : Color.FromArgb(200, 71, 85, 105), 2.2f)) {`,
    `        g.FillEllipse(cFill, innerRect);`,
    `        g.DrawEllipse(cRing, innerRect);`,
    `      }`,
    `      string ftr = "Cursor active on wheel  -  Keys 1-6/Alt or Scroll  -  Release key to apply";`,
    `      using (SolidBrush ftrBg = new SolidBrush(Color.FromArgb(205, 11, 15, 23)))`,
    `      using (SolidBrush ftrFg = new SolidBrush(Color.FromArgb(203, 213, 225))) {`,
    `        SizeF fs = g.MeasureString(ftr, _ftrFont);`,
    `        float fw = fs.Width + 24f;`,
    `        RectangleF fRect = new RectangleF(cx - fw * 0.5f, WheelSize - 28f, fw, 22f);`,
    `        g.FillRectangle(ftrBg, fRect);`,
    `        g.DrawString(ftr, _ftrFont, ftrFg, fRect, _sfCenter);`,
    `      }`,
    `    }`,
    `  }`,
    `  public void RenderWheel(string[] names, int activeIdx, int hoveredIdx, float aimDx, float aimDy, string previewMeta, float[] pathX, float[] pathY, string wheelTitle, int wheelIdx, int wheelTotal, string[] wheelKeys) {`,
    `    int count = (names == null) ? 0 : names.Length;`,
    `    float cx = WheelSize * 0.5f;`,
    `    float cy = WheelSize * 0.5f;`,
    `    string nextKey = wheelIdx + "|" + wheelTotal + "|" + activeIdx + "|" + hoveredIdx + "|" + count + "|" + (wheelTitle ?? "");`,
    `    if (nextKey != _cacheKey) {`,
    `      RebuildWheelCache(names, activeIdx, hoveredIdx, wheelTitle, wheelIdx, wheelTotal, wheelKeys);`,
    `      _cacheKey = nextKey;`,
    `    }`,
    `    if (!_smoothInitialized) {`,
    `      _smoothAimX = aimDx; _smoothAimY = aimDy;`,
    `      _smoothInitialized = true;`,
    `    } else {`,
    `      _smoothAimX += (aimDx - _smoothAimX) * 0.45f;`,
    `      _smoothAimY += (aimDy - _smoothAimY) * 0.45f;`,
    `    }`,
    `    _frameGfx.CompositingMode = CompositingMode.SourceCopy;`,
    `    _frameGfx.DrawImageUnscaled(_cacheBmp, 0, 0);`,
    `    _frameGfx.CompositingMode = CompositingMode.SourceOver;`,
    `    if (count == 0) {`,
    `      using (SolidBrush muted = new SolidBrush(Color.FromArgb(220, 148, 163, 184))) {`,
    `        _frameGfx.DrawString("EMPTY WHEEL", _tagFont, muted, new RectangleF(cx - 84f, cy - 16f, 168f, 20f), _sfCenter);`,
    `        _frameGfx.DrawString("Press 1-6/Alt or scroll", _subFont, muted, new RectangleF(cx - 84f, cy + 8f, 168f, 18f), _sfCenter);`,
    `      }`,
    `    } else if (hoveredIdx >= 0 && hoveredIdx < count) {`,
    `      if (pathX != null && pathY != null && pathX.Length > 1 && pathX.Length == pathY.Length) {`,
    `        float minX = pathX[0], maxX = pathX[0], minY = pathY[0], maxY = pathY[0];`,
    `        for (int k = 1; k < pathX.Length; k++) {`,
    `          if (pathX[k] < minX) minX = pathX[k]; if (pathX[k] > maxX) maxX = pathX[k];`,
    `          if (pathY[k] < minY) minY = pathY[k]; if (pathY[k] > maxY) maxY = pathY[k];`,
    `        }`,
    `        float span = Math.Max(0.001f, Math.Max(maxX - minX, maxY - minY));`,
    `        float boxS = 54f;`,
    `        float ox = cx - ((minX + maxX) * 0.5f / span) * boxS;`,
    `        float oy = (cy - 22f) - ((minY + maxY) * 0.5f / span) * boxS;`,
    `        PointF[] poly = new PointF[pathX.Length];`,
    `        for (int k = 0; k < pathX.Length; k++) {`,
    `          poly[k] = new PointF(ox + (pathX[k] / span) * boxS, oy + (pathY[k] / span) * boxS);`,
    `        }`,
    `        using (Pen pLine = new Pen(Color.FromArgb(245, 56, 189, 248), 2.0f)) { pLine.LineJoin = LineJoin.Round; _frameGfx.DrawLines(pLine, poly); }`,
    `        using (SolidBrush startDot = new SolidBrush(Color.FromArgb(255, 125, 211, 252))) { _frameGfx.FillEllipse(startDot, poly[0].X - 2.6f, poly[0].Y - 2.6f, 5.2f, 5.2f); }`,
    `      }`,
    `      using (SolidBrush white = new SolidBrush(Color.FromArgb(255, 248, 250, 252)))`,
    `      using (SolidBrush sky = new SolidBrush(Color.FromArgb(255, 125, 211, 252))) {`,
    `        _frameGfx.DrawString(TruncateLabel(names[hoveredIdx], 15), _nameFont, white, new RectangleF(cx - 84f, cy + 14f, 168f, 22f), _sfCenter);`,
    `        _frameGfx.DrawString(previewMeta ?? "", _metaFont, sky, new RectangleF(cx - 84f, cy + 36f, 168f, 18f), _sfCenter);`,
    `      }`,
    `    } else {`,
    `      using (SolidBrush muted = new SolidBrush(Color.FromArgb(220, 148, 163, 184)))`,
    `      using (SolidBrush white = new SolidBrush(Color.FromArgb(255, 241, 245, 249))) {`,
    `        _frameGfx.DrawString("CANCEL", _tagFont, muted, new RectangleF(cx - 80f, cy - 30f, 160f, 18f), _sfCenter);`,
    `        string curName = (activeIdx >= 0 && activeIdx < count) ? TruncateLabel(names[activeIdx], 15) : "";`,
    `        _frameGfx.DrawString(curName, _nameFont, white, new RectangleF(cx - 84f, cy - 10f, 168f, 22f), _sfCenter);`,
    `        _frameGfx.DrawString("Inner deadzone", _subFont, muted, new RectangleF(cx - 80f, cy + 14f, 160f, 18f), _sfCenter);`,
    `      }`,
    `    }`,
    `    double aimLen = Math.Sqrt(_smoothAimX * _smoothAimX + _smoothAimY * _smoothAimY);`,
    `    if (aimLen >= 6.0) {`,
    `      float ux = (float)(_smoothAimX / aimLen); float uy = (float)(_smoothAimY / aimLen);`,
    `      float dotR = Math.Min(OuterR - 4f, (float)aimLen);`,
    `      if (dotR < InnerR + 4f) dotR = InnerR + 4f;`,
    `      float dxP = cx + ux * dotR; float dyP = cy + uy * dotR;`,
    `      using (Pen guide = new Pen(hoveredIdx >= 0 ? Color.FromArgb(140, 125, 211, 252) : Color.FromArgb(85, 148, 163, 184), 1.5f)) {`,
    `        _frameGfx.DrawLine(guide, cx + ux * InnerR, cy + uy * InnerR, dxP, dyP);`,
    `      }`,
    `      using (SolidBrush ab = new SolidBrush(hoveredIdx >= 0 ? Color.FromArgb(245, 125, 211, 252) : Color.FromArgb(200, 148, 163, 184))) {`,
    `        _frameGfx.FillEllipse(ab, dxP - 4.5f, dyP - 4.5f, 9f, 9f);`,
    `      }`,
    `    }`,
    `    IntPtr screenDc = GetDC(IntPtr.Zero);`,
    `    IntPtr memDc = CreateCompatibleDC(screenDc);`,
    `    IntPtr hBitmap = IntPtr.Zero;`,
    `    IntPtr oldBitmap = IntPtr.Zero;`,
    `    try {`,
    `      hBitmap = _frameBmp.GetHbitmap(Color.FromArgb(0));`,
    `      oldBitmap = SelectObject(memDc, hBitmap);`,
    `      Sz sz = new Sz(WheelSize, WheelSize);`,
    `      Pt src = new Pt(0, 0);`,
    `      Pt dst = new Pt(Left, Top);`,
    `      Blend bl = new Blend { Op = 0, Flags = 0, Alpha = 255, Format = 1 };`,
    `      UpdateLayeredWindow(Handle, screenDc, ref dst, ref sz, memDc, ref src, 0, ref bl, 2);`,
    `    } finally {`,
    `      if (oldBitmap != IntPtr.Zero) SelectObject(memDc, oldBitmap);`,
    `      if (hBitmap != IntPtr.Zero) DeleteObject(hBitmap);`,
    `      DeleteDC(memDc);`,
    `      ReleaseDC(IntPtr.Zero, screenDc);`,
    `    }`,
    `  }`,
    `}`,
    `"@`,
    `  $scrR = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds`,
    `  $radialBackdrop = New-Object System.Windows.Forms.Form`,
    `  $radialBackdrop.FormBorderStyle = 'None'`,
    `  $radialBackdrop.ShowInTaskbar = $false`,
    `  $radialBackdrop.StartPosition = 'Manual'`,
    `  $radialBackdrop.TopMost = $true`,
    `  $radialBackdrop.BackColor = [System.Drawing.Color]::FromArgb(6, 9, 14)`,
    `  $radialBackdrop.Opacity = 0.58`,
    `  $radialBackdrop.Bounds = $scrR`,
    `  $radialForm = New-Object VectorMapRadialOverlay`,
    `  $radialForm.Location = New-Object System.Drawing.Point([int]($scrR.Left + ($scrR.Width - 620) / 2), [int]($scrR.Top + ($scrR.Height - 620) / 2))`,
    `  $radialReady = $true`,
    `} catch {`,
    `  $radialReady = $false`,
    `}`,
    ``,
    `function Add-Preset($presetObj) {`,
    `  if ($null -eq $presetObj -or -not $presetObj.name) { return }`,
    `  $newIdx = $presets.Count`,
    `  [void]$presets.Add($presetObj)`,
  `  if ($radialWheels.Count -gt 0) {`,
    `    $altWIdx = $radialWheels.Count - 1`,
    `    $list = New-Object System.Collections.Generic.List[int]`,
    `    foreach ($x in $radialWheels[$altWIdx].indices) { [void]$list.Add([int]$x) }`,
    `    [void]$list.Add($newIdx)`,
    `    $radialWheels[$altWIdx].indices = $list.ToArray()`,
    `  }`,
    `  $script:radialLastDrawKey = ''`,
    `}`,
    ``,
    `function Remove-Preset([string]$nameOrId) {`,
    `  if ($presets.Count -le 1) { return $false }`,
    `  $rmIdx = -1`,
    `  for ($i = 0; $i -lt $presets.Count; $i++) {`,
    `    if ($presets[$i].name -eq $nameOrId) { $rmIdx = $i; break }`,
    `  }`,
    `  if ($rmIdx -lt 0) { return $false }`,
    `  $presets.RemoveAt($rmIdx)`,
    `  foreach ($w in $radialWheels) {`,
    `    $nextList = New-Object System.Collections.Generic.List[int]`,
    `    foreach ($idxVal in $w.indices) {`,
    `      $iv = [int]$idxVal`,
    `      if ($iv -eq $rmIdx) { continue }`,
    `      if ($iv -gt $rmIdx) { $iv-- }`,
    `      [void]$nextList.Add($iv)`,
    `    }`,
    `    $w.indices = $nextList.ToArray()`,
    `  }`,
    `  if ($script:activeIdx -ge $presets.Count) { $script:activeIdx = $presets.Count - 1 }`,
    `  $script:radialHovered = -1`,
    `  $script:radialLastDrawKey = ''`,
    `  return $true`,
    `}`,
    ``,
    `function Update-RadialWheel([int]$hoveredIdx, [float]$aimDx, [float]$aimDy) {`,
    `  if (-not $radialReady -or $null -eq $radialForm) { return }`,
    `  $wCount = [Math]::Max(1, $radialWheels.Count)`,
    `  $wObj = $radialWheels[$radialWheelIdx]`,
    `  $wIndices = @($wObj.indices)`,
    `  $names = New-Object string[] $wIndices.Count`,
    `  $activeLocalIdx = -1`,
    `  for ($i = 0; $i -lt $wIndices.Count; $i++) {`,
    `    $gi = [int]$wIndices[$i]`,
    `    $names[$i] = [string]$presets[$gi].name`,
    `    if ($gi -eq $activeIdx) { $activeLocalIdx = $i }`,
    `  }`,
    `  $meta = ''`,
    `  $px = $null; $py = $null`,
    `  if ($hoveredIdx -ge 0 -and $hoveredIdx -lt $wIndices.Count) {`,
    `    $hp = $presets[[int]$wIndices[$hoveredIdx]]`,
    `    $meta = ("{0} dots  -  {1:0.00}x" -f $hp.dotCount, [double]$hp.speed)`,
    `    $stList = $hp.steps`,
    `    if ($null -ne $stList -and $stList.Count -gt 0) {`,
    `      $px = New-Object float[] ($stList.Count + 1)`,
    `      $py = New-Object float[] ($stList.Count + 1)`,
    `      $accX = 0.0; $accY = 0.0`,
    `      for ($k = 0; $k -lt $stList.Count; $k++) {`,
    `        $accX += [double]$stList[$k].dx; $accY += [double]$stList[$k].dy`,
    `        $px[$k + 1] = [float]$accX; $py[$k + 1] = [float]$accY`,
    `      }`,
    `    }`,
    `  }`,
    `  $wKeys = New-Object string[] $wCount`,
    `  for ($wi = 0; $wi -lt $wCount; $wi++) { $wKeys[$wi] = [string]$radialWheels[$wi].key }`,
    `  $radialForm.RenderWheel($names, $activeLocalIdx, $hoveredIdx, $aimDx, $aimDy, $meta, $px, $py, [string]$wObj.name, $radialWheelIdx, $wCount, $wKeys)`,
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
    `$script:lastSaveLabel = ''`,
    `function Save-ActivePresetToBat([int]$idx) {`,
    `  try {`,
    `    $batPath = $env:VM_SELF`,
    `    if (-not $batPath -or -not (Test-Path -LiteralPath $batPath)) { return $false }`,
    `    if ($idx -lt 0 -or $idx -ge $presets.Count) { return $false }`,
    `    $pObj = $presets[$idx]`,
    `    if ($null -eq $pObj.PSObject.Properties['baseSpeed']) {`,
    `      $origBs = [double]$pObj.speed`,
    `      if ($origBs -lt 0.05) { $origBs = 0.6 }`,
    `      $pObj | Add-Member -NotePropertyName 'baseSpeed' -NotePropertyValue $origBs -Force`,
    `    }`,
    `    $newScale = [Math]::Round([double]$script:scale, 2)`,
    `    $newSpeed = [Math]::Round([double]$script:speed, 2)`,
    `    $baseSpd = [double]$pObj.baseSpeed`,
    `    if ($baseSpd -lt 0.05) { $baseSpd = 0.6 }`,
    `    $newTap = [bool]$script:autoTapEnabled`,
    `    $pObj.scale = $newScale`,
    `    $pObj.speed = $newSpeed`,
    `    $pObj.autoTap = $newTap`,
    `    $rawBat = [System.IO.File]::ReadAllText($batPath, [System.Text.Encoding]::UTF8)`,
    `    $marker = [char]10 + '$payload' + 'Json = '''`,
    `    $mPos = $rawBat.IndexOf($marker, [System.StringComparison]::Ordinal)`,
    `    if ($mPos -lt 0) {`,
    `      $marker = '$payload' + 'Json = '''`,
    `      $mPos = $rawBat.IndexOf($marker, [System.StringComparison]::Ordinal)`,
    `    }`,
    `    if ($mPos -lt 0) { return $false }`,
    `    $jStart = $mPos + $marker.Length`,
    `    $jEnd = $rawBat.IndexOfAny([char[]]@([char]13, [char]10), $jStart)`,
    `    if ($jEnd -lt 0) { $jEnd = $rawBat.Length }`,
    `    if ($jEnd -le $jStart -or $rawBat[$jEnd - 1] -ne "'") { return $false }`,
    `    $oldEscJson = $rawBat.Substring($jStart, ($jEnd - 1) - $jStart)`,
    `    $oldJson = $oldEscJson.Replace("''", "'")`,
    `    $newJson = [VectorMapWin32]::PatchPresetInPayloadJson($oldJson, $idx, $newScale, $newSpeed, $baseSpd, $newTap)`,
    `    if ($null -eq $newJson) {`,
    `      $script:lastSaveLabel = "Save skipped (parse error)"`,
    `      return $false`,
    `    }`,
    `    if ($newJson -ne $oldJson) {`,
    `      $newEscJson = $newJson.Replace("'", "''")`,
    `      $updatedBat = $rawBat.Substring(0, $jStart) + $newEscJson + $rawBat.Substring($jEnd - 1)`,
    `      $tmpPath = "$batPath.vm_tmp"`,
    `      $utf8NoBom = New-Object System.Text.UTF8Encoding($false)`,
    `      [System.IO.File]::WriteAllText($tmpPath, $updatedBat, $utf8NoBom)`,
    `      try {`,
    `        [System.IO.File]::Replace($tmpPath, $batPath, $null)`,
    `      } catch {`,
    `        [System.IO.File]::Copy($tmpPath, $batPath, $true)`,
    `        Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue`,
    `      }`,
    `    }`,
    `    $script:lastSaveLabel = ("{0}  (size {1:N2}x, speed {2:N2}x)" -f $pObj.name, $newScale, $newSpeed)`,
    `    return $true`,
    `  } catch {`,
    `    $script:lastSaveLabel = ("Save failed: {0}" -f $_.Exception.Message)`,
    `    return $false`,
    `  }`,
    `}`,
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
    `$tapTxt = if ($autoTapEnabled) { "ON ({0}ms interval, {1}ms press)" -f $p.tapIntervalMs, $p.tapHoldMs } else { "OFF" }`,
    `  $tapColor = if ($autoTapEnabled) { "Cyan" } else { "DarkGray" }`,
    `  Write-Host ("Auto-tap LMB  : {0}   (press ${lblTapToggle} to toggle)" -f $tapTxt) -ForegroundColor $tapColor`,
  `  Write-Host ("Switch preset : ${lblPrev} / ${lblNext}   (hold 1-6 or Alt for 7 radials, scroll to cycle)")`,
  `  $drInfo = ("{0}%,{1}% {2}x{3}%" -f [int][Math]::Round($detectRegion.x * 100), [int][Math]::Round($detectRegion.y * 100), [int][Math]::Round($detectRegion.w * 100), [int][Math]::Round($detectRegion.h * 100))`,
  `  Write-Host ("Screen detect : ${lblDetect}   (press only, Shift+${lblDetect} calibrate | $drInfo)")`,
  `  $adTxt = if ($autoDetectEnabled) { "ON (auto every 0.55s)" } else { "OFF" }`,
  `  $adColor = if ($autoDetectEnabled) { "Green" } else { "DarkGray" }`,
  `  Write-Host ("Auto-switch   : {0}   (press ${lblAutoDetect} to turn ON/OFF)" -f $adTxt) -ForegroundColor $adColor`,
  `  if ($hasEditor) {`,
  `    $edInfo = if ($script:editorSizeKb -gt 0) { "VectorMap_Editor.html - $($script:editorSizeKb) KB" } else { "VectorMap_Editor.html" }`,
  `    Write-Host ("Offline editor: ${lblEditor}   ($edInfo)")`,
  `  }`,
  `  Write-Host ("Exit          : ${lblExit}")`,
  `  if ($script:lastSaveLabel) {`,
  `    Write-Host ("Saved to .bat : {0}" -f $script:lastSaveLabel) -ForegroundColor Green`,
  `  }`,
  `  Write-Host ""`,
  `  Write-Host "Ready. Relative deltas keep your physical mouse working." -ForegroundColor Gray`,
  `}`,
  ``,
  `# Key-triggered Screen Preset Detector (22 CS2 in-hand silhouettes + built-in Windows OCR fallback + region calibrator)`,
  `$script:screenDetectClassReady = $false`,
  `$script:screenDetectOcrTried = $false`,
  `$script:ocrEngine = $null`,
  `$script:winRtAsTaskGeneric = $null`,
  `function Ensure-ScreenDetectClassReady {`,
  `  if ($script:screenDetectClassReady) { return $true }`,
  `  try {`,
  `    Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @"`,
  `using System;`,
  `using System.Collections.Generic;`,
  `using System.Drawing;`,
  `using System.Drawing.Drawing2D;`,
  `using System.Drawing.Imaging;`,
  `using System.Globalization;`,
  `using System.IO;`,
  `using System.Runtime.InteropServices;`,
  `using System.Windows.Forms;`,
  `public static class VectorMapScreenDetect {`,
  `  private const int IconW = 36;`,
  `  private const int IconH = 14;`,
  `  private static void ClampCaptureRect(ref int x, ref int y, ref int w, ref int h) {`,
  `    Rectangle vs = SystemInformation.VirtualScreen;`,
  `    int x0 = Math.Max(vs.Left, x);`,
  `    int y0 = Math.Max(vs.Top, y);`,
  `    int x1 = Math.Min(vs.Right, x + w);`,
  `    int y1 = Math.Min(vs.Bottom, y + h);`,
  `    x = x0; y = y0;`,
  `    w = Math.Max(8, x1 - x0);`,
  `    h = Math.Max(8, y1 - y0);`,
  `  }`,
  `  public static string GetFrameStats(int x, int y, int w, int h) {`,
  `    ClampCaptureRect(ref x, ref y, ref w, ref h);`,
  `    using (Bitmap raw = new Bitmap(w, h, PixelFormat.Format24bppRgb)) {`,
  `      using (Graphics g = Graphics.FromImage(raw)) {`,
  `        g.CopyFromScreen(x, y, 0, 0, new Size(w, h), CopyPixelOperation.SourceCopy);`,
  `      }`,
  `      BitmapData bd = raw.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);`,
  `      try {`,
  `        int stride = bd.Stride;`,
  `        int bytes = Math.Abs(stride) * h;`,
  `        byte[] buf = new byte[bytes];`,
  `        Marshal.Copy(bd.Scan0, buf, 0, bytes);`,
  `        double sum = 0.0; int maxLum = 0; int bright = 0; int total = 0;`,
  `        int stepX = Math.Max(1, w / 160);`,
  `        int stepY = Math.Max(1, h / 120);`,
  `        for (int ry = 0; ry < h; ry += stepY) {`,
  `          int ro = ry * stride;`,
  `          for (int rx = 0; rx < w; rx += stepX) {`,
  `            int i = ro + rx * 3;`,
  `            int lum = (buf[i + 2] * 299 + buf[i + 1] * 587 + buf[i] * 114) / 1000;`,
  `            sum += lum; total++;`,
  `            if (lum > maxLum) maxLum = lum;`,
  `            if (lum >= 200) bright++;`,
  `          }`,
  `        }`,
  `        int avgLum = total > 0 ? (int)Math.Round(sum / total) : 0;`,
  `        double brightPct = total > 0 ? (bright * 100.0) / total : 0.0;`,
  `        return string.Format(CultureInfo.InvariantCulture, "{0}|{1}|{2:0.0}", avgLum, maxLum, brightPct);`,
  `      } finally {`,
  `        raw.UnlockBits(bd);`,
  `      }`,
  `    }`,
  `  }`,
  `  private static byte[] DecodeHexMask(string hex) {`,
  `    int total = IconW * IconH;`,
  `    byte[] bits = new byte[total];`,
  `    if (string.IsNullOrEmpty(hex)) return bits;`,
  `    int bi = 0;`,
  `    for (int i = 0; i < hex.Length && bi < total; i++) {`,
  `      char c = hex[i];`,
  `      int v = -1;`,
  `      if (c >= '0' && c <= '9') v = c - '0';`,
  `      else if (c >= 'a' && c <= 'f') v = 10 + (c - 'a');`,
  `      else if (c >= 'A' && c <= 'F') v = 10 + (c - 'A');`,
  `      if (v < 0) continue;`,
  `      bits[bi++] = (byte)((v >> 3) & 1);`,
  `      if (bi < total) bits[bi++] = (byte)((v >> 2) & 1);`,
  `      if (bi < total) bits[bi++] = (byte)((v >> 1) & 1);`,
  `      if (bi < total) bits[bi++] = (byte)(v & 1);`,
  `    }`,
  `    return bits;`,
  `  }`,
  `  private static double ScoreMask(byte[] sample, double sampleAsp, byte[] tmpl, double tmplAsp) {`,
  `    int interN = 0, unionN = 0, interM = 0, unionM = 0;`,
  `    for (int y = 0; y < IconH; y++) {`,
  `      int ro = y * IconW;`,
  `      for (int x = 0; x < IconW; x++) {`,
  `        byte av = sample[ro + x];`,
  `        byte bv = tmpl[ro + x];`,
  `        byte bvm = tmpl[ro + (IconW - 1 - x)];`,
  `        if (av != 0 && bv != 0) interN++;`,
  `        if (av != 0 || bv != 0) unionN++;`,
  `        if (av != 0 && bvm != 0) interM++;`,
  `        if (av != 0 || bvm != 0) unionM++;`,
  `      }`,
  `    }`,
  `    double iouN = unionN > 0 ? (double)interN / unionN : 0.0;`,
  `    double iouM = unionM > 0 ? (double)interM / unionM : 0.0;`,
  `    double bestIou = iouN >= iouM ? iouN : iouM;`,
  `    double sa = Math.Max(0.1, sampleAsp);`,
  `    double sb = Math.Max(0.1, tmplAsp);`,
  `    double aspSim = Math.Min(sa, sb) / Math.Max(sa, sb);`,
  `    return bestIou * 0.78 + aspSim * 0.22;`,
  `  }`,
  `  private static double ScoreLabelBand(byte[] buf, int stride, int w, int h, int lx0, int ly0, int lx1, int ly1, int minBandH, int maxBandH, out int bestX0, out int bestY0, out int bestX1, out int bestY1, out int bestRuns) {`,
  `    bestX0 = -1; bestY0 = -1; bestX1 = -1; bestY1 = -1; bestRuns = 0;`,
  `    if (lx0 < 0) lx0 = 0; if (ly0 < 0) ly0 = 0;`,
  `    if (lx1 >= w) lx1 = w - 1; if (ly1 >= h) ly1 = h - 1;`,
  `    int rw = lx1 - lx0 + 1; int rh = ly1 - ly0 + 1;`,
  `    if (rw < 16 || rh < 4) return 0.0;`,
  `    int[] hist = new int[256];`,
  `    int[] rowLum = new int[rw];`,
  `    int[] rowSat = new int[rw];`,
  `    double[] rScore = new double[rh];`,
  `    int[] rRuns = new int[rh];`,
  `    int[] rMinX = new int[rh];`,
  `    int[] rMaxX = new int[rh];`,
  `    for (int ry = 0; ry < rh; ry++) {`,
  `      Array.Clear(hist, 0, 256);`,
  `      int ro = (ly0 + ry) * stride;`,
  `      for (int rx = 0; rx < rw; rx++) {`,
  `        int i = ro + (lx0 + rx) * 3;`,
  `        int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `        int lum = (r * 299 + gr * 587 + b * 114) / 1000;`,
  `        int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `        int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `        rowLum[rx] = lum;`,
  `        rowSat[rx] = maxC - minC;`,
  `        if (lum >= 0 && lum < 256) hist[lum]++;`,
  `      }`,
  `      int pct = (rw * 3) / 10; int acc = 0; int bg = 128;`,
  `      for (int k = 0; k < 256; k++) { acc += hist[k]; if (acc >= pct) { bg = k; break; } }`,
  `      int reqDelta = bg >= 195 ? 28 : 22;`,
  `      int minAbsLum = bg >= 195 ? 228 : 162;`,
  `      int runs = 0; int fgCnt = 0; int curRun = 0; int maxRun = 0;`,
  `      int mnX = rw; int mxX = -1; bool prev = false;`,
  `      for (int rx = 0; rx < rw; rx++) {`,
  `        bool isTxt = (rowLum[rx] >= minAbsLum && rowLum[rx] - bg >= reqDelta && rowSat[rx] <= 60);`,
  `        if (isTxt) {`,
  `          fgCnt++; curRun++;`,
  `          if (curRun > maxRun) maxRun = curRun;`,
  `          if (!prev) runs++;`,
  `          if (rx < mnX) mnX = rx;`,
  `          if (rx > mxX) mxX = rx;`,
  `        } else {`,
  `          curRun = 0;`,
  `        }`,
  `        prev = isTxt;`,
  `      }`,
  `      double fill = (double)fgCnt / rw;`,
  `      if (runs >= 3 && fill >= 0.03 && fill <= 0.58 && maxRun <= rw * 0.30 && mxX > mnX) {`,
  `        rScore[ry] = Math.Min(28.0, runs * 2.0 + fgCnt * 0.15);`,
  `        rRuns[ry] = runs;`,
  `        rMinX[ry] = lx0 + mnX;`,
  `        rMaxX[ry] = lx0 + mxX;`,
  `      }`,
  `    }`,
  `    double bestSum = 0.0;`,
  `    double curSum = 0.0; int cY0 = -1; int cLast = -1; int cRuns = 0; int cMinX = w; int cMaxX = -1;`,
  `    for (int ry = 0; ry < rh; ry++) {`,
  `      if (rScore[ry] > 0.0) {`,
  `        int ay = ly0 + ry;`,
  `        if (cY0 < 0) {`,
  `          cY0 = ay; cLast = ay; curSum = rScore[ry]; cRuns = rRuns[ry]; cMinX = rMinX[ry]; cMaxX = rMaxX[ry];`,
  `        } else if (ay - cLast <= 2) {`,
  `          cLast = ay; curSum += rScore[ry]; cRuns += rRuns[ry];`,
  `          if (rMinX[ry] < cMinX) cMinX = rMinX[ry];`,
  `          if (rMaxX[ry] > cMaxX) cMaxX = rMaxX[ry];`,
  `        } else {`,
  `          int ch = cLast - cY0 + 1;`,
  `          int cwSpan = cMaxX - cMinX + 1;`,
  `          if (ch >= minBandH && ch <= maxBandH && cRuns >= 10 && cwSpan >= 16 && cwSpan <= rw && curSum > bestSum) {`,
  `            bestSum = curSum; bestY0 = cY0; bestY1 = cLast; bestX0 = cMinX; bestX1 = cMaxX; bestRuns = cRuns;`,
  `          }`,
  `          cY0 = ay; cLast = ay; curSum = rScore[ry]; cRuns = rRuns[ry]; cMinX = rMinX[ry]; cMaxX = rMaxX[ry];`,
  `        }`,
  `      }`,
  `    }`,
  `    if (cY0 >= 0) {`,
  `      int ch = cLast - cY0 + 1;`,
  `      int cwSpan = cMaxX - cMinX + 1;`,
  `      if (ch >= minBandH && ch <= maxBandH && cRuns >= 10 && cwSpan >= 16 && cwSpan <= rw && curSum > bestSum) {`,
  `        bestSum = curSum; bestY0 = cY0; bestY1 = cLast; bestX0 = cMinX; bestX1 = cMaxX; bestRuns = cRuns;`,
  `      }`,
  `    }`,
  `    return bestSum;`,
  `  }`,
  `  public static string FindActiveLabelRect(int x, int y, int w, int h) {`,
  `    ClampCaptureRect(ref x, ref y, ref w, ref h);`,
  `    if (w < 24 || h < 20) return "-1|-1|-1|-1|0";`,
  `    using (Bitmap raw = new Bitmap(w, h, PixelFormat.Format24bppRgb)) {`,
  `      using (Graphics g = Graphics.FromImage(raw)) {`,
  `        g.CopyFromScreen(x, y, 0, 0, new Size(w, h), CopyPixelOperation.SourceCopy);`,
  `      }`,
  `      BitmapData bd = raw.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);`,
  `      byte[] buf;`,
  `      int stride = bd.Stride;`,
  `      try {`,
  `        int bytes = Math.Abs(stride) * h;`,
  `        buf = new byte[bytes];`,
  `        Marshal.Copy(bd.Scan0, buf, 0, bytes);`,
  `      } finally {`,
  `        raw.UnlockBits(bd);`,
  `      }`,
  `      int bx0, by0, bx1, by1, bruns;`,
  `      int maxH = Math.Max(22, h / 8);`,
  `      double sc = ScoreLabelBand(buf, stride, w, h, 0, 0, w - 1, h - 1, 5, maxH, out bx0, out by0, out bx1, out by1, out bruns);`,
  `      if (sc <= 0.0 || bx0 < 0 || by0 < 0) return "-1|-1|-1|-1|0";`,
  `      return string.Format(CultureInfo.InvariantCulture, "{0}|{1}|{2}|{3}|{4:0.0}", bx0, by0, bx1, by1, sc);`,
  `    }`,
  `  }`,
  `  public static byte[] CaptureLabelBandPng(int x, int y, int w, int h, int lx0, int ly0, int lx1, int ly1, int mode) {`,
  `    int padX = Math.Max(14, (lx1 - lx0) / 8);`,
  `    int padY = Math.Max(8, (ly1 - ly0) / 2);`,
  `    int cx0 = Math.Max(0, lx0 - padX);`,
  `    int cy0 = Math.Max(0, ly0 - padY);`,
  `    int cx1 = Math.Min(w - 1, lx1 + padX);`,
  `    int cy1 = Math.Min(h - 1, ly1 + padY);`,
  `    int cw = Math.Max(16, cx1 - cx0 + 1);`,
  `    int ch = Math.Max(12, cy1 - cy0 + 1);`,
  `    int sx = x + cx0; int sy = y + cy0;`,
  `    ClampCaptureRect(ref sx, ref sy, ref cw, ref ch);`,
  `    using (Bitmap raw = new Bitmap(cw, ch, PixelFormat.Format24bppRgb)) {`,
  `      using (Graphics g = Graphics.FromImage(raw)) {`,
  `        g.CopyFromScreen(sx, sy, 0, 0, new Size(cw, ch), CopyPixelOperation.SourceCopy);`,
  `      }`,
  `      int targetScale = (cw <= 220 && ch <= 48) ? 4 : 3;`,
  `      double scale = Math.Min((double)targetScale, Math.Min(1400.0 / Math.Max(1, cw), 420.0 / Math.Max(1, ch)));`,
  `      if (scale < 0.25) scale = 0.25;`,
  `      int nw = Math.Max(8, (int)Math.Round(cw * scale));`,
  `      int nh = Math.Max(8, (int)Math.Round(ch * scale));`,
  `      int pad = (mode == 0 || mode == 1) ? 16 : 0;`,
  `      int bw = nw + pad * 2;`,
  `      int bh = nh + pad * 2;`,
  `      using (Bitmap scaled = new Bitmap(bw, bh, PixelFormat.Format24bppRgb)) {`,
  `        using (Graphics gs = Graphics.FromImage(scaled)) {`,
  `          gs.Clear(Color.White);`,
  `          gs.InterpolationMode = InterpolationMode.HighQualityBicubic;`,
  `          gs.DrawImage(raw, pad, pad, nw, nh);`,
  `        }`,
  `        BitmapData bd = scaled.LockBits(new Rectangle(0, 0, bw, bh), ImageLockMode.ReadWrite, PixelFormat.Format24bppRgb);`,
  `        try {`,
  `          int stride = bd.Stride;`,
  `          int bytes = Math.Abs(stride) * bh;`,
  `          byte[] buf = new byte[bytes];`,
  `          Marshal.Copy(bd.Scan0, buf, 0, bytes);`,
  `          if (mode == 0) {`,
  `            int[] hist = new int[256];`,
  `            int[] rLum = new int[bw];`,
  `            int[] rSat = new int[bw];`,
  `            for (int row = 0; row < bh; row++) {`,
  `              Array.Clear(hist, 0, 256);`,
  `              int ro = row * stride;`,
  `              for (int col = 0; col < bw; col++) {`,
  `                int i = ro + col * 3;`,
  `                int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `                int lum = (r * 299 + gr * 587 + b * 114) / 1000;`,
  `                int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `                int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `                rLum[col] = lum; rSat[col] = maxC - minC;`,
  `                if (col >= pad && col < bw - pad && row >= pad && row < bh - pad && lum >= 0 && lum < 256) hist[lum]++;`,
  `              }`,
  `              int half = nw / 2; int acc = 0; int bg = 128;`,
  `              for (int k = 0; k < 256; k++) { acc += hist[k]; if (acc >= half) { bg = k; break; } }`,
  `              for (int col = 0; col < bw; col++) {`,
  `                bool inside = (col >= pad && col < bw - pad && row >= pad && row < bh - pad);`,
  `                byte v = (inside && rLum[col] - bg >= 22 && rSat[col] <= 62) ? (byte)0 : (byte)255;`,
  `                int i = ro + col * 3;`,
  `                buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `              }`,
  `            }`,
  `          } else if (mode == 1) {`,
  `            for (int row = 0; row < bh; row++) {`,
  `              int ro = row * stride;`,
  `              for (int col = 0; col < bw; col++) {`,
  `                int i = ro + col * 3;`,
  `                bool inside = (col >= pad && col < bw - pad && row >= pad && row < bh - pad);`,
  `                int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `                double lum = r * 0.299 + gr * 0.587 + b * 0.114;`,
  `                int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `                int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `                byte v = (inside && lum >= 204.0 && (maxC - minC) <= 56) ? (byte)0 : (byte)255;`,
  `                buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `              }`,
  `            }`,
  `          } else if (mode == 2) {`,
  `            double lumSum = 0.0;`,
  `            for (int row = 0; row < bh; row++) {`,
  `              int ro = row * stride;`,
  `              for (int col = 0; col < bw; col++) {`,
  `                int i = ro + col * 3;`,
  `                lumSum += (buf[i + 2] * 0.299 + buf[i + 1] * 0.587 + buf[i] * 0.114);`,
  `              }`,
  `            }`,
  `            bool invert = (lumSum / Math.Max(1, bw * bh)) < 145.0;`,
  `            for (int row = 0; row < bh; row++) {`,
  `              int ro = row * stride;`,
  `              for (int col = 0; col < bw; col++) {`,
  `                int i = ro + col * 3;`,
  `                double lum = buf[i + 2] * 0.299 + buf[i + 1] * 0.587 + buf[i] * 0.114;`,
  `                double gVal = invert ? (255.0 - lum) : lum;`,
  `                double cVal = (gVal - 128.0) * 1.8 + 128.0;`,
  `                if (cVal < 0.0) cVal = 0.0; if (cVal > 255.0) cVal = 255.0;`,
  `                byte v = (byte)cVal;`,
  `                buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `              }`,
  `            }`,
  `          }`,
  `          Marshal.Copy(buf, 0, bd.Scan0, bytes);`,
  `        } finally {`,
  `          scaled.UnlockBits(bd);`,
  `        }`,
  `        using (MemoryStream ms = new MemoryStream()) {`,
  `          scaled.Save(ms, ImageFormat.Png);`,
  `          return ms.ToArray();`,
  `        }`,
  `      }`,
  `    }`,
  `  }`,
  `  public static string DetectInHandIcon(int x, int y, int w, int h, int[] idxArr, double[] aspArr, string[] hexArr) {`,
  `    ClampCaptureRect(ref x, ref y, ref w, ref h);`,
  `    if (w < 16 || h < 16 || idxArr == null || idxArr.Length == 0) return "-1|0|0|0|0|";`,
  `    using (Bitmap raw = new Bitmap(w, h, PixelFormat.Format24bppRgb)) {`,
  `      using (Graphics g = Graphics.FromImage(raw)) {`,
  `        g.CopyFromScreen(x, y, 0, 0, new Size(w, h), CopyPixelOperation.SourceCopy);`,
  `      }`,
  `      BitmapData bd = raw.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);`,
  `      byte[] buf;`,
  `      int stride = bd.Stride;`,
  `      try {`,
  `        int bytes = Math.Abs(stride) * h;`,
  `        buf = new byte[bytes];`,
  `        Marshal.Copy(bd.Scan0, buf, 0, bytes);`,
  `      } finally {`,
  `        raw.UnlockBits(bd);`,
  `      }`,
  `      byte[] fg = new byte[w * h];`,
  `      byte[] peak = new byte[w * h];`,
  `      int[] rowCount = new int[h];`,
  `      for (int ry = 0; ry < h; ry++) {`,
  `        int ro = ry * stride;`,
  `        int fo = ry * w;`,
  `        int cnt = 0;`,
  `        int neutralBright = 0;`,
  `        for (int rx = 0; rx < w; rx++) {`,
  `          int i = ro + rx * 3;`,
  `          int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `          int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `          int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `          int sat = maxC - minC;`,
  `          double lum = r * 0.299 + gr * 0.587 + b * 0.114;`,
  `          bool isWhite = (lum >= 176.0 && sat <= 52);`,
  `          bool isColor = (maxC >= 182 && sat >= 40 && lum >= 120.0);`,
  `          if (isWhite) neutralBright++;`,
  `          if (isWhite || isColor) {`,
  `            fg[fo + rx] = 1;`,
  `            peak[fo + rx] = (byte)maxC;`,
  `            cnt++;`,
  `          }`,
  `        }`,
  `        // Suppress wide neutral background walls/stripes (e.g. concrete bands across the HUD column)`,
  `        if (neutralBright > (int)(w * 0.68)) {`,
  `          cnt = 0;`,
  `          for (int rx = 0; rx < w; rx++) {`,
  `            int i = ro + rx * 3;`,
  `            int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `            int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `            int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `            int sat = maxC - minC;`,
  `            double lum = r * 0.299 + gr * 0.587 + b * 0.114;`,
  `            bool keepBright = (lum >= 228.0 && sat <= 42) || (maxC >= 182 && sat >= 40 && lum >= 120.0);`,
  `            if (keepBright) { fg[fo + rx] = 1; peak[fo + rx] = (byte)maxC; cnt++; }`,
  `            else { fg[fo + rx] = 0; }`,
  `          }`,
  `        }`,
  `        rowCount[ry] = cnt;`,
  `      }`,
  `      int maxGap = Math.Max(2, Math.Min(4, h / 110));`,
  `      List<int> bStart = new List<int>();`,
  `      List<int> bEnd = new List<int>();`,
  `      int st = -1; int last = -1;`,
  `      for (int ry = 0; ry < h; ry++) {`,
  `        if (rowCount[ry] >= 3) {`,
  `          if (st < 0) { st = ry; last = ry; }`,
  `          else if (ry - last > maxGap) { if (last - st >= 8) { bStart.Add(st); bEnd.Add(last); } st = ry; last = ry; }`,
  `          else { last = ry; }`,
  `        }`,
  `      }`,
  `      if (st >= 0 && last - st >= 8) { bStart.Add(st); bEnd.Add(last); }`,
  `      if (bStart.Count == 0) return "-1|0|0|0|0||";`,
  `      byte[][] tmpls = new byte[hexArr.Length][];`,
  `      for (int t = 0; t < hexArr.Length; t++) tmpls[t] = DecodeHexMask(hexArr[t]);`,
  `      int chosenIdx = -1; double chosenScore = 0.0; double chosenSecond = 0.0; double chosenPeak = 0.0; double chosenRank = -1.0;`,
  `      int chosenHasLabel = 0; string chosenLabelRect = "";`,
  `      List<string> candRects = new List<string>();`,
  `      List<double> candScores = new List<double>();`,
  `      int[] visited = new int[w * h];`,
  `      int stamp = 0;`,
  `      for (int bi = 0; bi < bStart.Count; bi++) {`,
  `        int y0 = bStart[bi]; int y1 = bEnd[bi];`,
  `        List<List<int>> comps = new List<List<int>>();`,
  `        stamp++;`,
  `        for (int ry = y0; ry <= y1; ry++) {`,
  `          for (int rx = 0; rx < w; rx++) {`,
  `            int p = ry * w + rx;`,
  `            if (fg[p] == 0 || visited[p] == stamp) continue;`,
  `            List<int> comp = new List<int>();`,
  `            Queue<int> q = new Queue<int>();`,
  `            visited[p] = stamp; q.Enqueue(p);`,
  `            while (q.Count > 0) {`,
  `              int cur = q.Dequeue(); comp.Add(cur);`,
  `              int cx = cur % w; int cy = cur / w;`,
  `              if (cx > 0) { int np = cur - 1; if (fg[np] != 0 && visited[np] != stamp) { visited[np] = stamp; q.Enqueue(np); } }`,
  `              if (cx + 1 < w) { int np = cur + 1; if (fg[np] != 0 && visited[np] != stamp) { visited[np] = stamp; q.Enqueue(np); } }`,
  `              if (cy > y0) { int np = cur - w; if (fg[np] != 0 && visited[np] != stamp) { visited[np] = stamp; q.Enqueue(np); } }`,
  `              if (cy < y1) { int np = cur + w; if (fg[np] != 0 && visited[np] != stamp) { visited[np] = stamp; q.Enqueue(np); } }`,
  `            }`,
  `            comps.Add(comp);`,
  `          }`,
  `        }`,
  `        if (comps.Count == 0) continue;`,
  `        int largest = 0;`,
  `        for (int ci = 0; ci < comps.Count; ci++) if (comps[ci].Count > largest) largest = comps[ci].Count;`,
  `        int minComp = Math.Max(8, (int)(largest * 0.20));`,
  `        stamp++;`,
  `        int minX = w, maxX = -1, minY = h, maxY = -1;`,
  `        List<int> keptVals = new List<int>();`,
  `        for (int ci = 0; ci < comps.Count; ci++) {`,
  `          if (comps[ci].Count < minComp) continue;`,
  `          List<int> cp = comps[ci];`,
  `          for (int k = 0; k < cp.Count; k++) {`,
  `            int p = cp[k]; visited[p] = stamp;`,
  `            int px = p % w; int py = p / w;`,
  `            if (px < minX) minX = px; if (px > maxX) maxX = px;`,
  `            if (py < minY) minY = py; if (py > maxY) maxY = py;`,
  `            keptVals.Add((int)peak[p]);`,
  `          }`,
  `        }`,
  `        if (keptVals.Count < 40 || maxX <= minX || maxY <= minY) continue;`,
  `        int bw = maxX - minX + 1; int bh = maxY - minY + 1;`,
  `        if (bw < 24 || bh < 9) continue;`,
  `        // Skip giant wall/background blobs spanning nearly the full box`,
  `        if (bw > (int)(w * 0.88) && bh > (int)(h * 0.22)) continue;`,
  `        double asp = (double)bw / bh;`,
  `        if (asp < 1.05 || asp > 4.9) continue;`,
  `        int lblX0, lblY0, lblX1, lblY1, lblRuns;`,
  `        int searchY0 = Math.Min(h - 1, maxY + Math.Max(2, bh / 14));`,
  `        int searchY1 = Math.Min(h - 1, maxY + Math.Max(24, (int)(bh * 0.90)));`,
  `        // Keep label search strictly above the next real weapon icon band (never stop at this icon's own text label)` ,
  `        int nextBandLimit = h - 1;`,
  `        int minNextIconH = Math.Max(18, (int)(bh * 0.65));`,
  `        int minNextIconGap = Math.Max(18, (int)(bh * 0.55));`,
  `        for (int bj = bi + 1; bj < bStart.Count; bj++) {`,
  `          if (bEnd[bj] - bStart[bj] >= minNextIconH && bStart[bj] > maxY + minNextIconGap) { nextBandLimit = bStart[bj] - 2; break; }`,
  `        }`,
  `        if (searchY1 > nextBandLimit) searchY1 = nextBandLimit;`,
  `        int searchX0 = Math.Max(0, maxX - Math.Max(130, (int)(bh * 4.0)));`,
  `        int searchX1 = Math.Min(w - 1, maxX + 14);`,
  `        int maxLblH = Math.Min(26, Math.Max(18, (int)(bh * 0.58)));`,
  `        int minLblH = Math.Max(4, bh / 9);`,
  `        double lblScore = 0.0;`,
  `        lblX0 = -1; lblY0 = -1; lblX1 = -1; lblY1 = -1; lblRuns = 0;`,
  `        if (searchY1 > searchY0 + 3) {`,
  `          lblScore = ScoreLabelBand(buf, stride, w, h, searchX0, searchY0, searchX1, searchY1, minLblH, maxLblH, out lblX0, out lblY0, out lblX1, out lblY1, out lblRuns);`,
  `        }`,
  `        if (lblScore <= 0.0 && searchY1 > searchY0 + 3) {`,
  `          int btx0 = -1; int bty0 = -1; int btx1 = -1; int bty1 = -1; int btruns = 0;`,
  `          int bBestSum = 0; int curSum = 0; int cy0 = -1; int clast = -1; int cruns = 0; int cmnX = w; int cmxX = -1;`,
  `          for (int ry = searchY0; ry <= searchY1; ry++) {`,
  `            int ro = ry * stride; int runs = 0; int fgCnt = 0; int curRun = 0; int maxRun = 0; bool prev = false; int rMn = w; int rMx = -1;`,
  `            for (int rx = searchX0; rx <= searchX1; rx++) {`,
  `              int i = ro + rx * 3;`,
  `              int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `              int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `              int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `              double lum = r * 0.299 + gr * 0.587 + b * 0.114;`,
  `              bool isW = (lum >= 200.0 && (maxC - minC) <= 56);`,
  `              if (isW) { fgCnt++; curRun++; if (curRun > maxRun) maxRun = curRun; if (!prev) runs++; if (rx < rMn) rMn = rx; if (rx > rMx) rMx = rx; } else { curRun = 0; }`,
  `              prev = isW;`,
  `            }`,
  `            int rw2 = searchX1 - searchX0 + 1;`,
  `            double fill2 = (double)fgCnt / Math.Max(1, rw2);`,
  `            if (runs >= 3 && fill2 >= 0.03 && fill2 <= 0.58 && maxRun <= rw2 * 0.30 && rMx > rMn) {`,
  `              int rs = Math.Min(28, runs * 2 + (fgCnt / 6));`,
  `              if (cy0 < 0) { cy0 = ry; clast = ry; curSum = rs; cruns = runs; cmnX = rMn; cmxX = rMx; }`,
  `              else if (ry - clast <= 2) { clast = ry; curSum += rs; cruns += runs; if (rMn < cmnX) cmnX = rMn; if (rMx > cmxX) cmxX = rMx; }`,
  `              else { int ch2 = clast - cy0 + 1; if (ch2 >= minLblH && ch2 <= maxLblH && cruns >= 10 && curSum > bBestSum) { bBestSum = curSum; btx0 = cmnX; bty0 = cy0; btx1 = cmxX; bty1 = clast; btruns = cruns; } cy0 = ry; clast = ry; curSum = rs; cruns = runs; cmnX = rMn; cmxX = rMx; }`,
  `            }`,
  `          }`,
  `          if (cy0 >= 0) { int ch2 = clast - cy0 + 1; if (ch2 >= minLblH && ch2 <= maxLblH && cruns >= 10 && curSum > bBestSum) { bBestSum = curSum; btx0 = cmnX; bty0 = cy0; btx1 = cmxX; bty1 = clast; btruns = cruns; } }`,
  `          if (bBestSum > 0) { lblScore = bBestSum; lblX0 = btx0; lblY0 = bty0; lblX1 = btx1; lblY1 = bty1; lblRuns = btruns; }`,
  `        }`,
  `        int hasLabel = lblScore > 0.0 ? 1 : 0;`,
  `        string lblRect = hasLabel == 1 ? string.Format(CultureInfo.InvariantCulture, "{0},{1},{2},{3}", lblX0, lblY0, lblX1, lblY1) : "";`,
  `        keptVals.Sort();`,
  `        int fromTop = (int)(keptVals.Count * 0.30);`,
  `        double sumPeak = 0.0; int cntPeak = 0;`,
  `        for (int k = fromTop; k < keptVals.Count; k++) { sumPeak += keptVals[k]; cntPeak++; }`,
  `        double avgPeak = cntPeak > 0 ? sumPeak / cntPeak : 0.0;`,
  `        byte[] sampleMask = new byte[IconW * IconH];`,
  `        for (int gy = 0; gy < IconH; gy++) {`,
  `          double sy0 = minY + (double)(gy * bh) / IconH;`,
  `          double sy1 = minY + (double)((gy + 1) * bh) / IconH;`,
  `          int iy0 = (int)sy0; int iy1 = Math.Max(iy0 + 1, (int)(sy1 + 0.999));`,
  `          if (iy1 > maxY + 1) iy1 = maxY + 1;`,
  `          for (int gx = 0; gx < IconW; gx++) {`,
  `            double sx0 = minX + (double)(gx * bw) / IconW;`,
  `            double sx1 = minX + (double)((gx + 1) * bw) / IconW;`,
  `            int ix0 = (int)sx0; int ix1 = Math.Max(ix0 + 1, (int)(sx1 + 0.999));`,
  `            if (ix1 > maxX + 1) ix1 = maxX + 1;`,
  `            int tot = 0; int hitc = 0;`,
  `            for (int yy = iy0; yy < iy1; yy++) {`,
  `              int yo = yy * w;`,
  `              for (int xx = ix0; xx < ix1; xx++) { tot++; if (visited[yo + xx] == stamp) hitc++; }`,
  `            }`,
  `            sampleMask[gy * IconW + gx] = (tot > 0 && (double)hitc / tot >= 0.35) ? (byte)1 : (byte)0;`,
  `          }`,
  `        }`,
  `        int bestT = -1; double bestS = 0.0; double secS = 0.0;`,
  `        for (int t = 0; t < tmpls.Length; t++) {`,
  `          double sc = ScoreMask(sampleMask, asp, tmpls[t], aspArr[t]);`,
  `          if (sc > bestS) { secS = bestS; bestS = sc; bestT = idxArr[t]; }`,
  `          else if (sc > secS) { secS = sc; }`,
  `        }`,
  `        // Collect tight under-icon label search rect for every plausible weapon slot so OCR checks all active candidates`,
  `        if (searchY1 > searchY0 + 3 && bestS >= 0.42) {`,
  `          string slotRect = hasLabel == 1 ? lblRect : string.Format(CultureInfo.InvariantCulture, "{0},{1},{2},{3}", searchX0, searchY0, searchX1, Math.Min(searchY1, searchY0 + maxLblH + 6));`,
  `          double slotPri = (hasLabel == 1 ? 500.0 : 0.0) + bestS * 200.0 + avgPeak * 0.4;`,
  `          candRects.Add(slotRect); candScores.Add(slotPri);`,
  `        }`,
  `        // Active (in-hand) weapon always shows a text label directly underneath it.`,
  `        // Once ANY labeled slot is found, strictly ignore every unlabeled inactive slot.`,
  `        if (chosenHasLabel == 1 && hasLabel == 0) continue;`,
  `        double labelBoost = hasLabel == 1 ? 1000.0 : 0.0;`,
  `        double rank = labelBoost + bestS * 220.0 + avgPeak * 0.45 + (hasLabel == 1 ? Math.Min(60.0, lblScore * 0.4) : 0.0);`,
  `        if (rank > chosenRank && (hasLabel == 1 || (bestT >= 0 && bestS >= 0.52))) {`,
  `          chosenRank = rank; chosenIdx = bestT; chosenScore = bestS; chosenSecond = secS; chosenPeak = avgPeak; chosenHasLabel = hasLabel; chosenLabelRect = lblRect;`,
  `        }`,
  `      }`,
  `      // Sort candidate OCR label rects descending by priority and take up to 3 unique rects`,
  `      List<string> orderedCands = new List<string>();`,
  `      if (!string.IsNullOrEmpty(chosenLabelRect)) orderedCands.Add(chosenLabelRect);`,
  `      for (int pass = 0; pass < candRects.Count && orderedCands.Count < 3; pass++) {`,
  `        int bestCi = -1; double bestCp = -1.0;`,
  `        for (int ci = 0; ci < candRects.Count; ci++) {`,
  `          if (candScores[ci] > bestCp) { bestCp = candScores[ci]; bestCi = ci; }`,
  `        }`,
  `        if (bestCi < 0) break;`,
  `        candScores[bestCi] = -2.0;`,
  `        if (!orderedCands.Contains(candRects[bestCi])) orderedCands.Add(candRects[bestCi]);`,
  `      }`,
  `      string candJoined = string.Join(";", orderedCands.ToArray());`,
  `      if (chosenIdx < 0 && chosenHasLabel == 0 && orderedCands.Count == 0) return "-1|0|0|0|0||";`,
  `      return string.Format(CultureInfo.InvariantCulture, "{0}|{1:0.000}|{2:0.000}|{3:0.0}|{4}|{5}|{6}", chosenIdx, chosenScore, chosenSecond, chosenPeak, chosenHasLabel, chosenLabelRect, candJoined);`,
  `    }`,
  `  }`,
  `  public static byte[] CaptureRegionPngMode(int x, int y, int w, int h, int mode) {`,
  `    Rectangle vs = SystemInformation.VirtualScreen;`,
  `    int x0 = Math.Max(vs.Left, x); int y0 = Math.Max(vs.Top, y);`,
  `    int x1 = Math.Min(vs.Right, x + w); int y1 = Math.Min(vs.Bottom, y + h);`,
  `    x = x0; y = y0; w = Math.Max(8, x1 - x0); h = Math.Max(8, y1 - y0);`,
  `    using (Bitmap raw = new Bitmap(w, h, PixelFormat.Format24bppRgb)) {`,
  `      using (Graphics g = Graphics.FromImage(raw)) {`,
  `        g.CopyFromScreen(x, y, 0, 0, new Size(w, h), CopyPixelOperation.SourceCopy);`,
  `      }`,
  `      double scale = Math.Min(2.0, Math.Min(1600.0 / Math.Max(1, w), 1200.0 / Math.Max(1, h)));`,
  `      if (scale < 0.25) scale = 0.25;`,
  `      int nw = Math.Max(8, (int)Math.Round(w * scale));`,
  `      int nh = Math.Max(8, (int)Math.Round(h * scale));`,
  `      using (Bitmap scaled = new Bitmap(nw, nh, PixelFormat.Format24bppRgb)) {`,
  `        using (Graphics gs = Graphics.FromImage(scaled)) {`,
  `          gs.InterpolationMode = InterpolationMode.HighQualityBicubic;`,
  `          gs.DrawImage(raw, 0, 0, nw, nh);`,
  `        }`,
  `        if (mode != 0) {`,
  `          BitmapData bd = scaled.LockBits(new Rectangle(0, 0, nw, nh), ImageLockMode.ReadWrite, PixelFormat.Format24bppRgb);`,
  `          try {`,
  `            int stride = bd.Stride;`,
  `            int bytes = Math.Abs(stride) * nh;`,
  `            byte[] buf = new byte[bytes];`,
  `            Marshal.Copy(bd.Scan0, buf, 0, bytes);`,
  `            if (mode == 1) {`,
  `              for (int row = 0; row < nh; row++) {`,
  `                int ro = row * stride;`,
  `                for (int col = 0; col < nw; col++) {`,
  `                  int i = ro + col * 3;`,
  `                  double lum = buf[i + 2] * 0.299 + buf[i + 1] * 0.587 + buf[i] * 0.114;`,
  `                  double cVal = (lum - 128.0) * 1.25 + 128.0;`,
  `                  if (cVal < 0.0) cVal = 0.0; if (cVal > 255.0) cVal = 255.0;`,
  `                  byte v = (byte)cVal;`,
  `                  buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `                }`,
  `              }`,
  `            } else if (mode == 2) {`,
  `              for (int row = 0; row < nh; row++) {`,
  `                int ro = row * stride;`,
  `                for (int col = 0; col < nw; col++) {`,
  `                  int i = ro + col * 3;`,
  `                  int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `                  double lum = r * 0.299 + gr * 0.587 + b * 0.114;`,
  `                  int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `                  int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `                  byte v = (lum >= 200.0 && (maxC - minC) <= 56) ? (byte)0 : (byte)255;`,
  `                  buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `                }`,
  `              }`,
  `            } else {`,
  `              int[] hist = new int[256];`,
  `              int[] rLum = new int[nw];`,
  `              int[] rSat = new int[nw];`,
  `              for (int row = 0; row < nh; row++) {`,
  `                Array.Clear(hist, 0, 256);`,
  `                int ro = row * stride;`,
  `                for (int col = 0; col < nw; col++) {`,
  `                  int i = ro + col * 3;`,
  `                  int b = buf[i]; int gr = buf[i + 1]; int r = buf[i + 2];`,
  `                  int lum = (r * 299 + gr * 587 + b * 114) / 1000;`,
  `                  int maxC = r > gr ? (r > b ? r : b) : (gr > b ? gr : b);`,
  `                  int minC = r < gr ? (r < b ? r : b) : (gr < b ? gr : b);`,
  `                  rLum[col] = lum; rSat[col] = maxC - minC;`,
  `                  if (lum >= 0 && lum < 256) hist[lum]++;`,
  `                }`,
  `                int half = nw / 2; int acc = 0; int bg = 128;`,
  `                for (int k = 0; k < 256; k++) { acc += hist[k]; if (acc >= half) { bg = k; break; } }`,
  `                for (int col = 0; col < nw; col++) {`,
  `                  byte v = (rLum[col] - bg >= 22 && rSat[col] <= 64) ? (byte)0 : (byte)255;`,
  `                  int i = ro + col * 3;`,
  `                  buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `                }`,
  `              }`,
  `            }`,
  `            Marshal.Copy(buf, 0, bd.Scan0, bytes);`,
  `          } finally {`,
  `            scaled.UnlockBits(bd);`,
  `          }`,
  `        }`,
  `        using (MemoryStream ms = new MemoryStream()) {`,
  `          scaled.Save(ms, ImageFormat.Png);`,
  `          return ms.ToArray();`,
  `        }`,
  `      }`,
  `    }`,
  `  }`,
  `  public static byte[] CaptureRegionPng(int x, int y, int w, int h, bool brightMaskOnly, int threshold) {`,
  `    if (w < 8) w = 8; if (h < 8) h = 8;`,
  `    using (Bitmap raw = new Bitmap(w, h, PixelFormat.Format24bppRgb)) {`,
  `      using (Graphics g = Graphics.FromImage(raw)) {`,
  `        g.CopyFromScreen(x, y, 0, 0, new Size(w, h), CopyPixelOperation.SourceCopy);`,
  `      }`,
  `      int scale = 2;`,
  `      int nw = Math.Min(1600, w * scale);`,
  `      int nh = Math.Min(1200, h * scale);`,
  `      using (Bitmap scaled = new Bitmap(nw, nh, PixelFormat.Format24bppRgb)) {`,
  `        using (Graphics gs = Graphics.FromImage(scaled)) {`,
  `          gs.InterpolationMode = InterpolationMode.HighQualityBicubic;`,
  `          gs.DrawImage(raw, 0, 0, nw, nh);`,
  `        }`,
  `        Rectangle rect = new Rectangle(0, 0, nw, nh);`,
  `        BitmapData bd = scaled.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format24bppRgb);`,
  `        try {`,
  `          int stride = bd.Stride;`,
  `          int bytes = Math.Abs(stride) * nh;`,
  `          byte[] buf = new byte[bytes];`,
  `          Marshal.Copy(bd.Scan0, buf, 0, bytes);`,
  `          double lumSum = 0;`,
  `          int pxCount = nw * nh;`,
  `          if (!brightMaskOnly) {`,
  `            for (int row = 0; row < nh; row++) {`,
  `              int ro = row * stride;`,
  `              for (int col = 0; col < nw; col++) {`,
  `                int i = ro + col * 3;`,
  `                lumSum += (buf[i + 2] * 0.299 + buf[i + 1] * 0.587 + buf[i] * 0.114);`,
  `              }`,
  `            }`,
  `          }`,
  `          bool invert = (!brightMaskOnly && (lumSum / Math.Max(1, pxCount)) < 140.0);`,
  `          for (int row = 0; row < nh; row++) {`,
  `            int ro = row * stride;`,
  `            for (int col = 0; col < nw; col++) {`,
  `              int i = ro + col * 3;`,
  `              double lum = buf[i + 2] * 0.299 + buf[i + 1] * 0.587 + buf[i] * 0.114;`,
  `              byte v;`,
  `              if (brightMaskOnly) {`,
  `                v = (lum >= threshold) ? (byte)0 : (byte)255;`,
  `              } else {`,
  `                double gVal = invert ? (255.0 - lum) : lum;`,
  `                double cVal = (gVal - 128.0) * 1.45 + 128.0;`,
  `                if (cVal < 0.0) cVal = 0.0; if (cVal > 255.0) cVal = 255.0;`,
  `                v = (byte)cVal;`,
  `              }`,
  `              buf[i] = v; buf[i + 1] = v; buf[i + 2] = v;`,
  `            }`,
  `          }`,
  `          Marshal.Copy(buf, 0, bd.Scan0, bytes);`,
  `        } finally {`,
  `          scaled.UnlockBits(bd);`,
  `        }`,
  `        using (MemoryStream ms = new MemoryStream()) {`,
  `          scaled.Save(ms, ImageFormat.Png);`,
  `          return ms.ToArray();`,
  `        }`,
  `      }`,
  `    }`,
  `  }`,
  `  public static string SelectRegion(Rectangle bounds) {`,
  `    string result = "";`,
  `    using (Form f = new Form()) {`,
  `      f.FormBorderStyle = FormBorderStyle.None;`,
  `      f.StartPosition = FormStartPosition.Manual;`,
  `      f.Bounds = bounds;`,
  `      f.TopMost = true;`,
  `      f.ShowInTaskbar = false;`,
  `      f.BackColor = Color.FromArgb(10, 14, 22);`,
  `      f.Opacity = 0.42;`,
  `      f.Cursor = Cursors.Cross;`,
  `      bool dragging = false;`,
  `      Point startPt = Point.Empty;`,
  `      Rectangle selRect = Rectangle.Empty;`,
  `      f.KeyPreview = true;`,
  `      f.KeyDown += delegate(object s, KeyEventArgs e) {`,
  `        if (e.KeyCode == Keys.Escape) { result = "CANCEL"; f.Close(); }`,
  `      };`,
  `      f.MouseDown += delegate(object s, MouseEventArgs e) {`,
  `        if (e.Button == MouseButtons.Right) { result = "RESET"; f.Close(); return; }`,
  `        if (e.Button == MouseButtons.Left) { dragging = true; startPt = e.Location; selRect = new Rectangle(e.Location, Size.Empty); f.Invalidate(); }`,
  `      };`,
  `      f.MouseMove += delegate(object s, MouseEventArgs e) {`,
  `        if (!dragging) return;`,
  `        int rx = Math.Min(startPt.X, e.X); int ry = Math.Min(startPt.Y, e.Y);`,
  `        int rw = Math.Abs(e.X - startPt.X); int rh = Math.Abs(e.Y - startPt.Y);`,
  `        selRect = new Rectangle(rx, ry, rw, rh);`,
  `        f.Invalidate();`,
  `      };`,
  `      f.MouseUp += delegate(object s, MouseEventArgs e) {`,
  `        if (!dragging) return;`,
  `        dragging = false;`,
  `        if (selRect.Width >= 24 && selRect.Height >= 16) {`,
  `          double nx = (double)selRect.X / Math.Max(1, bounds.Width);`,
  `          double ny = (double)selRect.Y / Math.Max(1, bounds.Height);`,
  `          double nw = (double)selRect.Width / Math.Max(1, bounds.Width);`,
  `          double nh = (double)selRect.Height / Math.Max(1, bounds.Height);`,
  `          result = string.Format(CultureInfo.InvariantCulture, "{0:0.000},{1:0.000},{2:0.000},{3:0.000}", nx, ny, nw, nh);`,
  `          f.Close();`,
  `        }`,
  `      };`,
  `      f.Paint += delegate(object s, PaintEventArgs e) {`,
  `        using (Font hintFont = new Font("Segoe UI", 12, FontStyle.Bold))`,
  `        using (SolidBrush fg = new SolidBrush(Color.FromArgb(248, 250, 252))) {`,
  `          e.Graphics.DrawString("Drag box around weapon HUD column  |  Right-click: Reset default  |  Esc: Cancel", hintFont, fg, 24f, 24f);`,
  `        }`,
  `        if (selRect.Width > 0 && selRect.Height > 0) {`,
  `          using (SolidBrush fill = new SolidBrush(Color.FromArgb(80, 56, 189, 248)))`,
  `          using (Pen pen = new Pen(Color.FromArgb(255, 56, 189, 248), 2f)) {`,
  `            e.Graphics.FillRectangle(fill, selRect);`,
  `            e.Graphics.DrawRectangle(pen, selRect);`,
  `          }`,
  `        }`,
  `      };`,
  `      f.ShowDialog();`,
  `    }`,
  `    return result;`,
  `  }`,
  `}`,
  `"@`,
  `    $script:screenDetectClassReady = $true`,
  `    return $true`,
  `  } catch {`,
  `    if ("VectorMapScreenDetect" -as [type]) { $script:screenDetectClassReady = $true; return $true }`,
  `    Show-HudPopup "Screen Detect init failed" "amber"`,
  `    return $false`,
  `  }`,
  `}`,
  ``,
  `function Ensure-ScreenDetectOcrReady {`,
  `  if ($script:screenDetectOcrTried) { return ($null -ne $script:ocrEngine) }`,
  `  $script:screenDetectOcrTried = $true`,
  `  try {`,
  `    Add-Type -AssemblyName System.Runtime.WindowsRuntime`,
  `    $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]`,
  `    $null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]`,
  `    $null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Foundation, ContentType = WindowsRuntime]`,
  `    $null = [Windows.Storage.Streams.DataWriter, Windows.Foundation, ContentType = WindowsRuntime]`,
  `    $null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]`,
  `    $script:winRtAsTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {`,
  `      $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation\`1'`,
  `    })[0]`,
  `    $script:ocrEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()`,
  `    if ($null -eq $script:ocrEngine) {`,
  `      $lang = New-Object Windows.Globalization.Language('en-US')`,
  `      $script:ocrEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($lang)`,
  `    }`,
  `    return ($null -ne $script:ocrEngine)`,
  `  } catch {`,
  `    return $false`,
  `  }`,
  `}`,
  ``,
  `function Wait-WinRtOp($op, [Type]$resultType) {`,
  `  $task = $script:winRtAsTaskGeneric.MakeGenericMethod($resultType).Invoke($null, @($op))`,
  `  $task.Wait()`,
  `  return $task.Result`,
  `}`,
  ``,
  `function Get-OcrTextFromPngBytes([byte[]]$pngBytes) {`,
  `  if ($null -eq $pngBytes -or $pngBytes.Length -eq 0 -or $null -eq $script:ocrEngine) { return '' }`,
  `  $ras = $null; $writer = $null`,
  `  try {`,
  `    $ras = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream`,
  `    $writer = New-Object Windows.Storage.Streams.DataWriter($ras)`,
  `    $writer.WriteBytes($pngBytes)`,
  `    [void](Wait-WinRtOp ($writer.StoreAsync()) ([uint32]))`,
  `    [void](Wait-WinRtOp ($writer.FlushAsync()) ([bool]))`,
  `    $null = $writer.DetachStream()`,
  `    $ras.Seek(0)`,
  `    $dec = Wait-WinRtOp ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($ras)) ([Windows.Graphics.Imaging.BitmapDecoder])`,
  `    $swBmp = Wait-WinRtOp ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])`,
  `    $ocrRes = Wait-WinRtOp ($script:ocrEngine.RecognizeAsync($swBmp)) ([Windows.Media.Ocr.OcrResult])`,
  `    if ($null -eq $ocrRes) { return '' }`,
  `    return [string]$ocrRes.Text`,
  `  } catch {`,
  `    return ''`,
  `  } finally {`,
  `    if ($null -ne $writer) { try { $writer.Dispose() } catch {} }`,
  `    if ($null -ne $ras) { try { $ras.Dispose() } catch {} }`,
  `  }`,
  `}`,
  ``,
  `function Normalize-OcrTok([string]$s) {`,
  `  if (-not $s) { return '' }`,
  `  return [System.Text.RegularExpressions.Regex]::Replace($s.ToUpperInvariant(), '[^A-Z0-9]', '')`,
  `}`,
  ``,
  `function Normalize-OcrSkel([string]$s) {`,
  `  $t = Normalize-OcrTok $s`,
  `  if (-not $t) { return '' }`,
  `  return $t.Replace('O','0').Replace('I','1').Replace('L','1').Replace('S','5').Replace('Z','2').Replace('B','8')`,
  `}`,
  ``,
  `function Get-EditDistance([string]$a, [string]$b, [int]$maxDist = 2) {`,
  `  if ($a -eq $b) { return 0 }`,
  `  $la = $a.Length; $lb = $b.Length`,
  `  if ([Math]::Abs($la - $lb) -gt $maxDist) { return ($maxDist + 1) }`,
  `  if ($la -eq 0) { return $lb }`,
  `  if ($lb -eq 0) { return $la }`,
  `  $prev = New-Object 'int[]' ($lb + 1)`,
  `  $curr = New-Object 'int[]' ($lb + 1)`,
  `  for ($j = 0; $j -le $lb; $j++) { $prev[$j] = $j }`,
  `  for ($i = 1; $i -le $la; $i++) {`,
  `    $curr[0] = $i`,
  `    $rowMin = $curr[0]`,
  `    $ca = $a[$i - 1]`,
  `    for ($j = 1; $j -le $lb; $j++) {`,
  `      $cost = if ($ca -eq $b[$j - 1]) { 0 } else { 1 }`,
  `      $v1 = $prev[$j] + 1`,
  `      $v2 = $curr[$j - 1] + 1`,
  `      $v3 = $prev[$j - 1] + $cost`,
  `      $val = [Math]::Min([Math]::Min($v1, $v2), $v3)`,
  `      $curr[$j] = $val`,
  `      if ($val -lt $rowMin) { $rowMin = $val }`,
  `    }`,
  `    if ($rowMin -gt $maxDist) { return ($maxDist + 1) }`,
  `    $tmp = $prev; $prev = $curr; $curr = $tmp`,
  `  }`,
  `  return $prev[$lb]`,
  `}`,
  ``,
  `function Find-PresetFromOcrText([string]$ocrText) {`,
  `  if (-not $ocrText) { return -1 }`,
  `  $compactAll = Normalize-OcrTok $ocrText`,
  `  $compactSkel = Normalize-OcrSkel $ocrText`,
  `  $wordSet = New-Object 'System.Collections.Generic.HashSet[string]'`,
  `  $fuzzyList = New-Object 'System.Collections.Generic.HashSet[string]'`,
  `  foreach ($ln in ($ocrText -split '[\\r\\n]+')) {`,
  `    $nl = Normalize-OcrTok $ln`,
  `    if ($nl.Length -ge 2) { [void]$wordSet.Add($nl) }`,
  `    if ($nl.Length -ge 4 -and $nl.Length -le 16) { [void]$fuzzyList.Add($nl) }`,
  `    $parts = New-Object System.Collections.Generic.List[string]`,
  `    foreach ($pt in ($ln -split '[^A-Za-z0-9-]+')) {`,
  `      $np = Normalize-OcrTok $pt`,
  `      if ($np.Length -ge 2) { [void]$parts.Add($np) }`,
  `    }`,
  `    for ($pi = 0; $pi -lt $parts.Count; $pi++) {`,
  `      $pcur = $parts[$pi]`,
  `      [void]$wordSet.Add($pcur)`,
  `      if ($pcur.Length -ge 4 -and $pcur.Length -le 16) { [void]$fuzzyList.Add($pcur) }`,
  `      if (($pi + 1) -lt $parts.Count) {`,
  `        $pair = $pcur + $parts[$pi + 1]`,
  `        if ($pair.Length -ge 4 -and $pair.Length -le 16) {`,
  `          [void]$wordSet.Add($pair)`,
  `          [void]$fuzzyList.Add($pair)`,
  `        }`,
  `      }`,
  `    }`,
  `  }`,
  `  $bestIdx = -1; $bestScore = -1; $bestLen = -1`,
  `  foreach ($entry in $detectAliases) {`,
  `    $presetNorm = Normalize-OcrTok $entry.name`,
  `    foreach ($tok in $entry.tokens) {`,
  `      if ($tok.Length -lt 2) { continue }`,
  `      $isNum = $tok -match '^[0-9]+$'`,
  `      $nameBonus = if ($tok -eq $presetNorm) { 50 } else { 0 }`,
  `      $sc = -1`,
  `      if ($wordSet.Contains($tok)) {`,
  `        $sc = 1000 + $nameBonus + $tok.Length`,
  `      } elseif (-not $isNum -and $tok.Length -ge 3 -and $compactAll.Contains($tok)) {`,
  `        $sc = 800 + $nameBonus + $tok.Length`,
  `      } elseif (-not $isNum -and $tok.Length -ge 4) {`,
  `        $sk = Normalize-OcrSkel $tok`,
  `        if ($sk.Length -ge 4 -and $compactSkel.Contains($sk)) {`,
  `          $sc = 600 + $nameBonus + $tok.Length`,
  `        } else {`,
  `          $maxD = if ($tok.Length -ge 7) { 2 } else { 1 }`,
  `          foreach ($fw in $fuzzyList) {`,
  `            if ($fw -match '^[0-9]+$') { continue }`,
  `            if ([Math]::Abs($fw.Length - $tok.Length) -gt $maxD) { continue }`,
  `            $dist = Get-EditDistance $fw $tok $maxD`,
  `            if ($dist -le $maxD -and ($dist * 3) -le $tok.Length) {`,
  `              $fsc = 400 + $nameBonus + $tok.Length - ($dist * 25)`,
  `              if ($fsc -gt $sc) { $sc = $fsc }`,
  `            }`,
  `          }`,
  `        }`,
  `      }`,
  `      if ($sc -ge 0 -and ($sc -gt $bestScore -or ($sc -eq $bestScore -and $tok.Length -gt $bestLen))) {`,
  `        $bestScore = $sc; $bestLen = $tok.Length; $bestIdx = [int]$entry.idx`,
  `      }`,
  `    }`,
  `  }`,
  `  return $bestIdx`,
  `}`,
  ``,
  `function Calibrate-ScreenDetectRegion {`,
  `  if (-not (Ensure-ScreenDetectClassReady)) { return }`,
  `  $scr = [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).Bounds`,
  `  $sel = [VectorMapScreenDetect]::SelectRegion($scr)`,
  `  if ($sel -eq 'RESET') {`,
  `    $script:detectRegion = @{ x = [double]$detectDefaultRegion.x; y = [double]$detectDefaultRegion.y; w = [double]$detectDefaultRegion.w; h = [double]$detectDefaultRegion.h }`,
  `    if (Test-Path -LiteralPath $detectRegionPath) { Remove-Item -LiteralPath $detectRegionPath -Force -ErrorAction SilentlyContinue }`,
  `    Show-Header`,
  `    Show-HudPopup "Detect region reset to default" "sky"`,
  `  } elseif ($sel -and $sel -ne 'CANCEL') {`,
  `    $rp = $sel.Split(',')`,
  `    if ($rp.Length -eq 4) {`,
  `      $script:detectRegion = @{`,
  `        x = [double]::Parse($rp[0], [System.Globalization.CultureInfo]::InvariantCulture);`,
  `        y = [double]::Parse($rp[1], [System.Globalization.CultureInfo]::InvariantCulture);`,
  `        w = [double]::Parse($rp[2], [System.Globalization.CultureInfo]::InvariantCulture);`,
  `        h = [double]::Parse($rp[3], [System.Globalization.CultureInfo]::InvariantCulture)`,
  `      }`,
  `      try { [IO.File]::WriteAllText($detectRegionPath, $sel) } catch {}`,
  `      Show-Header`,
  `      Show-HudPopup "Detect region saved!" "green"`,
  `    }`,
  `  } else {`,
  `    Show-HudPopup "Region calibration cancelled" "amber"`,
  `  }`,
  `}`,
  ``,
  `function Invoke-ScreenPresetDetect([bool]$silent = $false) {`,
  `  if (-not (Ensure-ScreenDetectClassReady)) { return }`,
  `  try {`,
  `    $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds`,
  `    $found = -1; $iconIdx = -1; $iconScore = 0.0; $iconSec = 0.0; $hasLabel = 0; $lblRect = ''; $candRectsStr = ''; $lastTxt = ''; $src = ''; $isBlackFrame = $false`,
  `    $ocrOk = Ensure-ScreenDetectOcrReady`,
  `    $dbg = New-Object System.Collections.Generic.List[string]`,
  `    $boxes = New-Object System.Collections.Generic.List[object]`,
  `    [void]$boxes.Add(@{ x = [double]$script:detectRegion.x; y = [double]$script:detectRegion.y; w = [double]$script:detectRegion.w; h = [double]$script:detectRegion.h; tag = 'cfg' })`,
  `    [void]$boxes.Add(@{ x = 0.76; y = 0.46; w = 0.24; h = 0.46; tag = 'hud' })`,
  `    foreach ($bx in $boxes) {`,
  `      if ($found -ge 0) { break }`,
  `      if ($bx.tag -eq 'hud' -and ($lastTxt -or $iconScore -ge 0.25)) { break }`,
  `      $cx = [int]($scr.Left + $scr.Width * [double]$bx.x)`,
  `      $cy = [int]($scr.Top + $scr.Height * [double]$bx.y)`,
  `      $cw = [int]($scr.Width * [double]$bx.w)`,
  `      $ch = [int]($scr.Height * [double]$bx.h)`,
  `      $fstats = [VectorMapScreenDetect]::GetFrameStats($cx, $cy, $cw, $ch)`,
  `      $fsp = $fstats.Split('|')`,
  `      $fMax = if ($fsp.Length -ge 2) { [int]$fsp[1] } else { 255 }`,
  `      [void]$dbg.Add(("tag={0} scr={1}x{2} box={3},{4},{5}x{6} ocr={7} lum={8}" -f $bx.tag, $scr.Width, $scr.Height, $cx, $cy, $cw, $ch, $ocrOk, $fstats))`,
  `      if ($fMax -le 5) { $isBlackFrame = $true; continue }`,
  `      $isBlackFrame = $false`,
  `      # Step 1 (Primary): full-region Windows OCR (raw color -> crisp white mask -> clean grayscale -> local contrast)`,
  `      if ($ocrOk) {`,
  `        foreach ($rmode in @(0, 2, 1, 3)) {`,
  `          $rpng = [VectorMapScreenDetect]::CaptureRegionPngMode($cx, $cy, $cw, $ch, $rmode)`,
  `          $rtxt = Get-OcrTextFromPngBytes $rpng`,
  `          $clean = if ($rtxt) { ($rtxt -replace '[\\r\\n]+', ' ').Trim() } else { '' }`,
  `          if ($clean -and -not $lastTxt) { $lastTxt = $clean }`,
  `          [void]$dbg.Add(("r{0}='{1}'" -f $rmode, $clean))`,
  `          $found = Find-PresetFromOcrText $rtxt`,
  `          if ($found -ge 0) { $src = "ocr_r$rmode"; break }`,
  `        }`,
  `      }`,
  `      # Step 2: run 22-weapon silhouette + label-band detector`,
  `      if ($found -lt 0 -and $detectIconIdxArr.Length -gt 0) {`,
  `        $iconRes = [VectorMapScreenDetect]::DetectInHandIcon($cx, $cy, $cw, $ch, $detectIconIdxArr, $detectIconAspArr, $detectIconHexArr)`,
  `        [void]$dbg.Add(("iconRes={0}" -f $iconRes))`,
  `        if ($iconRes) {`,
  `          $ip = $iconRes.Split('|')`,
  `          if ($ip.Length -ge 3) {`,
  `            $iconIdx = [int]$ip[0]`,
  `            $iconScore = [double]::Parse($ip[1], [System.Globalization.CultureInfo]::InvariantCulture)`,
  `            $iconSec = [double]::Parse($ip[2], [System.Globalization.CultureInfo]::InvariantCulture)`,
  `          }`,
  `          if ($ip.Length -ge 5) { $hasLabel = [int]$ip[4] }`,
  `          if ($ip.Length -ge 6) { $lblRect = $ip[5] }`,
  `          if ($ip.Length -ge 7) { $candRectsStr = $ip[6] }`,
  `        }`,
  `      }`,
  `      if ($found -lt 0 -and $ocrOk) {`,
  `        $tryRects = New-Object System.Collections.Generic.List[string]`,
  `        if ($lblRect) { [void]$tryRects.Add($lblRect) }`,
  `        if ($candRectsStr) {`,
  `          foreach ($cr in $candRectsStr.Split(';')) {`,
  `            if ($cr -and -not $tryRects.Contains($cr)) { [void]$tryRects.Add($cr) }`,
  `          }`,
  `        }`,
  `        if ($tryRects.Count -eq 0) {`,
  `          $rectRes = [VectorMapScreenDetect]::FindActiveLabelRect($cx, $cy, $cw, $ch)`,
  `          if ($rectRes) {`,
  `            $rr = $rectRes.Split('|')`,
  `            if ($rr.Length -ge 4 -and [int]$rr[0] -ge 0) {`,
  `              [void]$tryRects.Add(("{0},{1},{2},{3}" -f $rr[0], $rr[1], $rr[2], $rr[3]))`,
  `            }`,
  `          }`,
  `        }`,
  `        for ($ri = 0; $ri -lt $tryRects.Count -and $found -lt 0; $ri++) {`,
  `          $lp = $tryRects[$ri].Split(',')`,
  `          if ($lp.Length -eq 4) {`,
  `            $lx0 = [int]$lp[0]; $ly0 = [int]$lp[1]; $lx1 = [int]$lp[2]; $ly1 = [int]$lp[3]`,
  `            foreach ($lmode in @(3, 1, 0, 2)) {`,
  `              $lpng = [VectorMapScreenDetect]::CaptureLabelBandPng($cx, $cy, $cw, $ch, $lx0, $ly0, $lx1, $ly1, $lmode)`,
  `              $ltxt = Get-OcrTextFromPngBytes $lpng`,
  `              $lclean = if ($ltxt) { ($ltxt -replace '[\\r\\n]+', ' ').Trim() } else { '' }`,
  `              if ($lclean -and -not $lastTxt) { $lastTxt = $lclean }`,
  `              [void]$dbg.Add(("c{0}l{1}='{2}'" -f $ri, $lmode, $lclean))`,
  `              $found = Find-PresetFromOcrText $ltxt`,
  `              if ($found -ge 0) { $src = ("ocr_c{0}l{1}" -f $ri, $lmode); break }`,
  `            }`,
  `          }`,
  `        }`,
  `      }`,
  `      # Step 3: weapon silhouette paired with a detected label underneath (never switches to unlabeled inactive primary)`,
  `      if ($found -lt 0 -and $hasLabel -eq 1 -and $iconIdx -ge 0 -and $iconScore -ge 0.45) {`,
  `        $found = $iconIdx; $src = "icon_lbl"`,
  `      }`,
  `      # Step 4: high-confidence silhouette fallback ONLY when zero label band was detected`,
  `      if ($found -lt 0 -and $hasLabel -eq 0 -and $iconIdx -ge 0 -and ($iconScore -ge 0.68 -or ($iconScore -ge 0.60 -and ($iconScore - $iconSec) -ge 0.08))) {`,
  `        $found = $iconIdx; $src = "icon_hi"`,
  `      }`,
  `    }`,
  `    if (-not $silent) {`,
  `      try {`,
  `        $logPath = Join-Path $scriptDir 'VectorMap_DetectLog.txt'`,
  `        $resName = if ($found -ge 0 -and $found -lt $presets.Count) { "$($presets[$found].name) ($src)" } elseif ($isBlackFrame) { 'BLACK_FRAME' } else { 'NO_MATCH' }`,
  `        [IO.File]::WriteAllText($logPath, ("[{0}] {1} | {2}" -f (Get-Date -Format 'HH:mm:ss'), $resName, ($dbg -join ' | ')))`,
  `      } catch {}`,
  `    }`,
  `    if ($found -ge 0 -and $found -lt $presets.Count) {`,
  `      if ($silent -and $found -eq $script:activeIdx) { return }`,
  `      Release-AutoTap $true`,
  `      $script:activeIdx = $found`,
  `      $script:scale = [double]$presets[$found].scale`,
  `      $script:speed = [double]$presets[$found].speed`,
  `      $script:autoTapEnabled = [bool]$presets[$found].autoTap`,
  `      $script:stepIdx = 0; $script:remX = 0.0; $script:remY = 0.0; $script:nextStepAtMs = 0.0; $playSw.Reset()`,
  `      Show-Header`,
  `      $lblPrefix = if ($silent) { 'Auto' } else { 'Detected' }`,
  `      Show-HudPopup ("{0}: {1} ({2}/{3})" -f $lblPrefix, $presets[$found].name, ($found + 1), $presets.Count) "green"`,
  `    } elseif (-not $silent -and $isBlackFrame) {`,
  `      Show-HudPopup "Black frame (use Borderless)" "amber"`,
  `    } elseif (-not $silent) {`,
  `      $snip = if ($lastTxt) { ($lastTxt -replace '[\\r\\n]+', ' ').Trim() } else { '' }`,
  `      if ($snip.Length -gt 16) { $snip = $snip.Substring(0, 16) }`,
  `      $ocrTag = if ($ocrOk) { 'ocr' } else { 'noOCR' }`,
  `      $msg = if ($snip) { "No match [$ocrTag]: $snip" } else { ("No match [$ocrTag] ic={0:0.00}" -f $iconScore) }`,
  `      Show-HudPopup $msg "amber"`,
  `    }`,
  `  } catch {`,
  `    if (-not $silent) {`,
  `      try {`,
  `        $logPath = Join-Path $scriptDir 'VectorMap_DetectLog.txt'`,
  `        [IO.File]::WriteAllText($logPath, ("ERROR: {0}" -f $_.Exception.Message))`,
  `      } catch {}`,
  `      Show-HudPopup "Screen detect error" "amber"`,
  `    }`,
  `  }`,
  `}`,
    ``,
    `function Release-AutoTap([bool]$sendUp = $true) {`,
    `  if ($script:tapIsDown -and $sendUp) {`,
    `    [VectorMapWin32]::LeftUp()`,
    `  }`,
    `  $script:tapIsDown = $false`,
    `  $script:tapStarted = $false`,
    `  $script:tapSw.Reset()`,
    `}`,
    ``,
    `function Update-AutoTap($presetObj, [bool]$tapOn) {`,
    `  if (-not $tapOn) { return }`,
    `  $intMs = [double][Math]::Max(20, [Math]::Min(2000, [int]$presetObj.tapIntervalMs))`,
    `  $hldMs = [double][Math]::Max(5, [Math]::Min([Math]::Max(5, $intMs - 5), [int]$presetObj.tapHoldMs))`,
    `  if (-not $script:tapStarted) {`,
    `    $script:tapStarted = $true`,
    `    $script:tapSw.Restart()`,
    `    if ([int]$presetObj.vk -eq 1) {`,
    `      # Physical left click just started the hold`,
    `      $script:tapIsDown = $true`,
    `    } else {`,
    `      [VectorMapWin32]::LeftDown()`,
    `      $script:tapIsDown = $true`,
    `    }`,
    `    return`,
    `  }`,
    `  $el = $script:tapSw.Elapsed.TotalMilliseconds`,
    `  if ($script:tapIsDown -and $el -ge $hldMs) {`,
    `    [VectorMapWin32]::LeftUp()`,
    `    $script:tapIsDown = $false`,
    `  }`,
    `  if (-not $script:tapIsDown -and $el -ge $intMs) {`,
    `    $script:tapSw.Restart()`,
    `    [VectorMapWin32]::LeftDown()`,
    `    $script:tapIsDown = $true`,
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
    `    $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()`,
    `    Show-Header`,
    `    Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"`,
    `  }`,
    `  if ($bR -and -not $prevBracketR) {`,
    `    Release-AutoTap $true`,
    `    $activeIdx = ($activeIdx + 1) % $presets.Count`,
    `    $scale = [double]$presets[$activeIdx].scale`,
    `    $speed = [double]$presets[$activeIdx].speed`,
    `    $autoTapEnabled = [bool]$presets[$activeIdx].autoTap`,
    `    $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()`,
    `    Show-Header`,
    `    Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"`,
    `  }`,
    `  $prevBracketL = $bL; $prevBracketR = $bR`,
    ``,
    `  $p = $presets[$activeIdx]`,
    `  $pKey = [VectorMapWin32]::IsDown(${vkSizeUp})`,
    `  $mKey = [VectorMapWin32]::IsDown(${vkSizeDown})`,
    `  if ($pKey -and -not $prevPlus) {`,
    `    $scale = [Math]::Min(4.0, [Math]::Round($scale + 0.05, 2))`,
    `    [void](Save-ActivePresetToBat $activeIdx)`,
    `    Show-Header`,
    `    Show-HudPopup ("Size: {0:N2}x" -f $scale) "sky"`,
    `  }`,
    `  if ($mKey -and -not $prevMinus) {`,
    `    $scale = [Math]::Max(0.1, [Math]::Round($scale - 0.05, 2))`,
    `    [void](Save-ActivePresetToBat $activeIdx)`,
    `    Show-Header`,
    `    Show-HudPopup ("Size: {0:N2}x" -f $scale) "sky"`,
    `  }`,
    `  $prevPlus = $pKey; $prevMinus = $mKey`,
    ``,
    `  $suKey = ($p.vk -ne ${vkSpeedUp}) -and [VectorMapWin32]::IsDown(${vkSpeedUp})`,
    `  $sdKey = ($p.vk -ne ${vkSpeedDown}) -and [VectorMapWin32]::IsDown(${vkSpeedDown})`,
    `  if ($suKey -and -not $prevSpdUp) {`,
    `    $speed = [Math]::Min(30.0, [Math]::Round($speed + 0.05, 2))`,
    `    [void](Save-ActivePresetToBat $activeIdx)`,
    `    Show-Header`,
    `    Show-HudPopup ("Speed: {0:N2}x" -f $speed) "sky"`,
    `  }`,
    `  if ($sdKey -and -not $prevSpdDown) {`,
    `    $speed = [Math]::Max(0.05, [Math]::Round($speed - 0.05, 2))`,
    `    [void](Save-ActivePresetToBat $activeIdx)`,
    `    Show-Header`,
    `    Show-HudPopup ("Speed: {0:N2}x" -f $speed) "sky"`,
    `  }`,
    `  $prevSpdUp = $suKey; $prevSpdDown = $sdKey`,
    ``,
    `  $detKey = (-not $radialOpen) -and ($p.vk -ne ${vkDetect}) -and [VectorMapWin32]::IsDown(${vkDetect})`,
    `  if ($detKey -and -not $prevDetect) {`,
    `    $detShift = [VectorMapWin32]::IsDown(16) -or [VectorMapWin32]::IsDown(160) -or [VectorMapWin32]::IsDown(161)`,
    `    if ($detShift) {`,
    `      Calibrate-ScreenDetectRegion`,
    `    } else {`,
    `      Invoke-ScreenPresetDetect`,
    `    }`,
    `  }`,
    `  $prevDetect = $detKey`,
    ``,
    `  $adKey = (-not $radialOpen) -and ($p.vk -ne ${vkAutoDetect}) -and [VectorMapWin32]::IsDown(${vkAutoDetect})`,
    `  if ($adKey -and -not $prevAutoDetect) {`,
    `    $autoDetectEnabled = -not $autoDetectEnabled`,
    `    Show-Header`,
    `    if ($autoDetectEnabled) {`,
    `      Show-HudPopup "Auto-switch: ON" "green"`,
    `      if (-not [VectorMapWin32]::IsDown([int]$p.vk)) { Invoke-ScreenPresetDetect $true }`,
    `      $autoDetSw.Restart()`,
    `    } else {`,
    `      Show-HudPopup "Auto-switch: OFF" "amber"`,
    `    }`,
    `  }`,
    `  $prevAutoDetect = $adKey`,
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
    `      $wasActive = $false; $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()`,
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
    `    [void](Save-ActivePresetToBat $activeIdx)`,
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
    `  # GTA-Style 7 Radial Preset Wheels: Keys 1-6 open radials 1-6, Alt opens radial 7 intact, cursor centered every open`,
    `  $trigDownNow = [VectorMapWin32]::IsDown([int]$p.vk)`,
    `  if (-not $radialOpen -and $radialReady -and -not $trigDownNow) {`,
    `    for ($wi = 0; $wi -lt $radialWheels.Count; $wi++) {`,
    `      $wVk = [int]$radialWheels[$wi].vk`,
    `      $wKeyDown = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)`,
    `      $wPrev = if ($wi -lt $radialPrevWheelKeys.Length) { $radialPrevWheelKeys[$wi] } else { $false }`,
    `      if ($wKeyDown -and -not $wPrev) {`,
    `        $radialOpen = $true`,
    `        $radialWheelIdx = $wi`,
    `        $radialTriggerVk = $wVk`,
    `        $radialHovered = -1`,
    `        $radialLastDrawKey = ''`,
    `        $scrNow = [System.Windows.Forms.Screen]::FromPoint([System.Windows.Forms.Cursor]::Position).Bounds`,
    `        $cxScr = [int]($scrNow.Left + $scrNow.Width * 0.5)`,
    `        $cyScr = [int]($scrNow.Top + $scrNow.Height * 0.5)`,
    `        $radialBackdrop.Bounds = $scrNow`,
    `        $radialForm.Location = New-Object System.Drawing.Point([int]($cxScr - 310), [int]($cyScr - 310))`,
    `        $radialForm.ResetSmoothAim()`,
    `        [VectorMapWin32]::MakeClickThrough($radialBackdrop.Handle)`,
    `        [void][VectorMapWin32]::ShowWindow($radialBackdrop.Handle, 4)`,
    `        [void][VectorMapWin32]::ShowWindow($radialForm.Handle, 5)`,
    `        Update-RadialWheel -1 0 0`,
    `        [VectorMapWin32]::EnterRadialMode($radialForm.Handle, $cxScr, $cyScr)`,
    `        [System.Windows.Forms.Application]::DoEvents()`,
    `        break`,
    `      }`,
    `    }`,
    `  }`,
    `  if ($radialOpen) {`,
    `    # Pressing any other radial key (1-6 / Alt) while open switches directly to that wheel's presets`,
    `    for ($wi = 0; $wi -lt $radialWheels.Count; $wi++) {`,
    `      $wVk = [int]$radialWheels[$wi].vk`,
    `      $wKeyDown = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)`,
    `      $wPrev = if ($wi -lt $radialPrevWheelKeys.Length) { $radialPrevWheelKeys[$wi] } else { $false }`,
    `      if ($wKeyDown -and -not $wPrev -and $wi -ne $radialWheelIdx) {`,
    `        $radialWheelIdx = $wi`,
    `        $radialLastDrawKey = ''`,
    `      }`,
    `    }`,
    `    $heldTrigger = [VectorMapWin32]::IsDown($radialTriggerVk)`,
    `    if ([VectorMapWin32]::IsDown(27)) {`,
    `      # Esc cancels without switching and returns cursor/focus to game`,
    `      $radialOpen = $false; $radialHovered = -1`,
    `      $radialForm.Hide(); $radialBackdrop.Hide()`,
    `      [VectorMapWin32]::ExitRadialMode()`,
    `      Show-HudPopup ("Kept: {0}" -f $presets[$activeIdx].name) "amber"`,
    `    } elseif ($heldTrigger) {`,
    `      [VectorMapWin32]::KeepRadialCursorFree()`,
    `      $wd = [VectorMapWin32]::ConsumeRadialWheelDelta()`,
    `      if ($wd -ne 0 -and $radialWheels.Count -gt 1) {`,
    `        $wc = $radialWheels.Count`,
    `        $radialWheelIdx = (($radialWheelIdx + $wd) % $wc + $wc) % $wc`,
    `        $radialLastDrawKey = ''`,
    `      }`,
    `      $wIndices = @($radialWheels[$radialWheelIdx].indices)`,
    `      $cxScr = $radialForm.Left + 310`,
    `      $cyScr = $radialForm.Top + 310`,
    `      [float]$sx = 0; [float]$sy = 0`,
    `      $useStick = [VectorMapWin32]::GetStick([ref]$sx, [ref]$sy)`,
    `      if ($useStick) {`,
    `        [float]$aimDx = $sx * 240.0; [float]$aimDy = $sy * 240.0`,
    `        $radialHovered = [VectorMapRadialOverlay]::GetSliceIndex([double]$sx, [double]$sy, $wIndices.Count, 0.28)`,
    `      } else {`,
    `        [int]$mx = 0; [int]$my = 0`,
    `        [VectorMapWin32]::GetMousePos([ref]$mx, [ref]$my)`,
    `        [float]$aimDx = $mx - $cxScr; [float]$aimDy = $my - $cyScr`,
    `        if (-not [VectorMapWin32]::IsRadialFocused() -and [Math]::Sqrt($aimDx * $aimDx + $aimDy * $aimDy) -lt 8.0) {`,
    `          [float]$hx = 0; [float]$hy = 0`,
    `          [VectorMapWin32]::GetRadialHookAim([ref]$hx, [ref]$hy)`,
    `          if ([Math]::Sqrt($hx * $hx + $hy * $hy) -ge 8.0) { $aimDx = $hx; $aimDy = $hy }`,
    `        }`,
    `        $radialHovered = [VectorMapRadialOverlay]::GetSliceIndex([double]$aimDx, [double]$aimDy, $wIndices.Count, 96.0)`,
    `      }`,
    `      $drawKey = ("{0}:{1}:{2}:{3}:{4}:{5}" -f $radialWheelIdx, $wIndices.Count, $activeIdx, $radialHovered, [int][Math]::Round($aimDx * 0.5), [int][Math]::Round($aimDy * 0.5))`,
    `      if ($drawKey -ne $radialLastDrawKey) {`,
    `        Update-RadialWheel $radialHovered $aimDx $aimDy`,
    `        $radialLastDrawKey = $drawKey`,
    `      }`,
    `      [System.Windows.Forms.Application]::DoEvents()`,
    `      for ($wi = 0; $wi -lt $radialWheels.Count -and $wi -lt $radialPrevWheelKeys.Length; $wi++) {`,
    `        $wVk = [int]$radialWheels[$wi].vk`,
    `        $radialPrevWheelKeys[$wi] = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)`,
    `      }`,
    `      $radialPrevAlt = [VectorMapWin32]::IsDown(18)`,
    `      Start-Sleep -Milliseconds 4`,
    `      continue`,
    `    } else {`,
    `      # Trigger key released: confirm highlighted preset from active wheel, then return cursor/focus to game`,
    `      $radialOpen = $false`,
    `      $radialForm.Hide(); $radialBackdrop.Hide()`,
    `      [VectorMapWin32]::ExitRadialMode()`,
    `      $wIndices = @($radialWheels[$radialWheelIdx].indices)`,
    `      if ($radialHovered -ge 0 -and $radialHovered -lt $wIndices.Count) {`,
    `        $chosenGlobal = [int]$wIndices[$radialHovered]`,
    `        if ($chosenGlobal -ge 0 -and $chosenGlobal -lt $presets.Count) {`,
    `          Release-AutoTap $true`,
    `          $activeIdx = $chosenGlobal`,
    `          $scale = [double]$presets[$activeIdx].scale`,
    `          $speed = [double]$presets[$activeIdx].speed`,
    `          $autoTapEnabled = [bool]$presets[$activeIdx].autoTap`,
    `          $stepIdx = 0; $remX = 0.0; $remY = 0.0; $nextStepAtMs = 0.0; $playSw.Reset()`,
    `          Show-Header`,
    `          Show-HudPopup ("Preset: {0} ({1}/{2})" -f $presets[$activeIdx].name, ($activeIdx + 1), $presets.Count) "sky"`,
    `        }`,
    `      } else {`,
    `        Show-HudPopup ("Kept: {0}" -f $presets[$activeIdx].name) "amber"`,
    `      }`,
    `      $radialHovered = -1`,
    `    }`,
    `  }`,
    `  for ($wi = 0; $wi -lt $radialWheels.Count -and $wi -lt $radialPrevWheelKeys.Length; $wi++) {`,
    `    $wVk = [int]$radialWheels[$wi].vk`,
    `    $radialPrevWheelKeys[$wi] = ($wVk -gt 0) -and ($p.vk -ne $wVk) -and [VectorMapWin32]::IsDown($wVk)`,
    `  }`,
    `  $radialPrevAlt = [VectorMapWin32]::IsDown(18)`,
    ``,
    `  $trigDown = [VectorMapWin32]::IsDown([int]$p.vk)`,
    `  $shouldRun = $false`,
    `  if ($appEnabled) {`,
    `    if ($trigDown -and -not $prevTrigger) {`,
    `      Show-HudPopup ("Active: {0}" -f $p.name) "sky"`,
    `      $script:tapStarted = $false`,
    `      $nextStepAtMs = 0.0`,
    `      $playSw.Restart()`,
    `    }`,
    `    $shouldRun = $trigDown`,
    `  }`,
    `  $prevTrigger = $trigDown`,
    ``,
    `  if ($autoDetectEnabled -and $appEnabled -and -not $radialOpen -and -not $trigDown -and $autoDetSw.Elapsed.TotalMilliseconds -ge $autoDetectIntervalMs) {`,
    `    Invoke-ScreenPresetDetect $true`,
    `    $autoDetSw.Restart()`,
    `  }`,
    ``,
    `  if ($shouldRun) {`,
    `    $wasActive = $true`,
    `    Update-AutoTap $p $autoTapEnabled`,
    `    if ($stepIdx -lt $p.steps.Count) {`,
    `      if (-not $playSw.IsRunning) { $nextStepAtMs = 0.0; $playSw.Restart() }`,
    `      $st = $p.steps[$stepIdx]`,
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
    `      $baseSpeed = if ($null -ne $p.PSObject.Properties['baseSpeed']) { [double]$p.baseSpeed } else { [double]$p.speed }; if ($baseSpeed -lt 0.05) { $baseSpeed = 0.6 }`,
    `      $targetMs = [Math]::Max(0.05, ([double]$st.ms * $baseSpeed) / $speed)`,
    `      $nextStepAtMs += $targetMs`,
    `      $elapsedNow = $playSw.Elapsed.TotalMilliseconds`,
    `      if (($elapsedNow - $nextStepAtMs) -gt 50.0) { $nextStepAtMs = $elapsedNow }`,
    `      while ($playSw.Elapsed.TotalMilliseconds -lt $nextStepAtMs) {`,
    `        if (-not [VectorMapWin32]::IsDown([int]$p.vk)) { break }`,
    `        Update-AutoTap $p $autoTapEnabled`,
    `        $remWait = $nextStepAtMs - $playSw.Elapsed.TotalMilliseconds`,
    `        if ($hasHighRes -and $remWait -gt 3.0) { [System.Threading.Thread]::Sleep(1) } else { [System.Threading.Thread]::SpinWait(150) }`,
    `      }`,
    `      if ($stepIdx -ge $p.steps.Count -and $p.loop) {`,
    `        $stepIdx = 0`,
    `        $remX = 0.0`,
    `        $remY = 0.0`,
    `        $nextStepAtMs = 0.0`,
    `        $playSw.Restart()`,
    `        Show-HudPopup ("Trace Reset - Continuing: {0}" -f $p.name) "sky"`,
    `      }`,
    `      continue`,
    `    } elseif ($autoTapEnabled) {`,
    `      Start-Sleep -Milliseconds 1`,
    `      continue`,
    `    }`,
    `  } elseif ($wasActive) {`,
    `    Release-AutoTap $true`,
    `    $wasActive = $false`,
    `    $stepIdx = 0`,
    `    $remX = 0.0`,
    `    $remY = 0.0`,
    `    $nextStepAtMs = 0.0`,
    `    $playSw.Reset()`,
    `    Show-HudPopup "Reset" "amber"`,
    `  }`,
    ``,
    `  Start-Sleep -Milliseconds 10`,
    `}`,
    `} finally {`,
    `  Release-AutoTap $true`,
    `  [VectorMapWin32]::ExitRadialMode()`,
    `  [VectorMapWin32]::StopMouseHook()`,
    `  [VectorMapWin32]::EndHighResTimer()`,
    `  if ($null -ne $radialForm) { $radialForm.Close(); $radialForm.Dispose() }`,
    `  if ($null -ne $radialBackdrop) { $radialBackdrop.Close(); $radialBackdrop.Dispose() }`,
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
