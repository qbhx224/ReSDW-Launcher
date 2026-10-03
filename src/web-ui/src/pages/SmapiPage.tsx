import React, { useEffect, useState } from 'react';
import type {
  DiagnosticsSnapshot,
  GameStatus,
  LauncherSettings,
  LogAnalysis,
  ModFixPlugin,
} from '../bridge/types';
import { callNative, hapticTick } from '../bridge/nativeBridge';
import {
  ChevronRightIcon,
  CloseIcon,
  CopyIcon,
  DescriptionIcon,
  ExtensionIcon,
  SearchIcon,
  TuneIcon,
  UploadIcon,
} from '../components/Icons';
import {
  EmptyStateCard,
  FabButton,
  InfoLine,
  LetterAvatar,
  M3Switch,
  ScreenHeader,
  SubPageLayout,
} from '../components/Md3Components';

interface Props {
  status: GameStatus | null;
  modFixes: ModFixPlugin[];
  diag: DiagnosticsSnapshot | null;
  settings: LauncherSettings;
  onUpdateSettings: (patch: Partial<LauncherSettings>) => void;
  onRefresh: () => void;
  onToast: (msg: string) => void;
}

type SmapiSubPage = 'main' | 'plugins' | 'patches' | 'logs';
type LogFilter = 'all' | 'problems' | 'error' | 'warn';

