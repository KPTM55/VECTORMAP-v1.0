import {
  BackgroundConfig,
  BuiltinBackgroundId,
  MappingPreset,
  PresetsStoreState,
  TriggerConfig,
} from '../types';
import { DEFAULT_AUTO_DOTS, DEFAULT_KEYBINDS, makeId, syncSegmentsWithDots } from './mapping';
import { WEAPON_TRACE_TEMPLATES } from './weaponPresets';
import { createDefaultRadialWheels, normalizeRadialWheels } from './radialMenu';
import {
  DEFAULT_SCREEN_DETECT_REGION,
  normalizeScreenDetectRegion,
} from './screenDetect';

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
  speed: 0.6,
  movementScale: 0.9,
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

export function getDefaultPresets(): MappingPreset[] {
  return buildWeaponPresets(Date.now());
}

export const DEFAULT_ACTIVE_PRESET_ID = 'preset_dual_berettas';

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
        durationMs: tpl.segmentDurations?.[idx] ?? tpl.segmentDurationMs,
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
      trigger: {
        ...DEFAULT_TRIGGER,
        speed: tpl.defaultSpeed ?? 0.6,
        ...(tpl.defaultBaseSpeed !== undefined ? { baseSpeed: tpl.defaultBaseSpeed } : {}),
        movementScale: tpl.defaultMovementScale ?? DEFAULT_TRIGGER.movementScale,
        autoTapEnabled: tpl.defaultAutoTapEnabled ?? false,
        ...(tpl.defaultTapIntervalMs !== undefined
          ? { tapIntervalMs: tpl.defaultTapIntervalMs }
          : {}),
      },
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
  const buildFreshState = (): PresetsStoreState => {
    const defaults = getDefaultPresets();
    const activeId = defaults.some((p) => p.id === DEFAULT_ACTIVE_PRESET_ID)
      ? DEFAULT_ACTIVE_PRESET_ID
      : defaults[0].id;
    return {
      activePresetId: activeId,
      presets: defaults,
      keybinds: { ...DEFAULT_KEYBINDS },
      radialWheels: createDefaultRadialWheels(defaults),
      screenDetectRegion: { ...DEFAULT_SCREEN_DETECT_REGION },
    };
  };

  try {
    const batImportKey = 'vectormap_bat_import_vecreal_62736619_v1';
    if (localStorage.getItem(batImportKey) !== '1') {
      localStorage.setItem(batImportKey, '1');
      const importedState = buildFreshState();
      savePresetsState(importedState);
      return importedState;
    }

    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) {
      return buildFreshState();
    }
    const parsed = JSON.parse(raw) as Partial<PresetsStoreState>;
    if (!Array.isArray(parsed.presets) || parsed.presets.length === 0) {
      return buildFreshState();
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
    const migratedSpeed30Key = 'vectormap_speed_30_v1';
    const shouldMigrateSpeed30 = localStorage.getItem(migratedSpeed30Key) !== '1';
    if (shouldMigrateSpeed30) {
      localStorage.setItem(migratedSpeed30Key, '1');
    }
    const migratedSpeed030Key = 'vectormap_speed_030_v1';
    const shouldMigrateSpeed030 = localStorage.getItem(migratedSpeed030Key) !== '1';
    if (shouldMigrateSpeed030) {
      localStorage.setItem(migratedSpeed030Key, '1');
    }
    const migratedSpeed055Key = 'vectormap_speed_055_v1';
    const shouldMigrateSpeed055 = localStorage.getItem(migratedSpeed055Key) !== '1';
    if (shouldMigrateSpeed055) {
      localStorage.setItem(migratedSpeed055Key, '1');
    }
    const migratedSpeed070Key = 'vectormap_speed_070_v1';
    const shouldMigrateSpeed070 = localStorage.getItem(migratedSpeed070Key) !== '1';
    if (shouldMigrateSpeed070) {
      localStorage.setItem(migratedSpeed070Key, '1');
    }
    const readdPistolsKey = 'vectormap_readd_pistols_v1';
    const shouldReaddPistols = localStorage.getItem(readdPistolsKey) !== '1';
    if (shouldReaddPistols) {
      localStorage.setItem(readdPistolsKey, '1');
      localStorage.setItem('vectormap_remove_pistols_v1', '1');
    }
    const migratedPistolsSpeed005Key = 'vectormap_pistols_speed_005_v1';
    const shouldMigratePistols005 = localStorage.getItem(migratedPistolsSpeed005Key) !== '1';
    if (shouldMigratePistols005) {
      localStorage.setItem(migratedPistolsSpeed005Key, '1');
    }
    const migratedSize090Speed060Key = 'vectormap_size090_speed060_v1';
    const shouldMigrateSize090Speed060 = localStorage.getItem(migratedSize090Speed060Key) !== '1';
    if (shouldMigrateSize090Speed060) {
      localStorage.setItem(migratedSize090Speed060Key, '1');
    }
    const pistolIds = new Set([
      'preset_cz75a',
      'preset_dual_berettas',
      'preset_glock',
      'preset_usps',
    ]);
    const allPistolIds = new Set([
      'preset_deagle',
      'preset_tec9',
      'preset_glock',
      'preset_usps',
      'preset_cz75a',
      'preset_dual_berettas',
      'preset_p250',
      'preset_fiveseven',
    ]);
    const allPistolNames = new Set([
      'deagle',
      'tec-9',
      'glock',
      'usp-s',
      'cz75a',
      'dual berettas',
      'p250',
      'five-seven',
    ]);
    const rawMappedPresets: MappingPreset[] = parsed.presets.map((p) => {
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
      const isPistol =
        allPistolIds.has(p.id) ||
        allPistolNames.has((p.name ?? '').trim().toLowerCase());
      const resolvedSpeed = shouldMigrateSize090Speed060
        ? 0.6
        : shouldMigratePistols005 && isPistol
          ? 0.05
          : shouldMigrateSpeed070
            ? 0.7
            : shouldMigrateSpeed055
              ? 0.55
              : shouldMigrateSpeed030
                ? 0.3
                : shouldMigrateSpeed30
                  ? 30
                  : baseSpeed;
      const resolvedMovementScale = shouldMigrateSize090Speed060
        ? 0.9
        : (p.trigger?.movementScale ?? DEFAULT_TRIGGER.movementScale);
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
          speed: resolvedSpeed,
          movementScale: resolvedMovementScale,
          ...(shouldMigrateLmb ? { keyCode: 'MouseLeft' } : {}),
        },
        background: bg,
      };
    });
    const mappedPresets = rawMappedPresets;
    if (mappedPresets.length === 0) {
      const defaults = getDefaultPresets();
      return {
        activePresetId: defaults[0].id,
        presets: defaults,
        keybinds: { ...DEFAULT_KEYBINDS },
        radialWheels: createDefaultRadialWheels(defaults),
      };
    }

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
    const swapggKey = 'vectormap_swapgg_dots_v1';
    const shouldApplySwapgg = localStorage.getItem(swapggKey) !== '1';
    if (shouldApplySwapgg) {
      localStorage.setItem(swapggKey, '1');
      const swapggIds = new Set([
        'preset_ak47',
        'preset_m4a4',
        'preset_m4a1s',
        'preset_famas',
        'preset_galil',
        'preset_mp7',
        'preset_ump45',
        'preset_mp9',
        'preset_mac10',
      ]);
      for (const wp of weaponPresets) {
        if (!swapggIds.has(wp.id)) continue;
        const idx = mappedPresets.findIndex(
          (p) => p.id === wp.id || p.name.trim().toLowerCase() === wp.name.trim().toLowerCase(),
        );
        if (idx >= 0) {
          mappedPresets[idx] = {
            ...mappedPresets[idx],
            dots: wp.dots,
            segments: wp.segments,
            autoDotCount: wp.dots.length,
            updatedAt: Date.now(),
          };
        } else {
          mappedPresets.push(wp);
          existingIds.add(wp.id);
          existingNames.add(wp.name.trim().toLowerCase());
        }
      }
    }
    for (const wp of weaponPresets) {
      if (!existingIds.has(wp.id) && !existingNames.has(wp.name.trim().toLowerCase())) {
        mappedPresets.push(wp);
        existingIds.add(wp.id);
        existingNames.add(wp.name.trim().toLowerCase());
      } else if (shouldReaddPistols && pistolIds.has(wp.id)) {
        const idx = mappedPresets.findIndex(
          (p) => p.id === wp.id || p.name.trim().toLowerCase() === wp.name.trim().toLowerCase(),
        );
        if (idx >= 0) {
          mappedPresets[idx] = {
            ...mappedPresets[idx],
            dots: wp.dots,
            segments: wp.segments,
            autoDotCount: wp.dots.length,
            updatedAt: Date.now(),
          };
        }
      }
    }

    const famasGifKey = 'vectormap_famas_gif_v1';
    if (localStorage.getItem(famasGifKey) !== '1') {
      localStorage.setItem(famasGifKey, '1');
      const freshFamas = weaponPresets.find((wp) => wp.id === 'preset_famas');
      if (freshFamas) {
        const famasIdx = mappedPresets.findIndex(
          (p) => p.id === 'preset_famas' || p.name.trim().toLowerCase() === 'famas',
        );
        if (famasIdx >= 0) {
          mappedPresets[famasIdx] = {
            ...mappedPresets[famasIdx],
            dots: freshFamas.dots,
            segments: freshFamas.segments,
            autoDotCount: freshFamas.dots.length,
            mode: 'dots',
            trigger: {
              ...mappedPresets[famasIdx].trigger,
              speed: 0.6,
              movementScale: 0.9,
            },
            updatedAt: Date.now(),
          };
        }
      }
    }

    const galilGifKey = 'vectormap_galil_gif_v1';
    if (localStorage.getItem(galilGifKey) !== '1') {
      localStorage.setItem(galilGifKey, '1');
      const freshGalil = weaponPresets.find((wp) => wp.id === 'preset_galil');
      if (freshGalil) {
        const galilIdx = mappedPresets.findIndex(
          (p) => p.id === 'preset_galil' || p.name.trim().toLowerCase() === 'galil',
        );
        if (galilIdx >= 0) {
          mappedPresets[galilIdx] = {
            ...mappedPresets[galilIdx],
            dots: freshGalil.dots,
            segments: freshGalil.segments,
            autoDotCount: freshGalil.dots.length,
            mode: 'dots',
            trigger: {
              ...mappedPresets[galilIdx].trigger,
              speed: freshGalil.trigger.speed,
              baseSpeed: freshGalil.trigger.baseSpeed,
              movementScale: freshGalil.trigger.movementScale,
            },
            updatedAt: Date.now(),
          };
        }
      }
    }

    const batch11GifKey = 'vectormap_gif_batch_11_v1';
    const shouldApplyBatch11 = localStorage.getItem(batch11GifKey) !== '1';
    if (shouldApplyBatch11) {
      localStorage.setItem(batch11GifKey, '1');
      const batch11Ids = new Set([
        'preset_ak47',
        'preset_sg553',
        'preset_aug',
        'preset_m249',
        'preset_m4a4',
        'preset_ump45',
        'preset_bizon',
        'preset_p90',
        'preset_mac10',
        'preset_mp7',
        'preset_mp9',
      ]);
      for (const wp of weaponPresets) {
        if (!batch11Ids.has(wp.id)) continue;
        const idx = mappedPresets.findIndex(
          (p) => p.id === wp.id || p.name.trim().toLowerCase() === wp.name.trim().toLowerCase(),
        );
        if (idx >= 0) {
          mappedPresets[idx] = {
            ...mappedPresets[idx],
            dots: wp.dots,
            segments: wp.segments,
            autoDotCount: wp.dots.length,
            mode: 'dots',
            trigger: {
              ...mappedPresets[idx].trigger,
              speed: wp.trigger.speed,
              ...(wp.trigger.baseSpeed !== undefined ? { baseSpeed: wp.trigger.baseSpeed } : {}),
              movementScale: wp.trigger.movementScale,
            },
            updatedAt: Date.now(),
          };
        } else {
          mappedPresets.push(wp);
          existingIds.add(wp.id);
          existingNames.add(wp.name.trim().toLowerCase());
        }
      }
    }

    const batchPistols8Key = 'vectormap_gif_batch_pistols_8_v1';
    const shouldApplyPistols8 = localStorage.getItem(batchPistols8Key) !== '1';
    if (shouldApplyPistols8) {
      localStorage.setItem(batchPistols8Key, '1');
      for (const wp of weaponPresets) {
        if (!allPistolIds.has(wp.id)) continue;
        const idx = mappedPresets.findIndex(
          (p) => p.id === wp.id || p.name.trim().toLowerCase() === wp.name.trim().toLowerCase(),
        );
        if (idx >= 0) {
          mappedPresets[idx] = {
            ...mappedPresets[idx],
            dots: wp.dots,
            segments: wp.segments,
            autoDotCount: wp.dots.length,
            mode: 'dots',
            trigger: {
              ...mappedPresets[idx].trigger,
              speed: wp.trigger.speed,
              ...(wp.trigger.baseSpeed !== undefined ? { baseSpeed: wp.trigger.baseSpeed } : {}),
              movementScale: wp.trigger.movementScale,
              autoTapEnabled: wp.trigger.autoTapEnabled,
            },
            updatedAt: Date.now(),
          };
        } else {
          mappedPresets.push(wp);
          existingIds.add(wp.id);
          existingNames.add(wp.name.trim().toLowerCase());
        }
      }
    }

    const finalActiveId = mappedPresets.some((p) => p.id === validActive)
      ? validActive
      : mappedPresets[0].id;

    let radialWheels = normalizeRadialWheels(parsed.radialWheels, mappedPresets);
    const migratedRadial7Key = 'vectormap_radial_7_v1';
    if (localStorage.getItem(migratedRadial7Key) !== '1') {
      localStorage.setItem(migratedRadial7Key, '1');
      radialWheels = createDefaultRadialWheels(mappedPresets);
      try {
        localStorage.setItem(
          STORAGE_KEY,
          JSON.stringify({
            ...parsed,
            activePresetId: finalActiveId,
            presets: mappedPresets,
            radialWheels,
          }),
        );
      } catch {
        // Ignore quota errors
      }
    } else if (shouldReaddPistols && !Array.isArray(parsed.radialWheels)) {
      radialWheels = createDefaultRadialWheels(mappedPresets);
    }

    const cs2NamesKey = 'vectormap_cs2_names_v1';
    if (localStorage.getItem(cs2NamesKey) !== '1') {
      localStorage.setItem(cs2NamesKey, '1');
      const nameById = new Map(WEAPON_TRACE_TEMPLATES.map((tpl) => [tpl.id, tpl.name]));
      let renamed = false;
      for (let i = 0; i < mappedPresets.length; i++) {
        const nextName = nameById.get(mappedPresets[i].id);
        if (nextName && mappedPresets[i].name !== nextName) {
          mappedPresets[i] = { ...mappedPresets[i], name: nextName };
          renamed = true;
        }
      }
      if (renamed) {
        try {
          localStorage.setItem(
            STORAGE_KEY,
            JSON.stringify({
              ...parsed,
              activePresetId: finalActiveId,
              presets: mappedPresets,
              radialWheels,
            }),
          );
        } catch {
          // Ignore quota errors
        }
      }
    }

    return {
      activePresetId: finalActiveId,
      keybinds: { ...DEFAULT_KEYBINDS, ...(parsed.keybinds ?? {}) },
      presets: mappedPresets,
      radialWheels,
      screenDetectRegion: normalizeScreenDetectRegion(parsed.screenDetectRegion),
      autoDetectEnabled: Boolean(parsed.autoDetectEnabled),
    };
  } catch {
    return buildFreshState();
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
      radialWheels: normalizeRadialWheels(state.radialWheels, state.presets),
      screenDetectRegion: normalizeScreenDetectRegion(state.screenDetectRegion),
      autoDetectEnabled: Boolean(state.autoDetectEnabled),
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
