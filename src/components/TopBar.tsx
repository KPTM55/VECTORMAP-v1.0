import React from 'react';
import {
  ChevronDown,
  Play,
  Power,
  RefreshCw,
  SlidersHorizontal,
  SquarePen,
} from 'lucide-react';
import { MappingMode, MappingPreset, WorkspaceMode } from '../types';
import { PWAInstallButton } from './PWAInstallButton';

interface TopBarProps {
  activePreset: MappingPreset;
  presetIndex: number;
  presetCount: number;
  workspaceMode: WorkspaceMode;
  appEnabled: boolean;
  presetMenuOpen: boolean;
  onTogglePresetMenu: () => void;
  onCyclePreset: () => void;
  onChangeMappingMode: (mode: MappingMode) => void;
  onToggleAppEnabled: () => void;
  onToggleWorkspaceMode: () => void;
  onToggleMobileInspector: () => void;
}

export const TopBar: React.FC<TopBarProps> = ({
  activePreset,
  presetIndex,
  presetCount,
  workspaceMode,
  appEnabled,
  presetMenuOpen,
  onTogglePresetMenu,
  onCyclePreset,
  onChangeMappingMode,
  onToggleAppEnabled,
  onToggleWorkspaceMode,
  onToggleMobileInspector,
}) => {
  const modeLabel = activePreset.mode === 'dots' ? 'Dot Graph' : 'Mouse Track';

  return (
    <header className="h-14 shrink-0 border-b border-[#1E2532] bg-[#0F131B] px-3 md:px-5 flex items-center justify-between gap-3 md:gap-6 z-30">
      {/* Zone 1: Always-visible Preset Name at top-left corner + Quick Switch button */}
      <div className="flex items-center gap-2 md:gap-3 min-w-0">
        <button
          type="button"
          onClick={onTogglePresetMenu}
          aria-expanded={presetMenuOpen}
          aria-haspopup="dialog"
          aria-label={`Active preset: ${activePreset.name}. Open preset menu`}
          className="group flex items-center gap-1.5 min-w-0 rounded-lg py-1.5 px-2 -ml-2 hover:bg-[#19202D] transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400"
        >
          <span
            data-testid="active-preset-name"
            style={{ fontFamily: 'var(--font-display)' }}
            className="text-[16px] md:text-[18px] font-semibold tracking-tight text-slate-50 truncate max-w-[140px] sm:max-w-[220px] md:max-w-[260px]"
          >
            {activePreset.name}
          </span>
          <ChevronDown
            className={`w-4 h-4 text-slate-400 group-hover:text-slate-200 shrink-0 transition-transform ${
              presetMenuOpen ? 'rotate-180' : ''
            }`}
          />
        </button>

        <span
          aria-hidden="true"
          className="hidden lg:inline text-slate-600 text-xs select-none"
        >
          ·
        </span>
        <span className="hidden lg:inline text-xs text-slate-400 whitespace-nowrap shrink-0 tabular-nums">
          {modeLabel} ({presetIndex + 1}/{presetCount})
        </span>

        <button
          type="button"
          onClick={onCyclePreset}
          title="Quickly switch to next preset (PC shortcuts: [ / ] or 1–9)"
          aria-label="Switch Preset"
          className="inline-flex items-center gap-1.5 rounded-lg border border-[#283244] bg-[#161C27] hover:bg-[#1F2736] hover:border-[#364359] text-slate-200 text-xs font-medium px-2.5 md:px-3 py-1.5 transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400"
        >
          <RefreshCw className="w-3.5 h-3.5 text-sky-400" />
          <span className="hidden sm:inline">Switch Preset</span>
          <span className="sm:hidden">Switch</span>
        </button>
      </div>

      {/* Zone 2: Mapping Mode Selector */}
      <div
        role="group"
        aria-label="Mapping mode"
        className="hidden md:flex items-center p-1 rounded-lg bg-[#0A0D12] border border-[#1E2532] shrink-0"
      >
        <button
          type="button"
          onClick={() => onChangeMappingMode('dots')}
          aria-pressed={activePreset.mode === 'dots'}
          className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400 ${
            activePreset.mode === 'dots'
              ? 'bg-[#1D2535] text-slate-50'
              : 'text-slate-400 hover:text-slate-200'
          }`}
        >
          Dot Graph
        </button>
        <button
          type="button"
          onClick={() => onChangeMappingMode('direct')}
          aria-pressed={activePreset.mode === 'direct'}
          className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400 ${
            activePreset.mode === 'direct'
              ? 'bg-[#1D2535] text-slate-50'
              : 'text-slate-400 hover:text-slate-200'
          }`}
        >
          Mouse Track
        </button>
      </div>

      {/* Zone 3: Primary Mode Action + Mobile Inspector Toggle */}
      <div className="flex items-center gap-2 shrink-0">
        <PWAInstallButton variant="header" />
        <button
          type="button"
          data-testid="app-power-button"
          onClick={onToggleAppEnabled}
          aria-pressed={appEnabled}
          title={
            appEnabled
              ? 'Turn OFF application functioning (pause trigger execution)'
              : 'Turn ON application functioning'
          }
          className={`inline-flex items-center gap-1.5 rounded-lg border text-xs font-semibold px-2.5 md:px-3 py-2 transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400 ${
            appEnabled
              ? 'border-emerald-500/50 bg-emerald-500/15 text-emerald-300 hover:bg-emerald-500/20'
              : 'border-amber-500/50 bg-amber-500/15 text-amber-300 hover:bg-amber-500/20'
          }`}
        >
          <Power className="w-3.5 h-3.5" />
          <span className="hidden sm:inline">{appEnabled ? 'App ON' : 'App OFF'}</span>
          <span className="sm:hidden">{appEnabled ? 'ON' : 'OFF'}</span>
        </button>

        <button
          type="button"
          onClick={onToggleMobileInspector}
          aria-label="Toggle controls panel"
          className="lg:hidden inline-flex items-center justify-center rounded-lg border border-[#283244] bg-[#161C27] hover:bg-[#1F2736] text-slate-200 p-2 transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400"
        >
          <SlidersHorizontal className="w-4 h-4" />
        </button>

        <button
          type="button"
          data-testid="workspace-mode-toggle"
          onClick={onToggleWorkspaceMode}
          className={`inline-flex items-center gap-1.5 rounded-lg text-xs font-semibold px-3.5 py-2 transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400 ${
            workspaceMode === 'test'
              ? 'bg-[#1D2636] border border-sky-400/50 text-sky-300 hover:bg-[#242F42]'
              : 'bg-sky-500 hover:bg-sky-400 text-[#071018]'
          }`}
        >
          {workspaceMode === 'test' ? (
            <>
              <SquarePen className="w-3.5 h-3.5" />
              <span className="hidden sm:inline">Edit Map</span>
              <span className="sm:hidden">Edit</span>
            </>
          ) : (
            <>
              <Play className="w-3.5 h-3.5 fill-current" />
              <span className="hidden sm:inline">Live Test</span>
              <span className="sm:hidden">Test</span>
            </>
          )}
        </button>
      </div>
    </header>
  );
};
