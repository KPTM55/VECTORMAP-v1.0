import {
  BackgroundConfig,
  BuiltinBackgroundId,
  DirectSample,
  MappingPreset,
  PresetsStoreState,
  TriggerConfig,
} from '../types';
import { DEFAULT_AUTO_DOTS, DEFAULT_KEYBINDS, makeId, sampleRandomDotsFromTrack, syncSegmentsWithDots } from './mapping';
import { WEAPON_TRACE_TEMPLATES } from './weaponPresets';

export const STORAGE_KEY = 'vectormap_presets_v1';

export const BUILTIN_BACKGROUNDS: Record<
  BuiltinBackgroundId,
  { label: string; url: string | null; description: string }
> = {
  none: {
    label: 'Clean Grid',
    url: null,
    description: 'Drafting crosshair axes only',
  },
  reticle: {
    label: 'Optical Reticle',
    url: '/src/assets/images/bg_precision_grid_1798600616922.jpg',
    description: 'Concentric calibration rings',
  },
  deskmat: {
    label: 'Graphite Mat',
    url: '/src/assets/images/bg_ergonomic_zone_1798600617499.jpg',
    description: 'Minimal desk surface with rulers',
  },
};

export const DEFAULT_TRIGGER: TriggerConfig = {
  keyCode: 'MouseLeft',
  behavior: 'hold',
  speed: 0.25,
  movementScale: 1.0,
  sensitivityX: 1.0,
  sensitivityY: 1.0,
  invertY: false,
  loopWhileHeld: false,
  usePointerLock: false,
  autoTapEnabled: false,
  tapIntervalMs: 120,
  tapHoldMs: 25,
};

export function createBackground(
  id: BuiltinBackgroundId = 'reticle',
  opacity = 0.55,
  scale?: number,
): BackgroundConfig {
  const entry = BUILTIN_BACKGROUNDS[id];
  return {
    sourceType: id,
    imageUrl: entry.url,
    imageName: id === 'none' ? null : entry.label,
    opacity,
    scale: scale ?? 1.0,
    fit: 'contain',
    offsetX: 0,
    offsetY: 0,
    rotation: 0,
    brightness: 1,
    contrast: 1,
  };
}

function buildSampleArc(): DirectSample[] {
  const points: DirectSample[] = [];
  const steps = 28;
  for (let i = 0; i <= steps; i++) {
    const u = i / steps;
    const t = Math.round(u * 1450);
    const x = Math.sin(u * Math.PI * 2) * 0.14 + u * 0.16;
    const y = u * 0.62 - Math.sin(u * Math.PI) * 0.04;
    points.push({
      t,
      x: Number(x.toFixed(4)),
      y: Number(y.toFixed(4)),
    });
  }
  return points;
}

