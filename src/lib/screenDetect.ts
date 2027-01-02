import { MappingPreset, ScreenDetectRegion } from '../types';
import {
  WEAPON_ICON_H,
  WEAPON_ICON_TEMPLATES,
  WEAPON_ICON_W,
  WeaponIconTemplate,
} from './weaponIcons';

export interface ScreenDetectRegionPreset {
  id: string;
  label: string;
  region: ScreenDetectRegion;
}

/**
 * Default normalized region targeting the bottom-right weapon HUD column
 * (e.g. CS2 / tactical FPS active weapon icon and name label such as M4A4, USP-S, Glock-18).
 */
export const DEFAULT_SCREEN_DETECT_REGION: ScreenDetectRegion = {
  x: 0.78,
  y: 0.54,
  w: 0.22,
  h: 0.36,
};

export const SCREEN_DETECT_REGION_PRESETS: ScreenDetectRegionPreset[] = [
  {
    id: 'bottom_right',
    label: 'Bottom-Right',
    region: { x: 0.78, y: 0.54, w: 0.22, h: 0.36 },
  },
  {
    id: 'bottom_center',
    label: 'Bottom-Center',
    region: { x: 0.32, y: 0.76, w: 0.36, h: 0.22 },
  },
  {
    id: 'top_right',
    label: 'Top-Right',
    region: { x: 0.72, y: 0.04, w: 0.26, h: 0.24 },
  },
  {
    id: 'full_screen',
    label: 'Full Screen',
    region: { x: 0.0, y: 0.0, w: 1.0, h: 1.0 },
  },
];

export const BUILTIN_PRESET_ALIASES: Record<string, string[]> = {
  preset_bizon: ['PPBIZON', 'BIZON', 'PP19BIZON', 'PP19'],
  preset_p90: ['P90', 'P-90'],
  preset_mp7: ['MP7', 'MP-7'],
  preset_ak47: ['AK47', 'AK-47', 'AKM', 'AK4T', 'AX47', '4K47', 'AK41', 'AK4I', 'AK4L'],
  preset_famas: ['FAMAS'],
  preset_m4a1s: ['M4A1S', 'M4A1-S', 'M4A1', 'M4ATS', 'M4AIS', 'M4ALS'],
  preset_galil: ['GALILAR', 'GALIL', 'GALIL-AR'],
  preset_deagle: ['DESERTEAGLE', 'DEAGLE', 'DEAG', 'EAGLE'],
  preset_m4a4: ['M4A4', 'M4-A4'],
  preset_aug: ['AUG'],
  preset_sg553: ['SG553', 'SG-553', 'KRIEG'],
  preset_m249: ['M249', 'M-249'],
  preset_ump45: ['UMP45', 'UMP-45', 'UMP'],
  preset_mac10: ['MAC10', 'MAC-10'],
  preset_tec9: ['TEC9', 'TEC-9', 'TFC9', 'TEG9', 'TEC6'],
  preset_mp9: ['MP9', 'MP-9'],
  preset_glock: ['GLOCK18', 'GLOCK-18', 'GLOCK'],
  preset_usps: ['USPS', 'USP-S', 'USP'],
  preset_cz75a: ['CZ75AUTO', 'CZ75-AUTO', 'CZ75A', 'CZ75'],
  preset_dualies: ['DUALBERETTAS', 'BERETTAS', 'DUALIES', 'DUAL'],
  preset_p250: ['P250', 'P-250'],
  preset_fiveseven: ['FIVESEVEN', 'FIVE-SEVEN', 'FN57', '57'],
};

const NAME_ALIAS_MAP: Record<string, string[]> = {
  BIZON: ['PPBIZON', 'BIZON', 'PP19BIZON', 'PP19'],
  PPBIZON: ['PPBIZON', 'BIZON', 'PP19BIZON', 'PP19'],
  P90: ['P90'],
  MP7: ['MP7'],
  AK47: ['AK47', 'AKM', 'AK4T', 'AX47', '4K47', 'AK41', 'AK4I', 'AK4L'],
  FAMAS: ['FAMAS'],
  M4A1S: ['M4A1S', 'M4A1', 'M4ATS', 'M4AIS', 'M4ALS'],
  GALIL: ['GALILAR', 'GALIL'],
  GALILAR: ['GALILAR', 'GALIL'],
  DEAGLE: ['DESERTEAGLE', 'DEAGLE', 'EAGLE'],
  DESERTEAGLE: ['DESERTEAGLE', 'DEAGLE', 'EAGLE'],
  M4A4: ['M4A4'],
  AUG: ['AUG'],
  SG553: ['SG553', 'KRIEG'],
  M249: ['M249'],
  UMP45: ['UMP45', 'UMP'],
  UMP: ['UMP45', 'UMP'],
  MAC10: ['MAC10'],
  TEC9: ['TEC9', 'TFC9', 'TEG9', 'TEC6'],
  MP9: ['MP9'],
  GLOCK: ['GLOCK18', 'GLOCK'],
  GLOCK18: ['GLOCK18', 'GLOCK'],
  USPS: ['USPS', 'USP'],
  USP: ['USPS', 'USP'],
  CZ75A: ['CZ75AUTO', 'CZ75A', 'CZ75'],
  CZ75AUTO: ['CZ75AUTO', 'CZ75A', 'CZ75'],
  DUALBERETTAS: ['DUALBERETTAS', 'BERETTAS', 'DUALIES'],
  P250: ['P250'],
  FIVESEVEN: ['FIVESEVEN', 'FN57'],
};

