import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { callNative, isAndroidNative, onNativeEvent } from './bridge/nativeBridge';
import type {
  BackupListItem,
  DiagnosticsSnapshot,
  GameStatus,
  LauncherSettings,
  ModFixPlugin,
  ModItem,
  ModScanResponse,
  ProgressEvent,
  SaveItem,
  StorageInfo,
  SystemThemePayload,
} from './bridge/types';
import { FloatingBottomBar, type NavItemDef } from './components/FloatingBottomBar';
import {
  DescriptionIcon,
  FolderIcon,
  InventoryIcon,
  PlayIcon,
  SettingsIcon,
} from './components/Icons';
import { ModsPage, type ModFilterMode } from './pages/ModsPage';
import { SavesPage } from './pages/SavesPage';
import { SettingsPage } from './pages/SettingsPage';
import { SmapiPage } from './pages/SmapiPage';
import { StartPage } from './pages/StartPage';
import { applyMd3ThemeToDom, resolveMd3Scheme } from './theme/palettes';

type TabId = 'mods' | 'saves' | 'start' | 'smapi' | 'settings';

const DEFAULT_SETTINGS: LauncherSettings = {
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

export const App: React.FC = () => {
  // Exact SDWManager ergonomics: 5 tabs with "启动" centered as default landing screen
  const [tab, setTab] = useState<TabId>('start');
  const [modFilterIntent, setModFilterIntent] = useState<ModFilterMode>('all');
  const [status, setStatus] = useState<GameStatus | null>(null);
  const [mods, setMods] = useState<ModItem[]>([]);
  const [modFixes, setModFixes] = useState<ModFixPlugin[]>([]);
  const [saves, setSaves] = useState<SaveItem[]>([]);
  const [backups, setBackups] = useState<BackupListItem[]>([]);
  const [settings, setSettings] = useState<LauncherSettings>(DEFAULT_SETTINGS);
  const [storage, setStorage] = useState<StorageInfo | null>(null);
  const [diag, setDiag] = useState<DiagnosticsSnapshot | null>(null);
  const [systemTheme, setSystemTheme] = useState<SystemThemePayload | null>(null);
  const [launching, setLaunching] = useState(false);
  const [progress, setProgress] = useState<ProgressEvent | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  const showToast = useCallback((msg: string) => {
    setToast(msg);
  }, []);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 2600);
    return () => clearTimeout(t);
  }, [toast]);

  const refreshAll = useCallback(async () => {
    try {
      const [st, modRes, fixRes, sv, bks, cfg, sto, dg, sysTheme] = await Promise.all([
        callNative<GameStatus>('getStatus'),
        callNative<ModScanResponse>('getMods'),
        callNative<ModFixPlugin[]>('getModFixes'),
        callNative<SaveItem[]>('getSaves'),
        callNative<BackupListItem[]>('listBackups'),
        callNative<LauncherSettings>('getSettings'),
        callNative<StorageInfo>('getStorageInfo'),
        callNative<DiagnosticsSnapshot>('getDiagnostics'),
        callNative<SystemThemePayload>('getSystemTheme'),
      ]);
      if (st) setStatus(st);
      if (modRes?.mods) setMods(modRes.mods);
      if (Array.isArray(fixRes)) setModFixes(fixRes);
      if (Array.isArray(sv)) setSaves(sv);
      if (Array.isArray(bks)) setBackups(bks);
      if (cfg) {
        // Gracefully migrate legacy v0.1 theme names ('midnight'/'parchment'/'forest') -> 'md3'
        const normalizedTheme =
          cfg.theme === 'bay' || cfg.theme === 'lava' ? cfg.theme : 'md3';
        setSettings({
          ...DEFAULT_SETTINGS,
          ...cfg,
          theme: normalizedTheme,
          darkMode: cfg.darkMode || 'system',
          navStyle: cfg.navStyle || 'liquid',
        });
      }
      if (sto) setStorage(sto);
      if (dg) setDiag(dg);
      if (sysTheme) setSystemTheme(sysTheme);
    } catch (e) {
      showToast(`刷新失败：${(e as Error).message}`);
    }
  }, [showToast]);

  useEffect(() => {
    refreshAll();
    const offProg = onNativeEvent<ProgressEvent>('launchProgress', (ev) => {
      setProgress(ev);
      if (ev.done || ev.error) {
        setLaunching(false);
        if (ev.error) showToast(ev.error);
      }
    });
    const offToast = onNativeEvent<{ message: string }>('toast', (ev) => {
      if (ev?.message) showToast(ev.message);
    });
    const offRefresh = onNativeEvent('refresh', () => {
      refreshAll();
    });
    const offSysTheme = onNativeEvent<SystemThemePayload>('systemThemeChanged', (ev) => {
      if (ev) setSystemTheme(ev);
    });
    return () => {
      offProg();
      offToast();
      offRefresh();
      offSysTheme();
    };
  }, [refreshAll, showToast]);

  // Apply Material Design 3 palette + Android 12+ Material You Monet colors + Native StatusBar sync
  useEffect(() => {
    const { scheme, isDark } = resolveMd3Scheme(settings.theme, settings.darkMode, systemTheme);
    applyMd3ThemeToDom(scheme, isDark);
    if (isAndroidNative()) {
      callNative('syncSystemBars', { isDark, background: scheme.background }).catch(() => {});
    }
  }, [settings.theme, settings.darkMode, systemTheme]);

  const handleUpdateSettings = async (patch: Partial<LauncherSettings>) => {
    const next = { ...settings, ...patch };
    setSettings(next);
    try {
      const saved = await callNative<LauncherSettings>(
        'saveSettings',
        next as unknown as Record<string, unknown>
      );
      if (saved) setSettings({ ...DEFAULT_SETTINGS, ...saved });
    } catch (e) {
      showToast(`保存设置失败：${(e as Error).message}`);
    }
  };

  const handleLaunch = async () => {
    setLaunching(true);
    setProgress({ stage: 'init', message: '正在初始化启动流程...', percent: 10 });
    try {
      await callNative('launchGame');
    } catch (e) {
      setLaunching(false);
      setProgress(null);
      showToast(`启动失败：${(e as Error).message}`);
    }
  };

  const issueCount = useMemo(
    () => mods.filter((m) => m.broken || m.isDuplicate || m.missingDependencies.length > 0).length,
    [mods]
  );

  // Exact SDWManager 5-tab order with "启动" centered
  const navItems: NavItemDef[] = useMemo(
    () => [
      { id: 'mods', label: 'Mod', icon: <InventoryIcon size={21} />, badge: issueCount },
      { id: 'saves', label: '存档', icon: <FolderIcon size={21} /> },
      { id: 'start', label: '启动', icon: <PlayIcon size={21} /> },
      { id: 'smapi', label: 'SMAPI', icon: <DescriptionIcon size={21} /> },
      { id: 'settings', label: '设置', icon: <SettingsIcon size={21} /> },
    ],
    [issueCount]
  );

  const handleNavigate = (
    nextTab: 'mods' | 'saves' | 'smapi' | 'settings',
    opts?: { modFilter?: ModFilterMode }
  ) => {
    if (opts?.modFilter) setModFilterIntent(opts.modFilter);
    setTab(nextTab);
  };

  return (
    <div
      className="min-h-screen flex flex-col md:flex-row"
      style={{ backgroundColor: 'var(--md-background)', color: 'var(--md-on-background)' }}
    >
      {/* Tablet / Desktop MD3 Navigation Rail */}
      <aside
        className="hidden md:flex md:w-56 md:flex-col p-4 gap-1.5 shrink-0 border-r"
        style={{
          backgroundColor: 'var(--md-surface-low)',
          borderColor: 'var(--md-outline-variant)',
        }}
      >
        <div className="px-3 py-3 mb-2">
          <div className="font-bold text-base tracking-tight">ReSDW Launcher</div>
          <div className="text-[11px]" style={{ color: 'var(--md-on-surface-variant)' }}>
            {isAndroidNative() ? 'Material Design 3 · Android' : 'MD3 Desktop Preview'}
          </div>
        </div>
        {navItems.map((item) => {
          const active = tab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => setTab(item.id as TabId)}
              className="flex items-center gap-3 px-4 py-3 rounded-full text-sm font-medium transition-colors"
              style={{
                backgroundColor: active ? 'var(--md-primary-container)' : 'transparent',
                color: active ? 'var(--md-on-primary-container)' : 'var(--md-on-surface-variant)',
              }}
            >
              {item.icon}
              <span className="flex-1 text-left">{item.label}</span>
              {item.badge != null && item.badge > 0 && (
                <span
                  className="px-1.5 py-0.5 rounded-full text-[10px] font-bold"
                  style={{ backgroundColor: 'var(--md-error)', color: 'var(--md-on-error)' }}
                >
                  {item.badge}
                </span>
              )}
            </button>
          );
        })}
      </aside>

      {/* Main Content Area (Generous bottom inset for Floating Capsule Bar + FAB) */}
      <main className="flex-1 w-full max-w-2xl mx-auto px-5 pb-[112px] md:pb-10">
        {tab === 'start' && (
          <StartPage
            status={status}
            mods={mods}
            launching={launching}
            progress={progress}
            onLaunch={handleLaunch}
            onRefresh={refreshAll}
            onNavigate={handleNavigate}
          />
        )}
        {tab === 'mods' && (
          <ModsPage
            mods={mods}
            initialFilter={modFilterIntent}
            onRefresh={refreshAll}
            onToast={showToast}
          />
        )}
        {tab === 'saves' && (
          <SavesPage saves={saves} backups={backups} onRefresh={refreshAll} onToast={showToast} />
        )}
        {tab === 'smapi' && (
          <SmapiPage
            status={status}
            modFixes={modFixes}
            diag={diag}
            settings={settings}
            onUpdateSettings={handleUpdateSettings}
            onRefresh={refreshAll}
            onToast={showToast}
          />
        )}
        {tab === 'settings' && (
          <SettingsPage
            settings={settings}
            storage={storage}
            systemTheme={systemTheme}
            onUpdateSettings={handleUpdateSettings}
            onRefresh={refreshAll}
            onToast={showToast}
          />
        )}
      </main>

      {/* Floating Capsule Bottom Navigation Bar (Liquid Glass / Classic Frosted) */}
      <FloatingBottomBar
        items={navItems}
        activeId={tab}
        navStyle={settings.navStyle}
        onSelect={(id) => setTab(id as TabId)}
      />

      {/* MD3 Snackbar Toast */}
      {toast && (
        <div
          className="animate-sheet fixed bottom-[86px] md:bottom-6 left-1/2 -translate-x-1/2 z-50 px-4 py-2.5 rounded-[14px] text-xs font-medium shadow-xl max-w-[90vw] text-center"
          style={{
            backgroundColor: 'var(--md-on-surface)',
            color: 'var(--md-surface)',
          }}
        >
          {toast}
        </div>
      )}
    </div>
  );
};
