import React, { useEffect, useMemo, useRef } from 'react';
import { MappingPreset, RadialWheelConfig } from '../types';
import {
  buildRadialSlices,
  formatWheelKeyLabel,
  getNextWheelIndex,
  getRadialSliceIndexFromVector,
  getSliceAngleDeg,
  presetToRadialInput,
} from '../lib/radialMenu';

export const RADIAL_VIEWBOX_SIZE = 620;
export const RADIAL_OUTER_RADIUS = 266;
export const RADIAL_INNER_RADIUS = 96;

interface RadialPresetMenuProps {
  open: boolean;
  wheels: RadialWheelConfig[];
  activeWheelIndex: number;
  allPresets: MappingPreset[];
  activePresetId: string;
  hoveredIndex: number | null;
  aimVector: { x: number; y: number };
  onWheelIndexChange: (index: number) => void;
  onHoverIndexChange: (index: number | null) => void;
  onAimVectorChange: (vec: { x: number; y: number }) => void;
  onCancel: () => void;
}

function buildMiniPreviewPath(points: { x: number; y: number }[], size = 44): string {
  if (points.length < 2) return '';
  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  for (const pt of points) {
    if (pt.x < minX) minX = pt.x;
    if (pt.x > maxX) maxX = pt.x;
    if (pt.y < minY) minY = pt.y;
    if (pt.y > maxY) maxY = pt.y;
  }
  const span = Math.max(maxX - minX, maxY - minY, 0.01);
  const scale = size / span;
  const cx = (minX + maxX) / 2;
  const cy = (minY + maxY) / 2;
  return points
    .map((pt, i) => {
      const x = (pt.x - cx) * scale;
      const y = (pt.y - cy) * scale;
      return `${i === 0 ? 'M' : 'L'} ${x.toFixed(1)} ${y.toFixed(1)}`;
    })
    .join(' ');
}

function truncateLabel(name: string, maxLen: number): string {
  if (name.length <= maxLen) return name;
  return `${name.slice(0, Math.max(1, maxLen - 1))}…`;
}

