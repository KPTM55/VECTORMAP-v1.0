import React, { useEffect, useRef, useState } from 'react';
import {
  Download,
  FlipHorizontal2,
  FlipVertical2,
  Image as ImageIcon,
  Keyboard,
  Monitor,
  Plus,
  Repeat2,
  ScanSearch,
  Shuffle,
  Terminal,
  Trash2,
  Upload,
  WandSparkles,
  X,
} from 'lucide-react';
import {
  BuiltinBackgroundId,
  KeybindConfig,
  LiveTelemetry,
  MappingMode,
  MappingPreset,
  RadialWheelConfig,
  ScreenDetectRegion,
  WorkspaceMode,
} from '../types';
import { formatWheelKeyLabel } from '../lib/radialMenu';
import {
  buildScreenDetectIconPayload,
  decodeWeaponIconHex,
  DEFAULT_SCREEN_DETECT_REGION,
  normalizeScreenDetectRegion,
  SCREEN_DETECT_REGION_PRESETS,
} from '../lib/screenDetect';
import { WEAPON_ICON_H, WEAPON_ICON_W } from '../lib/weaponIcons';
import {
  DEFAULT_TAP_INTERVAL_MS,
  formatKeyLabel,
  getTotalDotDurationMs,
  MAX_AUTO_DOTS,
  MAX_DURATION_MS,
  MAX_MOVEMENT_SCALE,
  MAX_SENSITIVITY,
  MAX_TAP_HOLD_MS,
  MAX_TAP_INTERVAL_MS,
  MIN_AUTO_DOTS,
  MIN_DURATION_MS,
  MIN_MOVEMENT_SCALE,
  MIN_SENSITIVITY,
  MIN_TAP_HOLD_MS,
  MIN_TAP_INTERVAL_MS,
  normalizeTapTiming,
  roundTo,
} from '../lib/mapping';
import { BUILTIN_BACKGROUNDS } from '../lib/presets';
import { PWAInstallButton } from './PWAInstallButton';

type InspectorTab = 'map' | 'trigger' | 'backdrop';

interface InspectorPanelProps {
  preset: MappingPreset;
  presets: MappingPreset[];
  workspaceMode: WorkspaceMode;
  liveTelemetry: LiveTelemetry;
  selectedDotId: string | null;
  selectedSegmentId: string | null;
  mobileOpen: boolean;
  onCloseMobile: () => void;
  onChangeMappingMode: (mode: MappingMode) => void;
  onSelectDot: (id: string | null) => void;
  onSelectSegment: (id: string | null) => void;
  onDeleteDot: (id: string) => void;
  onUpdateSegment: (id: string, patch: { sensitivity?: number; durationMs?: number }) => void;
  onResetAllSegmentSensitivity: () => void;
  onChangeAutoDotCount: (count: number) => void;
  onShuffleDotsFromTrack: () => void;
  onToggleTrackOverlay: (show: boolean) => void;
  onSmoothDirect: () => void;
  onMirrorDirect: (axis: 'x' | 'y') => void;
  onReverseDirect: () => void;
  onUpdateTrigger: (patch: Partial<MappingPreset['trigger']>) => void;
  onUpdateBackground: (patch: Partial<MappingPreset['background']>) => void;
  onSelectBuiltinBackground: (id: BuiltinBackgroundId) => void;
  onUploadBackgroundFile: (file: File) => void;
  onSelectPreset: (id: string) => void;
  onRenamePreset: (id: string, name: string) => void;
  onCreatePreset: (name: string) => void;
  onDuplicatePreset: (id: string) => void;
  onDeletePreset: (id: string) => void;
  onExportPreset: () => void;
  onExportAllPresets: () => void;
  onExportAhkScript: () => void;
  onExportWindowsBat: () => void;
  onExportLauncherBat: () => void;
  onImportPresetText: (text: string) => void;
  onResetDefaults: () => void;
  keybinds: KeybindConfig;
  onUpdateKeybind: (action: keyof KeybindConfig, code: string) => void;
  onResetKeybinds: () => void;
  onToggleAutoTapForPreset?: (id: string, enabled: boolean) => void;
  onSetAutoTapAllPresets?: (enabled: boolean) => void;
  onCapturingKeyChange?: (capturing: boolean) => void;
  radialWheels?: RadialWheelConfig[];
  onUpdateRadialWheel?: (wheelIndex: number, patch: { name?: string; openKey?: string; presetIds?: string[] }) => void;
  onResetRadialWheels?: () => void;
  screenDetectRegion?: ScreenDetectRegion;
  onUpdateScreenDetectRegion?: (region: ScreenDetectRegion) => void;
  onResetScreenDetectRegion?: () => void;
  autoDetectEnabled?: boolean;
  onToggleAutoDetectEnabled?: (enabled: boolean) => void;
}

