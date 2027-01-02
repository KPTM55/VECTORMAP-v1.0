import { MappingPreset, RadialWheelConfig } from '../types';

export const RADIAL_WHEEL_COUNT = 7;

export interface RadialSliceInput {
  id: string;
  name: string;
  dotCount: number;
  mode: string;
  speed: number;
  pathPoints?: { x: number; y: number }[];
}

export interface RadialSlice {
  index: number;
  id: string;
  name: string;
  dotCount: number;
  mode: string;
  speed: number;
  startAngleDeg: number;
  endAngleDeg: number;
  midAngleDeg: number;
  sliceAngleDeg: number;
  pathD: string;
  outerArcD: string;
  labelX: number;
  labelY: number;
  labelRotationDeg: number;
  fontSize: number;
  useRadialLabel: boolean;
  pathPoints: { x: number; y: number }[];
}

export interface RadialGeometryOptions {
  outerRadius?: number;
  innerRadius?: number;
  gapDeg?: number;
}

const DEG_TO_RAD = Math.PI / 180;

export function normalizeAngleDeg(deg: number): number {
  const m = deg % 360;
  return m < 0 ? m + 360 : m;
}

/**
 * Dynamic slice angle in degrees: 360 / totalPresets.
 */
export function getSliceAngleDeg(totalPresets: number): number {
  if (!Number.isFinite(totalPresets) || totalPresets <= 0) return 360;
  return 360 / totalPresets;
}

export function polarToCartesian(
  radius: number,
  angleDeg: number,
  cx = 0,
  cy = 0,
): { x: number; y: number } {
  const rad = angleDeg * DEG_TO_RAD;
  return {
    x: cx + radius * Math.cos(rad),
    y: cy + radius * Math.sin(rad),
  };
}

function describeArcOnly(
  radius: number,
  startDeg: number,
  endDeg: number,
): string {
  const sweep = endDeg - startDeg;
  if (sweep >= 359.99) {
    const p1 = polarToCartesian(radius, startDeg);
    const p2 = polarToCartesian(radius, startDeg + 180);
    return `M ${p1.x.toFixed(2)} ${p1.y.toFixed(2)} A ${radius} ${radius} 0 1 1 ${p2.x.toFixed(2)} ${p2.y.toFixed(2)} A ${radius} ${radius} 0 1 1 ${p1.x.toFixed(2)} ${p1.y.toFixed(2)}`;
  }
  const s = polarToCartesian(radius, startDeg);
  const e = polarToCartesian(radius, endDeg);
  const largeArc = sweep > 180 ? 1 : 0;
  return `M ${s.x.toFixed(2)} ${s.y.toFixed(2)} A ${radius} ${radius} 0 ${largeArc} 1 ${e.x.toFixed(2)} ${e.y.toFixed(2)}`;
}

function describeWedgePath(
  innerRadius: number,
  outerRadius: number,
  startDeg: number,
  endDeg: number,
): string {
  const sweep = endDeg - startDeg;
  if (sweep >= 359.99) {
    // Full donut ring for a single preset
    const o1 = polarToCartesian(outerRadius, startDeg);
    const o2 = polarToCartesian(outerRadius, startDeg + 180);
    const i1 = polarToCartesian(innerRadius, startDeg);
    const i2 = polarToCartesian(innerRadius, startDeg + 180);
    return [
      `M ${o1.x.toFixed(2)} ${o1.y.toFixed(2)}`,
      `A ${outerRadius} ${outerRadius} 0 1 1 ${o2.x.toFixed(2)} ${o2.y.toFixed(2)}`,
      `A ${outerRadius} ${outerRadius} 0 1 1 ${o1.x.toFixed(2)} ${o1.y.toFixed(2)}`,
      `M ${i1.x.toFixed(2)} ${i1.y.toFixed(2)}`,
      `A ${innerRadius} ${innerRadius} 0 1 0 ${i2.x.toFixed(2)} ${i2.y.toFixed(2)}`,
      `A ${innerRadius} ${innerRadius} 0 1 0 ${i1.x.toFixed(2)} ${i1.y.toFixed(2)}`,
      'Z',
    ].join(' ');
  }

  const os = polarToCartesian(outerRadius, startDeg);
  const oe = polarToCartesian(outerRadius, endDeg);
  const ie = polarToCartesian(innerRadius, endDeg);
  const is = polarToCartesian(innerRadius, startDeg);
  const largeArc = sweep > 180 ? 1 : 0;

  return [
    `M ${os.x.toFixed(2)} ${os.y.toFixed(2)}`,
    `A ${outerRadius} ${outerRadius} 0 ${largeArc} 1 ${oe.x.toFixed(2)} ${oe.y.toFixed(2)}`,
    `L ${ie.x.toFixed(2)} ${ie.y.toFixed(2)}`,
    `A ${innerRadius} ${innerRadius} 0 ${largeArc} 0 ${is.x.toFixed(2)} ${is.y.toFixed(2)}`,
    'Z',
  ].join(' ');
}

