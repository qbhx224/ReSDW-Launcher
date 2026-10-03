export type ThemeId = 'md3' | 'bay' | 'lava';
export type DarkModeId = 'system' | 'light' | 'dark';
export type NavStyleId = 'liquid' | 'classic';

export interface Md3ColorScheme {
  primary: string;
  onPrimary: string;
  primaryContainer: string;
  onPrimaryContainer: string;
  secondary: string;
  onSecondary: string;
  secondaryContainer: string;
  onSecondaryContainer: string;
  tertiary: string;
  onTertiary: string;
  tertiaryContainer: string;
  onTertiaryContainer: string;
  error: string;
  onError: string;
  errorContainer: string;
  onErrorContainer: string;
  background: string;
  onBackground: string;
  surface: string;
  onSurface: string;
  surfaceVariant: string;
  onSurfaceVariant: string;
  outline: string;
  outlineVariant: string;
  surfaceContainerLowest: string;
  surfaceContainerLow: string;
  surfaceContainer: string;
  surfaceContainerHigh: string;
  surfaceContainerHighest: string;
}

export interface SystemThemePayload {
  supported: boolean;
  systemDark: boolean;
  light: Md3ColorScheme | null;
  dark: Md3ColorScheme | null;
}

export interface GameStatus {
  gameInstalled: boolean;
  gamePackage: string;
  gameVersion: string;
  gameSupported: boolean;
  gameStore: 'play' | 'galaxy' | 'unknown';
  smapiInstalled: boolean;
  smapiVersion: string;
  cloneReady: boolean;
  rustCoreVersion: string;
  androidApi: number;
  isDroitong: boolean;
  droitongReason: string;
  enabledModCount: number;
  disabledModCount: number;
  brokenModCount?: number;
  modFixEnabledCount?: number;
  modFixTotalCount?: number;
  saveCount: number;
  storageMode?: 'private' | 'shared';
  hasAllFilesAccess?: boolean;
  activeDataRoot?: string;
  launcherVersion: string;
  activeProfile: string;
  profiles: string[];
}

export interface ModItem {
  uniqueId: string;
  name: string;
  author: string;
  version: string;
  description: string;
  folderPath: string;
  enabled: boolean;
  hasConfig: boolean;
  isContentPack: boolean;
  requiredDependencies: string[];
  missingDependencies: string[];
  disabledDependencies?: string[];
  isDuplicate: boolean;
  broken?: boolean;
  brokenReason?: string;
  updateKeys?: string[];
  url?: string;
}

export interface ModScanResponse {
  ok: boolean;
  mods: ModItem[];
  duplicateIds: string[];
  error?: string;
}

export interface ModFixPlugin {
  id: string;
  name: string;
  description: string;
  targetModId: string;
  version: string;
  fileName: string;
  enabled: boolean;
}

export interface ConfigField {
  key: string;
  type: 'bool' | 'number' | 'string' | 'json';
  value: unknown;
}

export interface StructuredConfig {
  ok: boolean;
  content: string;
  fields: ConfigField[];
  error?: string;
}

export interface SaveItem {
  folderName: string;
  farmName: string;
  playerName: string;
  money: number;
  season: string;
  day: number;
  year: number;
  lastModified: string;
  sizeBytes: number;
}

export interface BackupListItem {
  fileName: string;
  type: 'save' | 'mod';
  name: string;
  folderName: string;
  gameVersion: string;
  createdAt: string;
  sizeBytes: number;
  verified: boolean;
}

export interface LauncherSettings {
  theme: ThemeId;
  darkMode: DarkModeId;
  navStyle: NavStyleId;
  enable8msBudgetPatch: boolean;
  enableAdbLogThrottle: boolean;
  enableMemoryOverlay: boolean;
  enableDroitongFix: boolean;
  enableGameThreadOrientation: boolean;
  enableLaunchPreflight: boolean;
  activeProfile: string;
  useSharedStorage: boolean;
}

export interface StorageInfo {
  assembliesBytes: number;
  assetsBytes: number;
  modsBytes: number;
  modFixesBytes?: number;
  savesBytes: number;
  backupsBytes?: number;
  cacheBytes: number;
  externalDir: string;
  activeDataRoot?: string;
  sharedStorageRoot?: string;
  storageMode?: 'private' | 'shared';
  hasAllFilesAccess?: boolean;
}

export interface DiagnosticsSnapshot {
  latestLog: string;
  crashSummary: string;
  exitReasons: string;
  redactedReport: string;
  errorCount?: number;
  warnCount?: number;
}

export interface LogAnalysis {
  ok: boolean;
  errorCount: number;
  warnCount: number;
  totalLines: number;
  matchedLines: number;
  filteredText: string;
}

export interface ProgressEvent {
  stage: string;
  message: string;
  percent: number;
  done?: boolean;
  error?: string;
}
