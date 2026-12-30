import React from 'react';
import { CheckCircle2, Info, Zap } from 'lucide-react';
import { ActionToast } from '../types';

interface ActionHudToastProps {
  toast: ActionToast | null;
}

export const ActionHudToast: React.FC<ActionHudToastProps> = ({ toast }) => {
  if (!toast) return null;

  const tone = toast.tone ?? 'info';
  const borderClass =
    tone === 'active'
      ? 'border-sky-400/70 shadow-sky-950/60'
      : tone === 'warn'
        ? 'border-amber-400/70 shadow-amber-950/60'
        : 'border-[#2E3C54] shadow-black/70';

  const textAccent =
    tone === 'active'
      ? 'text-sky-300'
      : tone === 'warn'
        ? 'text-amber-300'
        : 'text-emerald-300';

  return (
    <div
      role="status"
      aria-live="polite"
      aria-atomic="true"
      data-testid="action-hud-toast"
      className="fixed top-[68px] left-4 z-[100] pointer-events-none max-w-[calc(100vw-32px)]"
    >
      <div
        key={toast.id}
        className={`flex items-center gap-2 rounded-lg border bg-[#0E141F]/95 px-3.5 py-2 shadow-2xl backdrop-blur-md ${borderClass}`}
      >
        {tone === 'active' ? (
          <Zap className={`w-3.5 h-3.5 shrink-0 ${textAccent}`} />
        ) : tone === 'warn' ? (
          <Info className={`w-3.5 h-3.5 shrink-0 ${textAccent}`} />
        ) : (
          <CheckCircle2 className={`w-3.5 h-3.5 shrink-0 ${textAccent}`} />
        )}
        <span className="text-xs font-semibold tracking-tight text-slate-50 truncate max-w-[72vw] sm:max-w-[460px]">
          {toast.message}
        </span>
      </div>
    </div>
  );
};