/**
 * Generates N equal annular wedge slices centered around 12 o'clock (-90°).
 * Labels stay readable and automatically switch between horizontal and radial
 * orientation depending on slice count.
 */
export function buildRadialSlices(
  items: RadialSliceInput[],
  options: RadialGeometryOptions = {},
): RadialSlice[] {
  const count = items.length;
  if (count === 0) return [];

  const outerRadius = options.outerRadius ?? 258;
  const innerRadius = options.innerRadius ?? 94;
  const sliceAngleDeg = getSliceAngleDeg(count);
  // Subtle separation gap scales down smoothly as slice count grows
  const gapDeg = options.gapDeg ?? (count <= 1 ? 0 : Math.min(1.6, sliceAngleDeg * 0.055));
  const useRadialLabel = count > 6;
  const labelRadius = useRadialLabel
    ? innerRadius + (outerRadius - innerRadius) * 0.56
    : innerRadius + (outerRadius - innerRadius) * 0.52;

  const fontSize =
    count <= 4
      ? 14
      : count <= 6
        ? 13
        : count <= 10
          ? 12.5
          : count <= 16
            ? 11.5
            : count <= 22
              ? 10.5
              : 9.5;

  return items.map((item, index) => {
    const rawStart = index * sliceAngleDeg - 90 - sliceAngleDeg / 2;
    const rawEnd = rawStart + sliceAngleDeg;
    const startAngleDeg = rawStart + gapDeg / 2;
    const endAngleDeg = rawEnd - gapDeg / 2;
    const midAngleDeg = rawStart + sliceAngleDeg / 2;
    const labelPos = polarToCartesian(labelRadius, midAngleDeg);

    // Keep text upright in [-90, 90] so labels never render upside down
    let labelRotationDeg = 0;
    if (useRadialLabel) {
      const norm = normalizeAngleDeg(midAngleDeg);
      labelRotationDeg = norm > 90 && norm <= 270 ? norm - 180 : norm > 270 ? norm - 360 : norm;
    }

    return {
      index,
      id: item.id,
      name: item.name,
      dotCount: item.dotCount,
      mode: item.mode,
      speed: item.speed,
      startAngleDeg,
      endAngleDeg,
      midAngleDeg,
      sliceAngleDeg,
      pathD: describeWedgePath(innerRadius, outerRadius, startAngleDeg, endAngleDeg),
      outerArcD: describeArcOnly(outerRadius, startAngleDeg, endAngleDeg),
      labelX: Number(labelPos.x.toFixed(2)),
      labelY: Number(labelPos.y.toFixed(2)),
      labelRotationDeg: Number(labelRotationDeg.toFixed(2)),
      fontSize,
      useRadialLabel,
      pathPoints: item.pathPoints ?? [],
    };
  });
}

/**
 * Angle-based hit detection using atan2(dy, dx).
 * Returns null when inside the inner neutral deadzone circle.
 */
export function getRadialSliceIndexFromVector(
  dx: number,
  dy: number,
  totalPresets: number,
  deadzoneRadius: number,
): number | null {
  if (totalPresets <= 0) return null;
  const dist = Math.hypot(dx, dy);
  if (dist < deadzoneRadius) return null;
  if (totalPresets === 1) return 0;

  const sliceAngleDeg = getSliceAngleDeg(totalPresets);
  const angleDeg = (Math.atan2(dy, dx) * 180) / Math.PI;
  // Slice 0 spans [-90 - sliceAngle/2, -90 + sliceAngle/2]
  const startOfSlice0 = -90 - sliceAngleDeg / 2;
  const relative = normalizeAngleDeg(angleDeg - startOfSlice0);
  return Math.min(totalPresets - 1, Math.floor(relative / sliceAngleDeg));
}

