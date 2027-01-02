import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ActionToast,
  BuiltinBackgroundId,
  DirectSample,
  KeybindConfig,
  LiveTelemetry,
  MappingMode,
  MappingPreset,
  Point2D,
  PresetsStoreState,
  RadialWheelConfig,
  ScreenDetectRegion,
  WorkspaceMode,
} from './types';
import {
  clamp,
  combineOffsets,
  DEFAULT_KEYBINDS,
  DEFAULT_SEGMENT_SENSITIVITY,
  evaluatePresetAt,
  formatKeyLabel,
  generateAutoHotkeyScript,
  generateLauncherBatScript,
  generateWindowsBatScript,
  getTimedClickState,
  makeId,
  MAX_AUTO_DOTS,
  MIN_AUTO_DOTS,
  MAX_MOVEMENT_SCALE,
  MIN_MOVEMENT_SCALE,
  mirrorDirectSamples,
  normalizeDirectSamples,
  reverseDirectSamples,
  roundTo,
  sampleRandomDotsFromTrack,
  smoothDirectSamples,
  syncSegmentsWithDots,
} from './lib/mapping';
import {
  BUILTIN_BACKGROUNDS,
  createBlankPreset,
  duplicatePreset,
  getDefaultPresets,
  getNextPresetId,
  loadPresetsState,
  parseImportedPresets,
  savePresetsState,
  serializeAllPresets,
  serializePreset,
} from './lib/presets';
import { TopBar } from './components/TopBar';
import { PresetPopover } from './components/PresetPopover';
import { MappingCanvas } from './components/MappingCanvas';
import { InspectorPanel } from './components/InspectorPanel';
import { OfflineIndicator } from './components/OfflineIndicator';
import { ActionHudToast } from './components/ActionHudToast';
import { RadialPresetMenu } from './components/RadialPresetMenu';
import {
  addPreset,
  createDefaultRadialWheels,
  normalizeRadialWheels,
  removePreset,
} from './lib/radialMenu';
import {
  DEFAULT_SCREEN_DETECT_REGION,
  normalizeScreenDetectRegion,
} from './lib/screenDetect';

const IDLE_TELEMETRY: LiveTelemetry = {
  active: false,
  phase: 'idle',
  mapOffset: { x: 0, y: 0 },
  handOffset: { x: 0, y: 0 },
  combinedOffset: { x: 0, y: 0 },
  progress: 0,
  activeSegmentIndex: -1,
  activeSegmentSensitivity: 1,
  elapsedMs: 0,
  totalDurationMs: 0,
  pointerLocked: false,
  triggerSource: 'none',
  tapCount: 0,
  tapDown: false,
};