export const InspectorPanel: React.FC<InspectorPanelProps> = ({
  preset,
  presets,
  workspaceMode,
  liveTelemetry,
  selectedDotId,
  selectedSegmentId,
  mobileOpen,
  onCloseMobile,
  onChangeMappingMode,
  onSelectDot,
  onSelectSegment,
  onDeleteDot,
  onUpdateSegment,
  onResetAllSegmentSensitivity,
  onChangeAutoDotCount,
  onShuffleDotsFromTrack,
  onToggleTrackOverlay,
  onSmoothDirect,
  onMirrorDirect,
  onReverseDirect,
  onUpdateTrigger,
  onUpdateBackground,
  onSelectBuiltinBackground,
  onUploadBackgroundFile,
  onSelectPreset,
  onRenamePreset,
  onCreatePreset,
  onDuplicatePreset,
  onDeletePreset,
  onExportPreset,
  onExportAllPresets,
  onExportAhkScript,
  onExportWindowsBat,
  onExportLauncherBat,
  onImportPresetText,
  onResetDefaults,
  keybinds,
  onUpdateKeybind,
  onResetKeybinds,
  onToggleAutoTapForPreset,
  onSetAutoTapAllPresets,
  onCapturingKeyChange,
  radialWheels,
  onUpdateRadialWheel,
  onResetRadialWheels,
  screenDetectRegion,
  onUpdateScreenDetectRegion,
  onResetScreenDetectRegion,
  autoDetectEnabled = false,
  onToggleAutoDetectEnabled,
}) => {
  const [activeTab, setActiveTab] = useState<InspectorTab>('map');
  const [activeWheelTab, setActiveWheelTab] = useState(0);
  const [capturingTarget, setCapturingTarget] = useState<'trigger' | keyof KeybindConfig | null>(null);
  const [renameDraft, setRenameDraft] = useState(preset.name);
  const [newPresetName, setNewPresetName] = useState('');
  const [importError, setImportError] = useState<string | null>(null);
  const [confirmReset, setConfirmReset] = useState(false);
  const [detectPreviewUrl, setDetectPreviewUrl] = useState<string | null>(null);
  const [showLinkedIcons, setShowLinkedIcons] = useState(false);
  const bgFileRef = useRef<HTMLInputElement>(null);
  const importFileRef = useRef<HTMLInputElement>(null);
  const detectPreviewFileRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    setRenameDraft(preset.name);
  }, [preset.id, preset.name]);

  // Capture keybind press when remapping trigger or any global action key
  useEffect(() => {
    onCapturingKeyChange?.(capturingTarget !== null);
  }, [capturingTarget, onCapturingKeyChange]);

  useEffect(() => {
    if (!capturingTarget) return;
    const onKeyDown = (e: KeyboardEvent) => {
      e.preventDefault();
      e.stopPropagation();
      if (e.key === 'Escape' && capturingTarget !== 'exitRunner') {
        setCapturingTarget(null);
        return;
      }
      if (capturingTarget === 'trigger') {
        onUpdateTrigger({ keyCode: e.code });
      } else {
        onUpdateKeybind(capturingTarget, e.code);
      }
      setCapturingTarget(null);
    };
    window.addEventListener('keydown', onKeyDown, true);
    return () => window.removeEventListener('keydown', onKeyDown, true);
  }, [capturingTarget, onUpdateTrigger, onUpdateKeybind]);

  const [bgSize, setBgSize] = useState<{ width: number; height: number } | null>(null);
  useEffect(() => {
    const url = preset.background.imageUrl;
    if (!url) {
      setBgSize(null);
      return;
    }
    let cancelled = false;
    const img = new Image();
    img.onload = () => {
      if (!cancelled && img.naturalWidth > 0 && img.naturalHeight > 0) {
        setBgSize({ width: img.naturalWidth, height: img.naturalHeight });
      }
    };
    img.onerror = () => {
      if (!cancelled) setBgSize(null);
    };
    img.src = url;
    return () => {
      cancelled = true;
    };
  }, [preset.background.imageUrl]);

  const bgAspectLabel = (() => {
    if (!bgSize) return 'Original (no crop)';
    const gcd = (a: number, b: number): number => (b === 0 ? a : gcd(b, a % b));
    const d = gcd(bgSize.width, bgSize.height);
    const rw = Math.round(bgSize.width / d);
    const rh = Math.round(bgSize.height / d);
    const ratioStr =
      rw <= 32 && rh <= 32 ? `${rw}:${rh}` : `${(bgSize.width / bgSize.height).toFixed(2)}:1`;
    return `${ratioStr} · ${bgSize.width}×${bgSize.height}`;
  })();

  const movementScale = preset.trigger.movementScale ?? 1;
  const tapTiming = normalizeTapTiming(preset.trigger.tapIntervalMs, preset.trigger.tapHoldMs);
  const tapIntervalMs = tapTiming.intervalMs;
  const tapHoldMs = tapTiming.holdMs;
  const maxAllowedHoldMs = Math.max(MIN_TAP_HOLD_MS, Math.min(MAX_TAP_HOLD_MS, tapIntervalMs - 5));
  const autoTapEnabled = Boolean(preset.trigger.autoTapEnabled);
  const totalDurationMs =
    preset.segments.length > 0
      ? getTotalDotDurationMs(preset.segments, preset.trigger.speed)
      : preset.directSamples.length >= 2
        ? (preset.directSamples[preset.directSamples.length - 1].t -
            preset.directSamples[0].t) /
          preset.trigger.speed
        : 0;

  const handleRenameCommit = () => {
    const trimmed = renameDraft.trim();
    if (trimmed && trimmed !== preset.name) {
      onRenamePreset(preset.id, trimmed);
    } else {
      setRenameDraft(preset.name);
    }
  };

  const handleCreateSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = newPresetName.trim();
    if (!trimmed) return;
    onCreatePreset(trimmed);
    setNewPresetName('');
  };

  const handleImportFile = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        onImportPresetText(String(reader.result ?? ''));
        setImportError(null);
      } catch (err) {
        setImportError(err instanceof Error ? err.message : 'Invalid preset file.');
      }
    };
    reader.readAsText(file);
    e.target.value = '';
  };

  const panelBody = (
    <aside
      aria-label="Mapping controls"
      className="h-full w-full lg:w-[336px] shrink-0 border-l border-[#1E2532] bg-[#10141C] flex flex-col"
    >
      {/* Mobile Drawer Header */}
      <div className="lg:hidden px-4 py-3 border-b border-[#1E2532] flex items-center justify-between">
        <span className="text-sm font-semibold text-slate-100">Controls</span>
        <button
          type="button"
          onClick={onCloseMobile}
          aria-label="Close controls panel"
          className="p-1.5 rounded-lg text-slate-400 hover:text-slate-100 hover:bg-[#1A212E]"
        >
          <X className="w-4 h-4" />
        </button>
      </div>

      {/* Live Readout Section when in Live Test mode */}
      {workspaceMode === 'test' && (
        <section className="px-4 py-3.5 border-b border-[#1E2532] bg-[#0D1118]">
          <div className="flex items-center justify-between mb-2.5">
            <h2 className="text-xs font-semibold text-slate-200">Live Output</h2>
            <span
              className={`text-[11px] font-medium ${
                liveTelemetry.phase === 'holding'
                  ? 'text-sky-300'
                  : liveTelemetry.phase === 'reset'
                    ? 'text-amber-300'
                    : 'text-slate-400'
              }`}
            >
              {liveTelemetry.phase === 'holding'
                ? 'Active · Holding'
                : liveTelemetry.phase === 'reset'
                  ? 'Released · Reset'
                  : 'Ready'}
            </span>
          </div>
          <div className="space-y-1.5 font-mono text-xs tabular-nums">
            <div className="flex items-center justify-between">
              <span className="font-sans text-slate-400">Map delta</span>
              <span className="text-sky-300">
                {liveTelemetry.mapOffset.x.toFixed(1)}, {liveTelemetry.mapOffset.y.toFixed(1)} px
              </span>
            </div>
            <div className="flex items-center justify-between">
              <span className="font-sans text-slate-400">Hand delta</span>
              <span className="text-amber-300">
                {liveTelemetry.handOffset.x.toFixed(1)}, {liveTelemetry.handOffset.y.toFixed(1)} px
              </span>
            </div>
            <div className="flex items-center justify-between pt-1 border-t border-[#1D2432]">
              <span className="font-sans font-medium text-slate-200">Combined</span>
              <span className="text-slate-50 font-semibold">
                {liveTelemetry.combinedOffset.x.toFixed(1)},{' '}
                {liveTelemetry.combinedOffset.y.toFixed(1)} px
              </span>
            </div>
            {autoTapEnabled && (
              <div className="flex items-center justify-between pt-1 border-t border-[#1D2432]">
                <span className="font-sans text-slate-400">Timed clicks</span>
                <span className={liveTelemetry.tapDown ? 'text-sky-300 font-semibold' : 'text-slate-200'}>
                  {liveTelemetry.tapCount ?? 0} ({tapIntervalMs}ms) ·{' '}
                  {liveTelemetry.tapDown ? 'DOWN' : 'UP'}
                </span>
              </div>
            )}
          </div>

          <div className="mt-3">
            <div className="h-1.5 rounded-full bg-[#1C2331] overflow-hidden">
              <div
                className="h-full bg-sky-400 transition-[width] duration-75"
                style={{ width: `${Math.round(liveTelemetry.progress * 100)}%` }}
              />
            </div>
            <div className="mt-1.5 flex items-center justify-between text-[11px] text-slate-400 tabular-nums">
              <span>
                {liveTelemetry.activeSegmentIndex >= 0
                  ? `Seg ${liveTelemetry.activeSegmentIndex + 1} · ${liveTelemetry.activeSegmentSensitivity.toFixed(2)}×`
                  : `${Math.round(liveTelemetry.progress * 100)}%`}
              </span>
              <span>
                {Math.round(liveTelemetry.elapsedMs)} / {Math.round(liveTelemetry.totalDurationMs)} ms
              </span>
            </div>
          </div>
        </section>
      )}

      {/* Inspector Navigation Tabs */}
      <div
        role="tablist"
        aria-label="Inspector sections"
        className="px-3 pt-2.5 pb-2 border-b border-[#1E2532] grid grid-cols-3 gap-1"
      >
        {(
          [
            { id: 'map', label: 'Map' },
            { id: 'trigger', label: 'Trigger' },
            { id: 'backdrop', label: 'Backdrop' },
          ] as const
        ).map((tab) => (
          <button
            key={tab.id}
            role="tab"
            type="button"
            aria-selected={activeTab === tab.id}
            onClick={() => setActiveTab(tab.id)}
            className={`py-1.5 text-xs font-medium rounded-lg transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400 ${
              activeTab === tab.id
                ? 'bg-[#1D2636] text-slate-50'
                : 'text-slate-400 hover:text-slate-200 hover:bg-[#161C27]'
            }`}
          >
            {tab.label}
          </button>
        ))}
      </div>

      {/* Scrollable Inspector Body */}
      <div className="flex-1 overflow-y-auto vm-scroll px-4 py-4 space-y-5">
        {/* TAB 1: MAP */}
        {activeTab === 'map' && (
          <>
            {/* Mobile mode switcher */}
            <div className="md:hidden">
              <p className="text-[11px] font-medium text-slate-400 mb-1.5">Mapping Mode</p>
              <div className="grid grid-cols-2 gap-1 p-1 rounded-lg bg-[#0A0D12] border border-[#1E2532]">
                <button
                  type="button"
                  onClick={() => onChangeMappingMode('dots')}
                  className={`py-1.5 text-xs font-medium rounded-md ${
                    preset.mode === 'dots'
                      ? 'bg-[#1D2535] text-slate-50'
                      : 'text-slate-400'
                  }`}
                >
                  Dot Graph
                </button>
                <button
                  type="button"
                  onClick={() => onChangeMappingMode('direct')}
                  className={`py-1.5 text-xs font-medium rounded-md ${
                    preset.mode === 'direct'
                      ? 'bg-[#1D2535] text-slate-50'
                      : 'text-slate-400'
                  }`}
                >
                  Mouse Track
                </button>
              </div>
            </div>

            {/* Overall Movement Resize (scales entire movement without changing any dot!) */}
            <div className="pb-4 border-b border-[#1E2532]">
              <div className="flex items-center justify-between mb-1">
                <label
                  htmlFor="vm-movement-scale"
                  className="text-xs font-semibold text-slate-100"
                >
                  Overall Movement Size
                </label>
                <div className="flex items-center gap-2">
                  <span className="font-mono text-xs text-sky-300 tabular-nums">
                    {movementScale.toFixed(2)}×
                  </span>
                  {Math.abs(movementScale - 0.9) > 0.01 && (
                    <button
                      type="button"
                      onClick={() => onUpdateTrigger({ movementScale: 0.9 })}
                      className="text-[11px] text-slate-400 hover:text-sky-300"
                    >
                      Reset
                    </button>
                  )}
                </div>
              </div>
              <input
                id="vm-movement-scale"
                type="range"
                min={MIN_MOVEMENT_SCALE}
                max={MAX_MOVEMENT_SCALE}
                step={0.05}
                value={movementScale}
                onChange={(e) =>
                  onUpdateTrigger({ movementScale: roundTo(Number(e.target.value), 2) })
                }
                className="vm-slider"
              />
              <p className="text-[11px] text-slate-400 mt-0.5">
                Shrink or expand the full movement without moving individual dots.
              </p>
            </div>

            {/* Mouse Track & Auto-Dots section */}
            <div className="pb-4 border-b border-[#1E2532] space-y-3">
              <div className="flex items-center justify-between">
                <div>
                  <h3 className="text-xs font-semibold text-slate-100">
                    Mouse Track & Auto Dots
                  </h3>
                  <p className="text-[11px] text-slate-400 mt-0.5 tabular-nums">
                    {preset.directSamples.length} track samples
                  </p>
                </div>
                {preset.mode === 'dots' && (
                  <label className="inline-flex items-center gap-1.5 text-[11px] text-slate-300 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={preset.showTrackOverlay}
                      onChange={(e) => onToggleTrackOverlay(e.target.checked)}
                      className="h-3.5 w-3.5 rounded accent-amber-500"
                    />
                    Show track
                  </label>
                )}
              </div>

              <div>
                <div className="flex items-center justify-between mb-1">
                  <label
                    htmlFor="vm-auto-dot-count"
                    className="text-xs text-slate-300"
                  >
                    Number of Dots on Track (max {MAX_AUTO_DOTS})
                  </label>
                  <input
                    type="number"
                    min={MIN_AUTO_DOTS}
                    max={MAX_AUTO_DOTS}
                    value={preset.autoDotCount}
                    aria-label="Number of dots on track"
                    onChange={(e) => {
                      const val = Number(e.target.value);
                      if (Number.isFinite(val)) {
                        onChangeAutoDotCount(
                          Math.min(MAX_AUTO_DOTS, Math.max(MIN_AUTO_DOTS, Math.round(val))),
                        );
                      }
                    }}
                    className="w-14 rounded-md border border-[#263042] bg-[#0B0E14] px-2 py-0.5 text-right font-mono text-xs text-slate-100 tabular-nums focus:outline-none focus:border-sky-400"
                  />
                </div>
                <input
                  id="vm-auto-dot-count"
                  type="range"
                  min={MIN_AUTO_DOTS}
                  max={MAX_AUTO_DOTS}
                  step={1}
                  value={preset.autoDotCount}
                  onChange={(e) => onChangeAutoDotCount(Number(e.target.value))}
                  className="vm-slider"
                />
              </div>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  disabled={preset.directSamples.length < 2}
                  onClick={onShuffleDotsFromTrack}
                  className="flex-1 inline-flex items-center justify-center gap-1.5 rounded-lg border border-sky-500/40 bg-sky-500/10 hover:bg-sky-500/20 disabled:opacity-40 text-sky-200 text-xs font-medium py-1.5 px-3 transition-colors"
                >
                  <Shuffle className="w-3.5 h-3.5" />
                  Shuffle Random Dots
                </button>
              </div>

              {preset.mode === 'direct' && (
                <div className="grid grid-cols-2 gap-1.5 pt-1">
                  <button
                    type="button"
                    disabled={preset.directSamples.length < 3}
                    onClick={onSmoothDirect}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] disabled:opacity-40 text-slate-200 text-[11px] font-medium py-1.5 px-2.5 transition-colors"
                  >
                    <WandSparkles className="w-3.5 h-3.5 text-sky-400" />
                    Smooth
                  </button>
                  <button
                    type="button"
                    disabled={preset.directSamples.length < 2}
                    onClick={onReverseDirect}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] disabled:opacity-40 text-slate-200 text-[11px] font-medium py-1.5 px-2.5 transition-colors"
                  >
                    <Repeat2 className="w-3.5 h-3.5 text-sky-400" />
                    Reverse
                  </button>
                  <button
                    type="button"
                    disabled={preset.directSamples.length < 2}
                    onClick={() => onMirrorDirect('x')}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] disabled:opacity-40 text-slate-200 text-[11px] font-medium py-1.5 px-2.5 transition-colors"
                  >
                    <FlipHorizontal2 className="w-3.5 h-3.5 text-slate-300" />
                    Flip X
                  </button>
                  <button
                    type="button"
                    disabled={preset.directSamples.length < 2}
                    onClick={() => onMirrorDirect('y')}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] disabled:opacity-40 text-slate-200 text-[11px] font-medium py-1.5 px-2.5 transition-colors"
                  >
                    <FlipVertical2 className="w-3.5 h-3.5 text-slate-300" />
                    Flip Y
                  </button>
                </div>
              )}
            </div>

            {/* Connected Segments (always available for adjusting per-segment sensitivity!) */}
            <div className="space-y-3">
              <div className="flex items-center justify-between">
                <div>
                  <h3 className="text-xs font-semibold text-slate-100">
                    Connected Segments
                  </h3>
                  <p className="text-[11px] text-slate-400 mt-0.5 tabular-nums">
                    {preset.dots.length}/{MAX_AUTO_DOTS} dots · {preset.segments.length} links ·{' '}
                    {Math.round(totalDurationMs)} ms
                  </p>
                </div>
                {preset.segments.length > 0 && (
                  <button
                    type="button"
                    onClick={onResetAllSegmentSensitivity}
                    className="text-[11px] font-medium text-sky-400 hover:text-sky-300 transition-colors whitespace-nowrap"
                  >
                    Reset all to 1×
                  </button>
                )}
              </div>

              {preset.segments.length === 0 ? (
                <p className="text-xs text-slate-400 py-3 border-y border-[#1E2532]">
                  {preset.mode === 'direct'
                    ? 'Drag on the canvas to track your mouse and automatically place connected dots.'
                    : 'Place at least 2 dots on the canvas to adjust segment sensitivity.'}
                </p>
              ) : (
                <div className="divide-y divide-[#1C2330] border-y border-[#1E2532]">
                  {preset.segments.map((seg, i) => {
                    const isSelected = seg.id === selectedSegmentId;
                    return (
                      <div
                        key={seg.id}
                        onClick={() => {
                          onSelectSegment(seg.id);
                          onSelectDot(null);
                        }}
                        className={`py-2.5 transition-colors cursor-pointer ${
                          isSelected ? 'bg-sky-500/8 -mx-4 px-4' : ''
                        }`}
                      >
                        <div className="flex items-center justify-between mb-0.5">
                          <span
                            className={`text-xs font-medium tabular-nums ${
                              isSelected ? 'text-sky-300' : 'text-slate-200'
                            }`}
                          >
                            Dot {i + 1} → Dot {i + 2}
                          </span>
                          <span className="font-mono text-xs text-slate-100 tabular-nums">
                            {seg.sensitivity.toFixed(2)}×
                          </span>
                        </div>
                        <input
                          type="range"
                          min={MIN_SENSITIVITY}
                          max={MAX_SENSITIVITY}
                          step={0.05}
                          value={seg.sensitivity}
                          aria-label={`Sensitivity between dot ${i + 1} and dot ${i + 2}`}
                          onChange={(e) =>
                            onUpdateSegment(seg.id, {
                              sensitivity: roundTo(Number(e.target.value), 2),
                            })
                          }
                          className="vm-slider"
                        />
                        <div className="mt-0.5 flex items-center justify-between gap-3">
                          <label className="text-[11px] text-slate-400 whitespace-nowrap">
                            Duration (ms)
                          </label>
                          <input
                            type="number"
                            min={MIN_DURATION_MS}
                            max={MAX_DURATION_MS}
                            step={20}
                            value={seg.durationMs}
                            onClick={(e) => e.stopPropagation()}
                            onChange={(e) => {
                              const val = Number(e.target.value);
                              if (Number.isFinite(val)) {
                                onUpdateSegment(seg.id, {
                                  durationMs: Math.min(
                                    MAX_DURATION_MS,
                                    Math.max(MIN_DURATION_MS, Math.round(val)),
                                  ),
                                });
                              }
                            }}
                            className="w-20 rounded-md border border-[#263042] bg-[#0B0E14] px-2 py-0.5 text-right font-mono text-[11px] text-slate-100 tabular-nums focus:outline-none focus:border-sky-400"
                          />
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}

              {selectedDotId && (
                <div className="pt-1 flex items-center justify-between">
                  <span className="text-xs text-slate-300 tabular-nums">
                    Selected: Dot{' '}
                    {preset.dots.findIndex((d) => d.id === selectedDotId) + 1}
                  </span>
                  <button
                    type="button"
                    onClick={() => onDeleteDot(selectedDotId)}
                    className="inline-flex items-center gap-1 rounded-lg border border-rose-500/35 bg-rose-500/10 hover:bg-rose-500/20 text-rose-300 px-2.5 py-1 text-xs font-medium transition-colors"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                    Remove Dot
                  </button>
                </div>
              )}
            </div>

            {/* Global Axis Multipliers */}
            <div className="pt-4 border-t border-[#1E2532] space-y-3">
              <div>
                <div className="flex items-center justify-between mb-1">
                  <label
                    htmlFor="vm-sens-x"
                    className="text-xs font-medium text-slate-300"
                  >
                    Axis Sensitivity X
                  </label>
                  <span className="font-mono text-xs text-slate-100 tabular-nums">
                    {preset.trigger.sensitivityX.toFixed(2)}×
                  </span>
                </div>
                <input
                  id="vm-sens-x"
                  type="range"
                  min={0.2}
                  max={3.0}
                  step={0.05}
                  value={preset.trigger.sensitivityX}
                  onChange={(e) =>
                    onUpdateTrigger({ sensitivityX: roundTo(Number(e.target.value), 2) })
                  }
                  className="vm-slider"
                />
              </div>
              <div>
                <div className="flex items-center justify-between mb-1">
                  <label
                    htmlFor="vm-sens-y"
                    className="text-xs font-medium text-slate-300"
                  >
                    Axis Sensitivity Y
                  </label>
                  <span className="font-mono text-xs text-slate-100 tabular-nums">
                    {preset.trigger.sensitivityY.toFixed(2)}×
                  </span>
                </div>
                <input
                  id="vm-sens-y"
                  type="range"
                  min={0.2}
                  max={3.0}
                  step={0.05}
                  value={preset.trigger.sensitivityY}
                  onChange={(e) =>
                    onUpdateTrigger({ sensitivityY: roundTo(Number(e.target.value), 2) })
                  }
                  className="vm-slider"
                />
              </div>
            </div>
          </>
        )}

        {/* TAB 2: TRIGGER & PC SHORTCUTS */}
        {activeTab === 'trigger' && (
          <div className="space-y-3.5">
            <div>
              <h3 className="text-xs font-semibold text-slate-100 mb-2">
                Activation Key
              </h3>
              <button
                type="button"
                data-testid="trigger-key-button"
                onClick={() =>
                  setCapturingTarget((prev) => (prev === 'trigger' ? null : 'trigger'))
                }
                className={`w-full flex items-center justify-between rounded-lg border px-3.5 py-2 text-xs font-medium transition-colors ${
                  capturingTarget === 'trigger'
                    ? 'border-sky-400 bg-sky-500/15 text-sky-200'
                    : 'border-[#283244] bg-[#0D1118] hover:border-[#394760] text-slate-100'
                }`}
              >
                <span className="inline-flex items-center gap-2">
                  <Keyboard className="w-4 h-4 text-sky-400" />
                  {capturingTarget === 'trigger' ? 'Press any key (Esc cancels)' : 'Trigger key'}
                </span>
                <span className="font-mono text-sky-300" data-testid="trigger-key-label">
                  {capturingTarget === 'trigger' ? '...' : formatKeyLabel(preset.trigger.keyCode)}
                </span>
              </button>
              <div className="grid grid-cols-3 gap-1 mt-1.5">
                {(
                  [
                    { code: 'MouseLeft', label: 'Left Click' },
                    { code: 'MouseRight', label: 'Right Click' },
                    { code: 'MouseMiddle', label: 'Middle Click' },
                  ] as const
                ).map((btn) => {
                  const selected = preset.trigger.keyCode === btn.code;
                  return (
                    <button
                      key={btn.code}
                      type="button"
                      data-testid={`trigger-${btn.code}`}
                      onClick={() => {
                        setCapturingTarget(null);
                        onUpdateTrigger({ keyCode: btn.code });
                      }}
                      className={`rounded-md border py-1 text-[11px] font-medium transition-colors whitespace-nowrap ${
                        selected
                          ? 'border-sky-500/60 bg-sky-500/15 text-sky-200'
                          : 'border-[#222B3B] bg-[#0A0D12] text-slate-400 hover:text-slate-200 hover:border-[#34415A]'
                      }`}
                    >
                      {btn.label}
                    </button>
                  );
                })}
              </div>
              <p className="text-[11px] text-slate-400 mt-1.5 leading-relaxed">
                Defaults to <strong>Left Click</strong>. Holding it runs the map while
                accepting hand movement, and releasing resets to zero.
              </p>
            </div>

            <div className="rounded-lg border border-[#1E2532] bg-[#0D1118]/70 px-3 py-2">
              <p className="text-[11px] text-slate-300 leading-relaxed">
                <strong className="text-slate-100">Hold &amp; Release only:</strong> the map
                runs while holding your trigger and resets to zero when released.
              </p>
            </div>

            <div>
              <div className="flex items-center justify-between mb-1">
                <label
                  htmlFor="vm-speed"
                  className="text-xs font-medium text-slate-300"
                >
                  Playback Speed
                </label>
                <span className="font-mono text-xs text-slate-100 tabular-nums">
                  {preset.trigger.speed.toFixed(2)}×
                </span>
              </div>
              <input
                id="vm-speed"
                type="range"
                min={0.05}
                max={30.0}
                step={0.05}
                value={preset.trigger.speed}
                onChange={(e) =>
                  onUpdateTrigger({ speed: roundTo(Number(e.target.value), 2) })
                }
                className="vm-slider"
              />
              <div className="grid grid-cols-4 gap-1 mt-1.5">
                {[0.6, 1, 5, 30].map((val) => (
                  <button
                    key={val}
                    type="button"
                    onClick={() => onUpdateTrigger({ speed: val })}
                    className={`rounded-md border py-1 text-[10px] font-mono font-medium transition-colors ${
                      Math.abs(preset.trigger.speed - val) < 0.02
                        ? 'border-sky-400/70 bg-sky-500/20 text-sky-200'
                        : 'border-[#242D3E] bg-[#0D1118] text-slate-400 hover:text-slate-100 hover:border-[#34415A]'
                    }`}
                  >
                    {val === 0.6 ? '0.60×' : `${val}×`}
                  </button>
                ))}
              </div>
            </div>

            {/* Repeated Left Click (time-based interval) */}
            <div className="space-y-2.5 pt-2 border-t border-[#1E2532]">
              <label className="flex items-center justify-between gap-3 cursor-pointer">
                <div>
                  <span className="block text-xs font-semibold text-slate-100">
                    Repeated Left Click
                  </span>
                  <span className="block text-[11px] text-slate-400" data-testid="autotap-time-summary">
                    Every {tapIntervalMs} ms ({tapTiming.cps} clicks/sec) · Toggle: {formatKeyLabel(keybinds.toggleAutoTap)}
                  </span>
                </div>
                <input
                  type="checkbox"
                  data-testid="autotap-toggle"
                  checked={autoTapEnabled}
                  onChange={(e) =>
                    onUpdateTrigger({
                      autoTapEnabled: e.target.checked,
                      tapIntervalMs,
                      tapHoldMs,
                    })
                  }
                  className="h-4 w-4 rounded accent-sky-500 shrink-0"
                />
              </label>

              {autoTapEnabled && (
                <div className="space-y-2.5 rounded-lg border border-[#1E2532] bg-[#0D1118]/80 p-2.5">
                  <div>
                    <div className="flex items-center justify-between mb-1">
                      <label htmlFor="vm-tap-interval" className="text-[11px] text-slate-300">
                        Click interval (ms)
                      </label>
                      <input
                        type="number"
                        min={MIN_TAP_INTERVAL_MS}
                        max={MAX_TAP_INTERVAL_MS}
                        step={5}
                        value={tapIntervalMs}
                        aria-label="Click interval in milliseconds"
                        data-testid="autotap-interval-input"
                        onChange={(e) => {
                          const val = Number(e.target.value);
                          if (!Number.isFinite(val)) return;
                          const next = normalizeTapTiming(val, tapHoldMs);
                          onUpdateTrigger({
                            tapIntervalMs: next.intervalMs,
                            tapHoldMs: next.holdMs,
                          });
                        }}
                        className="w-16 rounded-md border border-[#263042] bg-[#0B0E14] px-1.5 py-0.5 text-right font-mono text-[11px] text-slate-100 tabular-nums focus:outline-none focus:border-sky-400"
                      />
                    </div>
                    <input
                      id="vm-tap-interval"
                      type="range"
                      min={MIN_TAP_INTERVAL_MS}
                      max={MAX_TAP_INTERVAL_MS}
                      step={5}
                      value={tapIntervalMs}
                      onChange={(e) => {
                        const next = normalizeTapTiming(Number(e.target.value), tapHoldMs);
                        onUpdateTrigger({
                          tapIntervalMs: next.intervalMs,
                          tapHoldMs: next.holdMs,
                        });
                      }}
                      className="vm-slider"
                    />
                    <div className="grid grid-cols-4 gap-1 mt-1.5">
                      {[50, 100, 150, 250].map((ms) => (
                        <button
                          key={ms}
                          type="button"
                          onClick={() => {
                            const next = normalizeTapTiming(ms, tapHoldMs);
                            onUpdateTrigger({
                              tapIntervalMs: next.intervalMs,
                              tapHoldMs: next.holdMs,
                            });
                          }}
                          className={`rounded-md border py-1 text-[10px] font-mono font-medium transition-colors ${
                            tapIntervalMs === ms
                              ? 'border-sky-400/70 bg-sky-500/20 text-sky-200'
                              : 'border-[#242D3E] bg-[#0D1118] text-slate-400 hover:text-slate-100 hover:border-[#34415A]'
                          }`}
                        >
                          {ms}ms
                        </button>
                      ))}
                    </div>
                  </div>

                  <div>
                    <div className="flex items-center justify-between mb-1">
                      <label htmlFor="vm-tap-hold" className="text-[11px] text-slate-300">
                        Press duration (ms)
                      </label>
                      <input
                        type="number"
                        min={MIN_TAP_HOLD_MS}
                        max={maxAllowedHoldMs}
                        step={5}
                        value={tapHoldMs}
                        aria-label="Press duration in milliseconds"
                        data-testid="autotap-hold-input"
                        onChange={(e) => {
                          const val = Number(e.target.value);
                          if (!Number.isFinite(val)) return;
                          const next = normalizeTapTiming(tapIntervalMs, val);
                          onUpdateTrigger({
                            tapIntervalMs: next.intervalMs,
                            tapHoldMs: next.holdMs,
                          });
                        }}
                        className="w-16 rounded-md border border-[#263042] bg-[#0B0E14] px-1.5 py-0.5 text-right font-mono text-[11px] text-slate-100 tabular-nums focus:outline-none focus:border-sky-400"
                      />
                    </div>
                    <input
                      id="vm-tap-hold"
                      type="range"
                      min={MIN_TAP_HOLD_MS}
                      max={maxAllowedHoldMs}
                      step={5}
                      value={tapHoldMs}
                      onChange={(e) => {
                        const next = normalizeTapTiming(tapIntervalMs, Number(e.target.value));
                        onUpdateTrigger({
                          tapIntervalMs: next.intervalMs,
                          tapHoldMs: next.holdMs,
                        });
                      }}
                      className="vm-slider"
                    />
                  </div>
                  <p className="text-[11px] text-slate-400 leading-relaxed">
                    Repeats left clicks on a fixed time interval while holding your trigger (default {DEFAULT_TAP_INTERVAL_MS} ms).
                  </p>
                </div>
              )}

              {onToggleAutoTapForPreset && presets.length > 0 && (
                <div className="rounded-lg border border-[#1E2532] bg-[#0D1118]/60 p-2.5 space-y-2">
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[11px] font-medium text-slate-300">
                      Enable for presets ({presets.filter((item) => item.trigger.autoTapEnabled).length}/{presets.length})
                    </span>
                    {onSetAutoTapAllPresets && (
                      <div className="flex items-center gap-1.5">
                        <button
                          type="button"
                          data-testid="autotap-select-all"
                          onClick={() => onSetAutoTapAllPresets(true)}
                          className="text-[10px] font-medium text-sky-400 hover:text-sky-300 transition-colors"
                        >
                          All
                        </button>
                        <span className="text-slate-600 text-[10px]">·</span>
                        <button
                          type="button"
                          data-testid="autotap-select-none"
                          onClick={() => onSetAutoTapAllPresets(false)}
                          className="text-[10px] font-medium text-slate-400 hover:text-slate-200 transition-colors"
                        >
                          None
                        </button>
                      </div>
                    )}
                  </div>
                  <div
                    className="max-h-36 overflow-y-auto vm-scroll space-y-1 pr-1"
                    data-testid="autotap-preset-list"
                  >
                    {presets.map((item) => {
                      const checked = Boolean(item.trigger.autoTapEnabled);
                      const isActive = item.id === preset.id;
                      const itemTiming = normalizeTapTiming(
                        item.trigger.tapIntervalMs,
                        item.trigger.tapHoldMs,
                      );
                      return (
                        <label
                          key={item.id}
                          className={`flex items-center justify-between gap-2 rounded-md px-2 py-1 text-[11px] cursor-pointer transition-colors ${
                            isActive
                              ? 'bg-sky-500/10 text-slate-100'
                              : 'hover:bg-[#161C27] text-slate-300'
                          }`}
                        >
                          <span className="flex items-center gap-2 min-w-0">
                            <input
                              type="checkbox"
                              checked={checked}
                              onChange={(e) => onToggleAutoTapForPreset(item.id, e.target.checked)}
                              className="h-3.5 w-3.5 rounded accent-sky-500 shrink-0"
                            />
                            <span className="truncate">{item.name}</span>
                          </span>
                          <span className="font-mono text-[10px] text-slate-500 shrink-0 tabular-nums">
                            {itemTiming.intervalMs}ms
                          </span>
                        </label>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>

            {/* Radial Wheels (7) Customization */}
            {radialWheels && radialWheels.length > 0 && onUpdateRadialWheel && (() => {
              const safeIdx = Math.min(Math.max(0, activeWheelTab), radialWheels.length - 1);
              const selectedWheel = radialWheels[safeIdx];
              const assignedSet = new Set(selectedWheel.presetIds);
              const selectedKeyLabel = formatWheelKeyLabel(selectedWheel.openKey);
              return (
                <div
                  className="space-y-2.5 pt-2 border-t border-[#1E2532]"
                  data-testid="radial-wheels-customizer"
                >
                  <div className="flex items-center justify-between gap-2">
                    <h3 className="text-xs font-semibold text-slate-100">
                      Radial Wheels ({radialWheels.length})
                    </h3>
                    {onResetRadialWheels && (
                      <button
                        type="button"
                        data-testid="radial-wheels-reset"
                        onClick={onResetRadialWheels}
                        className="text-[11px] font-medium text-sky-400 hover:text-sky-300 transition-colors"
                      >
                        Reset 7 Wheels
                      </button>
                    )}
                  </div>

                  <div className="grid grid-cols-4 gap-1">
                    {radialWheels.map((wheel, idx) => {
                      const isSelected = idx === safeIdx;
                      const kLbl = formatWheelKeyLabel(wheel.openKey);
                      return (
                        <button
                          key={wheel.id}
                          type="button"
                          data-testid={`radial-custom-tab-${idx}`}
                          onClick={() => setActiveWheelTab(idx)}
                          className={`rounded-md border px-1.5 py-1.5 text-left transition-colors min-w-0 ${
                            isSelected
                              ? 'border-sky-400/70 bg-sky-500/15 text-sky-100'
                              : 'border-[#242D3E] bg-[#0D1118] text-slate-400 hover:text-slate-200 hover:border-[#34415A]'
                          }`}
                        >
                          <div className="flex items-center justify-between gap-1 text-[9.5px] font-mono">
                            <span className="text-sky-300 font-semibold">{kLbl}</span>
                            <span className="tabular-nums opacity-75">{wheel.presetIds.length}</span>
                          </div>
                          <div className="text-[10px] font-medium truncate mt-0.5">
                            {wheel.name}
                          </div>
                        </button>
                      );
                    })}
                  </div>

                  <div className="rounded-lg border border-[#1E2532] bg-[#0D1118]/75 p-2.5 space-y-2">
                    <div className="flex items-end gap-2">
                      <div className="flex-1 min-w-0">
                        <label
                          htmlFor="vm-radial-wheel-name"
                          className="block text-[11px] text-slate-400 mb-1"
                        >
                          Wheel {safeIdx + 1} name
                        </label>
                        <input
                          id="vm-radial-wheel-name"
                          type="text"
                          maxLength={24}
                          value={selectedWheel.name}
                          data-testid="radial-wheel-name-input"
                          onChange={(e) =>
                            onUpdateRadialWheel(safeIdx, { name: e.target.value })
                          }
                          className="w-full rounded-md border border-[#263042] bg-[#0B0E14] px-2.5 py-1 text-xs text-slate-100 focus:outline-none focus:border-sky-400"
                        />
                      </div>
                      <div className="shrink-0">
                        <span className="block text-[11px] text-slate-400 mb-1">Key</span>
                        <span
                          data-testid="radial-wheel-key-badge"
                          className="inline-flex h-[28px] min-w-[42px] items-center justify-center rounded-md border border-sky-400/40 bg-sky-500/12 px-2 font-mono text-xs font-semibold text-sky-200"
                        >
                          {selectedKeyLabel}
                        </span>
                      </div>
                    </div>

                    <div className="flex items-center justify-between gap-2 pt-0.5">
                      <span className="text-[11px] font-medium text-slate-300">
                        Presets on Wheel {safeIdx + 1} ({selectedWheel.presetIds.length}/{presets.length})
                      </span>
                      <div className="flex items-center gap-1.5">
                        <button
                          type="button"
                          data-testid="radial-wheel-assign-all"
                          onClick={() =>
                            onUpdateRadialWheel(safeIdx, {
                              presetIds: presets.map((item) => item.id),
                            })
                          }
                          className="text-[10px] font-medium text-sky-400 hover:text-sky-300 transition-colors"
                        >
                          All
                        </button>
                        <span className="text-slate-600 text-[10px]">·</span>
                        <button
                          type="button"
                          data-testid="radial-wheel-clear"
                          onClick={() =>
                            onUpdateRadialWheel(safeIdx, { presetIds: [] })
                          }
                          className="text-[10px] font-medium text-slate-400 hover:text-slate-200 transition-colors"
                        >
                          Clear
                        </button>
                      </div>
                    </div>

                    <div
                      className="max-h-40 overflow-y-auto vm-scroll space-y-1 pr-1"
                      data-testid="radial-wheel-preset-list"
                    >
                      {presets.map((item) => {
                        const checked = assignedSet.has(item.id);
                        return (
                          <label
                            key={item.id}
                            className={`flex items-center justify-between gap-2 rounded-md px-2 py-1 text-[11px] cursor-pointer transition-colors ${
                              checked
                                ? 'bg-sky-500/10 text-slate-100'
                                : 'hover:bg-[#161C27] text-slate-400'
                            }`}
                          >
                            <span className="flex items-center gap-2 min-w-0">
                              <input
                                type="checkbox"
                                checked={checked}
                                onChange={(e) => {
                                  const nextIds = e.target.checked
                                    ? [...selectedWheel.presetIds, item.id]
                                    : selectedWheel.presetIds.filter((id) => id !== item.id);
                                  onUpdateRadialWheel(safeIdx, { presetIds: nextIds });
                                }}
                                className="h-3.5 w-3.5 rounded accent-sky-500 shrink-0"
                              />
                              <span className="truncate">{item.name}</span>
                            </span>
                            <span className="font-mono text-[10px] text-slate-500 shrink-0 tabular-nums">
                              {item.dots.length}d
                            </span>
                          </label>
                        );
                      })}
                    </div>
                    <p className="text-[11px] text-slate-400 leading-relaxed">
                      Hold <strong>{selectedKeyLabel}</strong> to open Wheel {safeIdx + 1} · Press <strong>1–6 / Alt</strong> or <strong>scroll</strong> to switch radials.
                    </p>
                  </div>
                </div>
              );
            })()}

            <div className="space-y-2 pt-2 border-t border-[#1E2532]">
              <label className="flex items-center justify-between gap-3 cursor-pointer">
                <span className="text-xs text-slate-200">Invert Y axis</span>
                <input
                  type="checkbox"
                  checked={preset.trigger.invertY}
                  onChange={(e) => onUpdateTrigger({ invertY: e.target.checked })}
                  className="h-4 w-4 rounded accent-sky-500"
                />
              </label>

              <label className="flex items-center justify-between gap-3 cursor-pointer">
                <span className="text-xs text-slate-200">Loop while held</span>
                <input
                  type="checkbox"
                  checked={preset.trigger.loopWhileHeld}
                  onChange={(e) =>
                    onUpdateTrigger({ loopWhileHeld: e.target.checked })
                  }
                  className="h-4 w-4 rounded accent-sky-500"
                />
              </label>

              <label className="flex items-center justify-between gap-3 cursor-pointer">
                <span className="text-xs text-slate-200">
                  Capture raw PC mouse (Pointer Lock)
                </span>
                <input
                  type="checkbox"
                  checked={preset.trigger.usePointerLock}
                  onChange={(e) =>
                    onUpdateTrigger({ usePointerLock: e.target.checked })
                  }
                  className="h-4 w-4 rounded accent-sky-500"
                />
              </label>
            </div>

            {/* Key Remap (Web & Windows .bat runner) */}
            <div className="pt-3 border-t border-[#1E2532]">
              <div className="flex items-center justify-between mb-2">
                <h3 className="text-xs font-semibold text-slate-100 flex items-center gap-1.5">
                  <Monitor className="w-3.5 h-3.5 text-sky-400" />
                  Key Remap
                </h3>
                <button
                  type="button"
                  onClick={() => {
                    setCapturingTarget(null);
                    onResetKeybinds();
                  }}
                  className="text-[11px] font-medium text-sky-400 hover:text-sky-300 transition-colors"
                >
                  Reset Keys
                </button>
              </div>
              <div className="space-y-1">
                {(
                  [
                    { key: 'toggleAppEnabled', label: 'App ON / OFF' },
                    { key: 'toggleAutoTap', label: 'Repeated clicks ON / OFF' },
                    { key: 'prevPreset', label: 'Previous preset' },
                    { key: 'nextPreset', label: 'Next preset' },
                    { key: 'toggleMode', label: 'Edit / Live Test' },
                    { key: 'resetLive', label: 'Reset crosshair' },
                    { key: 'sizeUp', label: 'Size up' },
                    { key: 'sizeDown', label: 'Size down' },
                    { key: 'speedUp', label: 'Speed up' },
                    { key: 'speedDown', label: 'Speed down' },
                    { key: 'detectPreset', label: 'Screen detect (.bat)' },
                    { key: 'autoDetectToggle', label: 'Auto-switch ON / OFF (.bat)' },
                    { key: 'openOfflineEditor', label: 'Open editor (.bat)' },
                    { key: 'exitRunner', label: 'Exit runner (.bat)' },
                  ] as { key: keyof KeybindConfig; label: string }[]
                ).map((item) => {
                  const isCapturing = capturingTarget === item.key;
                  return (
                    <button
                      key={item.key}
                      type="button"
                      data-testid={`remap-${item.key}`}
                      onClick={() =>
                        setCapturingTarget((prev) => (prev === item.key ? null : item.key))
                      }
                      className={`w-full flex items-center justify-between rounded-md border px-2.5 py-1 text-[11px] transition-colors ${
                        isCapturing
                          ? 'border-sky-400 bg-sky-500/15 text-sky-200'
                          : 'border-[#242E40] bg-[#0D1118] hover:border-[#36445C] text-slate-300'
                      }`}
                    >
                      <span>{isCapturing ? 'Press a key...' : item.label}</span>
                      <span className="font-mono text-sky-300">
                        {isCapturing ? '...' : formatKeyLabel(keybinds[item.key])}
                      </span>
                    </button>
                  );
                })}
              </div>
              <p className="text-[11px] text-slate-400 mt-2 leading-relaxed">
                Click any action above to remap its key. Custom keys also apply when you
                export <strong>VectorMap_Runner.bat</strong>.
              </p>
              <dl className="mt-3 pt-2.5 border-t border-[#1C2330] space-y-1 text-[11px]">
                <div className="flex items-center justify-between gap-2">
                  <dt className="text-slate-400">Resize overall map</dt>
                  <dd className="font-mono text-slate-300">Ctrl + Scroll</dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt className="text-slate-400">Adjust segment sens</dt>
                  <dd className="font-mono text-slate-300">Scroll on line</dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt className="text-slate-400">Zoom / Pan canvas</dt>
                  <dd className="font-mono text-slate-300">Scroll / Shift+Drag</dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt className="text-slate-400">Nudge / Delete dot</dt>
                  <dd className="font-mono text-slate-300">Arrows / Del</dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt className="text-slate-400">Radial preset wheel</dt>
                  <dd className="font-mono text-sky-300">Hold 1–6 / Alt</dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt className="text-slate-400">Calibrate detect box</dt>
                  <dd className="font-mono text-sky-300">
                    Shift + {formatKeyLabel(keybinds.detectPreset)}
                  </dd>
                </div>
              </dl>
            </div>

            {/* Key-Triggered Screen Detector (.bat) */}
            {onUpdateScreenDetectRegion && (() => {
              const curRegion = normalizeScreenDetectRegion(
                screenDetectRegion ?? DEFAULT_SCREEN_DETECT_REGION,
              );
              const detectKeyLabel = formatKeyLabel(keybinds.detectPreset);
              return (
                <div
                  className="pt-3 border-t border-[#1E2532] space-y-2.5"
                  data-testid="screen-detect-section"
                >
                  <div className="flex items-center justify-between">
                    <h3 className="text-xs font-semibold text-slate-100 flex items-center gap-1.5">
                      <ScanSearch className="w-3.5 h-3.5 text-sky-400" />
                      Screen Detect (.bat)
                    </h3>
                    {onResetScreenDetectRegion && (
                      <button
                        type="button"
                        onClick={() => {
                          setDetectPreviewUrl(null);
                          onResetScreenDetectRegion();
                        }}
                        className="text-[11px] font-medium text-sky-400 hover:text-sky-300 transition-colors"
                      >
                        Reset Box
                      </button>
                    )}
                  </div>
                  <p className="text-[11px] text-slate-400 leading-relaxed">
                    Checks automatically in the background when enabled, or instantly when you press{' '}
                    <span className="font-mono text-sky-300">{detectKeyLabel}</span>. Press{' '}
                    <span className="font-mono text-sky-300">
                      {formatKeyLabel(keybinds.autoDetectToggle)}
                    </span>{' '}
                    in-game to turn auto-switch ON/OFF, or{' '}
                    <span className="font-mono text-slate-200">Shift+{detectKeyLabel}</span>{' '}
                    to drag-select a custom region.
                  </p>

                  {onToggleAutoDetectEnabled && (
                    <button
                      type="button"
                      data-testid="toggle-auto-detect"
                      onClick={() => onToggleAutoDetectEnabled(!autoDetectEnabled)}
                      className={`w-full flex items-center justify-between rounded-md border px-2.5 py-1.5 text-[11px] transition-colors ${
                        autoDetectEnabled
                          ? 'border-emerald-500/60 bg-emerald-500/12 text-emerald-200'
                          : 'border-[#242E40] bg-[#0D1118] hover:border-[#36445C] text-slate-300'
                      }`}
                    >
                      <span className="font-medium">
                        Auto-Switch on launch
                      </span>
                      <span className="flex items-center gap-2 font-mono">
                        <span className="text-[10px] text-slate-400">
                          {formatKeyLabel(keybinds.autoDetectToggle)}
                        </span>
                        <span
                          className={
                            autoDetectEnabled ? 'text-emerald-300 font-semibold' : 'text-slate-500'
                          }
                        >
                          {autoDetectEnabled ? 'ON' : 'OFF'}
                        </span>
                      </span>
                    </button>
                  )}

                  {/* Region Preview (16:9 schematic or user-loaded screenshot) */}
                  <div className="relative w-full aspect-video rounded-md overflow-hidden border border-[#242E40] bg-[#090C12]">
                    {detectPreviewUrl ? (
                      <img
                        src={detectPreviewUrl}
                        alt="Screen detect region preview"
                        className="w-full h-full object-fill opacity-85"
                      />
                    ) : (
                      <div className="absolute inset-0">
                        {/* Subtle HUD reference lines */}
                        <div className="absolute top-[4%] left-1/2 -translate-x-1/2 w-[26%] h-[7%] rounded-sm border border-slate-700/60 bg-slate-800/30" />
                        <div className="absolute top-[6%] left-[3%] w-[12%] h-[22%] rounded-full border border-slate-700/50 bg-slate-800/20" />
                        <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-2.5 h-2.5">
                          <div className="absolute left-1/2 top-0 bottom-0 w-px -translate-x-1/2 bg-emerald-400/60" />
                          <div className="absolute top-1/2 left-0 right-0 h-px -translate-y-1/2 bg-emerald-400/60" />
                        </div>
                        <div className="absolute bottom-[5%] left-[3%] w-[16%] h-[6%] rounded-sm border border-slate-700/50 bg-slate-800/25" />
                        <div className="absolute bottom-[13%] right-[2%] w-[15%] h-[26%] flex flex-col justify-end gap-1.5 pr-1">
                          <div className="h-[22%] w-[75%] ml-auto rounded-sm bg-slate-700/35" />
                          <div className="h-[22%] w-[82%] ml-auto rounded-sm bg-slate-600/35" />
                          <div className="h-[30%] w-full rounded-sm bg-slate-200/25 border border-slate-300/35 flex items-end justify-end px-1 pb-0.5">
                            <span className="text-[7px] font-mono text-slate-200/80 leading-none">
                              HUD
                            </span>
                          </div>
                        </div>
                      </div>
                    )}
                    <div
                      data-testid="screen-detect-preview-box"
                      className="absolute border-2 border-sky-400 bg-sky-400/20 pointer-events-none"
                      style={{
                        left: `${curRegion.x * 100}%`,
                        top: `${curRegion.y * 100}%`,
                        width: `${curRegion.w * 100}%`,
                        height: `${curRegion.h * 100}%`,
                      }}
                    >
                      <span className="absolute -top-4 left-0 text-[9px] font-mono bg-[#0B0E14]/90 text-sky-300 px-1 rounded-xs whitespace-nowrap">
                        Scan
                      </span>
                    </div>
                  </div>

                  {/* Quick Region Presets */}
                  <div className="grid grid-cols-2 gap-1">
                    {SCREEN_DETECT_REGION_PRESETS.map((rp) => {
                      const isMatch =
                        Math.abs(curRegion.x - rp.region.x) < 0.01 &&
                        Math.abs(curRegion.y - rp.region.y) < 0.01 &&
                        Math.abs(curRegion.w - rp.region.w) < 0.01 &&
                        Math.abs(curRegion.h - rp.region.h) < 0.01;
                      return (
                        <button
                          key={rp.id}
                          type="button"
                          data-testid={`screen-region-${rp.id}`}
                          onClick={() => onUpdateScreenDetectRegion({ ...rp.region })}
                          className={`rounded-md border px-2 py-1 text-[11px] font-medium transition-colors ${
                            isMatch
                              ? 'border-sky-400 bg-sky-500/15 text-sky-200'
                              : 'border-[#242E40] bg-[#0D1118] text-slate-300 hover:border-[#36445C]'
                          }`}
                        >
                          {rp.label}
                        </button>
                      );
                    })}
                  </div>

                  {/* Fine-tuned % bounds */}
                  <div className="grid grid-cols-2 gap-2 text-[11px]">
                    {(
                      [
                        { field: 'x', label: 'Left %', max: Math.max(0, Math.round((1 - curRegion.w) * 100)) },
                        { field: 'y', label: 'Top %', max: Math.max(0, Math.round((1 - curRegion.h) * 100)) },
                        { field: 'w', label: 'Width %', min: 5, max: 100 },
                        { field: 'h', label: 'Height %', min: 5, max: 100 },
                      ] as { field: keyof ScreenDetectRegion; label: string; min?: number; max: number }[]
                    ).map((item) => (
                      <label key={item.field} className="space-y-1">
                        <div className="flex items-center justify-between text-slate-400">
                          <span>{item.label}</span>
                          <span className="font-mono text-slate-200">
                            {Math.round(curRegion[item.field] * 100)}%
                          </span>
                        </div>
                        <input
                          type="range"
                          min={item.min ?? 0}
                          max={item.max}
                          step={1}
                          value={Math.round(curRegion[item.field] * 100)}
                          onChange={(e) => {
                            const val = Number(e.target.value) / 100;
                            onUpdateScreenDetectRegion(
                              normalizeScreenDetectRegion({
                                ...curRegion,
                                [item.field]: val,
                              }),
                            );
                          }}
                          className="w-full accent-sky-400 cursor-pointer"
                        />
                      </label>
                    ))}
                  </div>

                  <div className="flex items-center gap-1.5">
                    <input
                      ref={detectPreviewFileRef}
                      type="file"
                      accept="image/*"
                      className="hidden"
                      onChange={(e) => {
                        const file = e.target.files?.[0];
                        if (!file) return;
                        const reader = new FileReader();
                        reader.onload = () => {
                          if (typeof reader.result === 'string') {
                            setDetectPreviewUrl(reader.result);
                          }
                        };
                        reader.readAsDataURL(file);
                        e.target.value = '';
                      }}
                    />
                    <button
                      type="button"
                      onClick={() => detectPreviewFileRef.current?.click()}
                      className="flex-1 flex items-center justify-center gap-1.5 rounded-md border border-[#242E40] bg-[#0D1118] hover:border-[#36445C] px-2 py-1 text-[11px] text-slate-300 transition-colors"
                    >
                      <ImageIcon className="w-3 h-3 text-sky-400" />
                      {detectPreviewUrl ? 'Change Screenshot' : 'Preview on Screenshot'}
                    </button>
                    {detectPreviewUrl && (
                      <button
                        type="button"
                        onClick={() => setDetectPreviewUrl(null)}
                        className="rounded-md border border-[#242E40] bg-[#0D1118] hover:border-[#36445C] px-2 py-1 text-[11px] text-slate-400 hover:text-slate-200 transition-colors"
                        title="Clear screenshot preview"
                      >
                        Clear
                      </button>
                    )}
                  </div>

                  {/* Linked 22 CS2 weapon silhouettes */}
                  {(() => {
                    const linkedIcons = buildScreenDetectIconPayload(presets);
                    return (
                      <div className="pt-2 border-t border-[#1C2330]">
                        <button
                          type="button"
                          data-testid="toggle-linked-icons"
                          onClick={() => setShowLinkedIcons((v) => !v)}
                          className="w-full flex items-center justify-between text-[11px] text-slate-300 hover:text-sky-300 transition-colors py-0.5"
                        >
                          <span>Linked weapon icons ({linkedIcons.length})</span>
                          <span className="font-mono text-sky-400">
                            {showLinkedIcons ? 'Hide' : 'Show'}
                          </span>
                        </button>
                        {showLinkedIcons && (
                          <div
                            data-testid="linked-weapon-icons-grid"
                            className="mt-2 grid grid-cols-2 gap-1 max-h-56 overflow-y-auto pr-0.5"
                          >
                            {linkedIcons.map((entry) => {
                              const p = presets[entry.idx];
                              if (!p) return null;
                              const isActive = p.id === preset.id;
                              const bits = decodeWeaponIconHex(entry.hex);
                              const pathParts: string[] = [];
                              for (let y = 0; y < WEAPON_ICON_H; y++) {
                                const ro = y * WEAPON_ICON_W;
                                let x = 0;
                                while (x < WEAPON_ICON_W) {
                                  if (bits[ro + x]) {
                                    const start = x;
                                    while (x < WEAPON_ICON_W && bits[ro + x]) x++;
                                    pathParts.push(`M${start},${y}h${x - start}v1h-${x - start}z`);
                                  } else {
                                    x++;
                                  }
                                }
                              }
                              return (
                                <button
                                  key={`${p.id}-${entry.idx}`}
                                  type="button"
                                  onClick={() => onSelectPreset(p.id)}
                                  className={`flex flex-col items-center gap-1 rounded-md border px-1.5 py-1.5 transition-colors ${
                                    isActive
                                      ? 'border-sky-400 bg-sky-500/15 text-sky-200'
                                      : 'border-[#242E40] bg-[#0D1118] text-slate-300 hover:border-[#36445C]'
                                  }`}
                                  title={`Select ${entry.name} preset`}
                                >
                                  <svg
                                    viewBox={`0 0 ${WEAPON_ICON_W} ${WEAPON_ICON_H}`}
                                    className="w-full h-5"
                                    preserveAspectRatio="xMidYMid meet"
                                  >
                                    <path
                                      d={pathParts.join('')}
                                      fill={isActive ? '#7dd3fc' : '#e2e8f0'}
                                    />
                                  </svg>
                                  <span className="text-[10px] font-medium leading-none truncate max-w-full">
                                    {entry.name}
                                  </span>
                                </button>
                              );
                            })}
                          </div>
                        )}
                      </div>
                    );
                  })()}
                </div>
              );
            })()}
          </div>
        )}

        {/* TAB 3: BACKDROP, PRESETS & PC EXPORT */}
        {activeTab === 'backdrop' && (
          <div className="space-y-5">
            <div className="space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-xs font-semibold text-slate-100">
                  Background Image
                </h3>
                {preset.background.imageUrl && (
                  <button
                    type="button"
                    onClick={() => onSelectBuiltinBackground('none')}
                    className="text-[11px] text-slate-400 hover:text-rose-300 transition-colors"
                  >
                    Remove
                  </button>
                )}
              </div>

              <div className="grid grid-cols-3 gap-1.5">
                {(['none', 'reticle', 'deskmat'] as BuiltinBackgroundId[]).map((id) => {
                  const bg = BUILTIN_BACKGROUNDS[id];
                  const active = preset.background.sourceType === id;
                  return (
                    <button
                      key={id}
                      type="button"
                      onClick={() => onSelectBuiltinBackground(id)}
                      className={`rounded-lg border p-1.5 text-center transition-colors ${
                        active
                          ? 'border-sky-400 bg-sky-500/12 text-slate-50'
                          : 'border-[#242D3E] bg-[#0D1118] text-slate-400 hover:text-slate-200 hover:border-[#34415A]'
                      }`}
                    >
                      <span className="block h-9 w-full rounded overflow-hidden bg-[#0B0E14] mb-1">
                        {bg.url ? (
                          <img
                            src={bg.url}
                            alt={bg.label}
                            referrerPolicy="no-referrer"
                            className="w-full h-full object-contain"
                          />
                        ) : (
                          <span className="w-full h-full flex items-center justify-center text-slate-500">
                            <ImageIcon className="w-3.5 h-3.5" />
                          </span>
                        )}
                      </span>
                      <span className="block text-[10px] font-medium truncate">
                        {bg.label.split(' ')[0]}
                      </span>
                    </button>
                  );
                })}
              </div>

              <input
                ref={bgFileRef}
                type="file"
                accept="image/*"
                className="hidden"
                onChange={(e) => {
                  const file = e.target.files?.[0];
                  if (file) onUploadBackgroundFile(file);
                  e.target.value = '';
                }}
              />
              <div className="flex items-center gap-1.5">
                <button
                  type="button"
                  data-testid="backdrop-upload-button"
                  onClick={() => bgFileRef.current?.click()}
                  className="flex-1 min-w-0 inline-flex items-center justify-center gap-2 rounded-lg border border-dashed border-[#34415A] bg-[#0D1118] hover:border-sky-400 hover:bg-sky-500/5 text-slate-200 text-xs font-medium py-2.5 px-3 transition-colors"
                >
                  <Upload className="w-3.5 h-3.5 text-sky-400 shrink-0" />
                  <span className="truncate">
                    {preset.background.sourceType === 'custom' && preset.background.imageName
                      ? preset.background.imageName
                      : 'Add background image'}
                  </span>
                </button>
                {preset.background.sourceType === 'custom' && preset.background.imageUrl && (
                  <button
                    type="button"
                    data-testid="backdrop-remove-button"
                    onClick={() => onSelectBuiltinBackground('none')}
                    title="Remove background image"
                    className="shrink-0 inline-flex items-center justify-center rounded-lg border border-[#283244] bg-[#0D1118] hover:border-rose-500/50 hover:text-rose-300 text-slate-400 p-2.5 transition-colors"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                )}
              </div>

              {preset.background.imageUrl && (
                <div className="space-y-2.5 pt-2 border-t border-[#1C2330]">
                  <div className="flex items-center justify-between">
                    <span className="text-[11px] font-semibold text-slate-200">
                      Adjust Image
                    </span>
                    <button
                      type="button"
                      data-testid="backdrop-reset-adjust"
                      onClick={() =>
                        onUpdateBackground({
                          offsetX: 0,
                          offsetY: 0,
                          rotation: 0,
                          scale: 1,
                          opacity: 0.55,
                          brightness: 1,
                          contrast: 1,
                          fit: 'contain',
                        })
                      }
                      className="text-[11px] font-medium text-sky-400 hover:text-sky-300 transition-colors"
                    >
                      Reset Adjust
                    </button>
                  </div>

                  <div>
                    <div className="flex items-center justify-between mb-1">
                      <label htmlFor="vm-bg-opacity" className="text-[11px] text-slate-300">
                        Opacity
                      </label>
                      <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                        {Math.round(preset.background.opacity * 100)}%
                      </span>
                    </div>
                    <input
                      id="vm-bg-opacity"
                      type="range"
                      min={0.05}
                      max={1}
                      step={0.05}
                      value={preset.background.opacity}
                      onChange={(e) =>
                        onUpdateBackground({ opacity: Number(e.target.value) })
                      }
                      className="vm-slider"
                    />
                  </div>

                  <div>
                    <div className="flex items-center justify-between mb-1">
                      <label htmlFor="vm-bg-scale" className="text-[11px] text-slate-300">
                        Zoom
                      </label>
                      <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                        {preset.background.scale.toFixed(2)}×
                      </span>
                    </div>
                    <input
                      id="vm-bg-scale"
                      type="range"
                      min={0.25}
                      max={4.0}
                      step={0.05}
                      value={preset.background.scale}
                      onChange={(e) =>
                        onUpdateBackground({ scale: roundTo(Number(e.target.value), 2) })
                      }
                      className="vm-slider"
                    />
                  </div>

                  <div className="grid grid-cols-2 gap-2">
                    <div>
                      <div className="flex items-center justify-between mb-1">
                        <label htmlFor="vm-bg-x" className="text-[11px] text-slate-300">
                          Pos X
                        </label>
                        <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                          {preset.background.offsetX ?? 0}px
                        </span>
                      </div>
                      <input
                        id="vm-bg-x"
                        type="range"
                        min={-500}
                        max={500}
                        step={1}
                        value={preset.background.offsetX ?? 0}
                        onChange={(e) =>
                          onUpdateBackground({ offsetX: Number(e.target.value) })
                        }
                        className="vm-slider"
                      />
                    </div>
                    <div>
                      <div className="flex items-center justify-between mb-1">
                        <label htmlFor="vm-bg-y" className="text-[11px] text-slate-300">
                          Pos Y
                        </label>
                        <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                          {preset.background.offsetY ?? 0}px
                        </span>
                      </div>
                      <input
                        id="vm-bg-y"
                        type="range"
                        min={-500}
                        max={500}
                        step={1}
                        value={preset.background.offsetY ?? 0}
                        onChange={(e) =>
                          onUpdateBackground({ offsetY: Number(e.target.value) })
                        }
                        className="vm-slider"
                      />
                    </div>
                  </div>

                  <div>
                    <div className="flex items-center justify-between mb-1">
                      <label htmlFor="vm-bg-rotation" className="text-[11px] text-slate-300">
                        Rotation
                      </label>
                      <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                        {preset.background.rotation ?? 0}°
                      </span>
                    </div>
                    <input
                      id="vm-bg-rotation"
                      type="range"
                      min={-180}
                      max={180}
                      step={1}
                      value={preset.background.rotation ?? 0}
                      onChange={(e) =>
                        onUpdateBackground({ rotation: Number(e.target.value) })
                      }
                      className="vm-slider"
                    />
                  </div>

                  <div className="grid grid-cols-2 gap-2">
                    <div>
                      <div className="flex items-center justify-between mb-1">
                        <label htmlFor="vm-bg-brightness" className="text-[11px] text-slate-300">
                          Bright
                        </label>
                        <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                          {Math.round((preset.background.brightness ?? 1) * 100)}%
                        </span>
                      </div>
                      <input
                        id="vm-bg-brightness"
                        type="range"
                        min={0.25}
                        max={2}
                        step={0.05}
                        value={preset.background.brightness ?? 1}
                        onChange={(e) =>
                          onUpdateBackground({ brightness: roundTo(Number(e.target.value), 2) })
                        }
                        className="vm-slider"
                      />
                    </div>
                    <div>
                      <div className="flex items-center justify-between mb-1">
                        <label htmlFor="vm-bg-contrast" className="text-[11px] text-slate-300">
                          Contrast
                        </label>
                        <span className="font-mono text-[11px] text-slate-100 tabular-nums">
                          {Math.round((preset.background.contrast ?? 1) * 100)}%
                        </span>
                      </div>
                      <input
                        id="vm-bg-contrast"
                        type="range"
                        min={0.25}
                        max={2}
                        step={0.05}
                        value={preset.background.contrast ?? 1}
                        onChange={(e) =>
                          onUpdateBackground({ contrast: roundTo(Number(e.target.value), 2) })
                        }
                        className="vm-slider"
                      />
                    </div>
                  </div>

                  <div
                    data-testid="backdrop-aspect-info"
                    className="flex items-center justify-between gap-2 px-2.5 py-1.5 rounded-lg bg-[#0A0D12] border border-[#1E2532] text-[11px]"
                  >
                    <span className="text-slate-400">Aspect ratio</span>
                    <span className="font-mono text-slate-200 tabular-nums truncate">
                      {bgAspectLabel}
                    </span>
                  </div>
                </div>
              )}
            </div>

            {/* Active Preset Settings & Manager */}
            <div className="pt-4 border-t border-[#1E2532] space-y-3">
              <h3 className="text-xs font-semibold text-slate-100">
                Active Preset
              </h3>
              <div className="flex items-center gap-2">
                <input
                  type="text"
                  value={renameDraft}
                  onChange={(e) => setRenameDraft(e.target.value)}
                  onBlur={handleRenameCommit}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') handleRenameCommit();
                  }}
                  aria-label="Rename active preset"
                  maxLength={36}
                  className="flex-1 min-w-0 rounded-lg border border-[#283244] bg-[#0D1118] px-3 py-1.5 text-xs text-slate-100 focus:outline-none focus:border-sky-400"
                />
                <button
                  type="button"
                  onClick={() => onDuplicatePreset(preset.id)}
                  title="Duplicate preset"
                  className="rounded-lg border border-[#283244] bg-[#161C27] hover:bg-[#1F2736] text-slate-200 px-2.5 py-1.5 text-xs font-medium whitespace-nowrap"
                >
                  Copy
                </button>
              </div>

              <div className="divide-y divide-[#1C2330] border-y border-[#1E2532] max-h-40 overflow-y-auto vm-scroll">
                {presets.map((p) => {
                  const isActive = p.id === preset.id;
                  return (
                    <div
                      key={p.id}
                      className={`flex items-center justify-between py-2 ${
                        isActive ? 'text-sky-300' : 'text-slate-300'
                      }`}
                    >
                      <button
                        type="button"
                        onClick={() => onSelectPreset(p.id)}
                        className="flex-1 min-w-0 text-left text-xs font-medium truncate hover:text-slate-50"
                      >
                        {p.name}
                      </button>
                      <button
                        type="button"
                        disabled={presets.length <= 1}
                        onClick={() => onDeletePreset(p.id)}
                        aria-label={`Delete ${p.name}`}
                        className="ml-2 p-1 rounded text-slate-500 hover:text-rose-400 disabled:opacity-30"
                      >
                        <Trash2 className="w-3 h-3" />
                      </button>
                    </div>
                  );
                })}
              </div>

              <form onSubmit={handleCreateSubmit} className="flex items-center gap-2">
                <input
                  type="text"
                  value={newPresetName}
                  onChange={(e) => setNewPresetName(e.target.value)}
                  placeholder="Create preset..."
                  aria-label="Create new preset name"
                  maxLength={36}
                  className="flex-1 min-w-0 rounded-lg border border-[#283244] bg-[#0D1118] px-3 py-1.5 text-xs text-slate-100 placeholder:text-slate-500 focus:outline-none focus:border-sky-400"
                />
                <button
                  type="submit"
                  disabled={!newPresetName.trim()}
                  className="inline-flex items-center gap-1 rounded-lg bg-sky-500 hover:bg-sky-400 disabled:bg-[#222B3B] disabled:text-slate-500 text-[#071018] text-xs font-semibold px-3 py-1.5 whitespace-nowrap shrink-0"
                >
                  <Plus className="w-3.5 h-3.5" />
                  New
                </button>
              </form>

              <div className="space-y-2 pt-2 border-t border-[#1E2532]">
                <div className="flex items-center justify-between">
                  <h4 className="text-xs font-semibold text-slate-100">
                    Windows PC (.bat)
                  </h4>
                  <span className="text-[10px] text-slate-400">Zero install</span>
                </div>
                <button
                  type="button"
                  onClick={onExportWindowsBat}
                  className="w-full inline-flex items-center justify-center gap-1.5 rounded-lg bg-sky-500 hover:bg-sky-400 text-[#071018] text-xs font-semibold py-2 px-3 transition-colors"
                >
                  <Terminal className="w-3.5 h-3.5" />
                  Download Windows Runner (.bat)
                </button>
                <div className="grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={onExportLauncherBat}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-sky-500/40 bg-sky-500/10 hover:bg-sky-500/20 text-sky-200 text-xs font-medium py-1.5 px-2.5 transition-colors whitespace-nowrap"
                  >
                    <Monitor className="w-3.5 h-3.5 shrink-0" />
                    Launcher (.bat)
                  </button>
                  <button
                    type="button"
                    onClick={onExportAhkScript}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] text-slate-200 text-xs font-medium py-1.5 px-2.5 transition-colors whitespace-nowrap"
                  >
                    <Download className="w-3.5 h-3.5 text-slate-400 shrink-0" />
                    Script (.ahk)
                  </button>
                </div>
                <p className="text-[11px] text-slate-400 leading-relaxed">
                  Double-click the Runner on Windows 10/11 to use all presets with no
                  compilation or AutoHotkey required.
                </p>
                <PWAInstallButton
                  variant="panel"
                  onExportWindowsBat={onExportWindowsBat}
                  onExportLauncherBat={onExportLauncherBat}
                />
                <div className="grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={onExportPreset}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] text-slate-200 text-xs font-medium py-1.5 px-2.5"
                  >
                    <Download className="w-3.5 h-3.5 text-slate-400" />
                    Export Preset
                  </button>
                  <button
                    type="button"
                    onClick={onExportAllPresets}
                    className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] text-slate-200 text-xs font-medium py-1.5 px-2.5"
                  >
                    <Download className="w-3.5 h-3.5 text-slate-400" />
                    Backup All
                  </button>
                </div>
                <input
                  ref={importFileRef}
                  type="file"
                  accept="application/json,.json"
                  className="hidden"
                  onChange={handleImportFile}
                />
                <button
                  type="button"
                  onClick={() => importFileRef.current?.click()}
                  className="w-full inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#273144] bg-[#161C27] hover:bg-[#1E2736] text-slate-200 text-xs font-medium py-1.5 px-2.5"
                >
                  <Upload className="w-3.5 h-3.5 text-slate-400" />
                  Import Preset / Backup JSON
                </button>

                <div className="pt-2 border-t border-[#1E2532]">
                  {confirmReset ? (
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => {
                          onResetDefaults();
                          setConfirmReset(false);
                        }}
                        className="flex-1 rounded-lg bg-rose-600 hover:bg-rose-500 text-white text-xs font-medium py-1.5 px-2.5"
                      >
                        Confirm Reset
                      </button>
                      <button
                        type="button"
                        onClick={() => setConfirmReset(false)}
                        className="flex-1 rounded-lg border border-[#273144] bg-[#161C27] text-slate-300 text-xs font-medium py-1.5 px-2.5"
                      >
                        Cancel
                      </button>
                    </div>
                  ) : (
                    <button
                      type="button"
                      onClick={() => setConfirmReset(true)}
                      className="w-full text-[11px] text-slate-400 hover:text-rose-300 py-1 transition-colors"
                    >
                      Restore default presets
                    </button>
                  )}
                </div>
              </div>
              {importError && (
                <p role="alert" className="text-[11px] text-rose-400">
                  {importError}
                </p>
              )}
            </div>
          </div>
        )}
      </div>
    </aside>
  );

  return (
    <>
      <div className="hidden lg:block h-full shrink-0">{panelBody}</div>

      {mobileOpen && (
        <div className="lg:hidden fixed inset-0 z-40 flex justify-end">
          <div
            aria-hidden="true"
            onClick={onCloseMobile}
            className="absolute inset-0 bg-black/60 backdrop-blur-[1px]"
          />
          <div className="relative z-10 h-full w-[310px] max-w-[92vw] shadow-2xl">
            {panelBody}
          </div>
        </div>
      )}
    </>
  );
};
