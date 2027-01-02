export type MappingMode = 'dots' | 'direct';

export type WorkspaceMode = 'edit' | 'test';

export type TriggerBehavior = 'hold';

export type BuiltinBackgroundId = 'none' | 'reticle' | 'deskmat';

export interface Point2D {
  x: number;
  y: number;
}

export interface DotNode {
  id: string;
  /** Normalized coordinate in [-1, 1] relative to canvas center */
  x: number;
  /** Normalized coordinate in [-1, 1] relative to canvas center */
  y: number;
}

export interface SegmentConfig {
  id: string;
  fromId: string;
  toId: string;
  /** Multiplier applied to this segment's displacement vector (0.1 to 5.0) */
  sensitivity: number;
  /** Duration in milliseconds to traverse this segment at 1x speed */
  durationMs: number;
}

export interface DirectSample {
  /** Elapsed milliseconds since recording started */
  t: number;
  /** Normalized X coordinate in [-1, 1] relative to start anchor (0, 0) */
  x: number;
  /** Normalized Y coordinate in [-1, 1] relative to start anchor (0, 0) */
  y: number;
}

export interface BackgroundConfig {
  sourceType: BuiltinBackgroundId | 'custom';
  /** Data URL or root-relative asset URL when custom or built-in image */
  imageUrl: string | null;
  imageName: string | null;
  opacity: number; // 0 to 1
  scale: number; // 0.25 to 4.0
  fit: 'contain' | 'cover';
  /** Horizontal pixel offset */
  offsetX?: number;
  /** Vertical pixel offset */
  offsetY?: number;
  /** Rotation in degrees (-180 to 180) */
  rotation?: number;
  /** CSS brightness multiplier (0.25 to 2.0) */
  brightness?: number;
  /** CSS contrast multiplier (0.25 to 2.0) */
  contrast?: number;
}

export interface TriggerConfig {
  /** Mouse button ('MouseLeft', 'MouseRight', 'MouseMiddle') or KeyboardEvent.code (e.g. 'Space', 'KeyF') */
  keyCode: string;
  /** Whether holding or clicking toggles playback */
  behavior: TriggerBehavior;
  /** Playback speed multiplier (0.25 to 3.0) */
  speed: number;
  /** Optional baseline speed used to compute step durations when playback speed differs (from .bat runtime saves) */
  baseSpeed?: number;
  /** Overall uniform movement size multiplier (0.1 to 4.0) without moving individual dots */
  movementScale: number;
  /** Global X sensitivity multiplier */
  sensitivityX: number;
  /** Global Y sensitivity multiplier */
  sensitivityY: number;
  /** Invert Y axis for map displacement */
  invertY: boolean;
  /** Repeat path continuously while held */
  loopWhileHeld: boolean;
  /** Attempt browser pointer lock on hold in live test mode */
  usePointerLock: boolean;
  /** Repeatedly tap left click on a fixed time interval while trigger is held */
  autoTapEnabled?: boolean;
  /** Time between repeated left-clicks in ms (20 to 2000) */
  tapIntervalMs?: number;
  /** Press duration of each repeated left-click in ms (5 to 200) */
  tapHoldMs?: number;
}

export interface RadialWheelConfig {
  id: string;
  name: string;
  openKey?: string;
  presetIds: string[];
}

export interface MappingPreset {
  id: string;
  name: string;
  mode: MappingMode;
  dots: DotNode[];
  segments: SegmentConfig[];
  directSamples: DirectSample[];
  /** Number of dots automatically placed along a recorded mouse track (2 to 60) */
  autoDotCount: number;
  /** Show direct mouse track overlay alongside the dot graph */
  showTrackOverlay: boolean;
  /** Normalized canvas anchor where the direct mouse track was recorded */
  trackOrigin?: Point2D;
  background: BackgroundConfig;
  trigger: TriggerConfig;
  updatedAt: number;
}

export interface ScreenDetectRegion {
  /** Normalized left edge in [0, 1] */
  x: number;
  /** Normalized top edge in [0, 1] */
  y: number;
  /** Normalized width in [0.05, 1] */
  w: number;
  /** Normalized height in [0.05, 1] */
  h: number;
}

export interface KeybindConfig {
  toggleAppEnabled: string;
  toggleAutoTap: string;
  prevPreset: string;
  nextPreset: string;
  toggleMode: string;
  resetLive: string;
  sizeUp: string;
  sizeDown: string;
  speedUp: string;
  speedDown: string;
  detectPreset: string;
  autoDetectToggle: string;
  openOfflineEditor: string;
  exitRunner: string;
}

export interface ActionToast {
  id: number;
  message: string;
  tone?: 'info' | 'active' | 'warn';
}

export interface PresetsStoreState {
  activePresetId: string;
  presets: MappingPreset[];
  keybinds?: KeybindConfig;
  radialWheels?: RadialWheelConfig[];
  screenDetectRegion?: ScreenDetectRegion;
  autoDetectEnabled?: boolean;
}

export interface PlaybackEvaluation {
  offset: Point2D;
  progress: number; // 0 to 1
  activeSegmentIndex: number; // -1 if none/direct/idle
  activeSegmentSensitivity: number;
  totalDurationMs: number;
  finished: boolean;
}

export interface LiveTelemetry {
  active: boolean;
  phase: 'idle' | 'holding' | 'reset';
  mapOffset: Point2D;
  handOffset: Point2D;
  combinedOffset: Point2D;
  progress: number;
  activeSegmentIndex: number;
  activeSegmentSensitivity: number;
  elapsedMs: number;
  totalDurationMs: number;
  pointerLocked: boolean;
  triggerSource: 'none' | 'mouse' | 'key' | 'toggle';
  /** Number of left-click taps fired during the current hold when auto-tap is enabled */
  tapCount?: number;
  /** Whether the simulated left-click tap is currently pressed down */
  tapDown?: boolean;
}