export function getDefaultPresets(): MappingPreset[] {
  const now = Date.now();

  const p1Dots = [
    { id: 'd1_1', x: 0, y: -0.46 },
    { id: 'd1_2', x: 0.02, y: -0.24 },
    { id: 'd1_3', x: -0.05, y: -0.02 },
    { id: 'd1_4', x: 0.08, y: 0.18 },
    { id: 'd1_5', x: -0.09, y: 0.34 },
    { id: 'd1_6', x: 0.04, y: 0.48 },
  ];
  const p1Segments = syncSegmentsWithDots(p1Dots, [
    { id: 's1_1', fromId: 'd1_1', toId: 'd1_2', sensitivity: 1.0, durationMs: 90 },
    { id: 's1_2', fromId: 'd1_2', toId: 'd1_3', sensitivity: 1.4, durationMs: 95 },
    { id: 's1_3', fromId: 'd1_3', toId: 'd1_4', sensitivity: 1.85, durationMs: 105 },
    { id: 's1_4', fromId: 'd1_4', toId: 'd1_5', sensitivity: 1.25, durationMs: 95 },
    { id: 's1_5', fromId: 'd1_5', toId: 'd1_6', sensitivity: 0.85, durationMs: 90 },
  ]);

  const p2Dots = [
    { id: 'd2_1', x: -0.48, y: -0.22 },
    { id: 'd2_2', x: -0.18, y: 0.16 },
    { id: 'd2_3', x: 0.12, y: -0.18 },
    { id: 'd2_4', x: 0.34, y: 0.12 },
    { id: 'd2_5', x: 0.52, y: -0.08 },
  ];
  const p2Segments = syncSegmentsWithDots(p2Dots, [
    { id: 's2_1', fromId: 'd2_1', toId: 'd2_2', sensitivity: 1.15, durationMs: 105 },
    { id: 's2_2', fromId: 'd2_2', toId: 'd2_3', sensitivity: 1.65, durationMs: 110 },
    { id: 's2_3', fromId: 'd2_3', toId: 'd2_4', sensitivity: 0.9, durationMs: 95 },
    { id: 's2_4', fromId: 'd2_4', toId: 'd2_5', sensitivity: 1.35, durationMs: 90 },
  ]);

  const p4Dots = [
    { id: 'd4_1', x: 0, y: -0.22 },
    { id: 'd4_2', x: 0.05, y: -0.05 },
    { id: 'd4_3', x: -0.04, y: 0.12 },
    { id: 'd4_4', x: 0, y: 0.28 },
  ];
  const p4Segments = syncSegmentsWithDots(p4Dots, [
    { id: 's4_1', fromId: 'd4_1', toId: 'd4_2', sensitivity: 0.75, durationMs: 80 },
    { id: 's4_2', fromId: 'd4_2', toId: 'd4_3', sensitivity: 1.1, durationMs: 90 },
    { id: 's4_3', fromId: 'd4_3', toId: 'd4_4', sensitivity: 0.8, durationMs: 85 },
  ]);

  let p3SeedIdx = 0;
  const p3Track = buildSampleArc();
  const p3Origin = { x: -0.06, y: -0.3 };
  const p3Auto = sampleRandomDotsFromTrack(p3Track, 6, () => {
    const seq = [0.18, 0.37, 0.56, 0.79];
    p3SeedIdx = (p3SeedIdx + 1) % seq.length;
    return seq[p3SeedIdx];
  }, p3Origin);

  return [
    {
      id: 'preset_vertical_pull',
      name: 'Vertical Pull',
      mode: 'dots',
      dots: p1Dots,
      segments: p1Segments,
      directSamples: p3Track,
      autoDotCount: DEFAULT_AUTO_DOTS,
      showTrackOverlay: false,
      trackOrigin: p3Origin,
      background: createBackground('reticle', 0.55),
      trigger: { ...DEFAULT_TRIGGER },
      updatedAt: now,
    },
    {
      id: 'preset_precision_sweep',
      name: 'Precision Sweep',
      mode: 'dots',
      dots: p2Dots,
      segments: p2Segments,
      directSamples: p3Track,
      autoDotCount: 5,
      showTrackOverlay: false,
      trackOrigin: p3Origin,
      background: createBackground('deskmat', 0.42, 1.0),
      trigger: { ...DEFAULT_TRIGGER, speed: 0.25 },
      updatedAt: now,
    },
    {
      id: 'preset_hand_trace',
      name: 'Hand Trace Alpha',
      mode: 'direct',
      dots: p3Auto.dots,
      segments: p3Auto.segments,
      directSamples: p3Track,
      autoDotCount: 6,
      showTrackOverlay: true,
      trackOrigin: p3Origin,
      background: createBackground('reticle', 0.42),
      trigger: { ...DEFAULT_TRIGGER },
      updatedAt: now,
    },
    {
      id: 'preset_tight_stabilizer',
      name: 'Tight Stabilizer',
      mode: 'dots',
      dots: p4Dots,
      segments: p4Segments,
      directSamples: p3Track,
      autoDotCount: 4,
      showTrackOverlay: false,
      trackOrigin: p3Origin,
      background: createBackground('none', 0.5),
      trigger: { ...DEFAULT_TRIGGER, sensitivityX: 0.9, sensitivityY: 0.9 },
      updatedAt: now,
    },
    ...buildWeaponPresets(now),
  ];
}

function buildWeaponPresets(now: number): MappingPreset[] {
  return WEAPON_TRACE_TEMPLATES.map((tpl) => {
    const dots = tpl.points.map((pt, idx) => ({
      id: `${tpl.id}_d${idx + 1}`,
      x: pt.x,
      y: pt.y,
    }));
    const segments = syncSegmentsWithDots(
      dots,
      dots.slice(0, -1).map((from, idx) => ({
        id: `${tpl.id}_s${idx + 1}`,
        fromId: from.id,
        toId: dots[idx + 1].id,
        sensitivity: 1.0,
        durationMs: tpl.segmentDurationMs,
      })),
    );
    return {
      id: tpl.id,
      name: tpl.name,
      mode: 'dots' as const,
      dots,
      segments,
      directSamples: [],
      autoDotCount: dots.length,
      showTrackOverlay: false,
      trackOrigin: { x: 0, y: 0 },
      background: createBackground('none', 0.5),
      trigger: { ...DEFAULT_TRIGGER, speed: 0.25 },
      updatedAt: now,
    };
  });
}

export function getNextPresetId(presets: MappingPreset[], currentId: string): string {
  if (presets.length === 0) return currentId;
  const idx = presets.findIndex((p) => p.id === currentId);
  if (idx === -1) return presets[0].id;
  return presets[(idx + 1) % presets.length].id;
}