export const SmapiPage: React.FC<Props> = ({
  status,
  modFixes,
  diag,
  settings,
  onUpdateSettings,
  onRefresh,
  onToast,
}) => {
  const [subPage, setSubPage] = useState<SmapiSubPage>('main');
  const [uploading, setUploading] = useState(false);
  const [logKeyword, setLogKeyword] = useState('');
  const [logLevel, setLogLevel] = useState<LogFilter>('all');
  const [analysis, setAnalysis] = useState<LogAnalysis | null>(null);

  useEffect(() => {
    if (subPage !== 'logs') return;
    let active = true;
    callNative<LogAnalysis>('analyzeLog', { keyword: logKeyword, levelFilter: logLevel })
      .then((res) => {
        if (active && res) setAnalysis(res);
      })
      .catch(() => {});
    return () => {
      active = false;
    };
  }, [subPage, logKeyword, logLevel, diag]);

  const handleToggleFix = async (fix: ModFixPlugin) => {
    try {
      await callNative('toggleModFix', { id: fix.id, enable: !fix.enabled });
      onToast(`${fix.name} 已${fix.enabled ? '停用' : '启用'}`);
      onRefresh();
    } catch (e) {
      onToast(`切换补丁失败：${(e as Error).message}`);
    }
  };

  const handleImportFix = async () => {
    try {
      await callNative('pickAndImportModFix');
      onRefresh();
    } catch (e) {
      onToast(`导入补丁失败：${(e as Error).message}`);
    }
  };

  const handleReclone = async () => {
    try {
      await callNative('resetCloneState');
      hapticTick('confirm');
      onToast('已重置克隆状态，下次启动将重新提取游戏程序集与内置 SMAPI');
      onRefresh();
    } catch (e) {
      onToast(`重置失败：${(e as Error).message}`);
    }
  };

  const handleCopyReport = async () => {
    const text = diag?.redactedReport || diag?.latestLog || '';
    try {
      await callNative('copyText', { text });
      if (navigator.clipboard) navigator.clipboard.writeText(text).catch(() => {});
      hapticTick('confirm');
      onToast('24KB 脱敏诊断报告已复制');
    } catch (e) {
      onToast(`复制失败：${(e as Error).message}`);
    }
  };

  const handleUploadSmapiIo = async () => {
    setUploading(true);
    try {
      const res = await callNative<{ ok: boolean; url?: string; error?: string }>('uploadLog');
      if (res.ok && res.url) {
        hapticTick('confirm');
        onToast(`日志已上传并复制链接：${res.url}`);
      } else {
        onToast(res.error || '上传失败');
      }
    } catch (e) {
      onToast(`上传失败：${(e as Error).message}`);
    } finally {
      setUploading(false);
    }
  };

  const enabledFixCount = modFixes.filter((f) => f.enabled).length;
  const errCount = analysis?.errorCount ?? diag?.errorCount ?? 0;
  const warnCount = analysis?.warnCount ?? diag?.warnCount ?? 0;

  if (subPage === 'plugins') {
    return (
      <SubPageLayout
        title="SDWModFixes 兼容插件"
        subtitle={`已启用 ${enabledFixCount} / ${modFixes.length} 个热插拔补丁`}
        onBack={() => setSubPage('main')}
      >
        <div
          className="rounded-[16px] px-4 py-3 text-xs leading-relaxed"
          style={{
            backgroundColor: 'var(--md-surface-container)',
            color: 'var(--md-on-surface-variant)',
          }}
        >
          插件存放于 <code className="font-mono">ExternalFilesDir/ModFixes/</code>，开关即时以{' '}
          <code className="font-mono">.dll / .dll.disabled</code> 原子切换，下次启动游戏生效。
        </div>

        {modFixes.length === 0 ? (
          <EmptyStateCard
            icon={<ExtensionIcon size={28} />}
            title="暂无兼容插件"
            subtitle="点击右下角 + 导入包含 IMobileFixPlugin DLL 的补丁包。"
          />
        ) : (
          <div className="space-y-3">
            {modFixes.map((fix) => (
              <div
                key={fix.id}
                className="md3-card p-3.5 flex items-center gap-3"
                style={{ opacity: fix.enabled ? 1 : 0.68 }}
              >
                <LetterAvatar letter={fix.name} size={40} active={fix.enabled} />
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-1.5">
                    <span className="text-[14px] font-semibold truncate">{fix.name}</span>
                    <span
                      className="text-[10px] px-1.5 py-0.5 rounded-md font-mono"
                      style={{
                        backgroundColor: 'var(--md-surface-highest)',
                        color: 'var(--md-on-surface-variant)',
                      }}
                    >
                      v{fix.version}
                    </span>
                  </div>
                  <div
                    className="text-[11px] mt-0.5 line-clamp-2"
                    style={{ color: 'var(--md-on-surface-variant)' }}
                  >
                    {fix.description}
                  </div>
                  {fix.targetModId && (
                    <div className="text-[10px] mt-0.5 font-mono truncate" style={{ color: 'var(--md-primary)' }}>
                      目标: {fix.targetModId}
                    </div>
                  )}
                </div>
                <M3Switch
                  checked={fix.enabled}
                  onChange={() => handleToggleFix(fix)}
                  ariaLabel={`切换 ${fix.name}`}
                />
              </div>
            ))}
          </div>
        )}

        <FabButton onClick={handleImportFix} label="导入 ModFix 补丁 ZIP" />
      </SubPageLayout>
    );
  }

  if (subPage === 'patches') {
    return (
      <SubPageLayout
        title="运行时性能与兼容补丁"
        subtitle="在独立 :game 进程启动时通过 Harmony 动态注入"
        onBack={() => setSubPage('main')}
      >
        <div className="md3-card p-4 divide-y" style={{ borderColor: 'var(--md-outline-variant)' }}>
          <PatchToggleRow
            title="SMAPI 主线程 8ms 预算补丁"
            desc="Harmony Transpiler 将 AndroidSModHooks 单帧任务预算由 32ms 降至 8ms，显著减少掉帧"
            checked={settings.enable8msBudgetPatch}
            onChange={(v) => onUpdateSettings({ enable8msBudgetPatch: v })}
          />
          <PatchToggleRow
            title="ADB Logcat 日志限流（24条/秒）"
            desc="防止调试模式下高频非致命日志拖慢主线程（始终放行 ERROR/CRITICAL）"
            checked={settings.enableAdbLogThrottle}
            onChange={(v) => onUpdateSettings({ enableAdbLogThrottle: v })}
          />
          <PatchToggleRow
            title="免权限 FPS / 内存悬浮条 + malloc_trim"
            desc="挂载于游戏窗口内部，支持查看实时 PSS/GC 内存与一键归还原生堆"
            checked={settings.enableMemoryOverlay}
            onChange={(v) => onUpdateSettings({ enableMemoryOverlay: v })}
          />
          <PatchToggleRow
            title="鸿蒙卓易通 / ColorOS 深度兼容"
            desc="自动修正 MonoMod 平台探测、保护锁屏解锁与 Oplus 广播反注册"
            checked={settings.enableDroitongFix}
            onChange={(v) => onUpdateSettings({ enableDroitongFix: v })}
          />
          <PatchToggleRow
            title="游戏线程安全屏幕方向轮询"
            desc="将旋转检测移入 Game.DoUpdate，消除 UI 线程跨线程渲染竞态"
            checked={settings.enableGameThreadOrientation}
            onChange={(v) => onUpdateSettings({ enableGameThreadOrientation: v })}
          />
          <PatchToggleRow
            title="启动前 Mod 冲突与前置预检"
            desc="启动前自动扫描重复 UniqueID 与缺失前置依赖"
            checked={settings.enableLaunchPreflight}
            onChange={(v) => onUpdateSettings({ enableLaunchPreflight: v })}
          />
        </div>
      </SubPageLayout>
    );
  }

  if (subPage === 'logs') {
    return (
      <SubPageLayout
        title="SMAPI 日志与诊断"
        subtitle={`ERROR: ${errCount} · WARN: ${warnCount}`}
        onBack={() => setSubPage('main')}
      >
        {/* Action Bar */}
        <div className="flex gap-2">
          <button
            type="button"
            onClick={handleCopyReport}
            className="md3-btn-filled flex-1 py-2.5 text-xs !rounded-full"
          >
            <CopyIcon size={15} />
            <span>复制 24KB 脱敏报告</span>
          </button>
          <button
            type="button"
            disabled={uploading}
            onClick={handleUploadSmapiIo}
            className="md3-btn-tonal px-4 py-2.5 text-xs whitespace-nowrap"
          >
            <UploadIcon size={15} />
            <span>{uploading ? '上传中...' : 'smapi.io'}</span>
          </button>
        </div>

        {/* Exit Reasons */}
        <div className="md3-card p-4 space-y-2">
          <div className="text-[13px] font-semibold">系统进程退出原因（Android 11+）</div>
          <div
            className="rounded-[12px] p-3 font-mono text-[11px] whitespace-pre-wrap leading-relaxed"
            style={{
              backgroundColor: 'var(--md-surface-container)',
              color: 'var(--md-on-surface-variant)',
            }}
          >
            {diag?.exitReasons || '暂无系统退出记录'}
          </div>
        </div>

        {/* Search + FilterChips + 120KB Log */}
        <div className="md3-card p-4 space-y-3">
          <div className="flex items-center justify-between gap-2 flex-wrap">
            <div className="text-[13px] font-semibold">SMAPI-latest.txt（最多 120KB）</div>
            <div className="flex items-center gap-1.5 text-[11px] font-mono">
              <span
                className="px-2 py-0.5 rounded-md font-semibold"
                style={{
                  backgroundColor: 'var(--md-error-container)',
                  color: 'var(--md-on-error-container)',
                }}
              >
                ERR {errCount}
              </span>
              <span
                className="px-2 py-0.5 rounded-md font-semibold"
                style={{
                  backgroundColor: 'var(--md-secondary-container)',
                  color: 'var(--md-on-secondary-container)',
                }}
              >
                WARN {warnCount}
              </span>
            </div>
          </div>

          <div className="md3-input-wrap !h-11">
            <span style={{ color: 'var(--md-on-surface-variant)' }}>
              <SearchIcon size={18} />
            </span>
            <input
              type="text"
              value={logKeyword}
              onChange={(e) => setLogKeyword(e.target.value)}
              placeholder="搜索日志关键字（如 SpaceCore、ModFix）"
              className="flex-1 bg-transparent text-xs outline-none min-w-0"
              style={{ color: 'var(--md-on-surface)' }}
            />
            {logKeyword && (
              <button type="button" onClick={() => setLogKeyword('')} className="md3-icon-btn !w-7 !h-7">
                <CloseIcon size={16} />
              </button>
            )}
          </div>

          <div className="flex gap-2 overflow-x-auto no-scrollbar">
            {(
              [
                ['all', '全部'],
                ['problems', '错误 & 警告'],
                ['error', '仅 ERROR'],
                ['warn', '仅 WARN'],
              ] as [LogFilter, string][]
            ).map(([lv, label]) => {
              const active = logLevel === lv;
              return (
                <button
                  key={lv}
                  type="button"
                  onClick={() => {
                    hapticTick('tick');
                    setLogLevel(lv);
                  }}
                  className="px-3 py-1.5 rounded-[10px] text-[11px] font-medium whitespace-nowrap"
                  style={{
                    backgroundColor: active ? 'var(--md-secondary-container)' : 'transparent',
                    color: active ? 'var(--md-on-secondary-container)' : 'var(--md-on-surface-variant)',
                    border: active ? '1px solid transparent' : '1px solid var(--md-outline-variant)',
                  }}
                >
                  {label}
                </button>
              );
            })}
          </div>

          <pre
            className="p-3 rounded-[14px] text-[11px] font-mono overflow-x-auto max-h-80 whitespace-pre-wrap leading-relaxed"
            style={{
              backgroundColor: 'var(--md-surface-lowest)',
              color: 'var(--md-on-surface-variant)',
              border: '1px solid var(--md-outline-variant)',
            }}
          >
            {analysis?.filteredText || diag?.latestLog || '尚未生成 SMAPI-latest.txt 日志'}
          </pre>
        </div>
      </SubPageLayout>
    );
  }

  // Main SMAPI Hub
  return (
    <div className="space-y-4">
      <div
        className="sticky top-0 z-20 -mx-5 px-5 pt-4 pb-2"
        style={{ backgroundColor: 'var(--md-background)' }}
      >
        <ScreenHeader
          title="SMAPI 内核"
          subtitle={`自编译 SMAPI-Android v${status?.smapiVersion || '4.5.2.0'} · 离线内置`}
          onRefresh={onRefresh}
        />
      </div>

      {/* Core Runtime Card */}
      <div className="md3-card p-4 space-y-2.5">
        <div className="flex items-center justify-between gap-2">
          <div className="text-[14px] font-semibold">内置核心与加速器</div>
          <span
            className="px-2.5 py-0.5 rounded-full text-[11px] font-semibold"
            style={{
              backgroundColor: 'var(--md-primary-container)',
              color: 'var(--md-on-primary-container)',
            }}
          >
            {status?.cloneReady ? '已校验就绪' : '待首次克隆'}
          </span>
        </div>
        <InfoLine label="SMAPI 版本" value={`v${status?.smapiVersion || '4.5.2.0'} (LGPL-3.0)`} />
        <InfoLine label="Rust 原生引擎" value={status?.rustCoreVersion || '检测中...'} mono />
        <InfoLine label="宿主进程隔离" value="主进程 (UI) / :game (MonoGame)" />
        <div className="pt-1 flex justify-end">
          <button
            type="button"
            onClick={handleReclone}
            className="md3-btn-outlined px-4 py-1.5 text-xs"
          >
            重装游戏克隆与 SMAPI 核心
          </button>
        </div>
      </div>

      {/* Grouped MD3 Navigation Entries */}
      <div className="md3-card overflow-hidden divide-y" style={{ borderColor: 'var(--md-outline-variant)' }}>
        <MenuRow
          icon={<ExtensionIcon size={20} />}
          title="SDWModFixes 兼容插件"
          subtitle={`已启用 ${enabledFixCount} / ${modFixes.length} 个热插拔补丁 · 支持独立开关与导入`}
          onClick={() => setSubPage('plugins')}
        />
        <MenuRow
          icon={<TuneIcon size={20} />}
          title="运行时性能与兼容补丁"
          subtitle="8ms 主线程预算 · ADB 限流 · FPS 内存悬浮条 · 卓易通兼容"
          onClick={() => setSubPage('patches')}
        />
        <MenuRow
          icon={<DescriptionIcon size={20} />}
          title="SMAPI 运行日志与崩溃诊断"
          subtitle={`最新日志 ERROR ${errCount} · WARN ${warnCount} · 支持搜索过滤与一键脱敏`}
          onClick={() => setSubPage('logs')}
        />
      </div>
    </div>
  );
};

const MenuRow: React.FC<{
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
        backgroundColor: 'var(--md-secondary-container)',
        color: 'var(--md-on-secondary-container)',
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

const PatchToggleRow: React.FC<{
  title: string;
  desc: string;
  checked: boolean;
  onChange: (v: boolean) => void;
}> = ({ title, desc, checked, onChange }) => (
  <div className="flex items-center justify-between gap-3 py-3 first:pt-0 last:pb-0">
    <div className="min-w-0 flex-1">
      <div className="text-[13px] font-medium">{title}</div>
      <div className="text-[11px] mt-0.5 leading-snug" style={{ color: 'var(--md-on-surface-variant)' }}>
        {desc}
      </div>
    </div>
    <M3Switch checked={checked} onChange={onChange} ariaLabel={title} />
  </div>
);
