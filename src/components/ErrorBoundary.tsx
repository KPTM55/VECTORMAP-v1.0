import React from 'react';
import { RotateCcw } from 'lucide-react';
import { STORAGE_KEY } from '../lib/presets';

interface ErrorBoundaryState {
  hasError: boolean;
  message: string;
}

export class ErrorBoundary extends React.Component<
  { children: React.ReactNode },
  ErrorBoundaryState
> {
  state: ErrorBoundaryState = { hasError: false, message: '' };

  static getDerivedStateFromError(error: Error): ErrorBoundaryState {
    return {
      hasError: true,
      message: error?.message || 'An unexpected error occurred.',
    };
  }

  private handleReload = () => {
    window.location.reload();
  };

  private handleResetAndReload = () => {
    try {
      localStorage.removeItem(STORAGE_KEY);
    } catch {
      // Ignore storage errors
    }
    window.location.reload();
  };

  render() {
    if (!this.state.hasError) {
      return this.props.children;
    }

    return (
      <div className="h-screen w-screen flex items-center justify-center bg-[#0B0E14] text-slate-100 p-6">
        <div className="max-w-md w-full rounded-xl border border-[#242E40] bg-[#111620] p-6 space-y-4">
          <h1 className="text-lg font-semibold text-slate-50">
            Something went wrong
          </h1>
          <p className="text-xs leading-relaxed text-slate-400">
            {this.state.message}
          </p>
          <div className="flex items-center gap-2 pt-1">
            <button
              type="button"
              onClick={this.handleReload}
              className="flex-1 inline-flex items-center justify-center gap-1.5 rounded-lg bg-sky-500 hover:bg-sky-400 text-[#071018] text-xs font-semibold py-2 px-3"
            >
              <RotateCcw className="w-3.5 h-3.5" />
              Reload App
            </button>
            <button
              type="button"
              onClick={this.handleResetAndReload}
              className="flex-1 rounded-lg border border-[#2B3548] bg-[#161C27] hover:bg-[#1E2736] text-slate-200 text-xs font-medium py-2 px-3"
            >
              Reset Saved Data
            </button>
          </div>
        </div>
      </div>
    );
  }
}