export function createBlankPreset(name: string): MappingPreset {
  const dots = [
    { id: makeId('dot'), x: 0, y: -0.25 },
    { id: makeId('dot'), x: 0, y: 0.25 },
  ];
  return {
    id: makeId('preset'),
    name: name.trim() || 'New Preset',
    mode: 'dots',
    dots,
    segments: syncSegmentsWithDots(dots, []),
    directSamples: [],
    autoDotCount: DEFAULT_AUTO_DOTS,
    showTrackOverlay: true,
    trackOrigin: { x: 0, y: 0 },
    background: createBackground('reticle', 0.5),
    trigger: { ...DEFAULT_TRIGGER },
    updatedAt: Date.now(),
  };
}

export function duplicatePreset(source: MappingPreset): MappingPreset {
  const idMap = new Map<string, string>();
  const dots = source.dots.map((d) => {
    const newId = makeId('dot');
    idMap.set(d.id, newId);
    return { ...d, id: newId };
  });
  const segments = source.segments.map((s) => ({
    ...s,
    id: makeId('seg'),
    fromId: idMap.get(s.fromId) ?? s.fromId,
    toId: idMap.get(s.toId) ?? s.toId,
  }));
  return {
    ...source,
    id: makeId('preset'),
    name: `${source.name} Copy`,
    dots,
    segments,
    directSamples: source.directSamples.map((pt) => ({ ...pt })),
    background: { ...source.background },
    trigger: { ...source.trigger },
    updatedAt: Date.now(),
  };
}

export function loadPresetsState(): PresetsStoreState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) {
      const defaults = getDefaultPresets();
      return { activePresetId: defaults[0].id, presets: defaults, keybinds: { ...DEFAULT_KEYBINDS } };
    }
    const parsed = JSON.parse(raw) as Partial<PresetsStoreState>;
    if (!Array.isArray(parsed.presets) || parsed.presets.length === 0) {
      const defaults = getDefaultPresets();
      return { activePresetId: defaults[0].id, presets: defaults, keybinds: { ...DEFAULT_KEYBINDS } };
    }
    const validActive = parsed.presets.some((p) => p.id === parsed.activePresetId)
      ? (parsed.activePresetId as string)
      : parsed.presets[0].id;
    const migratedLmbKey = 'vectormap_trigger_lmb_v1';
    const shouldMigrateLmb = localStorage.getItem(migratedLmbKey) !== '1';
    if (shouldMigrateLmb) {
      localStorage.setItem(migratedLmbKey, '1');
    }
    const migratedBgKey = 'vectormap_bg_uncropped_v1';
    const shouldMigrateBg = localStorage.getItem(migratedBgKey) !== '1';
    if (shouldMigrateBg) {
      localStorage.setItem(migratedBgKey, '1');
    }
    const migratedSpeedKey = 'vectormap_speed_boost_v1';
    const shouldMigrateSpeed = localStorage.getItem(migratedSpeedKey) !== '1';
    if (shouldMigrateSpeed) {
      localStorage.setItem(migratedSpeedKey, '1');
    }
    const migratedSpeed025Key = 'vectormap_speed_025_v1';
    const shouldMigrateSpeed025 = localStorage.getItem(migratedSpeed025Key) !== '1';
    if (shouldMigrateSpeed025) {
      localStorage.setItem(migratedSpeed025Key, '1');
    }
    const mappedPresets: MappingPreset[] = parsed.presets.map((p) => {
      const bg = { ...createBackground('none', 0.5), ...(p.background ?? {}), fit: 'contain' as const };
      if (shouldMigrateBg && bg.sourceType === 'deskmat' && Math.abs(bg.scale - 1.22) < 0.01) {
        bg.scale = 1;
      }
      const rawSegs = syncSegmentsWithDots(p.dots ?? [], p.segments ?? []);
      const segments = shouldMigrateSpeed
        ? rawSegs.map((s) => ({
            ...s,
            durationMs: s.durationMs >= 160 ? Math.max(45, Math.round(s.durationMs / 3)) : s.durationMs,
          }))
        : rawSegs;
      const baseSpeed = p.trigger?.speed ?? DEFAULT_TRIGGER.speed;
      return {
        ...p,
        autoDotCount: typeof p.autoDotCount === 'number' ? p.autoDotCount : DEFAULT_AUTO_DOTS,
        showTrackOverlay:
          typeof p.showTrackOverlay === 'boolean' ? p.showTrackOverlay : p.mode === 'direct',
        trackOrigin: p.trackOrigin ?? { x: 0, y: 0 },
        segments,
        trigger: {
          ...DEFAULT_TRIGGER,
          ...(p.trigger ?? {}),
          behavior: 'hold',
          speed: shouldMigrateSpeed025 ? 0.25 : baseSpeed,
          ...(shouldMigrateLmb ? { keyCode: 'MouseLeft' } : {}),
        },
        background: bg,
      };
    });

    // Auto-add any missing traced weapon presets for returning users without overwriting custom presets
    const existingIds = new Set(mappedPresets.map((p) => p.id));
    const existingNames = new Set(mappedPresets.map((p) => p.name.trim().toLowerCase()));
    const weaponPresets = buildWeaponPresets(Date.now());
    const resetDeagleKey = 'vectormap_reset_deagle_v1';
    const shouldResetDeagle = localStorage.getItem(resetDeagleKey) !== '1';
    if (shouldResetDeagle) {
      localStorage.setItem(resetDeagleKey, '1');
      const freshDeagle = weaponPresets.find((wp) => wp.id === 'preset_deagle');
      if (freshDeagle) {
        const deagleIdx = mappedPresets.findIndex(
          (p) => p.id === 'preset_deagle' || p.name.trim().toLowerCase() === 'deagle',
        );
        if (deagleIdx >= 0) {
          mappedPresets[deagleIdx] = freshDeagle;
        } else {
          mappedPresets.push(freshDeagle);
          existingIds.add(freshDeagle.id);
          existingNames.add(freshDeagle.name.trim().toLowerCase());
        }
      }
    }
    for (const wp of weaponPresets) {
      if (!existingIds.has(wp.id) && !existingNames.has(wp.name.trim().toLowerCase())) {
        mappedPresets.push(wp);
      }
    }

    return {
      activePresetId: validActive,
      keybinds: { ...DEFAULT_KEYBINDS, ...(parsed.keybinds ?? {}) },
      presets: mappedPresets,
    };
  } catch {
    const defaults = getDefaultPresets();
    return { activePresetId: defaults[0].id, presets: defaults, keybinds: { ...DEFAULT_KEYBINDS } };
  }
}

