import React, { useState } from 'react';
import { Download, Monitor, X } from 'lucide-react';
import { usePWAInstall } from '../hooks/usePWAInstall';

interface PWAInstallButtonProps {
  variant?: 'header' | 'panel';
  onExportWindowsBat?: () => void;
  onExportLauncherBat?: () => void;
}

export const PWAInstallButton: React.FC<PWAInstallButtonProps> = ({
  variant = 'panel',
  onExportWindowsBat,
  onExportLauncherBat,
}) => {
  const { isInstallable, isInstalled, isIOS, install } = usePWAInstall();
  const [showGuide, setShowGuide] = useState(false);

  if (isInstalled) {
    if (variant === 'header') return null;
    return (
      <div className="rounded-lg border border-[#222B3B] bg-[#0D1118] px-3 py-2 text-[11px] text-slate-300">
        Installed as a standalone offline app.
      </div>
    );
  }

  const handleClick = async () => {
    if (isInstallable) {
      await install();
    } else {
      setShowGuide(true);
    }
  };

  return (
    <>
      {variant === 'header' ? (
        isInstallable ? (
          <button
            type="button"
            onClick={handleClick}
            className="hidden sm:inline-flex items-center gap-1.5 rounded-lg border border-[#283244] bg-[#161C27] hover:bg-[#1F2736] text-slate-200 text-xs font-medium px-2.5 py-1.5 transition-colors whitespace-nowrap shrink-0 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-sky-400"
          >
            <Download className="w-3.5 h-3.5 text-sky-400" />
            Install
          </button>
        ) : null
      ) : (
        <button
          type="button"
          onClick={handleClick}
          className="w-full inline-flex items-center justify-center gap-1.5 rounded-lg border border-[#2B374D] bg-[#161C27] hover:bg-[#1E2736] text-slate-100 text-xs font-medium py-2 px-3 transition-colors"
        >
          <Download className="w-3.5 h-3.5 text-sky-400" />
          {isInstallable
            ? 'Install Desktop App (Offline)'
            : isIOS
              ? 'Install on iPhone / iPad'
              : 'How to Run Without Compilation'}
        </button>
      )}

      {showGuide && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="Run VectorMap without compilation"
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-4 backdrop-blur-[2px]"
          onClick={() => setShowGuide(false)}
        >
          <div
            className="w-full max-w-md rounded-xl border border-[#283244] bg-[#111620] p-5 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-start justify-between gap-3">
              <div className="flex items-center gap-2">
                <Monitor className="w-4 h-4 text-sky-400 shrink-0" />
                <h2 className="text-sm font-semibold text-slate-50">
                  Run VectorMap Without Compilation
                </h2>
              </div>
              <button
                type="button"
                onClick={() => setShowGuide(false)}
                aria-label="Close guide"
                className="p-1 rounded-md text-slate-400 hover:text-slate-100 hover:bg-[#1C2434]"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {isIOS ? (
              <div className="mt-3 space-y-2 text-xs leading-relaxed text-slate-300">
                <p>1. Tap the <strong>Share</strong> icon in Safari.</p>
                <p>2. Select <strong>Add to Home Screen</strong> to install VectorMap as a standalone app.</p>
              </div>
            ) : (
              <div className="mt-3.5 space-y-3 text-xs leading-relaxed text-slate-300">
                <div>
                  <p className="font-medium text-slate-100">1. Double-Click Windows Runner (.bat)</p>
                  <p className="text-slate-400 mt-0.5">
                    A browser can&apos;t compile a signed <span className="font-mono">.exe</span>,
                    so the self-contained <strong>Windows Runner (.bat)</strong> embeds all your
                    presets, live resize (<span className="font-mono">+ / -</span>), and preset
                    switching (<span className="font-mono">[ / ]</span>) using built-in Windows
                    tools. Just double-click it on Windows 10/11—no installs or compilation.
                  </p>
                  {(onExportWindowsBat || onExportLauncherBat) && (
                    <div className="mt-2 flex items-center gap-2">
                      {onExportWindowsBat && (
                        <button
                          type="button"
                          onClick={onExportWindowsBat}
                          className="flex-1 rounded-lg bg-sky-500 hover:bg-sky-400 text-[#071018] text-[11px] font-semibold py-1.5 px-2.5 transition-colors"
                        >
                          Download Runner (.bat)
                        </button>
                      )}
                      {onExportLauncherBat && (
                        <button
                          type="button"
                          onClick={onExportLauncherBat}
                          className="flex-1 rounded-lg border border-[#2B374D] bg-[#161C27] hover:bg-[#1E2736] text-slate-200 text-[11px] font-medium py-1.5 px-2.5 transition-colors"
                        >
                          Launcher (.bat)
                        </button>
                      )}
                    </div>
                  )}
                </div>
                <div>
                  <p className="font-medium text-slate-100">2. Standalone Desktop Window</p>
                  <p className="text-slate-400 mt-0.5">
                    Double-click <strong>VectorMap_Launcher.bat</strong> to open this app in its
                    own window, or install it directly from Chrome/Edge for offline access.
                  </p>
                </div>
                <div>
                  <p className="font-medium text-slate-100">3. Optional AutoHotkey v2 or JSON Backup</p>
                  <p className="text-slate-400 mt-0.5">
                    Use <strong>Script (.ahk)</strong> if you prefer AutoHotkey v2, or{' '}
                    <strong>Backup All</strong> to save and restore presets between PCs.
                  </p>
                </div>
              </div>
            )}

            <button
              type="button"
              onClick={() => setShowGuide(false)}
              className="mt-5 w-full rounded-lg bg-sky-500 hover:bg-sky-400 text-[#071018] text-xs font-semibold py-2 transition-colors"
            >
              Got it
            </button>
          </div>
        </div>
      )}
    </>
  );
};