export interface ScreenDetectAliasEntry {
  idx: number;
  name: string;
  tokens: string[];
}

export interface ScreenDetectIconEntry {
  idx: number;
  name: string;
  aspect: number;
  hex: string;
}

export function clampRegionValue(value: number, min: number, max: number): number {
  if (!Number.isFinite(value)) return min;
  return Math.min(max, Math.max(min, value));
}

export function normalizeScreenDetectRegion(
  region?: Partial<ScreenDetectRegion> | null,
): ScreenDetectRegion {
  if (!region) {
    return { ...DEFAULT_SCREEN_DETECT_REGION };
  }
  const w = clampRegionValue(region.w ?? DEFAULT_SCREEN_DETECT_REGION.w, 0.05, 1);
  const h = clampRegionValue(region.h ?? DEFAULT_SCREEN_DETECT_REGION.h, 0.05, 1);
  const x = clampRegionValue(region.x ?? DEFAULT_SCREEN_DETECT_REGION.x, 0, Math.max(0, 1 - w));
  const y = clampRegionValue(region.y ?? DEFAULT_SCREEN_DETECT_REGION.y, 0, Math.max(0, 1 - h));
  return {
    x: Math.round(x * 1000) / 1000,
    y: Math.round(y * 1000) / 1000,
    w: Math.round(w * 1000) / 1000,
    h: Math.round(h * 1000) / 1000,
  };
}

/**
 * Strips punctuation and whitespace and uppercases text for OCR comparison.
 */
export function normalizeOcrToken(input: string): string {
  return input.toUpperCase().replace(/[^A-Z0-9]/g, '');
}

/**
 * Normalizes common OCR character confusions for fallback skeleton matching.
 */
export function normalizeOcrSkeleton(input: string): string {
  return normalizeOcrToken(input)
    .replace(/O/g, '0')
    .replace(/[IL]/g, '1')
    .replace(/S/g, '5')
    .replace(/Z/g, '2')
    .replace(/B/g, '8');
}

/**
 * Computes Levenshtein edit distance between two normalized uppercase tokens.
 * Early-exits with maxDist + 1 if the distance exceeds maxDist.
 */
