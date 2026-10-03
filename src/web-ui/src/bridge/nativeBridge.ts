import type {
  DiagnosticsSnapshot,
  GameStatus,
  LauncherSettings,
  ModScanResponse,
  ProgressEvent,
  SaveItem,
  StorageInfo,
  SystemThemePayload,
} from './types';

interface AndroidBridgeRaw {
  invoke(id: string, method: string, payloadJson: string): void;
}

declare global {
  interface Window {
    ReSDWBridge?: AndroidBridgeRaw;
    __resdwCallback?: (id: string, ok: boolean, dataJson: string, error?: string) => void;
    __resdwEvent?: (eventName: string, payloadJson: string) => void;
  }
}

type PendingCall = {
  resolve: (value: unknown) => void;
  reject: (err: Error) => void;
};

const pending = new Map<string, PendingCall>();
const listeners = new Map<string, Set<(payload: unknown) => void>>();
let seq = 1;

window.__resdwCallback = (id, ok, dataJson, error) => {
  const entry = pending.get(id);
  if (!entry) return;
  pending.delete(id);
  if (ok) {
    try {
      entry.resolve(dataJson ? JSON.parse(dataJson) : null);
    } catch {
      entry.resolve(dataJson);
    }
  } else {
    entry.reject(new Error(error || 'Native call failed'));
  }
};

window.__resdwEvent = (eventName, payloadJson) => {
  const set = listeners.get(eventName);
  if (!set) return;
  let parsed: unknown = payloadJson;
  try {
    parsed = JSON.parse(payloadJson);
  } catch {
    // keep raw string
  }
  set.forEach((fn) => fn(parsed));
};

export function onNativeEvent<T = ProgressEvent>(
  eventName: string,
  handler: (payload: T) => void
): () => void {
  if (!listeners.has(eventName)) listeners.set(eventName, new Set());
  const set = listeners.get(eventName)!;
  const wrapped = handler as (payload: unknown) => void;
  set.add(wrapped);
  return () => set.delete(wrapped);
}

export function isAndroidNative(): boolean {
  return typeof window.ReSDWBridge?.invoke === 'function';
}

export function hapticTick(kind: 'tick' | 'confirm' = 'tick'): void {
  if (isAndroidNative()) {
    callNative('haptic', { kind }).catch(() => {});
  }
}

// --- Rich browser mock for PC preview (`pnpm dev`) ---
let mockSettings: LauncherSettings = {
  theme: 'md3',
  darkMode: 'system',
  navStyle: 'liquid',
  enable8msBudgetPatch: true,
  enableAdbLogThrottle: true,
  enableMemoryOverlay: false,
  enableDroitongFix: true,
  enableGameThreadOrientation: true,
  enableLaunchPreflight: true,
  activeProfile: '默认配置',
  useSharedStorage: false,
};

let mockMods: ModScanResponse['mods'] = [
  {
    uniqueId: 'spacechase0.SpaceCore',
    name: 'SpaceCore',
    author: 'spacechase0',
    version: '1.28.0',
    description: 'A framework mod used by many Stardew Valley mods for custom assets, skills, and serializers.',
    folderPath: '/storage/emulated/0/Android/data/com.resdw.launcher/files/Mods/SpaceCore',
    enabled: true,
    hasConfig: true,
    isContentPack: false,
    requiredDependencies: [],
    missingDependencies: [],
    disabledDependencies: [],
    isDuplicate: false,
    broken: false,
  },
  {
    uniqueId: 'FlashShifter.StardewValleyExpandedCP',
    name: 'Stardew Valley Expanded',
    author: 'FlashShifter',
    version: '1.15.8',
    description: 'Adds 27 new NPCs, 58 locations, 278 character events, and reimagined maps.',
    folderPath: '/storage/emulated/0/Android/data/com.resdw.launcher/files/Mods/StardewValleyExpanded',
    enabled: true,
    hasConfig: true,
    isContentPack: true,
    requiredDependencies: ['Pathoschild.ContentPatcher', 'spacechase0.SpaceCore'],
    missingDependencies: ['Pathoschild.ContentPatcher'],
    disabledDependencies: ['Pathoschild.ContentPatcher'],
    isDuplicate: false,
    broken: false,
  },
  {
    uniqueId: 'Pathoschild.ContentPatcher',
    name: 'Content Patcher',
    author: 'Pathoschild',
    version: '2.5.3',
    description: 'Loads content packs that edit game data, images, and maps without replacing XNB files.',
    folderPath: '/storage/emulated/0/Android/data/com.resdw.launcher/files/DisabledMods/ContentPatcher',
    enabled: false,
    hasConfig: true,
    isContentPack: false,
    requiredDependencies: [],
    missingDependencies: [],
    disabledDependencies: [],
    isDuplicate: false,
    broken: false,
  },
];