/**
 * Immutable helper that adds a preset to the dynamic wheel array.
 */
export function addPreset<T extends { id: string }>(list: T[], preset: T): T[] {
  if (list.some((item) => item.id === preset.id)) return list;
  return [...list, preset];
}

/**
 * Immutable helper that removes a preset from the dynamic wheel array.
 * Keeps at least 1 item when `keepMinOne` is true.
 */
export function removePreset<T extends { id: string }>(
  list: T[],
  presetId: string,
  keepMinOne = true,
): T[] {
  if (keepMinOne && list.length <= 1) return list;
  return list.filter((item) => item.id !== presetId);
}

/**
 * Projects a MappingPreset into the compact input needed by the radial wheel.
 */
export function presetToRadialInput(preset: MappingPreset): RadialSliceInput {
  return {
    id: preset.id,
    name: preset.name,
    dotCount: preset.dots.length,
    mode: preset.mode === 'dots' ? 'Dot Graph' : 'Mouse Track',
    speed: preset.trigger.speed,
    pathPoints:
      preset.dots.length >= 2
        ? preset.dots.map((d) => ({ x: d.x, y: d.y }))
        : preset.directSamples.slice(0, 24).map((s) => ({ x: s.x, y: s.y })),
  };
}

export function formatWheelKeyLabel(openKey?: string): string {
  if (!openKey) return '?';
  if (openKey === 'Alt' || openKey === 'AltLeft' || openKey === 'AltRight') return 'Alt';
  if (openKey === 'ControlLeft' || openKey === 'ControlRight') return 'Ctrl';
  if (openKey === 'ShiftLeft' || openKey === 'ShiftRight') return 'Shift';
  if (openKey.startsWith('Digit')) return openKey.slice(5);
  if (openKey.startsWith('Key')) return openKey.slice(3);
  if (openKey.startsWith('Numpad')) return `Num${openKey.slice(6)}`;
  return openKey;
}

export function wheelOpenKeyToWinVk(openKey?: string): number {
  if (!openKey || openKey === 'Alt') return 18; // VK_MENU (either Alt)
  if (openKey === 'AltLeft') return 0xa4;
  if (openKey === 'AltRight') return 0xa5;
  if (openKey === 'ControlLeft') return 0xa2;
  if (openKey === 'ControlRight') return 0xa3;
  if (openKey === 'ShiftLeft') return 0xa0;
  if (openKey === 'ShiftRight') return 0xa1;
  if (openKey === 'Tab') return 0x09;
  if (openKey === 'CapsLock') return 0x14;
  if (openKey === 'Space') return 0x20;
  if (openKey === 'Backquote') return 0xc0;
  if (openKey === 'Minus') return 0xbd;
  if (openKey === 'Equal') return 0xbb;
  if (/^Digit[0-9]$/.test(openKey)) return openKey.charCodeAt(5);
  if (/^Key[A-Z]$/.test(openKey)) return openKey.charCodeAt(3);
  if (/^Numpad[0-9]$/.test(openKey)) return 0x60 + Number(openKey.slice(6));
  if (/^F([1-9]|1[0-2])$/.test(openKey)) return 0x6f + Number(openKey.slice(1));
  return 18;
}

