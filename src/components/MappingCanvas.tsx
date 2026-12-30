import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  Hand,
  ImagePlus,
  Minus,
  Move,
  Play,
  Plus,
  RotateCcw,
  Trash2,
} from 'lucide-react';
import {
  BackgroundConfig,
  DirectSample,
  DotNode,
  LiveTelemetry,
  MappingPreset,
  Point2D,
  WorkspaceMode,
} from '../types';
import {
  buildEffectiveDotPolyline,
  clamp,
  distanceToSegment,
  evaluatePresetAt,
  formatKeyLabel,
  getSegmentMidpoint,
  getSegmentStrokeWidth,
  MAX_MOVEMENT_SCALE,
  MAX_SENSITIVITY,
  MIN_MOVEMENT_SCALE,
  MIN_SENSITIVITY,
  roundTo,
} from '../lib/mapping';

interface MappingCanvasProps {
  preset: MappingPreset;
  workspaceMode: WorkspaceMode;
  appEnabled: boolean;
  selectedDotId: string | null;
  selectedSegmentId: string | null;
  liveTelemetry: LiveTelemetry;
  onSelectDot: (id: string | null) => void;
  onSelectSegment: (id: string | null) => void;
  onAddDot: (pos: Point2D) => void;
  onMoveDot: (id: string, pos: Point2D) => void;
  onDeleteDot: (id: string) => void;
  onUpdateSegmentSensitivity: (id: string, sensitivity: number) => void;
  onUpdateMovementScale: (scaleOrUpdater: number | ((prev: number) => number)) => void;
  onCommitDirectSamples: (samples: DirectSample[], anchor: Point2D) => void;
  onUploadBackgroundFile: (file: File) => void;
  onUpdateBackground: (patch: Partial<BackgroundConfig>) => void;
  onClearDots: () => void;
  onClearDirect: () => void;
  onArenaPointerDown: (clientX: number, clientY: number, el: HTMLDivElement) => void;
  onArenaPointerMove: (
    clientX: number,
    clientY: number,
    movementX: number,
    movementY: number,
  ) => void;
  onArenaPointerUp: () => void;
  onResetLive: () => void;
  showEffectiveGhost: boolean;
  onToggleEffectiveGhost: () => void;
  onResizePixelScale: (pixelScale: number) => void;
  onTriggerTestButtonDown: () => void;
  onTriggerTestButtonUp: () => void;
}