async function mockInvoke(method: string, payload: Record<string, unknown>): Promise<unknown> {
  await new Promise((r) => setTimeout(r, 90));
  switch (method) {
    case 'getSystemTheme':
      return {
        supported: false,
        systemDark: window.matchMedia?.('(prefers-color-scheme: dark)').matches ?? false,
        light: null,
        dark: null,
      } satisfies SystemThemePayload;
    case 'syncSystemBars':
    case 'haptic':
      return { ok: true };
    case 'getStatus':
      return {
        gameInstalled: true,
        gamePackage: 'com.chucklefish.stardewvalley',
        gameVersion: '1.6.15.3',
        gameSupported: true,
        gameStore: 'play',
        smapiInstalled: true,
        smapiVersion: '4.5.2.0',
        cloneReady: true,
        rustCoreVersion: 'resdw_core/0.2.0 (Preview)',
        androidApi: 37,
        isDroitong: false,
        droitongReason: 'standard-android',
        enabledModCount: mockMods.filter((m) => m.enabled).length,
        disabledModCount: mockMods.filter((m) => !m.enabled).length,
        brokenModCount: mockMods.filter((m) => m.broken).length,
        modFixEnabledCount: 8,
        modFixTotalCount: 8,
        saveCount: 2,
        storageMode: mockSettings.useSharedStorage ? 'shared' : 'private',
        hasAllFilesAccess: true,
        activeDataRoot: '/storage/emulated/0/Android/data/com.resdw.launcher/files',
        launcherVersion: '0.2.0',
        activeProfile: mockSettings.activeProfile,
        profiles: ['默认配置'],
      } satisfies GameStatus;
    case 'getMods':
      return { ok: true, mods: mockMods, duplicateIds: [] } satisfies ModScanResponse;
    case 'toggleMod': {
      const fp = String(payload.folderPath || '');
      mockMods = mockMods.map((m) => (m.folderPath === fp ? { ...m, enabled: !m.enabled } : m));
      return { ok: true };
    }
    case 'enableModById': {
      const id = String(payload.uniqueId || '').toLowerCase();
      mockMods = mockMods.map((m) => (m.uniqueId.toLowerCase() === id ? { ...m, enabled: true } : m));
      return { ok: true };
    }
    case 'deleteMods': {
      const fps = new Set((payload.folderPaths as string[]) || []);
      mockMods = mockMods.filter((m) => !fps.has(m.folderPath));
      return { ok: true, deleted: fps.size };
    }
    case 'readModConfig':
      return { ok: true, content: '{\n  "EnableDebugMode": false,\n  "SeasonOverride": "Default"\n}' };
    case 'readModConfigStructured':
      return {
        ok: true,
        content: '{\n  "EnableDebugMode": false,\n  "SeasonOverride": "Default"\n}',
        fields: [
          { key: 'EnableDebugMode', type: 'bool', value: false },
          { key: 'SeasonOverride', type: 'string', value: 'Default' },
        ],
      };
    case 'writeModConfig':
      return { ok: true };
    case 'getModFixes':
      return [
        { id: 'SpaceCoreFix', name: 'SpaceCoreFix', description: 'SpaceCore 移动端序列化器与反射兼容补丁', targetModId: 'spacechase0.SpaceCore', version: '1.0.0', fileName: 'SpaceCoreFix.dll', enabled: true },
        { id: 'SveFix', name: 'SveFix', description: 'Stardew Valley Expanded 移动端兼容补丁', targetModId: 'FlashShifter.StardewValleyExpandedCP', version: '1.0.0', fileName: 'SveFix.dll', enabled: true },
      ];
    case 'listBackups':
      return [];
    case 'analyzeLog':
      return {
        ok: true,
        errorCount: 0,
        warnCount: 0,
        totalLines: 4,
        matchedLines: 4,
        filteredText: '[23:48:06 INFO  SMAPI] SMAPI v4.5.2.0 - 1788933770 with Stardew Valley 1.6.15.3 on Android Unix 37\n[23:48:06 TRACE SMAPI] Mod fix plugins loaded: 8, failed/skipped: 0\n[23:48:09 INFO  SMAPI] Loaded 7 mods',
      };
    case 'getSaves':
      return [
        {
          folderName: 'Starlight_384729104',
          farmName: '星光农场',
          playerName: '林小谷',
          money: 128450,
          season: 'spring',
          day: 14,
          year: 2,
          lastModified: '2026-11-23 21:30',
          sizeBytes: 1_840_220,
        },
        {
          folderName: 'Pinewood_102938475',
          farmName: '松风牧场',
          playerName: '开发者',
          money: 4200,
          season: 'fall',
          day: 3,
          year: 1,
          lastModified: '2026-11-20 18:12',
          sizeBytes: 912_100,
        },
      ] satisfies SaveItem[];
    case 'getSettings':
      return mockSettings;
    case 'saveSettings':
      mockSettings = { ...mockSettings, ...(payload as Partial<LauncherSettings>) };
      return mockSettings;
    case 'getStorageInfo':
      return {
        assembliesBytes: 68_400_000,
        assetsBytes: 361_158_047,
        modsBytes: 142_500_000,
        modFixesBytes: 96_000,
        savesBytes: 2_752_320,
        backupsBytes: 4_100_000,
        cacheBytes: 4_200_000,
        externalDir: '/storage/emulated/0/Android/data/com.resdw.launcher/files',
        activeDataRoot: '/storage/emulated/0/Android/data/com.resdw.launcher/files',
        sharedStorageRoot: '/storage/emulated/0/ReSDW',
        storageMode: mockSettings.useSharedStorage ? 'shared' : 'private',
        hasAllFilesAccess: true,
      } satisfies StorageInfo;
    case 'getDiagnostics':
      return {
        latestLog:
          '[23:48:06 INFO  SMAPI] SMAPI v4.5.2.0 - 1788933770 with Stardew Valley 1.6.15.3\n[23:48:06 TRACE SMAPI] Mod fix plugins loaded: 8, failed/skipped: 0',
        crashSummary: '暂无未处理崩溃记录',
        exitReasons: '上次 :game 进程正常退出 (REASON_EXIT_SELF)',
        redactedReport: '# ReSDW Diagnostics\nGame: 1.6.15.3 | SMAPI: 4.5.2.0 | Core: resdw_core/0.2.0',
        errorCount: 0,
        warnCount: 0,
      } satisfies DiagnosticsSnapshot;
    case 'launchGame': {
      const emit = (p: ProgressEvent) => window.__resdwEvent?.('launchProgress', JSON.stringify(p));
      emit({ stage: 'verify', message: '校验正版星露谷 1.6.15.3 Split APK...', percent: 25 });
      await new Promise((r) => setTimeout(r, 300));
      emit({ stage: 'rust', message: 'Rust resdw_core/0.2.0 并行校验资产与 XABA...', percent: 65 });
      await new Promise((r) => setTimeout(r, 300));
      emit({ stage: 'boot', message: '正在拉起独立 :game 游戏进程...', percent: 100, done: true });
      return { ok: true };
    }
    case 'uploadLog':
      return { ok: true, url: 'https://smapi.io/log/preview-mock' };
    default:
      return { ok: true };
  }
}

export function callNative<T = unknown>(
  method: string,
  payload: Record<string, unknown> = {}
): Promise<T> {
  if (!isAndroidNative()) {
    return mockInvoke(method, payload) as Promise<T>;
  }
  const id = `rpc_${seq++}`;
  return new Promise<T>((resolve, reject) => {
    pending.set(id, { resolve: resolve as (v: unknown) => void, reject });
    try {
      window.ReSDWBridge!.invoke(id, method, JSON.stringify(payload));
    } catch (err) {
      pending.delete(id);
      reject(err instanceof Error ? err : new Error(String(err)));
    }
  });
}