export const DEFAULT_WHEEL_ASSIGNMENTS: { id: string; name: string; openKey: string; ids: string[] }[] = [
  {
    id: 'wheel_1',
    name: 'CT Rifles',
    openKey: 'Digit1',
    ids: [
      'preset_m4a4',
      'preset_aug',
      'preset_m4a1s',
      'preset_famas',
    ],
  },
  {
    id: 'wheel_2',
    name: 'SMGs',
    openKey: 'Digit2',
    ids: [
      'preset_bizon',
      'preset_p90',
      'preset_mp7',
      'preset_ump45',
      'preset_mac10',
    ],
  },
  {
    id: 'wheel_3',
    name: 'Pistols',
    openKey: 'Digit3',
    ids: [
      'preset_deagle',
      'preset_glock',
      'preset_cz75a',
      'preset_dual_berettas',
      'preset_p250',
      'preset_fiveseven',
    ],
  },
  {
    id: 'wheel_4',
    name: 'T Rifles',
    openKey: 'Digit4',
    ids: [
      'preset_ak47',
      'preset_galil',
      'preset_sg553',
    ],
  },
  {
    id: 'wheel_5',
    name: 'SMGs (No MP5/9)',
    openKey: 'Digit5',
    ids: [
      'preset_bizon',
      'preset_p90',
      'preset_mp7',
      'preset_ump45',
      'preset_mac10',
    ],
  },
  {
    id: 'wheel_6',
    name: 'Pistols (No 5-7/G)',
    openKey: 'Digit6',
    ids: [
      'preset_deagle',
      'preset_tec9',
      'preset_usps',
      'preset_cz75a',
      'preset_dual_berettas',
      'preset_p250',
    ],
  },
  {
    id: 'wheel_7',
    name: 'Alt Rifles',
    openKey: 'Alt',
    ids: [
      'preset_ak47',
      'preset_m4a4',
      'preset_m4a1s',
      'preset_famas',
      'preset_galil',
      'preset_aug',
      'preset_sg553',
      'preset_m249',
    ],
  },
];

const EXCLUDED_DEFAULT_IDS = new Set(['preset_mp9']);

/**
 * Builds the 7 default radial preset wheels (keys 1-6 + intact Alt wheel 7).
 * Any unrecognized custom presets are placed into the Alt wheel (Wheel 7),
 * while intentionally excluded built-ins (MP9) are not forced into Wheel 7.
 */
export function createDefaultRadialWheels(presets: MappingPreset[]): RadialWheelConfig[] {
  const validIds = new Set(presets.map((p) => p.id));
  const assigned = new Set<string>();
  const wheels: RadialWheelConfig[] = DEFAULT_WHEEL_ASSIGNMENTS.map((def) => {
    const presetIds = def.ids.filter((id) => validIds.has(id));
    presetIds.forEach((id) => assigned.add(id));
    return { id: def.id, name: def.name, openKey: def.openKey, presetIds };
  });
  const altWheel = wheels[wheels.length - 1];
  for (const p of presets) {
    if (!assigned.has(p.id) && !EXCLUDED_DEFAULT_IDS.has(p.id) && altWheel) {
      altWheel.presetIds.push(p.id);
    }
  }
  return wheels;
}

/**
 * Ensures there are always exactly 7 radial wheels with valid, deduplicated preset IDs and open keys.
 */
export function normalizeRadialWheels(
  wheels: RadialWheelConfig[] | undefined,
  presets: MappingPreset[],
): RadialWheelConfig[] {
  if (!Array.isArray(wheels) || wheels.length === 0) {
    return createDefaultRadialWheels(presets);
  }
  const validIds = new Set(presets.map((p) => p.id));
  const defaults = createDefaultRadialWheels(presets);
  const out: RadialWheelConfig[] = [];
  for (let i = 0; i < RADIAL_WHEEL_COUNT; i++) {
    const raw = wheels[i];
    if (!raw) {
      out.push(defaults[i]);
      continue;
    }
    const seen = new Set<string>();
    const cleanIds = Array.isArray(raw.presetIds)
      ? raw.presetIds.filter((id) => {
          if (typeof id !== 'string' || !validIds.has(id) || seen.has(id)) return false;
          seen.add(id);
          return true;
        })
      : [];
    const openKey =
      typeof raw.openKey === 'string' && raw.openKey.trim()
        ? raw.openKey.trim()
        : defaults[i].openKey;
    out.push({
      id: typeof raw.id === 'string' && raw.id.trim() ? raw.id : `wheel_${i + 1}`,
      name: typeof raw.name === 'string' && raw.name.trim() ? raw.name.trim() : `Wheel ${i + 1}`,
      openKey,
      presetIds: cleanIds,
    });
  }
  return out;
}

/**
 * Wraps the active radial wheel index cleanly when scrolling up or down.
 */
export function getNextWheelIndex(
  currentIndex: number,
  delta: number,
  totalWheels = RADIAL_WHEEL_COUNT,
): number {
  if (totalWheels <= 1) return 0;
  const safeCurrent = ((currentIndex % totalWheels) + totalWheels) % totalWheels;
  if (delta === 0 || !Number.isFinite(delta)) return safeCurrent;
  const step = delta > 0 ? 1 : -1;
  return (safeCurrent + step + totalWheels) % totalWheels;
}
