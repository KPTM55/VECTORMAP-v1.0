import React, { useEffect, useRef, useState } from 'react';
import { Check, Copy, Plus, Trash2 } from 'lucide-react';
import { MappingPreset } from '../types';

interface PresetPopoverProps {
  open: boolean;
  presets: MappingPreset[];
  activePresetId: string;
  onClose: () => void;
  onSelect: (id: string) => void;
  onCreate: (name: string) => void;
  onDuplicate: (id: string) => void;
  onDelete: (id: string) => void;
}

export const PresetPopover: React.FC<PresetPopoverProps> = ({
  open,
  presets,
  activePresetId,
  onClose,
  onSelect,
  onCreate,
  onDuplicate,
  onDelete,
}) => {
  const [newName, setNewName] = useState('');
  const panelRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const handlePointerDown = (e: MouseEvent) => {
      if (panelRef.current && !panelRef.current.contains(e.target as Node)) {
        onClose();
      }
    };
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('mousedown', handlePointerDown);
    window.addEventListener('keydown', handleKeyDown);
    return () => {
      window.removeEventListener('mousedown', handlePointerDown);
      window.removeEventListener('keydown', handleKeyDown);
    };
  }, [open, onClose]);

  if (!open) return null;

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = newName.trim();
    if (!trimmed) return;
    onCreate(trimmed);
    setNewName('');
  };

  return (
    <div
      ref={panelRef}
      role="dialog"
      aria-label="Presets menu"
      className="fixed left-3 top-[58px] z-50 w-[300px] max-w-[calc(100vw-24px)] rounded-xl border border-[#283142] bg-[#131822] shadow-2xl shadow-black/50"
    >
      <div className="px-4 py-3 border-b border-[#202735] flex items-center justify-between">
        <h2 className="text-xs font-semibold text-slate-200 tracking-wide">
          Mapping Presets
        </h2>
        <span className="text-[11px] text-slate-400 tabular-nums">
          {presets.length} saved
        </span>
      </div>

      <div className="max-h-[260px] overflow-y-auto vm-scroll py-1.5">
        {presets.map((preset) => {
          const isActive = preset.id === activePresetId;
          const summary =
            preset.mode === 'dots'
              ? `Dot Graph · ${preset.dots.length} dots`
              : `Mouse Track · ${preset.dots.length} dots`;
          return (
            <div
              key={preset.id}
              className={`group flex items-center gap-2 px-3 py-2 transition-colors ${
                isActive ? 'bg-sky-500/12' : 'hover:bg-[#1A212E]'
              }`}
            >
              <button
                type="button"
                onClick={() => {
                  onSelect(preset.id);
                  onClose();
                }}
                className="flex-1 min-w-0 text-left flex items-center gap-2.5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400 rounded-md py-0.5"
              >
                <span className="w-4 shrink-0 flex items-center justify-center text-sky-400">
                  {isActive && <Check className="w-3.5 h-3.5" />}
                </span>
                <span className="min-w-0 flex-1">
                  <span
                    className={`block text-[13px] font-medium truncate ${
                      isActive ? 'text-slate-50' : 'text-slate-200'
                    }`}
                  >
                    {preset.name}
                  </span>
                  <span className="block text-[11px] text-slate-400 truncate tabular-nums">
                    {summary}
                  </span>
                </span>
              </button>
              <div className="flex items-center gap-0.5 shrink-0 opacity-75 group-hover:opacity-100">
                <button
                  type="button"
                  onClick={() => onDuplicate(preset.id)}
                  aria-label={`Duplicate ${preset.name}`}
                  title="Duplicate preset"
                  className="p-1.5 rounded-md text-slate-400 hover:text-slate-100 hover:bg-[#252E3F] transition-colors"
                >
                  <Copy className="w-3.5 h-3.5" />
                </button>
                <button
                  type="button"
                  onClick={() => onDelete(preset.id)}
                  disabled={presets.length <= 1}
                  aria-label={`Delete ${preset.name}`}
                  title={presets.length <= 1 ? 'At least one preset is required' : 'Delete preset'}
                  className="p-1.5 rounded-md text-slate-400 hover:text-rose-400 hover:bg-rose-500/10 disabled:opacity-30 transition-colors"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              </div>
            </div>
          );
        })}
      </div>

      <form
        onSubmit={handleSubmit}
        className="p-3 border-t border-[#202735] flex items-center gap-2"
      >
        <input
          type="text"
          value={newName}
          onChange={(e) => setNewName(e.target.value)}
          placeholder="New preset name..."
          aria-label="New preset name"
          maxLength={36}
          className="flex-1 min-w-0 rounded-lg border border-[#2A3446] bg-[#0D1118] px-3 py-1.5 text-xs text-slate-100 placeholder:text-slate-500 focus:outline-none focus:border-sky-400"
        />
        <button
          type="submit"
          disabled={!newName.trim()}
          aria-label="Create preset"
          className="inline-flex items-center gap-1 rounded-lg bg-sky-500 hover:bg-sky-400 disabled:bg-[#232B3A] disabled:text-slate-500 text-[#071018] font-semibold text-xs px-3 py-1.5 transition-colors whitespace-nowrap shrink-0"
        >
          <Plus className="w-3.5 h-3.5" />
          Add
        </button>
      </form>
    </div>
  );
};