export function savePresetsState(state: PresetsStoreState): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // Handle storage quota limits gracefully (e.g. very large custom data URL background)
  }
}

export function serializePreset(preset: MappingPreset): string {
  return JSON.stringify(preset, null, 2);
}

export function serializeAllPresets(state: PresetsStoreState): string {
  return JSON.stringify(
    {
      version: 1,
      exportedAt: new Date().toISOString(),
      activePresetId: state.activePresetId,
      presets: state.presets,
    },
    null,
    2,
  );
}

export function parseImportedPreset(jsonText: string): MappingPreset {
  const parsed = JSON.parse(jsonText) as Partial<MappingPreset>;
  if (!parsed || typeof parsed !== 'object' || typeof parsed.name !== 'string') {
    throw new Error('Invalid preset JSON: missing preset name.');
  }
  const dots = Array.isArray(parsed.dots)
    ? parsed.dots.filter(
        (d) => d && typeof d.id === 'string' && typeof d.x === 'number' && typeof d.y === 'number',
      )
    : [];
  const rawSegments = Array.isArray(parsed.segments) ? parsed.segments : [];
  const directSamples = Array.isArray(parsed.directSamples)
    ? parsed.directSamples.filter(
        (s) =>
          s && typeof s.t === 'number' && typeof s.x === 'number' && typeof s.y === 'number',
      )
    : [];

  return {
    id: makeId('preset'),
    name: parsed.name.trim() || 'Imported Preset',
    mode: parsed.mode === 'direct' ? 'direct' : 'dots',
    dots,
    segments: syncSegmentsWithDots(dots, rawSegments),
    directSamples,
    autoDotCount: typeof parsed.autoDotCount === 'number' ? parsed.autoDotCount : DEFAULT_AUTO_DOTS,
    showTrackOverlay:
      typeof parsed.showTrackOverlay === 'boolean' ? parsed.showTrackOverlay : parsed.mode === 'direct',
    trackOrigin: parsed.trackOrigin ?? { x: 0, y: 0 },
    background: {
      ...createBackground('none', 0.5),
      ...(parsed.background ?? {}),
      fit: 'contain',
    },
    trigger: {
      ...DEFAULT_TRIGGER,
      ...(parsed.trigger ?? {}),
      behavior: 'hold',
    },
    updatedAt: Date.now(),
  };
}

/**
 * Parses either a single preset JSON file or a full multi-preset backup bundle.
 */
export function parseImportedPresets(jsonText: string): MappingPreset[] {
  const raw = JSON.parse(jsonText) as { presets?: unknown };
  if (raw && typeof raw === 'object' && Array.isArray(raw.presets)) {
    const imported = raw.presets
      .filter((entry) => entry && typeof entry === 'object')
      .map((entry) => parseImportedPreset(JSON.stringify(entry)));
    if (imported.length === 0) {
      throw new Error('Backup file contains no valid presets.');
    }
    return imported;
  }
  return [parseImportedPreset(jsonText)];
}