export default function App() {
  const [store, setStore] = useState<PresetsStoreState>(() => loadPresetsState());
  const [workspaceMode, setWorkspaceMode] = useState<WorkspaceMode>('edit');
  const [presetMenuOpen, setPresetMenuOpen] = useState(false);
  const [mobileInspectorOpen, setMobileInspectorOpen] = useState(false);
  const [selectedDotId, setSelectedDotId] = useState<string | null>(null);
  const [selectedSegmentId, setSelectedSegmentId] = useState<string | null>(null);
  const [showEffectiveGhost, setShowEffectiveGhost] = useState(true);
  const [appEnabled, setAppEnabled] = useState(true);
  const [liveTelemetry, setLiveTelemetry] = useState<LiveTelemetry>(IDLE_TELEMETRY);
  const [actionToast, setActionToast] = useState<ActionToast | null>(null);
  const [radialOpen, setRadialOpen] = useState(false);
  const [radialWheelIndex, setRadialWheelIndex] = useState(0);
  const [radialHoveredIndex, setRadialHoveredIndex] = useState<number | null>(null);
  const [radialAimVector, setRadialAimVector] = useState<{ x: number; y: number }>({ x: 0, y: 0 });

  const keybinds: KeybindConfig = {
    ...DEFAULT_KEYBINDS,
    ...(store.keybinds ?? {}),
  };

  const radialWheels = useMemo(
    () => normalizeRadialWheels(store.radialWheels, store.presets),
    [store.radialWheels, store.presets],
  );

  const screenDetectRegion = useMemo(
    () => normalizeScreenDetectRegion(store.screenDetectRegion),
    [store.screenDetectRegion],
  );
  const autoDetectEnabled = Boolean(store.autoDetectEnabled);

  const activePreset =
    store.presets.find((p) => p.id === store.activePresetId) ?? store.presets[0];
  const activeIndex = Math.max(
    0,
    store.presets.findIndex((p) => p.id === activePreset.id),
  );

  // Refs for smooth, low-latency live hold execution
  const activePresetRef = useRef<MappingPreset>(activePreset);
  const storeRef = useRef<PresetsStoreState>(store);
  const radialWheelsRef = useRef<RadialWheelConfig[]>(radialWheels);
  const screenDetectRegionRef = useRef<ScreenDetectRegion>(screenDetectRegion);
  const autoDetectEnabledRef = useRef<boolean>(autoDetectEnabled);
  const keybindsRef = useRef<KeybindConfig>(keybinds);
  const appEnabledRef = useRef<boolean>(appEnabled);
  const capturingKeyRef = useRef<boolean>(false);
  const radialOpenRef = useRef<boolean>(false);
  const radialWheelIndexRef = useRef<number>(0);
  const radialTriggerKeyRef = useRef<string | null>(null);
  const radialHoveredRef = useRef<number | null>(null);
  const pixelScaleRef = useRef<number>(226.464);
  const holdActiveRef = useRef<boolean>(false);
  const holdStartRef = useRef<number>(0);
  const lastCycleRef = useRef<number>(0);
  const triggerSourceRef = useRef<'none' | 'mouse' | 'key' | 'toggle'>('none');
  const handOffsetRef = useRef<Point2D>({ x: 0, y: 0 });
  const lastPointerRef = useRef<Point2D | null>(null);
  const pointerLockedRef = useRef<boolean>(false);
  const resetFlashTimerRef = useRef<number | null>(null);
  const toastTimerRef = useRef<number | null>(null);
  const toastSeqRef = useRef<number>(0);
  const rafRef = useRef<number | null>(null);
  const offlineEditorB64Ref = useRef<string | null>(null);

  useEffect(() => {
    radialOpenRef.current = radialOpen;
  }, [radialOpen]);

  useEffect(() => {
    radialWheelIndexRef.current = radialWheelIndex;
  }, [radialWheelIndex]);

  useEffect(() => {
    radialWheelsRef.current = radialWheels;
  }, [radialWheels]);

  useEffect(() => {
    radialHoveredRef.current = radialHoveredIndex;
  }, [radialHoveredIndex]);

  useEffect(() => {
    activePresetRef.current = activePreset;
  }, [activePreset]);

  useEffect(() => {
    storeRef.current = store;
  }, [store]);

  useEffect(() => {
    keybindsRef.current = keybinds;
    screenDetectRegionRef.current = screenDetectRegion;
    autoDetectEnabledRef.current = autoDetectEnabled;
  }, [keybinds, screenDetectRegion, autoDetectEnabled]);

  useEffect(() => {
    appEnabledRef.current = appEnabled;
  }, [appEnabled]);

  const notifyAction = useCallback(
    (message: string, tone: ActionToast['tone'] = 'info') => {
      if (toastTimerRef.current !== null) {
        window.clearTimeout(toastTimerRef.current);
      }
      toastSeqRef.current += 1;
      setActionToast({ id: toastSeqRef.current, message, tone });
      toastTimerRef.current = window.setTimeout(() => {
        setActionToast(null);
        toastTimerRef.current = null;
      }, 2600);
    },
    [],
  );

  useEffect(() => {
    return () => {
      if (toastTimerRef.current !== null) {
        window.clearTimeout(toastTimerRef.current);
      }
    };
  }, []);

  // Persist presets to localStorage
  useEffect(() => {
    savePresetsState(store);
  }, [store]);

  const updateActivePreset = useCallback(
    (updater: (preset: MappingPreset) => MappingPreset) => {
      setStore((prev) => ({
        ...prev,
        presets: prev.presets.map((p) =>
          p.id === prev.activePresetId
            ? { ...updater(p), updatedAt: Date.now() }
            : p,
        ),
      }));
    },
    [],
  );

  const releaseHoldAndReset = useCallback(() => {
    const wasActive = holdActiveRef.current;
    holdActiveRef.current = false;
    triggerSourceRef.current = 'none';
    handOffsetRef.current = { x: 0, y: 0 };
    lastPointerRef.current = null;

    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }

    if (document.pointerLockElement) {
      try {
        document.exitPointerLock();
      } catch {
        // Ignore
      }
    }

    if (resetFlashTimerRef.current !== null) {
      window.clearTimeout(resetFlashTimerRef.current);
      resetFlashTimerRef.current = null;
    }

    if (wasActive) {
      lastCycleRef.current = 0;
      setLiveTelemetry({
        ...IDLE_TELEMETRY,
        phase: 'reset',
      });
      notifyAction('Stopped & Reset', 'warn');
      resetFlashTimerRef.current = window.setTimeout(() => {
        setLiveTelemetry((curr) => (curr.active ? curr : IDLE_TELEMETRY));
      }, 900);
    } else {
      setLiveTelemetry(IDLE_TELEMETRY);
    }
  }, [notifyAction]);

  const startHold = useCallback(
    (source: 'mouse' | 'key' | 'toggle', lockTarget?: HTMLElement | null) => {
      if (!appEnabledRef.current) {
        notifyAction('App Functioning is OFF (Paused)', 'warn');
        return;
      }
      if (resetFlashTimerRef.current !== null) {
        window.clearTimeout(resetFlashTimerRef.current);
        resetFlashTimerRef.current = null;
      }

      if (!holdActiveRef.current) {
        holdActiveRef.current = true;
        holdStartRef.current = performance.now();
        lastCycleRef.current = 0;
        triggerSourceRef.current = source;
        handOffsetRef.current = { x: 0, y: 0 };
        notifyAction(
          source === 'toggle'
            ? `Toggle: ON · ${activePresetRef.current.name}`
            : `Active · ${activePresetRef.current.name}`,
          'active',
        );
      }

      if (activePresetRef.current.trigger.usePointerLock && lockTarget) {
        try {
          if (lockTarget.requestPointerLock) {
            const result = lockTarget.requestPointerLock() as unknown as Promise<void> | undefined;
            if (result && typeof result.catch === 'function') {
              result.catch(() => {
                // Gracefully stay in relative delta mode when pointer lock is unavailable
              });
            }
          }
        } catch {
          // Ignore pointer lock rejection
        }
      }

      if (rafRef.current === null) {
        const tick = (now: number) => {
          if (!holdActiveRef.current) {
            rafRef.current = null;
            return;
          }
          const elapsedMs = now - holdStartRef.current;
          const evaluation = evaluatePresetAt(
            activePresetRef.current,
            elapsedMs,
            pixelScaleRef.current,
          );
          if (
            activePresetRef.current.trigger.loopWhileHeld &&
            evaluation.totalDurationMs > 0
          ) {
            const cycle = Math.floor(elapsedMs / evaluation.totalDurationMs);
            if (cycle > lastCycleRef.current) {
              lastCycleRef.current = cycle;
              notifyAction(`Trace Reset · Continuing (Cycle ${cycle + 1})`, 'active');
            }
          }
          const handOffset = { ...handOffsetRef.current };
          const combinedOffset = combineOffsets(evaluation.offset, handOffset);
          const autoTapOn = Boolean(activePresetRef.current.trigger.autoTapEnabled);
          let tapCount = 0;
          let tapDown = false;
          if (autoTapOn) {
            const timedClick = getTimedClickState(
              elapsedMs,
              activePresetRef.current.trigger.tapIntervalMs,
              activePresetRef.current.trigger.tapHoldMs,
            );
            tapCount = timedClick.tapCount;
            tapDown = timedClick.tapDown;
          }

          setLiveTelemetry({
            active: true,
            phase: 'holding',
            mapOffset: evaluation.offset,
            handOffset,
            combinedOffset,
            progress: evaluation.progress,
            activeSegmentIndex: evaluation.activeSegmentIndex,
            activeSegmentSensitivity: evaluation.activeSegmentSensitivity,
            elapsedMs:
              evaluation.totalDurationMs > 0
                ? evaluation.progress * evaluation.totalDurationMs
                : 0,
            totalDurationMs: evaluation.totalDurationMs,
            pointerLocked: pointerLockedRef.current,
            triggerSource: triggerSourceRef.current,
            tapCount,
            tapDown,
          });
          rafRef.current = requestAnimationFrame(tick);
        };
        rafRef.current = requestAnimationFrame(tick);
      }
    },
    [notifyAction],
  );

  // Stop active hold cleanly when leaving test mode or switching preset
  useEffect(() => {
    releaseHoldAndReset();
  }, [workspaceMode, activePreset.id, releaseHoldAndReset]);

  // Listen to pointer lock state changes
  useEffect(() => {
    const onLockChange = () => {
      pointerLockedRef.current = Boolean(document.pointerLockElement);
    };
    document.addEventListener('pointerlockchange', onLockChange);
    return () => document.removeEventListener('pointerlockchange', onLockChange);
  }, []);

  const handleCyclePreset = useCallback(
    (direction: 1 | -1 = 1) => {
      const current = storeRef.current;
      if (current.presets.length === 0) return;
      const nextId =
        direction === 1
          ? getNextPresetId(current.presets, current.activePresetId)
          : current.presets[
              (current.presets.findIndex((p) => p.id === current.activePresetId) -
                1 +
                current.presets.length) %
                current.presets.length
            ].id;
      const nextIdx = current.presets.findIndex((p) => p.id === nextId);
      const nextPreset = current.presets[nextIdx];
      setStore((prev) => ({
        ...prev,
        activePresetId: nextId,
      }));
      setSelectedDotId(null);
      setSelectedSegmentId(null);
      if (nextPreset) {
        notifyAction(`Preset: ${nextPreset.name} (${nextIdx + 1}/${current.presets.length})`, 'info');
      }
    },
    [notifyAction],
  );

  const handleToggleAppEnabled = useCallback(() => {
    const next = !appEnabledRef.current;
    appEnabledRef.current = next;
    setAppEnabled(next);
    if (!next) {
      releaseHoldAndReset();
      notifyAction('App Functioning: OFF (Paused)', 'warn');
    } else {
      notifyAction(`App Functioning: ON · ${activePresetRef.current.name}`, 'active');
    }
  }, [releaseHoldAndReset, notifyAction]);

  // Global PC keyboard shortcuts (fully remappable via Key Remap in Trigger tab)
  useEffect(() => {
    const isTypingTarget = (el: EventTarget | null) =>
      el instanceof HTMLInputElement ||
      el instanceof HTMLTextAreaElement ||
      el instanceof HTMLSelectElement;

    const onKeyDown = (e: KeyboardEvent) => {
      if (isTypingTarget(e.target) || capturingKeyRef.current) return;

      // GTA-style Hold [1-6] or [Alt] to open or switch directly between the 7 Radial Preset Wheels
      const matchesWheelKey = (keyEvt: KeyboardEvent, openKey?: string) => {
        if (!openKey || openKey === 'Alt') return keyEvt.key === 'Alt';
        if (openKey === 'AltLeft' || openKey === 'AltRight') return keyEvt.code === openKey;
        return keyEvt.code === openKey;
      };
      if (!e.ctrlKey && !e.metaKey) {
        const matchedWheelIdx = radialWheelsRef.current.findIndex(
          (w) =>
            matchesWheelKey(e, w.openKey) &&
            activePresetRef.current.trigger.keyCode !== e.code,
        );
        if (matchedWheelIdx >= 0) {
          e.preventDefault();
          const matchedWheel = radialWheelsRef.current[matchedWheelIdx];
          if (!e.repeat) {
            if (!radialOpenRef.current) {
              radialOpenRef.current = true;
              radialWheelIndexRef.current = matchedWheelIdx;
              radialTriggerKeyRef.current = matchedWheel.openKey ?? 'Alt';
              radialHoveredRef.current = null;
              setRadialWheelIndex(matchedWheelIdx);
              setRadialHoveredIndex(null);
              setRadialAimVector({ x: 0, y: 0 });
              setRadialOpen(true);
            } else if (radialWheelIndexRef.current !== matchedWheelIdx) {
              radialWheelIndexRef.current = matchedWheelIdx;
              setRadialWheelIndex(matchedWheelIdx);
            }
          }
          return;
        }
      }

      if (radialOpenRef.current) return;
      const kb = keybindsRef.current;

      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.toggleAppEnabled &&
        activePresetRef.current.trigger.keyCode !== kb.toggleAppEnabled
      ) {
        e.preventDefault();
        handleToggleAppEnabled();
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.toggleAutoTap &&
        activePresetRef.current.trigger.keyCode !== kb.toggleAutoTap
      ) {
        e.preventDefault();
        const cur = Boolean(activePresetRef.current.trigger.autoTapEnabled);
        const next = !cur;
        updateActivePreset((p) => ({
          ...p,
          trigger: { ...p.trigger, autoTapEnabled: next },
        }));
        notifyAction(
          next
            ? `Repeated Left Click: ON · ${activePresetRef.current.name}`
            : `Repeated Left Click: OFF · ${activePresetRef.current.name}`,
          next ? 'active' : 'warn',
        );
        return;
      }
      if (e.code === kb.nextPreset) {
        e.preventDefault();
        handleCyclePreset(1);
        return;
      }
      if (e.code === kb.prevPreset) {
        e.preventDefault();
        handleCyclePreset(-1);
        return;
      }
      if (!e.ctrlKey && !e.metaKey && !e.altKey && e.key >= '1' && e.key <= '9') {
        const idx = Number(e.key) - 1;
        const current = storeRef.current;
        if (idx >= current.presets.length) return;
        const target = current.presets[idx];
        setStore((prev) => ({ ...prev, activePresetId: target.id }));
        setSelectedDotId(null);
        setSelectedSegmentId(null);
        notifyAction(`Preset: ${target.name} (${idx + 1}/${current.presets.length})`, 'info');
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.toggleMode &&
        activePresetRef.current.trigger.keyCode !== kb.toggleMode
      ) {
        e.preventDefault();
        const next = workspaceMode === 'edit' ? 'test' : 'edit';
        setWorkspaceMode(next);
        notifyAction(next === 'test' ? 'Mode: Live Test' : 'Mode: Edit Map', 'info');
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.resetLive &&
        workspaceMode === 'test' &&
        activePresetRef.current.trigger.keyCode !== kb.resetLive
      ) {
        e.preventDefault();
        releaseHoldAndReset();
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.sizeUp &&
        activePresetRef.current.trigger.keyCode !== kb.sizeUp
      ) {
        e.preventDefault();
        const nextScale = clamp(
          roundTo((activePresetRef.current.trigger.movementScale ?? 1) + 0.05, 2),
          MIN_MOVEMENT_SCALE,
          MAX_MOVEMENT_SCALE,
        );
        updateActivePreset((p) => ({
          ...p,
          trigger: { ...p.trigger, movementScale: nextScale },
        }));
        notifyAction(`Size: ${nextScale.toFixed(2)}×`, 'info');
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.sizeDown &&
        activePresetRef.current.trigger.keyCode !== kb.sizeDown
      ) {
        e.preventDefault();
        const nextScale = clamp(
          roundTo((activePresetRef.current.trigger.movementScale ?? 1) - 0.05, 2),
          MIN_MOVEMENT_SCALE,
          MAX_MOVEMENT_SCALE,
        );
        updateActivePreset((p) => ({
          ...p,
          trigger: { ...p.trigger, movementScale: nextScale },
        }));
        notifyAction(`Size: ${nextScale.toFixed(2)}×`, 'info');
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.speedUp &&
        activePresetRef.current.trigger.keyCode !== kb.speedUp
      ) {
        e.preventDefault();
        const cur = activePresetRef.current.trigger.speed;
        const nextSpeed = clamp(roundTo(cur + 0.05, 2), 0.05, 30.0);
        updateActivePreset((p) => ({
          ...p,
          trigger: { ...p.trigger, speed: nextSpeed },
        }));
        notifyAction(`Speed: ${nextSpeed.toFixed(2)}×`, 'info');
        return;
      }
      if (
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        e.code === kb.speedDown &&
        activePresetRef.current.trigger.keyCode !== kb.speedDown
      ) {
        e.preventDefault();
        const cur = activePresetRef.current.trigger.speed;
        const nextSpeed = clamp(roundTo(cur - 0.05, 2), 0.05, 30.0);
        updateActivePreset((p) => ({
          ...p,
          trigger: { ...p.trigger, speed: nextSpeed },
        }));
        notifyAction(`Speed: ${nextSpeed.toFixed(2)}×`, 'info');
        return;
      }

      if (workspaceMode !== 'test') return;
      const boundCode = activePresetRef.current.trigger.keyCode;
      if (e.code === boundCode) {
        e.preventDefault();
        if (e.repeat) return;
        startHold('key');
      }
    };

    const onKeyUp = (e: KeyboardEvent) => {
      const activeKey = radialTriggerKeyRef.current;
      const isTriggerRelease =
        !activeKey || activeKey === 'Alt' ? e.key === 'Alt' : e.code === activeKey;
      if (radialOpenRef.current && isTriggerRelease) {
        e.preventDefault();
        const chosenIdx = radialHoveredRef.current;
        const chosenWheelIdx = radialWheelIndexRef.current;
        radialOpenRef.current = false;
        radialWheelIndexRef.current = 0;
        radialTriggerKeyRef.current = null;
        radialHoveredRef.current = null;
        setRadialOpen(false);
        setRadialWheelIndex(0);
        setRadialHoveredIndex(null);
        setRadialAimVector({ x: 0, y: 0 });

        if (chosenIdx !== null) {
          const current = storeRef.current;
          const wheelsNow = radialWheelsRef.current;
          const activeWheel = wheelsNow[chosenWheelIdx] ?? wheelsNow[0];
          const byId = new Map(current.presets.map((p) => [p.id, p]));
          const wheelPresets = activeWheel
            ? activeWheel.presetIds
                .map((id) => byId.get(id))
                .filter((p): p is MappingPreset => Boolean(p))
            : [];
          const target = wheelPresets[chosenIdx];
          if (target) {
            setStore((prev) => ({ ...prev, activePresetId: target.id }));
            setSelectedDotId(null);
            setSelectedSegmentId(null);
            notifyAction(
              `Preset: ${target.name} (${activeWheel?.name ?? `Wheel ${chosenWheelIdx + 1}`})`,
              'active',
            );
          }
        } else {
          notifyAction(`Kept: ${activePresetRef.current.name}`, 'info');
        }
        return;
      }
      if (workspaceMode !== 'test') return;
      const boundCode = activePresetRef.current.trigger.keyCode;
      if (e.code === boundCode && triggerSourceRef.current === 'key') {
        e.preventDefault();
        releaseHoldAndReset();
      }
    };

    const onBlur = () => {
      if (radialOpenRef.current) {
        radialOpenRef.current = false;
        radialWheelIndexRef.current = 0;
        radialTriggerKeyRef.current = null;
        radialHoveredRef.current = null;
        setRadialOpen(false);
        setRadialWheelIndex(0);
        setRadialHoveredIndex(null);
        setRadialAimVector({ x: 0, y: 0 });
      }
      if (holdActiveRef.current) releaseHoldAndReset();
    };

    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);
    window.addEventListener('blur', onBlur);
    return () => {
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      window.removeEventListener('blur', onBlur);
    };
  }, [workspaceMode, handleCyclePreset, handleToggleAppEnabled, startHold, releaseHoldAndReset, updateActivePreset, notifyAction]);

  // Canvas Live Test pointer handlers (allow simultaneous mouse movement!)
  const handleArenaPointerDown = useCallback(
    (clientX: number, clientY: number, el: HTMLDivElement) => {
      if (!appEnabledRef.current) {
        notifyAction('App Functioning is OFF (Paused)', 'warn');
        return;
      }
      lastPointerRef.current = { x: clientX, y: clientY };
      startHold('mouse', el);
    },
    [startHold, notifyAction],
  );

  const handleArenaPointerMove = useCallback(
    (clientX: number, clientY: number, movementX: number, movementY: number) => {
      // Always compute manual delta even while the map is running,
      // and NEVER cancel or interrupt map playback!
      let dx = 0;
      let dy = 0;
      if (pointerLockedRef.current) {
        dx = movementX;
        dy = movementY;
      } else if (lastPointerRef.current) {
        dx = clientX - lastPointerRef.current.x;
        dy = clientY - lastPointerRef.current.y;
        lastPointerRef.current = { x: clientX, y: clientY };
      } else {
        lastPointerRef.current = { x: clientX, y: clientY };
        return;
      }

      if (holdActiveRef.current) {
        handOffsetRef.current = {
          x: handOffsetRef.current.x + dx,
          y: handOffsetRef.current.y + dy,
        };
      }
    },
    [],
  );

  const handleArenaPointerUp = useCallback(() => {
    if (
      activePresetRef.current.trigger.behavior === 'hold' &&
      triggerSourceRef.current === 'mouse'
    ) {
      releaseHoldAndReset();
    }
  }, [releaseHoldAndReset]);

  // Track global mouse movement while holding a keyboard trigger even outside arena center
  useEffect(() => {
    if (workspaceMode !== 'test') return;
    const onWindowMouseMove = (e: MouseEvent) => {
      if (!holdActiveRef.current || triggerSourceRef.current === 'mouse') return;
      if (pointerLockedRef.current) {
        handOffsetRef.current = {
          x: handOffsetRef.current.x + e.movementX,
          y: handOffsetRef.current.y + e.movementY,
        };
      } else if (lastPointerRef.current) {
        handOffsetRef.current = {
          x: handOffsetRef.current.x + (e.clientX - lastPointerRef.current.x),
          y: handOffsetRef.current.y + (e.clientY - lastPointerRef.current.y),
        };
        lastPointerRef.current = { x: e.clientX, y: e.clientY };
      } else {
        lastPointerRef.current = { x: e.clientX, y: e.clientY };
      }
    };
    window.addEventListener('mousemove', onWindowMouseMove);
    return () => window.removeEventListener('mousemove', onWindowMouseMove);
  }, [workspaceMode]);

  // Edit mode mutations
  const handleChangeMappingMode = useCallback(
    (mode: MappingMode) => {
      updateActivePreset((p) => ({ ...p, mode }));
      setSelectedDotId(null);
      setSelectedSegmentId(null);
      notifyAction(mode === 'dots' ? 'Mode: Dot Graph' : 'Mode: Mouse Track', 'info');
    },
    [updateActivePreset, notifyAction],
  );

  const handleAddDot = useCallback(
    (pos: Point2D) => {
      if (activePresetRef.current.dots.length >= MAX_AUTO_DOTS) {
        notifyAction(`Maximum ${MAX_AUTO_DOTS} dots reached`, 'warn');
        return;
      }
      const newDotId = makeId('dot');
      let createdSegId: string | null = null;
      let count = 0;
      updateActivePreset((p) => {
        if (p.dots.length >= MAX_AUTO_DOTS) {
          count = p.dots.length;
          return p;
        }
        const dots = [...p.dots, { id: newDotId, x: pos.x, y: pos.y }];
        count = dots.length;
        const segments = syncSegmentsWithDots(dots, p.segments);
        if (segments.length > 0) createdSegId = segments[segments.length - 1].id;
        return { ...p, dots, segments };
      });
      setSelectedDotId(newDotId);
      setSelectedSegmentId(createdSegId);
      notifyAction(`Added Dot ${count}`, 'info');
    },
    [updateActivePreset, notifyAction],
  );

  const handleMoveDot = useCallback(
    (id: string, pos: Point2D) => {
      updateActivePreset((p) => ({
        ...p,
        dots: p.dots.map((d) => (d.id === id ? { ...d, x: pos.x, y: pos.y } : d)),
      }));
    },
    [updateActivePreset],
  );

  const handleDeleteDot = useCallback(
    (id: string) => {
      updateActivePreset((p) => {
        const dots = p.dots.filter((d) => d.id !== id);
        return { ...p, dots, segments: syncSegmentsWithDots(dots, p.segments) };
      });
      setSelectedDotId(null);
      setSelectedSegmentId(null);
      notifyAction('Removed Dot', 'warn');
    },
    [updateActivePreset, notifyAction],
  );

  const handleUpdateSegment = useCallback(
    (id: string, patch: { sensitivity?: number; durationMs?: number }) => {
      updateActivePreset((p) => ({
        ...p,
        segments: p.segments.map((s) => (s.id === id ? { ...s, ...patch } : s)),
      }));
    },
    [updateActivePreset],
  );

  const handleResetAllSegmentSensitivity = useCallback(() => {
    updateActivePreset((p) => ({
      ...p,
      segments: p.segments.map((s) => ({
        ...s,
        sensitivity: DEFAULT_SEGMENT_SENSITIVITY,
      })),
    }));
    notifyAction('All Segments Reset to 1.00×', 'warn');
  }, [updateActivePreset, notifyAction]);

  const handleCommitDirectSamples = useCallback(
    (samples: DirectSample[], anchor: Point2D) => {
      const normalized = normalizeDirectSamples(samples);
      let placedCount = 0;
      updateActivePreset((p) => {
        const generated = sampleRandomDotsFromTrack(
          normalized,
          p.autoDotCount,
          Math.random,
          anchor,
        );
        placedCount = generated.dots.length;
        return {
          ...p,
          directSamples: normalized,
          trackOrigin: anchor,
          showTrackOverlay: true,
          dots: generated.dots,
          segments: generated.segments,
        };
      });
      setSelectedDotId(null);
      setSelectedSegmentId(null);
      notifyAction(`Track Saved · ${placedCount} Dots Placed`, 'active');
    },
    [updateActivePreset, notifyAction],
  );

  const handleChangeAutoDotCount = useCallback(
    (count: number) => {
      const safe = clamp(Math.round(count), MIN_AUTO_DOTS, MAX_AUTO_DOTS);
      updateActivePreset((p) => {
        if (p.directSamples.length >= 2) {
          const generated = sampleRandomDotsFromTrack(
            p.directSamples,
            safe,
            Math.random,
            p.trackOrigin ?? { x: 0, y: 0 },
          );
          return {
            ...p,
            autoDotCount: safe,
            dots: generated.dots,
            segments: generated.segments,
          };
        }
        return { ...p, autoDotCount: safe };
      });
      setSelectedDotId(null);
      setSelectedSegmentId(null);
      notifyAction(`Auto Dots: ${safe}`, 'info');
    },
    [updateActivePreset, notifyAction],
  );

  const handleShuffleDotsFromTrack = useCallback(() => {
    updateActivePreset((p) => {
      if (p.directSamples.length < 2) return p;
      const generated = sampleRandomDotsFromTrack(
        p.directSamples,
        p.autoDotCount,
        Math.random,
        p.trackOrigin ?? { x: 0, y: 0 },
      );
      return {
        ...p,
        showTrackOverlay: true,
        dots: generated.dots,
        segments: generated.segments,
      };
    });
    setSelectedDotId(null);
    setSelectedSegmentId(null);
    notifyAction('Shuffled Dots Along Track', 'active');
  }, [updateActivePreset, notifyAction]);

  const handleExportAhkScript = useCallback(() => {
    const script = generateAutoHotkeyScript(
      activePresetRef.current,
      pixelScaleRef.current,
    );
    const blob = new Blob([script], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${activePresetRef.current.name
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')}.ahk`;
    a.click();
    URL.revokeObjectURL(url);
    notifyAction(`Exported ${a.download}`, 'info');
  }, [notifyAction]);

  const handleExportWindowsBat = useCallback(async () => {
    let editorPayload = offlineEditorB64Ref.current;
    if (window.location.protocol !== 'file:') {
      try {
        const res = await fetch(`/VectorMap_Editor.html.gz.b64?v=${Date.now()}`, {
          cache: 'no-store',
        });
        if (res.ok) {
          editorPayload = await res.text();
          offlineEditorB64Ref.current = editorPayload;
        }
      } catch {
        // Fall back to previously loaded payload if offline
      }
    }
    const script = generateWindowsBatScript(
      store.presets,
      store.activePresetId,
      pixelScaleRef.current,
      editorPayload ?? undefined,
      keybindsRef.current,
      radialWheelsRef.current,
      screenDetectRegionRef.current,
      autoDetectEnabledRef.current,
    );
    const blob = new Blob([script], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'VectorMap_Runner.bat';
    a.click();
    URL.revokeObjectURL(url);
    notifyAction(
      editorPayload
        ? 'Downloaded VectorMap_Runner.bat'
        : 'Downloaded runner only (update editor from web app)',
      editorPayload ? 'info' : 'active',
    );
  }, [store.presets, store.activePresetId, notifyAction]);

  const handleExportLauncherBat = useCallback(() => {
    const script = generateLauncherBatScript(window.location.origin);
    const blob = new Blob([script], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'VectorMap_Launcher.bat';
    a.click();
    URL.revokeObjectURL(url);
    notifyAction('Downloaded VectorMap_Launcher.bat', 'info');
  }, [notifyAction]);

  const handleUploadBackgroundFile = useCallback(
    (file: File) => {
      const applyDataUrl = (dataUrl: string) => {
        if (!dataUrl) return;
        updateActivePreset((p) => ({
          ...p,
          background: {
            ...p.background,
            sourceType: 'custom',
            imageUrl: dataUrl,
            imageName: file.name,
            opacity: Math.max(0.25, p.background.opacity),
            fit: 'contain',
            scale: 1,
            offsetX: 0,
            offsetY: 0,
            rotation: 0,
          },
        }));
        notifyAction(`Background: ${file.name}`, 'active');
      };

      const reader = new FileReader();
      reader.onload = () => {
        const rawUrl = String(reader.result ?? '');
        if (!rawUrl) return;
        // Downscale very large images so offline localStorage saves reliably
        if (rawUrl.length <= 1_800_000) {
          applyDataUrl(rawUrl);
          return;
        }
        const img = new Image();
        img.onload = () => {
          try {
            const maxDim = 1920;
            const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
            const canvas = document.createElement('canvas');
            canvas.width = Math.max(1, Math.round(img.width * scale));
            canvas.height = Math.max(1, Math.round(img.height * scale));
            const ctx = canvas.getContext('2d');
            if (!ctx) {
              applyDataUrl(rawUrl);
              return;
            }
            ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
            applyDataUrl(canvas.toDataURL('image/jpeg', 0.82));
          } catch {
            applyDataUrl(rawUrl);
          }
        };
        img.onerror = () => applyDataUrl(rawUrl);
        img.src = rawUrl;
      };
      reader.readAsDataURL(file);
    },
    [updateActivePreset, notifyAction],
  );

  const handleSelectBuiltinBackground = useCallback(
    (id: BuiltinBackgroundId) => {
      const entry = BUILTIN_BACKGROUNDS[id];
      updateActivePreset((p) => ({
        ...p,
        background: {
          ...p.background,
          sourceType: id,
          imageUrl: entry.url,
          imageName: id === 'none' ? null : entry.label,
        },
      }));
      notifyAction(`Background: ${entry.label}`, 'info');
    },
    [updateActivePreset, notifyAction],
  );

  // Preset CRUD handlers
  const handleSelectPreset = useCallback(
    (id: string) => {
      setStore((prev) => {
        const idx = prev.presets.findIndex((p) => p.id === id);
        if (idx >= 0) {
          notifyAction(`Preset: ${prev.presets[idx].name} (${idx + 1}/${prev.presets.length})`, 'info');
        }
        return { ...prev, activePresetId: id };
      });
      setSelectedDotId(null);
      setSelectedSegmentId(null);
    },
    [notifyAction],
  );

  const handleCreatePreset = useCallback(
    (name: string) => {
      const next = createBlankPreset(name);
      setStore((prev) => {
        const nextPresets = addPreset(prev.presets, next);
        const curWheels = normalizeRadialWheels(prev.radialWheels, prev.presets);
        const nextWheels = curWheels.map((w, i) =>
          i === 0 ? { ...w, presetIds: [...w.presetIds, next.id] } : w,
        );
        return {
          ...prev,
          activePresetId: next.id,
          presets: nextPresets,
          radialWheels: nextWheels,
        };
      });
      setSelectedDotId(null);
      setSelectedSegmentId(null);
      notifyAction(`Created Preset: ${next.name}`, 'active');
    },
    [notifyAction],
  );

  const handleDuplicatePreset = useCallback(
    (id: string) => {
      setStore((prev) => {
        const source = prev.presets.find((p) => p.id === id);
        if (!source) return prev;
        const copy = duplicatePreset(source);
        const curWheels = normalizeRadialWheels(prev.radialWheels, prev.presets);
        const hasSourceIdx = curWheels.findIndex((w) => w.presetIds.includes(source.id));
        const targetWheelIdx = hasSourceIdx >= 0 ? hasSourceIdx : 0;
        const nextWheels = curWheels.map((w, i) =>
          i === targetWheelIdx ? { ...w, presetIds: [...w.presetIds, copy.id] } : w,
        );
        notifyAction(`Copied Preset: ${copy.name}`, 'info');
        return {
          ...prev,
          activePresetId: copy.id,
          presets: [...prev.presets, copy],
          radialWheels: nextWheels,
        };
      });
    },
    [notifyAction],
  );

  const handleRenamePreset = useCallback(
    (id: string, name: string) => {
      setStore((prev) => ({
        ...prev,
        presets: prev.presets.map((p) =>
          p.id === id ? { ...p, name, updatedAt: Date.now() } : p,
        ),
      }));
      notifyAction(`Renamed Preset: ${name}`, 'info');
    },
    [notifyAction],
  );

  const handleDeletePreset = useCallback(
    (id: string) => {
      setStore((prev) => {
        if (prev.presets.length <= 1) return prev;
        const removed = prev.presets.find((p) => p.id === id);
        const remaining = removePreset(prev.presets, id, true);
        const activePresetId =
          prev.activePresetId === id ? remaining[0].id : prev.activePresetId;
        const nextWheels = normalizeRadialWheels(prev.radialWheels, remaining);
        if (removed) notifyAction(`Deleted Preset: ${removed.name}`, 'warn');
        return { ...prev, activePresetId, presets: remaining, radialWheels: nextWheels };
      });
      setSelectedDotId(null);
      setSelectedSegmentId(null);
    },
    [notifyAction],
  );

  const handleExportPreset = useCallback(() => {
    const blob = new Blob([serializePreset(activePresetRef.current)], {
      type: 'application/json',
    });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `${activePresetRef.current.name
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')}.json`;
    a.click();
    URL.revokeObjectURL(url);
    notifyAction(`Exported ${a.download}`, 'info');
  }, [notifyAction]);

  const handleExportAllPresets = useCallback(() => {
    const blob = new Blob([serializeAllPresets(store)], {
      type: 'application/json',
    });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'vectormap-presets-backup.json';
    a.click();
    URL.revokeObjectURL(url);
    notifyAction('Downloaded Preset Backup JSON', 'info');
  }, [store, notifyAction]);

  const handleImportPresetText = useCallback(
    (text: string) => {
      const imported = parseImportedPresets(text);
      setStore((prev) => {
        const nextPresets = [...prev.presets, ...imported];
        const curWheels = normalizeRadialWheels(prev.radialWheels, prev.presets);
        const nextWheels = curWheels.map((w, i) =>
          i === 0
            ? { ...w, presetIds: [...w.presetIds, ...imported.map((item) => item.id)] }
            : w,
        );
        return {
          ...prev,
          activePresetId: imported[0].id,
          presets: nextPresets,
          radialWheels: nextWheels,
        };
      });
      notifyAction(`Imported ${imported.length} Preset${imported.length > 1 ? 's' : ''}`, 'active');
    },
    [notifyAction],
  );

  const handleResetDefaults = useCallback(() => {
    const defaults = getDefaultPresets();
    setStore({
      activePresetId: defaults[0].id,
      presets: defaults,
      keybinds: { ...DEFAULT_KEYBINDS },
      radialWheels: createDefaultRadialWheels(defaults),
      screenDetectRegion: { ...DEFAULT_SCREEN_DETECT_REGION },
      autoDetectEnabled: false,
    });
    setSelectedDotId(null);
    setSelectedSegmentId(null);
    notifyAction('Restored Default Presets, Wheels & Keys', 'warn');
  }, [notifyAction]);

  const handleUpdateRadialWheel = useCallback(
    (wheelIndex: number, patch: { name?: string; openKey?: string; presetIds?: string[] }) => {
      setStore((prev) => {
        const current = normalizeRadialWheels(prev.radialWheels, prev.presets);
        const validIds = new Set(prev.presets.map((p) => p.id));
        const nextWheels = current.map((wheel, idx) => {
          if (idx !== wheelIndex) return wheel;
          const nextName =
            typeof patch.name === 'string' ? patch.name : wheel.name;
          const nextOpenKey =
            typeof patch.openKey === 'string' && patch.openKey.trim()
              ? patch.openKey.trim()
              : wheel.openKey;
          const nextPresetIds = Array.isArray(patch.presetIds)
            ? Array.from(new Set(patch.presetIds.filter((id) => validIds.has(id))))
            : wheel.presetIds;
          return { ...wheel, name: nextName, openKey: nextOpenKey, presetIds: nextPresetIds };
        });
        return { ...prev, radialWheels: nextWheels };
      });
    },
    [],
  );

  const handleResetRadialWheels = useCallback(() => {
    setStore((prev) => ({
      ...prev,
      radialWheels: createDefaultRadialWheels(prev.presets),
    }));
    notifyAction('Reset 7 Radial Wheels to Default', 'info');
  }, [notifyAction]);

  const handleUpdateKeybind = useCallback(
    (action: keyof KeybindConfig, code: string) => {
      setStore((prev) => ({
        ...prev,
        keybinds: {
          ...DEFAULT_KEYBINDS,
          ...(prev.keybinds ?? {}),
          [action]: code,
        },
      }));
      const labels: Record<keyof KeybindConfig, string> = {
        toggleAppEnabled: 'App ON / OFF',
        toggleAutoTap: 'Repeated Clicks ON / OFF',
        prevPreset: 'Previous Preset',
        nextPreset: 'Next Preset',
        toggleMode: 'Edit / Live Test',
        resetLive: 'Reset Crosshair',
        sizeUp: 'Size Up',
        sizeDown: 'Size Down',
        speedUp: 'Speed Up',
        speedDown: 'Speed Down',
        detectPreset: 'Screen Detect',
        autoDetectToggle: 'Auto-Switch ON / OFF',
        openOfflineEditor: 'Open Editor',
        exitRunner: 'Exit Runner',
      };
      notifyAction(`Remapped ${labels[action]} → ${formatKeyLabel(code)}`, 'active');
    },
    [notifyAction],
  );

  const handleResetKeybinds = useCallback(() => {
    setStore((prev) => ({
      ...prev,
      keybinds: { ...DEFAULT_KEYBINDS },
    }));
    notifyAction('Keybinds Reset to Default', 'warn');
  }, [notifyAction]);

  const handleUpdateScreenDetectRegion = useCallback((next: ScreenDetectRegion) => {
    setStore((prev) => ({
      ...prev,
      screenDetectRegion: normalizeScreenDetectRegion(next),
    }));
  }, []);

  const handleResetScreenDetectRegion = useCallback(() => {
    setStore((prev) => ({
      ...prev,
      screenDetectRegion: { ...DEFAULT_SCREEN_DETECT_REGION },
    }));
    notifyAction('Screen Detect Region Reset', 'info');
  }, [notifyAction]);

  const handleToggleAutoDetectEnabled = useCallback(
    (enabled: boolean) => {
      setStore((prev) => ({
        ...prev,
        autoDetectEnabled: enabled,
      }));
      notifyAction(
        enabled ? 'Auto-Switch starts ON in .bat' : 'Auto-Switch starts OFF in .bat',
        enabled ? 'active' : 'warn',
      );
    },
    [notifyAction],
  );

  const handleResizePixelScale = useCallback((scale: number) => {
    pixelScaleRef.current = scale;
  }, []);

  return (
    <div className="h-screen w-screen overflow-hidden flex flex-col bg-[#0B0E14] text-slate-100">
      <ActionHudToast toast={actionToast} />
      <RadialPresetMenu
        open={radialOpen}
        wheels={radialWheels}
        activeWheelIndex={radialWheelIndex}
        allPresets={store.presets}
        activePresetId={activePreset.id}
        hoveredIndex={radialHoveredIndex}
        aimVector={radialAimVector}
        onWheelIndexChange={(idx) => {
          radialWheelIndexRef.current = idx;
          setRadialWheelIndex(idx);
        }}
        onHoverIndexChange={(idx) => {
          radialHoveredRef.current = idx;
          setRadialHoveredIndex(idx);
        }}
        onAimVectorChange={setRadialAimVector}
        onCancel={() => {
          radialOpenRef.current = false;
          radialWheelIndexRef.current = 0;
          radialTriggerKeyRef.current = null;
          radialHoveredRef.current = null;
          setRadialOpen(false);
          setRadialWheelIndex(0);
          setRadialHoveredIndex(null);
          setRadialAimVector({ x: 0, y: 0 });
          notifyAction(`Kept: ${activePresetRef.current.name}`, 'info');
        }}
      />

      <TopBar
        activePreset={activePreset}
        presetIndex={activeIndex}
        presetCount={store.presets.length}
        workspaceMode={workspaceMode}
        appEnabled={appEnabled}
        presetMenuOpen={presetMenuOpen}
        onTogglePresetMenu={() => setPresetMenuOpen((o) => !o)}
        onCyclePreset={() => handleCyclePreset(1)}
        onChangeMappingMode={handleChangeMappingMode}
        onToggleAppEnabled={handleToggleAppEnabled}
        onToggleWorkspaceMode={() =>
          setWorkspaceMode((m) => {
            const next = m === 'edit' ? 'test' : 'edit';
            notifyAction(next === 'test' ? 'Mode: Live Test' : 'Mode: Edit Map', 'info');
            return next;
          })
        }
        onToggleMobileInspector={() => setMobileInspectorOpen((o) => !o)}
      />

      <PresetPopover
        open={presetMenuOpen}
        presets={store.presets}
        activePresetId={activePreset.id}
        onClose={() => setPresetMenuOpen(false)}
        onSelect={handleSelectPreset}
        onCreate={handleCreatePreset}
        onDuplicate={handleDuplicatePreset}
        onDelete={handleDeletePreset}
      />

      <main className="flex-1 min-h-0 flex overflow-hidden">
        <MappingCanvas
          preset={activePreset}
          workspaceMode={workspaceMode}
          appEnabled={appEnabled}
          selectedDotId={selectedDotId}
          selectedSegmentId={selectedSegmentId}
          liveTelemetry={liveTelemetry}
          onSelectDot={setSelectedDotId}
          onSelectSegment={setSelectedSegmentId}
          onAddDot={handleAddDot}
          onMoveDot={handleMoveDot}
          onDeleteDot={handleDeleteDot}
          onUpdateSegmentSensitivity={(id, sensitivity) => {
            handleUpdateSegment(id, { sensitivity });
            const idx = activePresetRef.current.segments.findIndex((s) => s.id === id);
            if (idx >= 0) {
              notifyAction(`Seg ${idx + 1}→${idx + 2}: ${sensitivity.toFixed(2)}×`, 'info');
            }
          }}
          onUpdateMovementScale={(scaleOrUpdater) =>
            updateActivePreset((p) => {
              const prevScale = p.trigger.movementScale ?? 1;
              const nextScale =
                typeof scaleOrUpdater === 'function'
                  ? scaleOrUpdater(prevScale)
                  : scaleOrUpdater;
              notifyAction(`Size: ${nextScale.toFixed(2)}×`, 'info');
              return {
                ...p,
                trigger: { ...p.trigger, movementScale: nextScale },
              };
            })
          }
          onCommitDirectSamples={handleCommitDirectSamples}
          onUploadBackgroundFile={handleUploadBackgroundFile}
          onUpdateBackground={(patch) =>
            updateActivePreset((p) => ({
              ...p,
              background: { ...p.background, ...patch },
            }))
          }
          onClearDots={() => {
            updateActivePreset((p) => ({ ...p, dots: [], segments: [] }));
            setSelectedDotId(null);
            setSelectedSegmentId(null);
            notifyAction('Cleared Dots', 'warn');
          }}
          onClearDirect={() => {
            updateActivePreset((p) => ({
              ...p,
              directSamples: [],
              dots: [],
              segments: [],
            }));
            setSelectedDotId(null);
            setSelectedSegmentId(null);
            notifyAction('Cleared Mouse Track', 'warn');
          }}
          onArenaPointerDown={handleArenaPointerDown}
          onArenaPointerMove={handleArenaPointerMove}
          onArenaPointerUp={handleArenaPointerUp}
          onResetLive={releaseHoldAndReset}
          showEffectiveGhost={showEffectiveGhost}
          onToggleEffectiveGhost={() =>
            setShowEffectiveGhost((g) => {
              notifyAction(!g ? 'Scaled Path: Shown' : 'Scaled Path: Hidden', 'info');
              return !g;
            })
          }
          onResizePixelScale={handleResizePixelScale}
          onTriggerTestButtonDown={() => {
            startHold('mouse');
          }}
          onTriggerTestButtonUp={() => {
            releaseHoldAndReset();
          }}
        />

        <InspectorPanel
          preset={activePreset}
          presets={store.presets}
          workspaceMode={workspaceMode}
          liveTelemetry={liveTelemetry}
          selectedDotId={selectedDotId}
          selectedSegmentId={selectedSegmentId}
          mobileOpen={mobileInspectorOpen}
          onCloseMobile={() => setMobileInspectorOpen(false)}
          onChangeMappingMode={handleChangeMappingMode}
          onSelectDot={setSelectedDotId}
          onSelectSegment={setSelectedSegmentId}
          onDeleteDot={handleDeleteDot}
          onUpdateSegment={handleUpdateSegment}
          onResetAllSegmentSensitivity={handleResetAllSegmentSensitivity}
          onChangeAutoDotCount={handleChangeAutoDotCount}
          onShuffleDotsFromTrack={handleShuffleDotsFromTrack}
          onToggleTrackOverlay={(showTrackOverlay) => {
            updateActivePreset((p) => ({ ...p, showTrackOverlay }));
            notifyAction(showTrackOverlay ? 'Track Overlay: Shown' : 'Track Overlay: Hidden', 'info');
          }}
          onSmoothDirect={() => {
            updateActivePreset((p) => ({
              ...p,
              directSamples: smoothDirectSamples(p.directSamples, 2),
            }));
            notifyAction('Smoothed Mouse Track', 'info');
          }}
          onMirrorDirect={(axis) => {
            updateActivePreset((p) => ({
              ...p,
              directSamples: mirrorDirectSamples(p.directSamples, axis),
            }));
            notifyAction(`Flipped Track (${axis.toUpperCase()})`, 'info');
          }}
          onReverseDirect={() => {
            updateActivePreset((p) => ({
              ...p,
              directSamples: reverseDirectSamples(p.directSamples),
            }));
            notifyAction('Reversed Mouse Track', 'info');
          }}
          onUpdateTrigger={(patch) => {
            updateActivePreset((p) => ({
              ...p,
              trigger: { ...p.trigger, ...patch, behavior: 'hold' },
            }));
            if (patch.keyCode) {
              notifyAction(`Trigger Key → ${formatKeyLabel(patch.keyCode)}`, 'active');
            } else if (typeof patch.autoTapEnabled === 'boolean') {
              notifyAction(
                patch.autoTapEnabled ? 'Repeated Left Click: ON' : 'Repeated Left Click: OFF',
                patch.autoTapEnabled ? 'active' : 'warn',
              );
            }
          }}
          onUpdateBackground={(patch) =>
            updateActivePreset((p) => ({
              ...p,
              background: { ...p.background, ...patch },
            }))
          }
          onSelectBuiltinBackground={handleSelectBuiltinBackground}
          onUploadBackgroundFile={handleUploadBackgroundFile}
          onSelectPreset={handleSelectPreset}
          onRenamePreset={handleRenamePreset}
          onCreatePreset={handleCreatePreset}
          onDuplicatePreset={handleDuplicatePreset}
          onDeletePreset={handleDeletePreset}
          onExportPreset={handleExportPreset}
          onExportAllPresets={handleExportAllPresets}
          onExportAhkScript={handleExportAhkScript}
          onExportWindowsBat={handleExportWindowsBat}
          onExportLauncherBat={handleExportLauncherBat}
          onImportPresetText={handleImportPresetText}
          onResetDefaults={handleResetDefaults}
          keybinds={keybinds}
          onUpdateKeybind={handleUpdateKeybind}
          onResetKeybinds={handleResetKeybinds}
          onToggleAutoTapForPreset={(id, enabled) => {
            const target = storeRef.current.presets.find((item) => item.id === id);
            setStore((prev) => ({
              ...prev,
              presets: prev.presets.map((p) =>
                p.id === id
                  ? { ...p, trigger: { ...p.trigger, autoTapEnabled: enabled }, updatedAt: Date.now() }
                  : p,
              ),
            }));
            if (target) {
              notifyAction(
                `Repeated Clicks ${enabled ? 'ON' : 'OFF'} · ${target.name}`,
                enabled ? 'active' : 'warn',
              );
            }
          }}
          onSetAutoTapAllPresets={(enabled) => {
            setStore((prev) => ({
              ...prev,
              presets: prev.presets.map((p) => ({
                ...p,
                trigger: { ...p.trigger, autoTapEnabled: enabled },
                updatedAt: Date.now(),
              })),
            }));
            notifyAction(
              enabled ? 'Repeated Clicks ON for all presets' : 'Repeated Clicks OFF for all presets',
              enabled ? 'active' : 'warn',
            );
          }}
          onCapturingKeyChange={(capturing) => {
            capturingKeyRef.current = capturing;
          }}
          radialWheels={radialWheels}
          onUpdateRadialWheel={handleUpdateRadialWheel}
          onResetRadialWheels={handleResetRadialWheels}
          screenDetectRegion={screenDetectRegion}
          onUpdateScreenDetectRegion={handleUpdateScreenDetectRegion}
          onResetScreenDetectRegion={handleResetScreenDetectRegion}
          autoDetectEnabled={autoDetectEnabled}
          onToggleAutoDetectEnabled={handleToggleAutoDetectEnabled}
        />
      </main>
      <OfflineIndicator />
    </div>
  );
}
