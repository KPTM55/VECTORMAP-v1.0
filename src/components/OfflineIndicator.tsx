import React from 'react';
import { WifiOff } from 'lucide-react';
import { useOnlineStatus } from '../hooks/useOnlineStatus';

export const OfflineIndicator: React.FC = () => {
  const isOnline = useOnlineStatus();
  if (isOnline) return null;

  return (
    <div
      role="status"
      aria-live="polite"
      className="fixed bottom-12 left-3 z-50 inline-flex items-center gap-2 rounded-lg border border-amber-500/40 bg-[#1B160B]/95 px-3 py-1.5 text-[11px] font-medium text-amber-200 shadow-lg"
    >
      <WifiOff className="w-3.5 h-3.5 text-amber-400" />
      <span>Offline — using saved local presets</span>
    </div>
  );
};
