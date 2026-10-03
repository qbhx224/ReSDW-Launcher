import React, { useState } from 'react';
import type {
  DarkModeId,
  LauncherSettings,
  NavStyleId,
  StorageInfo,
  SystemThemePayload,
  ThemeId,
} from '../bridge/types';
import { callNative, hapticTick } from '../bridge/nativeBridge';
import {
  CheckIcon,
  ChevronRightIcon,
  InfoIcon,
  PaletteIcon,
  StorageIcon,
} from '../components/Icons';
import { InfoLine, M3Switch, ScreenHeader, SubPageLayout } from '../components/Md3Components';

interface Props {
  settings: LauncherSettings;
  storage: StorageInfo | null;
  systemTheme: SystemThemePayload | null;
  onUpdateSettings: (patch: Partial<LauncherSettings>) => void;
  onRefresh: () => void;
  onToast: (msg: string) => void;
}

type SettingsSubPage = 'main' | 'appearance' | 'storage' | 'about';

const fmtMB = (b?: number) => `${((b || 0) / 1024 / 1024).toFixed(1)} MB`;

export const SettingsPage: React.FC<Props> = ({
  settings,
  storage,
  systemTheme,
  onUpdateSettings,
  onRefresh,
  onToast,
}) => {
  const [subPage, setSubPage] = useState<SettingsSubPage>('main');

  const handleClearCache = async () => {
    try {
      await callNative('clearCache');
      hapticTick('confirm');
      onToast('缓存与暂存目录已安全清理');
      onRefresh();
    } catch (e) {
      onToast(`清理失败：${(e as Error).message}`);
    }
  };

  const handleReclone = async () => {
    try {
      await callNative('resetCloneState');
      hapticTick('confirm');
      onToast('已重置克隆状态，下次启动将重新提取游戏程序集');
      onRefresh();
    } catch (e) {
      onToast(`重置失败：${(e as Error).message}`);
    }
  };

  const handleRequestAllFiles = async () => {
    try {
      await callNative('requestAllFilesPermission');
    } catch (e) {
      onToast(`打开授权页失败：${(e as Error).message}`);
    }
  };

  const handleToggleSharedStorage = async (next: boolean) => {
    if (next && !storage?.hasAllFilesAccess) {
      onToast('启用共享目录需要先授予“所有文件访问权限”');
      await handleRequestAllFiles();
      return;
    }
    await onUpdateSettings({ useSharedStorage: next });
    onToast(next ? '已切换至共享目录 /sdcard/ReSDW/' : '已切回 App 私有目录（免权限模式）');
    onRefresh();
  };

  const themeOptions: { id: ThemeId; name: string; desc: string; swatches: [string, string, string] }[] = [
    {
      id: 'md3',
      name: systemTheme?.supported ? 'Material You 动态取色' : '星谷森绿 (MD3)',
      desc: systemTheme?.supported ? '自动跟随系统壁纸生成 Monet 调色盘' : '温润暖纸与苔藓绿 Material 3 调色盘',
      swatches: systemTheme?.supported && systemTheme.light
        ? [systemTheme.light.primary, systemTheme.light.primaryContainer, systemTheme.light.tertiaryContainer]
        : ['#477A5B', '#C9E9CF', '#F5DFAC'],
    },
    {
      id: 'bay',
      name: '海湾蓝',
      desc: '清透低饱和海湾蓝调 MD3 主题',
      swatches: ['#2E6FA8', '#CDE5FF', '#EEDDFF'],
    },
    {
      id: 'lava',
      name: '熔岩橙',
      desc: '温暖赤陶熔岩橙调 MD3 主题',
      swatches: ['#C44A2B', '#FFDBD1', '#F5E2A8'],
    },
  ];

  const darkModeOptions: { id: DarkModeId; label: string }[] = [
    { id: 'system', label: '跟随系统' },
    { id: 'light', label: '浅色' },
    { id: 'dark', label: '深色' },
  ];

  const navStyleOptions: { id: NavStyleId; name: string; desc: string }[] = [
    { id: 'liquid', name: '液态玻璃高光', desc: '通透高光折射胶囊，支持按住横向滑动切页' },
    { id: 'classic', name: '经典悬浮毛玻璃', desc: '柔和磨砂悬浮底栏 + 主题色胶囊指示器' },
  ];

  if (subPage === 'appearance') {
    return (
      <SubPageLayout title="外观与导航" subtitle="Material Design 3 · 动态取色与底栏样式" onBack={() => setSubPage('main')}>
        {/* Dark Mode Segmented Control */}
        <div className="md3-card p-4 space-y-3">
          <div className="text-[13px] font-semibold">深浅色模式</div>
          <div
            className="grid grid-cols-3 p-1 rounded-full"
            style={{ backgroundColor: 'var(--md-surface-container)' }}
          >
            {darkModeOptions.map((opt) => {
              const active = settings.darkMode === opt.id;
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => {
                    hapticTick('tick');
                    onUpdateSettings({ darkMode: opt.id });
                  }}
                  className="py-2 rounded-full text-xs font-semibold transition-all"
                  style={{
                    backgroundColor: active ? 'var(--md-primary-container)' : 'transparent',
                    color: active ? 'var(--md-on-primary-container)' : 'var(--md-on-surface-variant)',
                  }}
                >
                  {opt.label}
                </button>
              );
            })}
          </div>
        </div>

        {/* MD3 Color Palette Selector */}
        <div className="md3-card p-4 space-y-2.5">
          <div className="text-[13px] font-semibold">配色主题</div>
          <div className="space-y-2">
            {themeOptions.map((t) => {
              const active = settings.theme === t.id;
              return (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => {
                    hapticTick('tick');
                    onUpdateSettings({ theme: t.id });
                  }}
                  className="w-full rounded-[16px] p-3.5 flex items-center gap-3 text-left transition-all"
                  style={{
                    backgroundColor: active ? 'var(--md-primary-container)' : 'var(--md-surface-container)',
                    color: active ? 'var(--md-on-primary-container)' : 'var(--md-on-surface)',
                  }}
                >
                  <div className="flex -space-x-1.5 shrink-0">
                    {t.swatches.map((hex, i) => (
                      <span
                        key={i}
                        className="w-6 h-6 rounded-full border-2"
                        style={{ backgroundColor: hex, borderColor: 'var(--md-surface-lowest)' }}
                      />
                    ))}
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className="text-[13px] font-semibold truncate">{t.name}</div>
                    <div className="text-[11px] opacity-75 truncate">{t.desc}</div>
                  </div>
                  {active && <CheckIcon size={18} />}
                </button>
              );
            })}
          </div>
        </div>

        {/* Bottom Navigation Bar Style */}
        <div className="md3-card p-4 space-y-2.5">
          <div className="text-[13px] font-semibold">底部导航栏样式</div>
          <div className="space-y-2">
            {navStyleOptions.map((opt) => {
              const active = settings.navStyle === opt.id;
              return (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => {
                    hapticTick('tick');
                    onUpdateSettings({ navStyle: opt.id });
                  }}
                  className="w-full rounded-[16px] p-3.5 flex items-center justify-between gap-3 text-left"
                  style={{
                    backgroundColor: active ? 'var(--md-secondary-container)' : 'var(--md-surface-container)',
                    color: active ? 'var(--md-on-secondary-container)' : 'var(--md-on-surface)',
                  }}
                >
                  <div className="min-w-0">
                    <div className="text-[13px] font-semibold">{opt.name}</div>
                    <div className="text-[11px] opacity-75 mt-0.5">{opt.desc}</div>
                  </div>
                  {active && <CheckIcon size={18} />}
                </button>
              );
            })}
          </div>
        </div>
      </SubPageLayout>
    );
  }

  if (subPage === 'storage') {
    const sharedOn = Boolean(settings.useSharedStorage && storage?.hasAllFilesAccess);
    return (
      <SubPageLayout title="存储与缓存" subtitle="单 App 双存储策略与空间占用" onBack={() => setSubPage('main')}>
        <div className="md3-card p-4 space-y-3">
          <div className="flex items-center justify-between gap-3">
            <div className="min-w-0 flex-1">
              <div className="text-[14px] font-semibold">启用共享存储目录 (/sdcard/ReSDW/)</div>
              <div className="text-[11px] mt-0.5 leading-snug" style={{ color: 'var(--md-on-surface-variant)' }}>
                默认使用 App 私有目录（免权限）；开启后自动将 Mods、Saves 与 HiddenSaves 重定向至公共目录方便直改。
              </div>
            </div>
            <M3Switch checked={sharedOn} onChange={handleToggleSharedStorage} ariaLabel="切换共享存储" />
          </div>

          <div
            className="rounded-[14px] p-3 space-y-1 text-[11px]"
            style={{ backgroundColor: 'var(--md-surface-container)' }}
          >
            <div>
              当前生效模式：
              <span className="font-semibold" style={{ color: 'var(--md-primary)' }}>
                {storage?.storageMode === 'shared' ? '共享目录 (/sdcard/ReSDW)' : 'App 私有目录 (免权限)'}
              </span>
            </div>
            <div className="font-mono break-all" style={{ color: 'var(--md-on-surface-variant)' }}>
              {storage?.activeDataRoot || storage?.externalDir || '-'}
            </div>
            {!storage?.hasAllFilesAccess && (
              <div className="pt-1.5">
                <button
                  type="button"
                  onClick={handleRequestAllFiles}
                  className="md3-btn-tonal px-3.5 py-1.5 text-[11px]"
                >
                  前往授予“所有文件访问权限”（可选）
                </button>
              </div>
            )}
          </div>
        </div>

        <div className="md3-card p-4">
          <div className="text-[13px] font-semibold mb-1">各目录空间占用</div>
          <InfoLine label="克隆程序集 (Stardew Assemblies)" value={fmtMB(storage?.assembliesBytes)} mono />
          <InfoLine label="游戏资产 (Stardew Assets)" value={fmtMB(storage?.assetsBytes)} mono />
          <InfoLine label="模组目录 (Mods / DisabledMods)" value={fmtMB(storage?.modsBytes)} mono />
          <InfoLine label="兼容补丁 (ModFixes)" value={fmtMB(storage?.modFixesBytes)} mono />
          <InfoLine label="存档目录 (Saves)" value={fmtMB(storage?.savesBytes)} mono />
          <InfoLine label="备份快照 (Backups)" value={fmtMB(storage?.backupsBytes)} mono />
          <InfoLine label="临时缓存 (Cache)" value={fmtMB(storage?.cacheBytes)} mono />
          <div className="flex gap-2 pt-3">
            <button type="button" onClick={handleClearCache} className="md3-btn-tonal flex-1 py-2.5 text-xs">
              清理缓存
            </button>
            <button type="button" onClick={handleReclone} className="md3-btn-outlined flex-1 py-2.5 text-xs">
              重置游戏克隆
            </button>
          </div>
        </div>
      </SubPageLayout>
    );
  }

  if (subPage === 'about') {
    return (
      <SubPageLayout title="关于 ReSDW" subtitle="ReSDW Launcher v0.2.0" onBack={() => setSubPage('main')}>
        <div className="md3-card p-5 space-y-3 text-xs leading-relaxed" style={{ color: 'var(--md-on-surface-variant)' }}>
          <div className="text-base font-bold" style={{ color: 'var(--md-on-surface)' }}>
            ReSDW Launcher v0.2.0
          </div>
          <p>
            面向安卓端星露谷物语的新一代单 App 模组启动器：采用 .NET 9 for Android 宿主、独立{' '}
            <code className="font-mono">:game</code> 进程隔离、16 KB 对齐 Rust 原生并行加速引擎（
            <code className="font-mono">resdw_core/0.2.0</code>）、自编译开源 SMAPI-Android 4.5.2.0 及
            SDWModFixes 热插拔兼容插件体系。
          </p>
          <p>
            开源致谢：Pathoschild/SMAPI (LGPL-3.0)、NRTnarathip/SMAPILoader (MIT)、MonoGame、Harmony、Mono.Cecil、rayon / zip / sevenz-rust。
          </p>
          <p>本启动器不包含任何星露谷正版游戏本体或素材，请支持正版游戏。</p>
        </div>
      </SubPageLayout>
    );
  }

  const themeLabel = themeOptions.find((t) => t.id === settings.theme)?.name || 'Material You';
  const darkLabel = darkModeOptions.find((d) => d.id === settings.darkMode)?.label || '跟随系统';
  const navLabel = settings.navStyle === 'liquid' ? '液态玻璃' : '经典毛玻璃';

  return (
    <div className="space-y-4">
      <div
        className="sticky top-0 z-20 -mx-5 px-5 pt-4 pb-2"
        style={{ backgroundColor: 'var(--md-background)' }}
      >
        <ScreenHeader title="设置" subtitle="外观、存储模式与启动器信息" />
      </div>

      <div className="md3-card overflow-hidden divide-y" style={{ borderColor: 'var(--md-outline-variant)' }}>
        <SettingsMenuRow
          icon={<PaletteIcon size={20} />}
          title="外观与导航"
          subtitle={`${themeLabel} · ${darkLabel} · ${navLabel}`}
          onClick={() => setSubPage('appearance')}
        />
        <SettingsMenuRow
          icon={<StorageIcon size={20} />}
          title="存储与缓存"
          subtitle={
            storage?.storageMode === 'shared'
              ? '共享目录 (/sdcard/ReSDW)'
              : 'App 私有目录 (默认免权限)'
          }
          onClick={() => setSubPage('storage')}
        />
        <SettingsMenuRow
          icon={<InfoIcon size={20} />}
          title="关于 ReSDW Launcher"
          subtitle="v0.2.0 · .NET 9 + Rust 16KB + SMAPI-Android 4.5.2"
          onClick={() => setSubPage('about')}
        />
      </div>
    </div>
  );
};

const SettingsMenuRow: React.FC<{
  icon: React.ReactNode;
  title: string;
  subtitle: string;
  onClick: () => void;
}> = ({ icon, title, subtitle, onClick }) => (
  <button
    type="button"
    onClick={() => {
      hapticTick('tick');
      onClick();
    }}
    className="w-full px-4 py-3.5 flex items-center gap-3.5 text-left transition-colors active:opacity-75"
  >
    <div
      className="w-10 h-10 rounded-[14px] flex items-center justify-center shrink-0"
      style={{
        backgroundColor: 'var(--md-primary-container)',
        color: 'var(--md-on-primary-container)',
      }}
    >
      {icon}
    </div>
    <div className="min-w-0 flex-1">
      <div className="text-[14px] font-semibold truncate">{title}</div>
      <div className="text-[11px] mt-0.5 truncate" style={{ color: 'var(--md-on-surface-variant)' }}>
        {subtitle}
      </div>
    </div>
    <span style={{ color: 'var(--md-on-surface-variant)' }}>
      <ChevronRightIcon size={20} />
    </span>
  </button>
);