export function levenshteinDistance(a: string, b: string, maxDist = 2): number {
  if (a === b) return 0;
  const la = a.length;
  const lb = b.length;
  if (Math.abs(la - lb) > maxDist) return maxDist + 1;
  if (la === 0) return lb;
  if (lb === 0) return la;

  let prev = new Array<number>(lb + 1);
  let curr = new Array<number>(lb + 1);
  for (let j = 0; j <= lb; j++) prev[j] = j;

  for (let i = 1; i <= la; i++) {
    curr[0] = i;
    let rowMin = curr[0];
    const ca = a.charCodeAt(i - 1);
    for (let j = 1; j <= lb; j++) {
      const cost = ca === b.charCodeAt(j - 1) ? 0 : 1;
      const val = Math.min(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost);
      curr[j] = val;
      if (val < rowMin) rowMin = val;
    }
    if (rowMin > maxDist) return maxDist + 1;
    const tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[lb];
}

export function buildScreenDetectAliasPayload(
  presets: Pick<MappingPreset, 'id' | 'name'>[],
): ScreenDetectAliasEntry[] {
  return presets.map((preset, idx) => {
    const rawTokens = new Set<string>();
    const normName = normalizeOcrToken(preset.name);
    if (normName.length >= 2) {
      rawTokens.add(normName);
    }
    const idAliases = BUILTIN_PRESET_ALIASES[preset.id];
    if (idAliases) {
      for (const a of idAliases) {
        const na = normalizeOcrToken(a);
        if (na.length >= 2) rawTokens.add(na);
      }
    }
    const nameAliases = NAME_ALIAS_MAP[normName];
    if (nameAliases) {
      for (const a of nameAliases) {
        const na = normalizeOcrToken(a);
        if (na.length >= 2) rawTokens.add(na);
      }
    }
    const tokens = Array.from(rawTokens).sort((a, b) => b.length - a.length);
    return { idx, name: preset.name, tokens };
  });
}

/**
 * Associates each extracted CS2 weapon silhouette template with the matching preset index
 * (matching by ID first, then normalized name / alias).
 */
export function buildScreenDetectIconPayload(
  presets: Pick<MappingPreset, 'id' | 'name'>[],
  templates: WeaponIconTemplate[] = WEAPON_ICON_TEMPLATES,
): ScreenDetectIconEntry[] {
  const byId = new Map<string, number>();
  const byNormName = new Map<string, number>();
  presets.forEach((p, idx) => {
    byId.set(p.id, idx);
    byNormName.set(normalizeOcrToken(p.name), idx);
  });

  const out: ScreenDetectIconEntry[] = [];
  for (const tmpl of templates) {
    let idx = byId.get(tmpl.presetId);
    if (idx === undefined) {
      idx = byNormName.get(normalizeOcrToken(tmpl.name));
    }
    if (idx === undefined) {
      const aliases = BUILTIN_PRESET_ALIASES[tmpl.presetId] ?? [];
      for (const a of aliases) {
        const hit = byNormName.get(normalizeOcrToken(a));
        if (hit !== undefined) {
          idx = hit;
          break;
        }
      }
    }
    if (idx !== undefined) {
      out.push({
        idx,
        name: presets[idx].name,
        aspect: tmpl.aspect,
        hex: tmpl.hex,
      });
    }
  }
  return out;
}

/**
 * Decodes a 126-char hex silhouette (36x14 = 504 bits) into a flat 0/1 array.
 */
export function decodeWeaponIconHex(hex: string): Uint8Array {
  const totalBits = WEAPON_ICON_W * WEAPON_ICON_H;
  const out = new Uint8Array(totalBits);
  const clean = hex.trim().toLowerCase();
  let bitIdx = 0;
  for (let i = 0; i < clean.length && bitIdx < totalBits; i++) {
    const val = parseInt(clean[i], 16);
    if (Number.isNaN(val)) continue;
    out[bitIdx++] = (val >> 3) & 1;
    if (bitIdx < totalBits) out[bitIdx++] = (val >> 2) & 1;
    if (bitIdx < totalBits) out[bitIdx++] = (val >> 1) & 1;
    if (bitIdx < totalBits) out[bitIdx++] = val & 1;
  }
  return out;
}

/**
 * Scores similarity between a captured 36x14 icon mask and a template icon
 * using both normal and horizontally mirrored orientations (IoU + aspect ratio).
 */
export function scoreWeaponIconMatch(
  sampleBits: Uint8Array,
  sampleAspect: number,
  templateBits: Uint8Array,
  templateAspect: number,
): number {
  let interN = 0;
  let unionN = 0;
  let interM = 0;
  let unionM = 0;

  for (let y = 0; y < WEAPON_ICON_H; y++) {
    const rowOff = y * WEAPON_ICON_W;
    for (let x = 0; x < WEAPON_ICON_W; x++) {
      const av = sampleBits[rowOff + x] ? 1 : 0;
      const bv = templateBits[rowOff + x] ? 1 : 0;
      const bvm = templateBits[rowOff + (WEAPON_ICON_W - 1 - x)] ? 1 : 0;
      if (av && bv) interN++;
      if (av || bv) unionN++;
      if (av && bvm) interM++;
      if (av || bvm) unionM++;
    }
  }
  const iouN = unionN > 0 ? interN / unionN : 0;
  const iouM = unionM > 0 ? interM / unionM : 0;
  const bestIou = iouN >= iouM ? iouN : iouM;
  const safeA = Math.max(0.1, sampleAspect);
  const safeB = Math.max(0.1, templateAspect);
  const aspSim = Math.min(safeA, safeB) / Math.max(safeA, safeB);
  return bestIou * 0.78 + aspSim * 0.22;
}

export function matchIconToPresetIndex(
  sampleBits: Uint8Array,
  sampleAspect: number,
  presets: Pick<MappingPreset, 'id' | 'name'>[],
  templates: WeaponIconTemplate[] = WEAPON_ICON_TEMPLATES,
): { index: number; name: string; score: number; runnerUpScore: number } | null {
  const entries = buildScreenDetectIconPayload(presets, templates);
  if (entries.length === 0) return null;

  let best: { index: number; name: string; score: number } | null = null;
  let runnerUpScore = 0;
  for (const entry of entries) {
    const tmplBits = decodeWeaponIconHex(entry.hex);
    const sc = scoreWeaponIconMatch(sampleBits, sampleAspect, tmplBits, entry.aspect);
    if (!best || sc > best.score) {
      runnerUpScore = best ? best.score : 0;
      best = { index: entry.idx, name: entry.name, score: sc };
    } else if (sc > runnerUpScore) {
      runnerUpScore = sc;
    }
  }
  if (!best) return null;
  return { ...best, runnerUpScore };
}

/**
 * Matches recognized OCR text against embedded preset aliases and names.
 * Prefers exact normalized token matches, then longest substring match,
 * then OCR lookalike skeleton match (for strings >= 4 chars).
 */
export function matchOcrTextToPresetIndex(
  ocrText: string,
  presets: Pick<MappingPreset, 'id' | 'name'>[],
): { index: number; token: string; score: number } | null {
  if (!ocrText || presets.length === 0) return null;

  const entries = buildScreenDetectAliasPayload(presets);
  const lines = ocrText
    .split(/[\r\n]+/)
    .map((line) => line.trim())
    .filter(Boolean);
  const compactAll = normalizeOcrToken(ocrText);
  const compactSkelAll = normalizeOcrSkeleton(ocrText);

  const wordTokens = new Set<string>();
  const fuzzyWords = new Set<string>();
  for (const line of lines) {
    const normLine = normalizeOcrToken(line);
    if (normLine.length >= 2) wordTokens.add(normLine);
    if (normLine.length >= 4 && normLine.length <= 16) fuzzyWords.add(normLine);
    const parts = line
      .split(/[^A-Za-z0-9-]+/)
      .map((p) => normalizeOcrToken(p))
      .filter((p) => p.length >= 2);
    for (let pi = 0; pi < parts.length; pi++) {
      const np = parts[pi];
      wordTokens.add(np);
      if (np.length >= 4 && np.length <= 16) fuzzyWords.add(np);
      // Include adjacent word pairs so multi-word HUD labels ("Desert Eagle", "Galil AR", "SG 553", "Dual Berettas") match accurately
      if (pi + 1 < parts.length) {
        const pair = np + parts[pi + 1];
        if (pair.length >= 4 && pair.length <= 16) {
          wordTokens.add(pair);
          fuzzyWords.add(pair);
        }
      }
    }
  }

  let best: { index: number; token: string; score: number } | null = null;

  const consider = (index: number, token: string, score: number) => {
    if (
      !best ||
      score > best.score ||
      (score === best.score && token.length > best.token.length)
    ) {
      best = { index, token, score };
    }
  };

  for (const entry of entries) {
    const presetNorm = normalizeOcrToken(entry.name);
    for (const tok of entry.tokens) {
      if (tok.length < 2) continue;
      const isNumericOnly = /^[0-9]+$/.test(tok);
      const isExactPreset = tok === presetNorm;
      const nameBonus = isExactPreset ? 50 : 0;
      if (wordTokens.has(tok)) {
        consider(entry.idx, tok, 1000 + nameBonus + tok.length);
        continue;
      }
      if (!isNumericOnly && tok.length >= 3 && compactAll.includes(tok)) {
        consider(entry.idx, tok, 800 + nameBonus + tok.length);
        continue;
      }
      if (!isNumericOnly && tok.length >= 4) {
        const skel = normalizeOcrSkeleton(tok);
        if (skel.length >= 4 && compactSkelAll.includes(skel)) {
          consider(entry.idx, tok, 600 + nameBonus + tok.length);
          continue;
        }
        // Tier 4: direct spelling fuzzy check (allows 1 OCR typo for 4-6 char names, 2 for 7+ char names)
        const maxDist = tok.length >= 7 ? 2 : 1;
        for (const fw of fuzzyWords) {
          if (/^[0-9]+$/.test(fw)) continue;
          if (Math.abs(fw.length - tok.length) > maxDist) continue;
          const dist = levenshteinDistance(fw, tok, maxDist);
          if (dist <= maxDist) {
            // Require >= 2/3 character match so unrelated HUD/wall words never collide
            const sc = 400 + nameBonus + tok.length - dist * 25;
            if (dist * 3 <= tok.length) {
              consider(entry.idx, tok, sc);
            }
          }
        }
      }
    }
  }

  return best;
}

export function formatRegionPercent(region: ScreenDetectRegion): string {
  const r = normalizeScreenDetectRegion(region);
  return `${Math.round(r.x * 100)}%, ${Math.round(r.y * 100)}% (${Math.round(r.w * 100)}×${Math.round(r.h * 100)}%)`;
}