export const RadialPresetMenu: React.FC<RadialPresetMenuProps> = ({
  open,
  wheels,
  activeWheelIndex,
  allPresets,
  activePresetId,
  hoveredIndex,
  aimVector,
  onWheelIndexChange,
  onHoverIndexChange,
  onAimVectorChange,
  onCancel,
}) => {
  const svgRef = useRef<SVGSVGElement>(null);
  const aimLineRef = useRef<SVGLineElement>(null);
  const aimDotRef = useRef<SVGCircleElement>(null);
  const originRef = useRef<{ x: number; y: number } | null>(null);
  const smoothAimRef = useRef<{ x: number; y: number }>({ x: 0, y: 0 });
  const hoveredRef = useRef<number | null>(hoveredIndex);
  hoveredRef.current = hoveredIndex;
  const activeWheelRef = useRef<number>(activeWheelIndex);
  activeWheelRef.current = activeWheelIndex;
  const aimRef = useRef<{ x: number; y: number }>(aimVector);
  aimRef.current = aimVector;

  const safeWheelIndex = wheels.length > 0 ? Math.min(Math.max(0, activeWheelIndex), wheels.length - 1) : 0;
  const activeWheel = wheels[safeWheelIndex] ?? { id: 'wheel_1', name: 'Wheel 1', openKey: 'Digit1', presetIds: [] };

  const wheelPresets = useMemo(() => {
    const map = new Map(allPresets.map((p) => [p.id, p]));
    return activeWheel.presetIds
      .map((id) => map.get(id))
      .filter((p): p is MappingPreset => Boolean(p));
  }, [activeWheel.presetIds, allPresets]);

  const wheelPresetsLenRef = useRef<number>(wheelPresets.length);
  wheelPresetsLenRef.current = wheelPresets.length;

  const slices = useMemo(
    () =>
      buildRadialSlices(wheelPresets.map(presetToRadialInput), {
        outerRadius: RADIAL_OUTER_RADIUS,
        innerRadius: RADIAL_INNER_RADIUS,
      }),
    [wheelPresets],
  );

  // Recalculate hovered slice immediately when switching wheels via key/tab/scroll
  useEffect(() => {
    if (!open) return;
    if (wheelPresets.length === 0) {
      if (hoveredRef.current !== null) onHoverIndexChange(null);
      return;
    }
    const nextIdx = getRadialSliceIndexFromVector(
      aimRef.current.x,
      aimRef.current.y,
      wheelPresets.length,
      RADIAL_INNER_RADIUS,
    );
    if (nextIdx !== hoveredRef.current) {
      onHoverIndexChange(nextIdx);
    }
  }, [open, safeWheelIndex, wheelPresets.length, onHoverIndexChange]);

  const sliceAngleDeg = getSliceAngleDeg(wheelPresets.length);
  const currentPreset = allPresets.find((p) => p.id === activePresetId) ?? allPresets[0] ?? null;
  const hoveredSlice = hoveredIndex !== null ? slices[hoveredIndex] ?? null : null;
  const maxLabelLen = wheelPresets.length <= 6 ? 16 : wheelPresets.length <= 12 ? 14 : 13;

  // Center virtual cursor on every open, smooth RAF aim indicator, scroll switching, and gamepad polling
  useEffect(() => {
    if (!open) {
      originRef.current = null;
      smoothAimRef.current = { x: 0, y: 0 };
      return;
    }

    // Always reset virtual cursor to dead center when the radial opens
    originRef.current = null;
    smoothAimRef.current = { x: 0, y: 0 };
    aimRef.current = { x: 0, y: 0 };

    const getUnitScale = () => {
      const rect = svgRef.current?.getBoundingClientRect();
      if (!rect || rect.width <= 0) return 1;
      return RADIAL_VIEWBOX_SIZE / rect.width;
    };

    const onMouseMove = (e: MouseEvent) => {
      if (!originRef.current) {
        // Anchor virtual center to the cursor's position at open so aim always begins at dead center
        originRef.current = { x: e.clientX, y: e.clientY };
        return;
      }
      const unitScale = getUnitScale();
      const vx = (e.clientX - originRef.current.x) * unitScale;
      const vy = (e.clientY - originRef.current.y) * unitScale;
      const vLen = Math.hypot(vx, vy);
      const maxLen = RADIAL_OUTER_RADIUS - 12;
      const clampedX = vLen > maxLen ? (vx / vLen) * maxLen : vx;
      const clampedY = vLen > maxLen ? (vy / vLen) * maxLen : vy;

      // Softly recenter anchor if user drags far beyond the outer ring so reversing feels immediate
      if (vLen > maxLen) {
        originRef.current = {
          x: e.clientX - clampedX / unitScale,
          y: e.clientY - clampedY / unitScale,
        };
      }

      aimRef.current = { x: clampedX, y: clampedY };
      const nextIdx = getRadialSliceIndexFromVector(
        clampedX,
        clampedY,
        wheelPresetsLenRef.current,
        RADIAL_INNER_RADIUS,
      );
      if (nextIdx !== hoveredRef.current) {
        onHoverIndexChange(nextIdx);
      }
    };

    const onWheel = (e: WheelEvent) => {
      if (wheels.length <= 1) return;
      e.preventDefault();
      e.stopPropagation();
      const delta = e.deltaY !== 0 ? e.deltaY : e.deltaX;
      if (delta === 0) return;
      const nextWheel = getNextWheelIndex(activeWheelRef.current, delta, wheels.length);
      activeWheelRef.current = nextWheel;
      onWheelIndexChange(nextWheel);
    };

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.preventDefault();
        onCancel();
      }
    };

    let rafId = 0;
    let lastEmitTs = 0;
    const tick = (now: number) => {
      const pads = typeof navigator.getGamepads === 'function' ? navigator.getGamepads() : [];
      for (const pad of pads) {
        if (!pad) continue;
        let ax = pad.axes[0] ?? 0;
        let ay = pad.axes[1] ?? 0;
        if (Math.hypot(ax, ay) < 0.25 && pad.axes.length >= 4) {
          ax = pad.axes[2] ?? 0;
          ay = pad.axes[3] ?? 0;
        }
        const mag = Math.hypot(ax, ay);
        if (mag > 0.08) {
          const nextIdx = getRadialSliceIndexFromVector(ax, ay, wheelPresetsLenRef.current, 0.28);
          const clampedMag = Math.min(1, mag);
          const r = clampedMag * (RADIAL_OUTER_RADIUS - 16);
          aimRef.current = { x: (ax / mag) * r, y: (ay / mag) * r };
          if (nextIdx !== hoveredRef.current) {
            onHoverIndexChange(nextIdx);
          }
          break;
        }
      }

      // Exponential smoothing directly on SVG nodes for zero-jitter 60fps pointer tracking
      const target = aimRef.current;
      const cur = smoothAimRef.current;
      const nextX = cur.x + (target.x - cur.x) * 0.42;
      const nextY = cur.y + (target.y - cur.y) * 0.42;
      smoothAimRef.current = { x: nextX, y: nextY };
      const sMag = Math.hypot(nextX, nextY);
      const showAim = sMag > 6 && wheelPresetsLenRef.current > 0;
      const lineEl = aimLineRef.current;
      const dotEl = aimDotRef.current;
      if (lineEl && dotEl) {
        if (showAim) {
          const ux = nextX / sMag;
          const uy = nextY / sMag;
          const inDz = hoveredRef.current === null;
          const lineStart = Math.min(sMag, RADIAL_INNER_RADIUS);
          lineEl.setAttribute('x1', (ux * lineStart).toFixed(1));
          lineEl.setAttribute('y1', (uy * lineStart).toFixed(1));
          lineEl.setAttribute('x2', nextX.toFixed(1));
          lineEl.setAttribute('y2', nextY.toFixed(1));
          lineEl.setAttribute('opacity', inDz ? '0.4' : '0.65');
          lineEl.setAttribute('stroke', inDz ? '#94A3B8' : '#7DD3FC');
          dotEl.setAttribute('cx', nextX.toFixed(1));
          dotEl.setAttribute('cy', nextY.toFixed(1));
          dotEl.setAttribute('r', inDz ? '4.5' : '5.5');
          dotEl.setAttribute('fill', inDz ? '#94A3B8' : '#38BDF8');
          dotEl.setAttribute('opacity', '1');
        } else {
          lineEl.setAttribute('opacity', '0');
          dotEl.setAttribute('cx', '0');
          dotEl.setAttribute('cy', '0');
          dotEl.setAttribute('r', '3');
          dotEl.setAttribute('fill', '#64748B');
          dotEl.setAttribute('opacity', '0.55');
        }
      }

      // Sync React aim state infrequently only when needed (tests/aria)
      if (now - lastEmitTs > 120 && Math.hypot(target.x - cur.x, target.y - cur.y) > 4) {
        lastEmitTs = now;
        onAimVectorChange({ x: Math.round(target.x), y: Math.round(target.y) });
      }

      rafId = requestAnimationFrame(tick);
    };
    rafId = requestAnimationFrame(tick);

    window.addEventListener('mousemove', onMouseMove);
    window.addEventListener('wheel', onWheel, { passive: false });
    window.addEventListener('keydown', onKeyDown, true);
    return () => {
      cancelAnimationFrame(rafId);
      window.removeEventListener('mousemove', onMouseMove);
      window.removeEventListener('wheel', onWheel);
      window.removeEventListener('keydown', onKeyDown, true);
    };
  }, [open, wheels.length, onWheelIndexChange, onHoverIndexChange, onAimVectorChange, onCancel]);

  if (!open) return null;

  const miniPath = hoveredSlice ? buildMiniPreviewPath(hoveredSlice.pathPoints, 48) : '';
  const half = RADIAL_VIEWBOX_SIZE / 2;
  const inDeadzone = hoveredIndex === null;

  return (
    <div
      role="dialog"
      aria-label="Radial preset wheels"
      aria-modal="true"
      data-testid="radial-menu-overlay"
      data-wheel-index={safeWheelIndex}
      data-wheel-name={activeWheel.name}
      data-wheel-key={formatWheelKeyLabel(activeWheel.openKey)}
      data-hovered-index={hoveredIndex ?? -1}
      data-slice-count={wheelPresets.length}
      className="fixed inset-0 z-50 flex flex-col items-center justify-center bg-[#06090F]/75 backdrop-blur-sm select-none pointer-events-none transition-opacity duration-150"
    >
      {/* 7-Wheel Clickable Switcher Tabs */}
      <div className="mb-2 flex flex-col items-center gap-1.5 pointer-events-auto">
        <div
          className="flex flex-wrap items-center justify-center gap-1 max-w-[92vw]"
          data-testid="radial-wheel-tabs"
        >
          {wheels.map((wheel, idx) => {
            const isActiveWheel = idx === safeWheelIndex;
            const keyLbl = formatWheelKeyLabel(wheel.openKey);
            return (
              <button
                key={wheel.id}
                type="button"
                data-testid={`radial-wheel-tab-${idx}`}
                onClick={() => onWheelIndexChange(idx)}
                className={`inline-flex items-center gap-1 px-2 py-1 rounded-md border text-[11px] font-medium transition-all duration-100 cursor-pointer ${
                  isActiveWheel
                    ? 'border-sky-400/85 bg-sky-500/22 text-sky-100 shadow-[0_0_12px_rgba(56,189,248,0.2)]'
                    : 'border-slate-700/70 bg-[#0B0F17]/80 text-slate-400 hover:text-slate-200 hover:border-slate-500/80'
                }`}
              >
                <span className="font-mono text-[10px] px-1 rounded bg-slate-950/60 text-sky-300/90">
                  {keyLbl}
                </span>
                <span className="max-w-[92px] truncate">{wheel.name}</span>
              </button>
            );
          })}
        </div>
        <div className="flex items-center gap-2.5 text-xs tracking-wide text-slate-300 pointer-events-none">
          <span className="font-semibold text-slate-100">
            Wheel {safeWheelIndex + 1}/{wheels.length} · {activeWheel.name}
          </span>
          <span className="text-slate-500">·</span>
          <span className="font-mono text-sky-300 tabular-nums" data-testid="radial-slice-info">
            {wheelPresets.length > 0
              ? `${wheelPresets.length} slices · ${sliceAngleDeg.toFixed(1)}° each`
              : 'Empty wheel'}
          </span>
        </div>
      </div>

      <svg
        ref={svgRef}
        viewBox={`${-half} ${-half} ${RADIAL_VIEWBOX_SIZE} ${RADIAL_VIEWBOX_SIZE}`}
        className="w-[min(82vw,72vh,548px)] h-[min(82vw,72vh,548px)] overflow-visible drop-shadow-[0_24px_60px_rgba(0,0,0,0.65)] transition-transform duration-150 ease-out"
      >
        {/* Outer subtle framing ring */}
        <circle
          cx={0}
          cy={0}
          r={RADIAL_OUTER_RADIUS + 8}
          fill="#090D15"
          fillOpacity={0.62}
          stroke="#1E293B"
          strokeWidth={1.5}
        />

        {wheelPresets.length === 0 && (
          <circle
            cx={0}
            cy={0}
            r={RADIAL_OUTER_RADIUS}
            fill="rgba(16, 22, 33, 0.85)"
            stroke="rgba(51, 65, 85, 0.65)"
            strokeWidth={1.5}
            strokeDasharray="6 6"
          />
        )}

        {/* Wedge Slices */}
        {slices.map((slice) => {
          const isHovered = hoveredIndex === slice.index;
          const isCurrent = slice.id === activePresetId;

          return (
            <g key={slice.id} data-testid={`radial-slice-${slice.index}`}>
              <path
                d={slice.pathD}
                className="transition-all duration-100 ease-out"
                fill={
                  isHovered
                    ? 'rgba(56, 189, 248, 0.3)'
                    : isCurrent
                      ? 'rgba(14, 165, 233, 0.14)'
                      : 'rgba(16, 22, 33, 0.9)'
                }
                stroke={
                  isHovered
                    ? '#38BDF8'
                    : isCurrent
                      ? 'rgba(56, 189, 248, 0.55)'
                      : 'rgba(51, 65, 85, 0.55)'
                }
                strokeWidth={isHovered ? 2.2 : 1}
              />

              {isHovered && (
                <path
                  d={slice.outerArcD}
                  fill="none"
                  stroke="#7DD3FC"
                  strokeWidth={4}
                  strokeLinecap="round"
                />
              )}

              <g
                transform={`translate(${slice.labelX}, ${slice.labelY}) rotate(${slice.labelRotationDeg})`}
              >
                <text
                  textAnchor="middle"
                  dominantBaseline="central"
                  fill={isHovered ? '#F8FAFC' : isCurrent ? '#BAE6FD' : '#CBD5E1'}
                  fontSize={slice.fontSize}
                  fontWeight={isHovered || isCurrent ? 700 : 500}
                  fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
                  letterSpacing="0.01em"
                >
                  {truncateLabel(slice.name, maxLabelLen)}
                </text>
              </g>
            </g>
          );
        })}

        {/* Smooth RAF-updated aiming indicator (starts dead center on every open) */}
        <line
          ref={aimLineRef}
          x1={0}
          y1={0}
          x2={0}
          y2={0}
          stroke="#7DD3FC"
          strokeWidth={1.6}
          opacity={0}
        />
        <circle
          ref={aimDotRef}
          cx={0}
          cy={0}
          r={3}
          fill="#64748B"
          stroke="#0B0E14"
          strokeWidth={1.5}
          opacity={0.55}
        />

        {/* Inner Neutral Deadzone Circle */}
        <circle
          cx={0}
          cy={0}
          r={RADIAL_INNER_RADIUS - 3}
          fill="#0B1019"
          stroke={inDeadzone ? '#64748B' : '#38BDF8'}
          strokeWidth={inDeadzone ? 1.5 : 2}
          className="transition-colors duration-100 ease-out"
        />

        {/* Center Preview / Cancel / Empty Readout */}
        {wheelPresets.length === 0 ? (
          <g>
            <text
              x={0}
              y={-10}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#94A3B8"
              fontSize={10.5}
              fontWeight={700}
              letterSpacing="0.1em"
              fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
            >
              NO PRESETS
            </text>
            <text
              x={0}
              y={10}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#CBD5E1"
              fontSize={10.5}
              fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
            >
              Assign in Trigger tab
            </text>
          </g>
        ) : hoveredSlice ? (
          <g>
            {miniPath && (
              <path
                d={miniPath}
                transform="translate(0, -16)"
                fill="none"
                stroke="#38BDF8"
                strokeWidth={2}
                strokeLinecap="round"
                strokeLinejoin="round"
                opacity={0.92}
              />
            )}
            <text
              x={0}
              y={miniPath ? 24 : -2}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#F8FAFC"
              fontSize={13}
              fontWeight={700}
              fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
            >
              {truncateLabel(hoveredSlice.name, 14)}
            </text>
            <text
              x={0}
              y={miniPath ? 42 : 16}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#7DD3FC"
              fontSize={10}
              fontWeight={600}
              fontFamily="ui-monospace, SFMono-Regular, monospace"
            >
              {hoveredSlice.dotCount} dots · {hoveredSlice.speed}×
            </text>
          </g>
        ) : (
          <g>
            <text
              x={0}
              y={-12}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#94A3B8"
              fontSize={10}
              fontWeight={600}
              letterSpacing="0.14em"
              fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
            >
              CANCEL
            </text>
            <text
              x={0}
              y={8}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#E2E8F0"
              fontSize={12.5}
              fontWeight={600}
              fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
            >
              {truncateLabel(currentPreset?.name ?? 'Current', 13)}
            </text>
            <text
              x={0}
              y={26}
              textAnchor="middle"
              dominantBaseline="central"
              fill="#64748B"
              fontSize={9.5}
              fontFamily="ui-sans-serif, system-ui, -apple-system, sans-serif"
            >
              Centered · Inner deadzone
            </text>
          </g>
        )}
      </svg>

      {/* Quiet single-line hint */}
      <div className="mt-3 flex flex-wrap items-center justify-center gap-x-4 gap-y-1 text-[11px] text-slate-400">
        <span>Move cursor or stick from center</span>
        <span className="text-slate-600">·</span>
        <span>
          <span className="font-mono text-slate-200">1–6 / Alt</span> or{' '}
          <span className="font-mono text-slate-200">Scroll</span> to switch radials
        </span>
        <span className="text-slate-600">·</span>
        <span>
          Release <span className="font-mono text-slate-200">{formatWheelKeyLabel(activeWheel.openKey)}</span> to apply
        </span>
      </div>
    </div>
  );
};