export const MappingCanvas: React.FC<MappingCanvasProps> = ({
  preset,
  workspaceMode,
  appEnabled,
  selectedDotId,
  selectedSegmentId,
  liveTelemetry,
  onSelectDot,
  onSelectSegment,
  onAddDot,
  onMoveDot,
  onDeleteDot,
  onUpdateSegmentSensitivity,
  onUpdateMovementScale,
  onCommitDirectSamples,
  onUploadBackgroundFile,
  onUpdateBackground,
  onClearDots,
  onClearDirect,
  onArenaPointerDown,
  onArenaPointerMove,
  onArenaPointerUp,
  onResetLive,
  showEffectiveGhost,
  onToggleEffectiveGhost,
  onResizePixelScale,
  onTriggerTestButtonDown,
  onTriggerTestButtonUp,
}) => {
  const containerRef = useRef<HTMLDivElement>(null);
  const [size, setSize] = useState({ width: 960, height: 640 });
  const [draggingDotId, setDraggingDotId] = useState<string | null>(null);
  const [isRecording, setIsRecording] = useState(false);
  const [recordingSamples, setRecordingSamples] = useState<DirectSample[]>([]);
  const [recordingAnchor, setRecordingAnchor] = useState<Point2D>({ x: 0, y: 0 });
  const recordStartRef = useRef<number>(0);
  const recordAnchorRef = useRef<Point2D>({ x: 0, y: 0 });
  const [isFileDragging, setIsFileDragging] = useState(false);
  const [bgLoadError, setBgLoadError] = useState(false);
  const [previewPlaying, setPreviewPlaying] = useState(false);
  const [previewPoint, setPreviewPoint] = useState<Point2D | null>(null);
  const [hoveredSegmentId, setHoveredSegmentId] = useState<string | null>(null);
  const [zoom, setZoom] = useState(1);
  const [pan, setPan] = useState<Point2D>({ x: 0, y: 0 });
  const [panMode, setPanMode] = useState(false);
  const [isPanning, setIsPanning] = useState(false);
  const panStartRef = useRef<{ x: number; y: number; origX: number; origY: number } | null>(null);
  const bgToolbarInputRef = useRef<HTMLInputElement>(null);
  const [bgAdjustMode, setBgAdjustMode] = useState(false);
  const [isDraggingBg, setIsDraggingBg] = useState(false);
  const bgDragStartRef = useRef<{ x: number; y: number; origX: number; origY: number } | null>(null);

  const movementScale = preset.trigger.movementScale ?? 1;
  const trackOrigin = preset.trackOrigin ?? { x: 0, y: 0 };
  const showMouseTrack = preset.mode === 'direct' || preset.showTrackOverlay;
  const showDotsLayer = preset.dots.length > 0 || preset.mode === 'dots';

  useEffect(() => {
    setBgLoadError(false);
    if (!preset.background.imageUrl) setBgAdjustMode(false);
  }, [preset.background.imageUrl]);

  // Track canvas container dimensions
  useEffect(() => {
    const el = containerRef.current;
    if (!el) return;
    const updateSize = () => {
      const rect = el.getBoundingClientRect();
      const width = Math.max(240, rect.width);
      const height = Math.max(240, rect.height);
      setSize({ width, height });
      onResizePixelScale(Math.min(width, height) * 0.42);
    };
    updateSize();
    const ro = new ResizeObserver(updateSize);
    ro.observe(el);
    return () => ro.disconnect();
  }, [onResizePixelScale]);

  useEffect(() => {
    setBgLoadError(false);
  }, [preset.background.imageUrl]);

  const cx = size.width / 2;
  const cy = size.height / 2;
  const pixelScale = Math.min(size.width, size.height) * 0.42;
  const effectiveZoom = workspaceMode === 'test' ? 1 : zoom;
  const effectivePan = workspaceMode === 'test' ? { x: 0, y: 0 } : pan;
  const zoomedScale = pixelScale * effectiveZoom;
  const originX = cx + effectivePan.x;
  const originY = cy + effectivePan.y;

  const toScreen = useCallback(
    (p: Point2D): Point2D => ({
      x: originX + p.x * zoomedScale,
      y: originY + p.y * zoomedScale,
    }),
    [originX, originY, zoomedScale],
  );

  const toNorm = useCallback(
    (clientX: number, clientY: number): Point2D => {
      const rect = containerRef.current?.getBoundingClientRect();
      if (!rect) return { x: 0, y: 0 };
      const sx = clientX - rect.left;
      const sy = clientY - rect.top;
      return {
        x: clamp(roundTo((sx - originX) / zoomedScale, 4), -1.15, 1.15),
        y: clamp(roundTo((sy - originY) / zoomedScale, 4), -1.15, 1.15),
      };
    },
    [originX, originY, zoomedScale],
  );

  const applyZoom = useCallback(
    (nextOrUpdater: number | ((prev: number) => number), anchorScreen?: Point2D) => {
      setZoom((prevZoom) => {
        const raw = typeof nextOrUpdater === 'function' ? nextOrUpdater(prevZoom) : nextOrUpdater;
        const nextZoom = clamp(roundTo(raw, 2), 0.5, 8);
        if (nextZoom === prevZoom) return prevZoom;
        const ax = anchorScreen ? anchorScreen.x - cx : 0;
        const ay = anchorScreen ? anchorScreen.y - cy : 0;
        const ratio = nextZoom / prevZoom;
        setPan((prevPan) => ({
          x: roundTo(ax - (ax - prevPan.x) * ratio, 1),
          y: roundTo(ay - (ay - prevPan.y) * ratio, 1),
        }));
        return nextZoom;
      });
    },
    [cx, cy],
  );

  const handleResetView = useCallback(() => {
    setZoom(1);
    setPan({ x: 0, y: 0 });
    setPanMode(false);
  }, []);

  // Stop preview and panning when switching modes or preset
  useEffect(() => {
    setPreviewPlaying(false);
    setPreviewPoint(null);
    setIsPanning(false);
    panStartRef.current = null;
    if (workspaceMode === 'test') setPanMode(false);
  }, [workspaceMode, preset.id, preset.mode]);

  // Edit mode path preview playback
  useEffect(() => {
    if (!previewPlaying) return;
    let raf = 0;
    const startTime = performance.now();
    const step = (now: number) => {
      const elapsed = now - startTime;
      const evalRes = evaluatePresetAt(preset, elapsed, zoomedScale);
      const anchor =
        preset.dots.length > 0
          ? toScreen(preset.dots[0])
          : toScreen(trackOrigin);
      setPreviewPoint({
        x: anchor.x + evalRes.offset.x,
        y: anchor.y + evalRes.offset.y,
      });
      if (evalRes.finished && !preset.trigger.loopWhileHeld) {
        setPreviewPlaying(false);
        setTimeout(() => setPreviewPoint(null), 350);
        return;
      }
      raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => cancelAnimationFrame(raf);
  }, [previewPlaying, preset, zoomedScale, toScreen, trackOrigin]);

  // Effective sensitivity & movementScale-resized polyline for Dot Graph visualization
  const effectivePolyline = useMemo(() => {
    if (preset.dots.length < 2) return [];
    return buildEffectiveDotPolyline(
      preset.dots,
      preset.segments,
      preset.trigger.sensitivityX,
      preset.trigger.sensitivityY,
      preset.trigger.invertY,
      movementScale,
    ).map(toScreen);
  }, [
    preset.dots,
    preset.segments,
    preset.trigger.sensitivityX,
    preset.trigger.sensitivityY,
    preset.trigger.invertY,
    movementScale,
    toScreen,
  ]);

  const effectivePathD = useMemo(() => {
    if (effectivePolyline.length < 2) return '';
    return effectivePolyline
      .map((p, i) => `${i === 0 ? 'M' : 'L'} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`)
      .join(' ');
  }, [effectivePolyline]);

  // Direct mouse track samples (active recording or saved preset samples)
  const shownDirectSamples = isRecording ? recordingSamples : preset.directSamples;
  const activeTrackAnchor = isRecording ? recordingAnchor : trackOrigin;

  const directPathD = useMemo(() => {
    if (shownDirectSamples.length < 2) return '';
    const anchorPx = toScreen(activeTrackAnchor);
    return shownDirectSamples
      .map((s, i) => {
        const sx = anchorPx.x + s.x * zoomedScale;
        const sy = anchorPx.y + s.y * zoomedScale;
        return `${i === 0 ? 'M' : 'L'} ${sx.toFixed(1)} ${sy.toFixed(1)}`;
      })
      .join(' ');
  }, [shownDirectSamples, activeTrackAnchor, toScreen, zoomedScale]);

  // Directional chevrons for mouse track
  const directChevrons = useMemo(() => {
    if (shownDirectSamples.length < 6) return [];
    const anchorPx = toScreen(activeTrackAnchor);
    const count = Math.min(5, Math.floor(shownDirectSamples.length / 5));
    const items: { x: number; y: number; angleDeg: number }[] = [];
    for (let k = 1; k <= count; k++) {
      const idx = Math.floor((k / (count + 1)) * (shownDirectSamples.length - 1));
      const prev = shownDirectSamples[Math.max(0, idx - 1)];
      const next = shownDirectSamples[Math.min(shownDirectSamples.length - 1, idx + 1)];
      const x = anchorPx.x + shownDirectSamples[idx].x * zoomedScale;
      const y = anchorPx.y + shownDirectSamples[idx].y * zoomedScale;
      const dx = next.x - prev.x;
      const dy = next.y - prev.y;
      if (Math.hypot(dx, dy) > 1e-4) {
        items.push({ x, y, angleDeg: (Math.atan2(dy, dx) * 180) / Math.PI });
      }
    }
    return items;
  }, [shownDirectSamples, activeTrackAnchor, toScreen, zoomedScale]);

  // Ctrl/Meta + Wheel resizes overall movement; Adjust BG zooms background; plain/Alt + Wheel zooms canvas around cursor
  const handleCanvasWheelRef = useRef<(e: WheelEvent) => void>(() => {});
  handleCanvasWheelRef.current = (e: WheelEvent) => {
    if (workspaceMode !== 'edit') return;
    if (e.ctrlKey || e.metaKey) {
      e.preventDefault();
      const delta = e.deltaY < 0 ? 0.05 : -0.05;
      onUpdateMovementScale((prev) =>
        clamp(roundTo(prev + delta, 2), MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE),
      );
      return;
    }
    if (bgAdjustMode && preset.background.imageUrl) {
      e.preventDefault();
      const delta = e.deltaY < 0 ? 0.1 : -0.1;
      onUpdateBackground({
        scale: clamp(roundTo(preset.background.scale + delta, 2), 0.25, 4.0),
      });
      return;
    }
    e.preventDefault();
    const rect = containerRef.current?.getBoundingClientRect();
    const anchor = rect ? { x: e.clientX - rect.left, y: e.clientY - rect.top } : undefined;
    const step = e.deltaY < 0 ? 0.2 : -0.2;
    applyZoom((prev) => prev + step, anchor);
  };

  useEffect(() => {
    const el = containerRef.current;
    if (!el) return;
    const listener = (e: WheelEvent) => handleCanvasWheelRef.current(e);
    el.addEventListener('wheel', listener, { passive: false });
    return () => el.removeEventListener('wheel', listener);
  }, []);

  // Pointer handlers on stage
  const handleStagePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if ((e.target as HTMLElement).closest('button, input, label, select')) return;

    // Adjust BG drag mode moves background image directly without affecting dots
    if (workspaceMode === 'edit' && bgAdjustMode && preset.background.imageUrl && e.button === 0) {
      e.preventDefault();
      bgDragStartRef.current = {
        x: e.clientX,
        y: e.clientY,
        origX: preset.background.offsetX ?? 0,
        origY: preset.background.offsetY ?? 0,
      };
      setIsDraggingBg(true);
      (e.currentTarget as HTMLDivElement).setPointerCapture(e.pointerId);
      return;
    }

    // Middle-drag, Shift+drag, or Pan tool drags the zoomed canvas
    if (workspaceMode === 'edit' && (e.button === 1 || (e.button === 0 && (panMode || e.shiftKey)))) {
      e.preventDefault();
      panStartRef.current = { x: e.clientX, y: e.clientY, origX: pan.x, origY: pan.y };
      setIsPanning(true);
      (e.currentTarget as HTMLDivElement).setPointerCapture(e.pointerId);
      return;
    }

    if (workspaceMode === 'test') {
      const boundButton =
        preset.trigger.keyCode === 'MouseRight'
          ? 2
          : preset.trigger.keyCode === 'MouseMiddle'
            ? 1
            : 0;
      if (e.button === boundButton && containerRef.current) {
        onArenaPointerDown(e.clientX, e.clientY, containerRef.current);
      }
      return;
    }

    if (e.button !== 0) return;

    if (preset.mode === 'direct') {
      const norm = toNorm(e.clientX, e.clientY);
      recordStartRef.current = performance.now();
      recordAnchorRef.current = norm;
      setRecordingAnchor(norm);
      setIsRecording(true);
      setRecordingSamples([{ t: 0, x: 0, y: 0 }]);
      (e.currentTarget as HTMLDivElement).setPointerCapture(e.pointerId);
      return;
    }

    // Dot Graph edit mode
    const norm = toNorm(e.clientX, e.clientY);
    const screenPt = toScreen(norm);

    for (let i = 0; i < preset.segments.length; i++) {
      const seg = preset.segments[i];
      const from = preset.dots[i];
      const to = preset.dots[i + 1];
      if (!from || !to) continue;
      const dist = distanceToSegment(screenPt, toScreen(from), toScreen(to));
      if (dist < 13) {
        onSelectSegment(seg.id);
        onSelectDot(null);
        return;
      }
    }

    onAddDot(norm);
  };

  const handleStagePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (isDraggingBg && bgDragStartRef.current) {
      const dx = (e.clientX - bgDragStartRef.current.x) / effectiveZoom;
      const dy = (e.clientY - bgDragStartRef.current.y) / effectiveZoom;
      onUpdateBackground({
        offsetX: clamp(Math.round(bgDragStartRef.current.origX + dx), -500, 500),
        offsetY: clamp(Math.round(bgDragStartRef.current.origY + dy), -500, 500),
      });
      return;
    }

    if (isPanning && panStartRef.current) {
      setPan({
        x: roundTo(panStartRef.current.origX + (e.clientX - panStartRef.current.x), 1),
        y: roundTo(panStartRef.current.origY + (e.clientY - panStartRef.current.y), 1),
      });
      return;
    }

    if (workspaceMode === 'test') {
      onArenaPointerMove(e.clientX, e.clientY, e.movementX, e.movementY);
      return;
    }

    if (draggingDotId) {
      onMoveDot(draggingDotId, toNorm(e.clientX, e.clientY));
      return;
    }

    if (isRecording && preset.mode === 'direct') {
      const norm = toNorm(e.clientX, e.clientY);
      const t = Math.round(performance.now() - recordStartRef.current);
      const relX = roundTo(norm.x - recordAnchorRef.current.x, 4);
      const relY = roundTo(norm.y - recordAnchorRef.current.y, 4);
      setRecordingSamples((prev) => {
        const last = prev[prev.length - 1];
        if (last && Math.hypot(relX - last.x, relY - last.y) < 0.008 && t - last.t < 24) {
          return prev;
        }
        return [...prev, { t, x: relX, y: relY }];
      });
    }
  };

  const handleStagePointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    if (isDraggingBg) {
      setIsDraggingBg(false);
      bgDragStartRef.current = null;
      try {
        (e.currentTarget as HTMLDivElement).releasePointerCapture(e.pointerId);
      } catch {
        // Ignore if not captured
      }
      return;
    }

    if (isPanning) {
      setIsPanning(false);
      panStartRef.current = null;
      try {
        (e.currentTarget as HTMLDivElement).releasePointerCapture(e.pointerId);
      } catch {
        // Ignore if not captured
      }
      return;
    }

    if (workspaceMode === 'test') {
      onArenaPointerUp();
      return;
    }

    if (draggingDotId) {
      setDraggingDotId(null);
      return;
    }

    if (isRecording) {
      setIsRecording(false);
      if (recordingSamples.length >= 2) {
        onCommitDirectSamples(recordingSamples, recordAnchorRef.current);
      }
      setRecordingSamples([]);
      try {
        (e.currentTarget as HTMLDivElement).releasePointerCapture(e.pointerId);
      } catch {
        // Ignore if not captured
      }
    }
  };

  const handleDotPointerDown = (e: React.PointerEvent, dot: DotNode) => {
    if (workspaceMode !== 'edit') return;
    if (panMode || e.button === 1 || e.shiftKey) return;
    e.stopPropagation();
    if (e.button === 2) {
      onDeleteDot(dot.id);
      return;
    }
    if (e.button !== 0) return;
    onSelectDot(dot.id);
    onSelectSegment(null);
    setDraggingDotId(dot.id);
  };

  const handleSegmentWheel = (e: React.WheelEvent, segId: string, currentSens: number) => {
    if (workspaceMode !== 'edit') return;
    if (e.ctrlKey || e.metaKey || e.altKey) return; // Let outer handler resize overall movement
    e.preventDefault();
    e.stopPropagation();
    const delta = e.deltaY < 0 ? 0.05 : -0.05;
    onSelectSegment(segId);
    onSelectDot(null);
    onUpdateSegmentSensitivity(
      segId,
      clamp(roundTo(currentSens + delta, 2), MIN_SENSITIVITY, MAX_SENSITIVITY),
    );
  };

  // Drag & drop custom background image onto canvas
  const handleDragOver = (e: React.DragEvent) => {
    e.preventDefault();
    if (!isFileDragging) setIsFileDragging(true);
  };

  const handleDragLeave = (e: React.DragEvent) => {
    if (e.currentTarget.contains(e.relatedTarget as Node)) return;
    setIsFileDragging(false);
  };

  const handleDrop = (e: React.DragEvent) => {
    e.preventDefault();
    setIsFileDragging(false);
    const file = e.dataTransfer.files?.[0];
    if (file && file.type.startsWith('image/')) {
      onUploadBackgroundFile(file);
    }
  };

  // PC keyboard Delete + Arrow-key nudge shortcuts for selected dot
  useEffect(() => {
    if (workspaceMode !== 'edit') return;
    const onKey = (e: KeyboardEvent) => {
      if (
        document.activeElement instanceof HTMLInputElement ||
        document.activeElement instanceof HTMLTextAreaElement ||
        document.activeElement instanceof HTMLSelectElement
      ) {
        return;
      }
      if (!selectedDotId) return;

      if (e.key === 'Delete' || e.key === 'Backspace') {
        e.preventDefault();
        onDeleteDot(selectedDotId);
        return;
      }

      const step = e.shiftKey ? 0.05 : 0.015;
      const dot = preset.dots.find((d) => d.id === selectedDotId);
      if (!dot) return;

      if (e.key === 'ArrowLeft') {
        e.preventDefault();
        onMoveDot(dot.id, { x: clamp(roundTo(dot.x - step, 4), -1.15, 1.15), y: dot.y });
      } else if (e.key === 'ArrowRight') {
        e.preventDefault();
        onMoveDot(dot.id, { x: clamp(roundTo(dot.x + step, 4), -1.15, 1.15), y: dot.y });
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        onMoveDot(dot.id, { x: dot.x, y: clamp(roundTo(dot.y - step, 4), -1.15, 1.15) });
      } else if (e.key === 'ArrowDown') {
        e.preventDefault();
        onMoveDot(dot.id, { x: dot.x, y: clamp(roundTo(dot.y + step, 4), -1.15, 1.15) });
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [workspaceMode, selectedDotId, preset.dots, onDeleteDot, onMoveDot]);

  const mapPos = {
    x: cx + liveTelemetry.mapOffset.x,
    y: cy + liveTelemetry.mapOffset.y,
  };
  const handPos = {
    x: cx + liveTelemetry.handOffset.x,
    y: cy + liveTelemetry.handOffset.y,
  };
  const combinedPos = {
    x: clamp(cx + liveTelemetry.combinedOffset.x, 22, size.width - 22),
    y: clamp(cy + liveTelemetry.combinedOffset.y, 22, size.height - 22),
  };

  const triggerLabel = formatKeyLabel(preset.trigger.keyCode);
  const trackAnchorPx = toScreen(activeTrackAnchor);

  return (
    <div
      ref={containerRef}
      data-testid="mapping-canvas"
      data-workspace-mode={workspaceMode}
      data-mapping-mode={preset.mode}
      data-hold-state={liveTelemetry.phase}
      onPointerDown={handleStagePointerDown}
      onPointerMove={handleStagePointerMove}
      onPointerUp={handleStagePointerUp}
      onContextMenu={(e) => e.preventDefault()}
      onPointerLeave={() => {
        if (workspaceMode === 'edit' && draggingDotId) setDraggingDotId(null);
      }}
      onDragOver={handleDragOver}
      onDragLeave={handleDragLeave}
      onDrop={handleDrop}
      className={`relative flex-1 min-w-0 min-h-[380px] overflow-hidden select-none bg-[#0B0E14] touch-none ${
        workspaceMode === 'test'
          ? liveTelemetry.active
            ? 'cursor-none'
            : 'cursor-crosshair'
          : isPanning
            ? 'cursor-grabbing'
            : panMode
              ? 'cursor-grab'
              : preset.mode === 'direct'
                ? 'cursor-crosshair'
                : 'cursor-cell'
      }`}
    >
      {/* Background image layer */}
      {preset.background.imageUrl && !bgLoadError && (
        <div
          aria-hidden="true"
          className="absolute inset-0 pointer-events-none flex items-center justify-center overflow-hidden"
        >
          <img
            src={preset.background.imageUrl}
            alt={preset.background.imageName ?? 'Background reference'}
            referrerPolicy="no-referrer"
            onError={() => setBgLoadError(true)}
            className={`w-full h-full object-contain ${
              isDraggingBg ? '' : 'transition-transform duration-150'
            }`}
            style={{
              opacity: preset.background.opacity,
              filter: `brightness(${preset.background.brightness ?? 1}) contrast(${preset.background.contrast ?? 1})`,
              transform: `translate(${effectivePan.x + (preset.background.offsetX ?? 0) * effectiveZoom}px, ${effectivePan.y + (preset.background.offsetY ?? 0) * effectiveZoom}px) scale(${preset.background.scale * effectiveZoom}) rotate(${preset.background.rotation ?? 0}deg)`,
            }}
          />
          <div className="absolute inset-0 bg-[radial-gradient(circle_at_center,transparent_45%,rgba(11,14,20,0.68)_100%)]" />
        </div>
      )}

      {/* Subtle architectural drafting grid & origin axes */}
      <svg
        aria-hidden="true"
        className="absolute inset-0 w-full h-full pointer-events-none"
      >
        <defs>
          <pattern
            id="vm-minor-grid"
            width={40 * effectiveZoom}
            height={40 * effectiveZoom}
            patternUnits="userSpaceOnUse"
            patternTransform={`translate(${originX % (40 * effectiveZoom)}, ${originY % (40 * effectiveZoom)})`}
          >
            <path
              d={`M ${40 * effectiveZoom} 0 L 0 0 0 ${40 * effectiveZoom}`}
              fill="none"
              stroke="rgba(148, 163, 184, 0.055)"
              strokeWidth="1"
            />
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill="url(#vm-minor-grid)" />
        <line
          x1="0"
          y1={originY}
          x2={size.width}
          y2={originY}
          stroke="rgba(148, 163, 184, 0.16)"
          strokeWidth="1"
        />
        <line
          x1={originX}
          y1="0"
          x2={originX}
          y2={size.height}
          stroke="rgba(148, 163, 184, 0.16)"
          strokeWidth="1"
        />
        <circle
          cx={originX}
          cy={originY}
          r={zoomedScale * 0.5}
          fill="none"
          stroke="rgba(148, 163, 184, 0.08)"
          strokeWidth="1"
          strokeDasharray="4 6"
        />
        <circle
          cx={originX}
          cy={originY}
          r={zoomedScale}
          fill="none"
          stroke="rgba(148, 163, 184, 0.09)"
          strokeWidth="1"
          strokeDasharray="4 6"
        />
      </svg>

      {/* Main interactive vector overlay */}
      <svg
        className="absolute inset-0 w-full h-full"
        viewBox={`0 0 ${size.width} ${size.height}`}
      >
        <defs>
          <marker
            id="vm-arrow-map"
            viewBox="0 0 10 10"
            refX="7"
            refY="5"
            markerWidth="5"
            markerHeight="5"
            orient="auto-start-reverse"
          >
            <path d="M 0 1 L 10 5 L 0 9 z" fill="#38BDF8" />
          </marker>
          <marker
            id="vm-arrow-hand"
            viewBox="0 0 10 10"
            refX="7"
            refY="5"
            markerWidth="5"
            markerHeight="5"
            orient="auto-start-reverse"
          >
            <path d="M 0 1 L 10 5 L 0 9 z" fill="#F59E0B" />
          </marker>
        </defs>

        {/* MOUSE TRACK LAYER (visible in Mouse Track mode OR alongside Dot Graph when toggled) */}
        {showMouseTrack && directPathD && (
          <g opacity={workspaceMode === 'test' ? 0.28 : isRecording ? 1 : 0.72}>
            <path
              d={directPathD}
              fill="none"
              stroke={isRecording ? '#FBBF24' : '#F59E0B'}
              strokeWidth={isRecording ? '2.5' : '1.9'}
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeDasharray={preset.mode === 'dots' && !isRecording ? '6 4' : undefined}
            />
            {directChevrons.map((c, idx) => (
              <g
                key={idx}
                transform={`translate(${c.x}, ${c.y}) rotate(${c.angleDeg})`}
              >
                <path
                  d="M -3.5 -3.5 L 3.5 0 L -3.5 3.5"
                  fill="none"
                  stroke="#FDE68A"
                  strokeWidth="1.4"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                />
              </g>
            ))}
            <circle
              cx={trackAnchorPx.x}
              cy={trackAnchorPx.y}
              r="4.5"
              fill="#0B0E14"
              stroke="#F59E0B"
              strokeWidth="1.75"
            />
          </g>
        )}

        {/* DOT GRAPH LAYER (always layered right over the track when dots exist!) */}
        {showDotsLayer && (
          <g opacity={workspaceMode === 'test' ? 0.35 : 1}>
            {/* Resized & sensitivity-scaled effective path ghost */}
            {showEffectiveGhost && effectivePathD && (
              <path
                d={effectivePathD}
                fill="none"
                stroke="#38BDF8"
                strokeWidth="1.6"
                strokeDasharray="5 5"
                opacity={Math.abs(movementScale - 1) > 0.01 ? 0.78 : 0.45}
              />
            )}

            {/* Connected segments */}
            {preset.segments.map((seg, i) => {
              const from = preset.dots[i];
              const to = preset.dots[i + 1];
              if (!from || !to) return null;
              const p1 = toScreen(from);
              const p2 = toScreen(to);
              const mid = getSegmentMidpoint(p1, p2);
              const isSelected = seg.id === selectedSegmentId;
              const isActivePlayback =
                workspaceMode === 'test' &&
                liveTelemetry.active &&
                liveTelemetry.activeSegmentIndex === i;
              const isHovered = seg.id === hoveredSegmentId;
              const strokeWidth = getSegmentStrokeWidth(
                seg.sensitivity,
                isSelected || isActivePlayback,
              );
              const strokeColor = isActivePlayback
                ? '#7DD3FC'
                : isSelected
                  ? '#38BDF8'
                  : isHovered
                    ? '#60A5FA'
                    : seg.sensitivity > 1.5
                      ? '#0EA5E9'
                      : '#94A3B8';

              const segLenPx = Math.hypot(p2.x - p1.x, p2.y - p1.y);
              const showBadge =
                workspaceMode === 'edit' &&
                (size.width >= 480 || isSelected) &&
                (segLenPx >= 48 || isSelected || isHovered);

              return (
                <g
                  key={seg.id}
                  onMouseEnter={() => setHoveredSegmentId(seg.id)}
                  onMouseLeave={() => setHoveredSegmentId(null)}
                  onWheel={(e) => handleSegmentWheel(e, seg.id, seg.sensitivity)}
                  className={workspaceMode === 'edit' ? 'cursor-pointer' : ''}
                >
                  <line
                    x1={p1.x}
                    y1={p1.y}
                    x2={p2.x}
                    y2={p2.y}
                    stroke="transparent"
                    strokeWidth="22"
                    onClick={(e) => {
                      if (workspaceMode !== 'edit') return;
                      e.stopPropagation();
                      onSelectSegment(seg.id);
                      onSelectDot(null);
                    }}
                  />
                  <line
                    x1={p1.x}
                    y1={p1.y}
                    x2={p2.x}
                    y2={p2.y}
                    stroke={strokeColor}
                    strokeWidth={strokeWidth}
                    strokeLinecap="round"
                    markerEnd={workspaceMode === 'edit' ? 'url(#vm-arrow-map)' : undefined}
                    opacity={isSelected || isActivePlayback ? 1 : 0.85}
                  />
                  {showBadge && (
                    <g
                      transform={`translate(${mid.x}, ${mid.y})`}
                      onClick={(e) => {
                        e.stopPropagation();
                        onSelectSegment(seg.id);
                        onSelectDot(null);
                      }}
                    >
                      <rect
                        x="-22"
                        y="-9.5"
                        width="44"
                        height="19"
                        rx="5"
                        fill={isSelected ? '#0C2B42' : '#0F141D'}
                        stroke={isSelected ? '#38BDF8' : '#2C374B'}
                        strokeWidth={isSelected ? '1.5' : '1'}
                      />
                      <text
                        textAnchor="middle"
                        dominantBaseline="central"
                        fill={isSelected ? '#E0F2FE' : '#CBD5E1'}
                        fontSize="10"
                        fontFamily="JetBrains Mono, monospace"
                        fontWeight="500"
                      >
                        {seg.sensitivity.toFixed(2)}×
                      </text>
                    </g>
                  )}
                </g>
              );
            })}

            {/* Dots (nodes) */}
            {preset.dots.map((dot, i) => {
              const pt = toScreen(dot);
              const isSelected = dot.id === selectedDotId;
              const isFirst = i === 0;
              return (
                <g
                  key={dot.id}
                  transform={`translate(${pt.x}, ${pt.y})`}
                  onPointerDown={(e) => handleDotPointerDown(e, dot)}
                  className={workspaceMode === 'edit' ? 'cursor-grab active:cursor-grabbing' : ''}
                >
                  {isSelected && (
                    <circle
                      r="17"
                      fill="rgba(56, 189, 248, 0.14)"
                      stroke="#38BDF8"
                      strokeWidth="1.5"
                    />
                  )}
                  <circle
                    r="11"
                    fill={isFirst ? '#0EA5E9' : isSelected ? '#F8FAFC' : '#161D29'}
                    stroke={isFirst ? '#E0F2FE' : isSelected ? '#38BDF8' : '#CBD5E1'}
                    strokeWidth={isSelected || isFirst ? '2' : '1.5'}
                  />
                  <text
                    textAnchor="middle"
                    dominantBaseline="central"
                    fontSize="10"
                    fontWeight="600"
                    fontFamily="JetBrains Mono, monospace"
                    fill={isFirst ? '#06131E' : isSelected ? '#0B0E14' : '#F1F5F9'}
                  >
                    {i + 1}
                  </text>
                </g>
              );
            })}
          </g>
        )}

        {/* Edit-mode preview playback dot */}
        {workspaceMode === 'edit' && previewPoint && (
          <g transform={`translate(${previewPoint.x}, ${previewPoint.y})`}>
            <circle r="12" fill="rgba(56, 189, 248, 0.25)" />
            <circle r="5" fill="#F8FAFC" stroke="#38BDF8" strokeWidth="2" />
          </g>
        )}

        {/* LIVE TEST MODE OVERLAY */}
        {workspaceMode === 'test' && (
          <g>
            <circle
              cx={cx}
              cy={cy}
              r="7"
              fill="none"
              stroke="#64748B"
              strokeWidth="1.25"
            />
            <circle cx={cx} cy={cy} r="2" fill="#94A3B8" />

            {(Math.abs(liveTelemetry.mapOffset.x) > 0.5 ||
              Math.abs(liveTelemetry.mapOffset.y) > 0.5) && (
              <g>
                <line
                  x1={cx}
                  y1={cy}
                  x2={clamp(mapPos.x, 12, size.width - 12)}
                  y2={clamp(mapPos.y, 12, size.height - 12)}
                  stroke="#38BDF8"
                  strokeWidth="2"
                  strokeDasharray="6 4"
                  markerEnd="url(#vm-arrow-map)"
                />
                <circle
                  cx={clamp(mapPos.x, 12, size.width - 12)}
                  cy={clamp(mapPos.y, 12, size.height - 12)}
                  r="4.5"
                  fill="#0B0E14"
                  stroke="#38BDF8"
                  strokeWidth="2"
                />
              </g>
            )}

            {(Math.abs(liveTelemetry.handOffset.x) > 0.5 ||
              Math.abs(liveTelemetry.handOffset.y) > 0.5) && (
              <g>
                <line
                  x1={cx}
                  y1={cy}
                  x2={clamp(handPos.x, 12, size.width - 12)}
                  y2={clamp(handPos.y, 12, size.height - 12)}
                  stroke="#F59E0B"
                  strokeWidth="1.75"
                  opacity="0.9"
                  markerEnd="url(#vm-arrow-hand)"
                />
                <line
                  x1={clamp(mapPos.x, 12, size.width - 12)}
                  y1={clamp(mapPos.y, 12, size.height - 12)}
                  x2={combinedPos.x}
                  y2={combinedPos.y}
                  stroke="#F59E0B"
                  strokeWidth="1.25"
                  strokeDasharray="3 3"
                  opacity="0.65"
                />
                <circle
                  cx={clamp(handPos.x, 12, size.width - 12)}
                  cy={clamp(handPos.y, 12, size.height - 12)}
                  r="4"
                  fill="#0B0E14"
                  stroke="#F59E0B"
                  strokeWidth="2"
                />
              </g>
            )}

            <g transform={`translate(${combinedPos.x}, ${combinedPos.y})`}>
              {liveTelemetry.tapDown && (
                <circle
                  r="24"
                  fill="rgba(56, 189, 248, 0.16)"
                  stroke="#38BDF8"
                  strokeWidth="2"
                />
              )}
              <circle
                r={liveTelemetry.active ? 14 : 11}
                fill={
                  liveTelemetry.active
                    ? 'rgba(56, 189, 248, 0.14)'
                    : 'rgba(241, 245, 249, 0.06)'
                }
                stroke={liveTelemetry.active ? '#F8FAFC' : '#CBD5E1'}
                strokeWidth="1.75"
              />
              <line x1="-20" y1="0" x2="-7" y2="0" stroke="#F8FAFC" strokeWidth="1.5" />
              <line x1="7" y1="0" x2="20" y2="0" stroke="#F8FAFC" strokeWidth="1.5" />
              <line x1="0" y1="-20" x2="0" y2="-7" stroke="#F8FAFC" strokeWidth="1.5" />
              <line x1="0" y1="7" x2="0" y2="20" stroke="#F8FAFC" strokeWidth="1.5" />
              <circle r="2.2" fill={liveTelemetry.active ? '#38BDF8' : '#F8FAFC'} />
            </g>
          </g>
        )}
      </svg>

      {/* Drag & drop custom background image cue */}
      {isFileDragging && (
        <div className="pointer-events-none absolute inset-4 rounded-xl border-2 border-dashed border-sky-400 bg-sky-950/50 backdrop-blur-[2px] flex flex-col items-center justify-center gap-2 z-20">
          <ImagePlus className="w-8 h-8 text-sky-300" />
          <p className="text-sm font-medium text-sky-100">
            Drop image to set as mapping background
          </p>
        </div>
      )}

      {/* Empty states */}
      {workspaceMode === 'edit' && preset.mode === 'dots' && preset.dots.length === 0 && (
        <div className="pointer-events-none absolute inset-0 flex items-center justify-center p-6">
          <div className="text-center max-w-sm rounded-xl border border-[#242D3E] bg-[#0F131B]/90 px-5 py-4">
            <p className="text-sm font-medium text-slate-100">
              Click anywhere to place your first dot
            </p>
            <p className="text-xs text-slate-400 mt-1">
              Each new dot connects automatically with adjustable segment sensitivity.
            </p>
          </div>
        </div>
      )}

      {workspaceMode === 'edit' &&
        preset.mode === 'direct' &&
        shownDirectSamples.length < 2 && (
          <div className="pointer-events-none absolute inset-0 flex items-center justify-center p-6">
            <div className="text-center max-w-sm rounded-xl border border-[#242D3E] bg-[#0F131B]/90 px-5 py-4">
              <p className="text-sm font-medium text-slate-100">
                Press and drag on the canvas to track your mouse
              </p>
              <p className="text-xs text-slate-400 mt-1">
                {preset.autoDotCount} connected dots will be placed randomly along your
                tracked movement automatically.
              </p>
            </div>
          </div>
        )}

      {/* Floating top-right compact canvas action bar */}
      <div className="absolute top-3 right-3 flex items-center gap-1.5 z-10 flex-wrap justify-end max-w-[calc(100%-24px)]">
        {workspaceMode === 'edit' ? (
          <>
            {/* Quick Overall Movement Resize control */}
            <div
              role="group"
              aria-label="Overall movement size"
              className="inline-flex items-center rounded-lg border border-[#252F40] bg-[#111620]/95 overflow-hidden"
            >
              <button
                type="button"
                aria-label="Shrink overall movement"
                title="Shrink overall movement (Ctrl+Scroll down)"
                onClick={() =>
                  onUpdateMovementScale((prev) =>
                    clamp(roundTo(prev - 0.1, 2), MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE),
                  )
                }
                className="px-1.5 py-1.5 text-slate-300 hover:bg-[#1C2536] hover:text-slate-50 transition-colors"
              >
                <Minus className="w-3 h-3" />
              </button>
              <button
                type="button"
                onClick={() => onUpdateMovementScale(1)}
                title="Reset overall movement size to 1.00×"
                className="px-2 py-1 text-[11px] font-mono text-slate-100 hover:bg-[#1C2536] tabular-nums whitespace-nowrap"
              >
                Size {movementScale.toFixed(2)}×
              </button>
              <button
                type="button"
                aria-label="Increase overall movement"
                title="Increase overall movement (Ctrl+Scroll up)"
                onClick={() =>
                  onUpdateMovementScale((prev) =>
                    clamp(roundTo(prev + 0.1, 2), MIN_MOVEMENT_SCALE, MAX_MOVEMENT_SCALE),
                  )
                }
                className="px-1.5 py-1.5 text-slate-300 hover:bg-[#1C2536] hover:text-slate-50 transition-colors"
              >
                <Plus className="w-3 h-3" />
              </button>
            </div>

            {/* Canvas Zoom & Pan controls (for easily editing up to 60 dots) */}
            <div
              role="group"
              aria-label="Canvas zoom"
              className="inline-flex items-center rounded-lg border border-[#252F40] bg-[#111620]/95 overflow-hidden"
            >
              <button
                type="button"
                aria-label="Zoom out canvas"
                title="Zoom out (Scroll down on empty canvas)"
                onClick={() => applyZoom((prev) => prev - (prev > 2 ? 0.5 : 0.25))}
                className="px-1.5 py-1.5 text-slate-300 hover:bg-[#1C2536] hover:text-slate-50 transition-colors"
              >
                <Minus className="w-3 h-3" />
              </button>
              <button
                type="button"
                onClick={handleResetView}
                title="Reset canvas zoom & pan to 100%"
                className="px-2 py-1 text-[11px] font-mono text-slate-100 hover:bg-[#1C2536] tabular-nums whitespace-nowrap"
              >
                {Math.round(zoom * 100)}%
              </button>
              <button
                type="button"
                aria-label="Zoom in canvas"
                title="Zoom in (Scroll up on empty canvas)"
                onClick={() => applyZoom((prev) => prev + (prev >= 2 ? 0.5 : 0.25))}
                className="px-1.5 py-1.5 text-slate-300 hover:bg-[#1C2536] hover:text-slate-50 transition-colors"
              >
                <Plus className="w-3 h-3" />
              </button>
              <button
                type="button"
                aria-label="Toggle pan tool"
                aria-pressed={panMode}
                title="Pan canvas (or hold Shift + drag / middle mouse)"
                onClick={() => setPanMode((p) => !p)}
                className={`px-1.5 py-1.5 border-l border-[#252F40] transition-colors ${
                  panMode
                    ? 'bg-sky-500/20 text-sky-300'
                    : 'text-slate-300 hover:bg-[#1C2536] hover:text-slate-50'
                }`}
              >
                <Hand className="w-3 h-3" />
              </button>
            </div>

            {preset.dots.length >= 2 && (
              <button
                type="button"
                onClick={onToggleEffectiveGhost}
                title="Toggle resized and sensitivity-scaled preview path"
                aria-pressed={showEffectiveGhost}
                className={`rounded-lg border px-2.5 py-1.5 text-[11px] font-medium transition-colors whitespace-nowrap shrink-0 ${
                  showEffectiveGhost
                    ? 'border-sky-400/50 bg-[#132234] text-sky-200'
                    : 'border-[#252F40] bg-[#111620]/90 text-slate-300 hover:bg-[#192130]'
                }`}
              >
                Scaled Path
              </button>
            )}
            <button
              type="button"
              onClick={() => setPreviewPlaying((p) => !p)}
              disabled={preset.dots.length < 2 && preset.directSamples.length < 2}
              className="inline-flex items-center gap-1 rounded-lg border border-[#252F40] bg-[#111620]/90 hover:bg-[#192130] disabled:opacity-40 text-slate-100 px-2.5 py-1.5 text-[11px] font-medium transition-colors whitespace-nowrap shrink-0"
            >
              <Play className="w-3 h-3 text-sky-400" />
              {previewPlaying ? 'Stop' : 'Preview'}
            </button>
            <input
              ref={bgToolbarInputRef}
              type="file"
              accept="image/*"
              className="hidden"
              onChange={(e) => {
                const file = e.target.files?.[0];
                if (file) onUploadBackgroundFile(file);
                e.target.value = '';
              }}
            />
            <button
              type="button"
              data-testid="canvas-bg-upload-button"
              onClick={() => bgToolbarInputRef.current?.click()}
              title="Add or change background image (or drag & drop an image onto the canvas)"
              className="inline-flex items-center gap-1 rounded-lg border border-[#252F40] bg-[#111620]/90 hover:bg-[#192130] text-slate-200 px-2.5 py-1.5 text-[11px] font-medium transition-colors whitespace-nowrap shrink-0"
            >
              <ImagePlus className="w-3 h-3 text-sky-400" />
              BG Image
            </button>
            {preset.background.imageUrl && (
              <button
                type="button"
                data-testid="canvas-bg-adjust-button"
                aria-pressed={bgAdjustMode}
                onClick={() => {
                  setBgAdjustMode((v) => !v);
                  setPanMode(false);
                }}
                title="Drag canvas to move background image, scroll to zoom it"
                className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1.5 text-[11px] font-medium transition-colors whitespace-nowrap shrink-0 ${
                  bgAdjustMode
                    ? 'border-sky-400/70 bg-sky-500/20 text-sky-200'
                    : 'border-[#252F40] bg-[#111620]/90 hover:bg-[#192130] text-slate-200'
                }`}
              >
                <Move className="w-3 h-3 text-sky-400" />
                {bgAdjustMode ? 'Done BG' : 'Adjust BG'}
              </button>
            )}
            <button
              type="button"
              onClick={preset.mode === 'dots' ? onClearDots : onClearDirect}
              aria-label="Clear path"
              title={preset.mode === 'dots' ? 'Clear dots' : 'Clear mouse track'}
              className="inline-flex items-center gap-1 rounded-lg border border-[#252F40] bg-[#111620]/90 hover:bg-rose-500/15 hover:border-rose-500/40 hover:text-rose-200 text-slate-300 px-2.5 py-1.5 text-[11px] font-medium transition-colors whitespace-nowrap shrink-0"
            >
              <Trash2 className="w-3 h-3" />
              Clear
            </button>
          </>
        ) : (
          <>
            <button
              type="button"
              onPointerDown={onTriggerTestButtonDown}
              onPointerUp={onTriggerTestButtonUp}
              onPointerLeave={() => {
                if (liveTelemetry.active) {
                  onTriggerTestButtonUp();
                }
              }}
              className={`rounded-lg border px-3 py-1.5 text-[11px] font-semibold transition-colors whitespace-nowrap shrink-0 ${
                !appEnabled
                  ? 'border-amber-500/40 bg-amber-500/10 text-amber-300'
                  : liveTelemetry.active
                    ? 'border-sky-300 bg-sky-500 text-[#071018]'
                    : 'border-sky-500/40 bg-[#122031]/95 text-sky-200 hover:bg-[#182B41]'
              }`}
            >
              {!appEnabled ? 'Paused (App OFF)' : `Hold to Run (${triggerLabel})`}
            </button>
            <button
              type="button"
              onClick={onResetLive}
              title="Reset crosshair to origin (shortcut: R)"
              aria-label="Reset crosshair"
              className="inline-flex items-center gap-1 rounded-lg border border-[#252F40] bg-[#111620]/90 hover:bg-[#192130] text-slate-300 px-2.5 py-1.5 text-[11px] font-medium transition-colors whitespace-nowrap shrink-0"
            >
              <RotateCcw className="w-3 h-3" />
              Reset
            </button>
          </>
        )}
      </div>

      {/* Selected segment quick nudge bar in Edit Mode */}
      {workspaceMode === 'edit' &&
        selectedSegmentId &&
        (() => {
          const segIndex = preset.segments.findIndex((s) => s.id === selectedSegmentId);
          const seg = preset.segments[segIndex];
          if (!seg) return null;
          return (
            <div className="absolute bottom-11 left-1/2 -translate-x-1/2 z-10 flex items-center gap-2.5 rounded-lg border border-[#2A3548] bg-[#111620]/95 px-3 py-1.5 shadow-lg shadow-black/40">
              <span className="text-[11px] font-medium text-slate-300 whitespace-nowrap tabular-nums">
                Seg {segIndex + 1}→{segIndex + 2}
              </span>
              <button
                type="button"
                aria-label="Decrease segment sensitivity"
                onClick={() =>
                  onUpdateSegmentSensitivity(
                    seg.id,
                    clamp(roundTo(seg.sensitivity - 0.1, 2), MIN_SENSITIVITY, MAX_SENSITIVITY),
                  )
                }
                className="p-1 rounded bg-[#1B2331] hover:bg-[#253044] text-slate-200"
              >
                <Minus className="w-3 h-3" />
              </button>
              <span className="font-mono text-xs text-sky-300 tabular-nums w-12 text-center">
                {seg.sensitivity.toFixed(2)}×
              </span>
              <button
                type="button"
                aria-label="Increase segment sensitivity"
                onClick={() =>
                  onUpdateSegmentSensitivity(
                    seg.id,
                    clamp(roundTo(seg.sensitivity + 0.1, 2), MIN_SENSITIVITY, MAX_SENSITIVITY),
                  )
                }
                className="p-1 rounded bg-[#1B2331] hover:bg-[#253044] text-slate-200"
              >
                <Plus className="w-3 h-3" />
              </button>
            </div>
          );
        })()}

      {/* Minimal quiet bottom bar */}
      <div className="pointer-events-none absolute inset-x-0 bottom-0 px-3.5 py-2 flex items-center justify-between gap-3 bg-gradient-to-t from-[#0B0E14]/90 to-transparent text-[11px] text-slate-400">
        {workspaceMode === 'edit' ? (
          <span className="truncate">
            {bgAdjustMode && preset.background.imageUrl
              ? 'Adjust BG active — drag canvas to move background · scroll to zoom background · click Done BG when finished'
              : preset.mode === 'dots'
                ? 'Click add dot · Drag move · Scroll zoom · Shift+Drag pan · Scroll line sens · Ctrl+Scroll resize'
                : isRecording
                  ? `Tracking mouse · ${recordingSamples.length} samples (release to place ${preset.autoDotCount} dots)`
                  : `Drag canvas to track mouse & auto-place ${preset.autoDotCount} dots · Scroll zoom · Ctrl+Scroll resize`}
          </span>
        ) : (
          <span className="truncate">
            {!appEnabled
              ? 'Application is OFF — click App OFF in the top bar (or press P) to resume'
              : liveTelemetry.active
                ? 'Active — move your mouse freely to blend hand input · Release to reset'
                : preset.trigger.keyCode.startsWith('Mouse')
                  ? `Hold ${triggerLabel} to run map while controlling mouse`
                  : `Hold ${triggerLabel} or left mouse to run map while controlling mouse`}
          </span>
        )}

        {workspaceMode === 'test' && (
          <div className="hidden sm:flex items-center gap-3 shrink-0 text-[11px]">
            <span className="text-sky-300">Map</span>
            <span aria-hidden="true" className="text-slate-600">
              ·
            </span>
            <span className="text-amber-300">Hand</span>
            <span aria-hidden="true" className="text-slate-600">
              ·
            </span>
            <span className="text-slate-100">Combined</span>
          </div>
        )}
      </div>
    </div>
  );
};
