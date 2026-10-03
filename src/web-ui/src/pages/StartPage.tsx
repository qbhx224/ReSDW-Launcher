import React from 'react';
import type { GameStatus, ModItem, ProgressEvent } from '../bridge/types';
import { hapticTick } from '../bridge/nativeBridge';
import {
  ArchiveIcon,
  CheckCircleIcon,
  InventoryIcon,
  PlayIcon,
  RefreshIcon,
  WarningIcon,
} from '../components/Icons';
import { ErrorBanner, InfoLine, ScreenHeader, StatTile } from '../components/Md3Components';

interface Props {
  status: GameStatus | null;
  mods: ModItem[];
  launching: boolean;
  progress: ProgressEvent | null;
  onLaunch: () => void;
  onRefresh: () => void;
  onNavigate: (tab: 'mods' | 'saves' | 'smapi' | 'settings', opts?: { modFilter?: 'all' | 'enabled' | 'disabled' | 'issues' }) => void;
}

export const StartPage: React.FC<Props> = ({
  status,
  mods,
  launching,
  progress,
  onLaunch,
  onRefresh,
  onNavigate,
}) => {
  const ready = Boolean(status?.gameInstalled && status?.gameSupported);
  const enabledCount = mods.filter((m) => m.enabled && !m.broken).length;
  const issueMods = mods.filter((m) => m.broken || m.isDuplicate || m.missingDependencies.length > 0);
  const issueCount = issueMods.length;

  const subtitle = status
    ? status.gameInstalled
      ? `星露谷 ${status.gameVersion} · SMAPI ${status.smapiVersion}`
      : '未检测到正版星露谷物语'
    : '正在检测本地运行环境...';

  return (
    <div className="space-y-4">
      {/* Sticky Header */}
      <div
        className="sticky top-0 z-20 -mx-5 px-5 pt-4 pb-2"
        style={{ backgroundColor: 'var(--md-background)' }}
      >
        <ScreenHeader title="ReSDW Launcher" subtitle={subtitle} onRefresh={onRefresh} />
      </div>

      {/* Missing Game Error Banner */}
      {status && (!status.gameInstalled || !status.gameSupported) && (
        <ErrorBanner
          title={status.gameInstalled ? '游戏版本过旧或分包不完整' : '未检测到正版星露谷物语'}
          subtitle={
            status.gameInstalled
              ? `当前版本 ${status.gameVersion}，需要安装 1.6.15.0+ ARM64 完整正版应用`
              : '请先安装正版 com.chucklefish.stardewvalley 后点击右上角刷新'
          }
          actionLabel="刷新"
          onAction={onRefresh}
        />
      )}

      {/* Hero Launch Card (SDWManager extraLarge 28px primaryContainer) */}
      <div className="md3-card-hero p-5">
        <div className="flex items-center gap-3">
          <div
            className="w-11 h-11 rounded-[16px] flex items-center justify-center shrink-0"
            style={{
              backgroundColor: 'color-mix(in srgb, var(--md-primary) 16%, transparent)',
              color: 'var(--md-primary)',
            }}
          >
            <PlayIcon size={24} />
          </div>
          <div className="min-w-0 flex-1">
            <div className="text-[19px] font-bold leading-snug truncate">启动星露谷物语</div>
            <div className="text-xs opacity-75 truncate mt-0.5">
              {status?.cloneReady
                ? `独立 :game 进程已就绪 · ${status.rustCoreVersion}`
                : '首次启动自动并行提取资产并校验 SMAPI 核心'}
            </div>
          </div>
        </div>

        {launching && progress && (
          <div className="mt-4 space-y-1.5">
            <div className="flex items-center justify-between text-xs font-medium opacity-90">
              <span className="truncate pr-2">{progress.message}</span>
              <span className="font-mono shrink-0">{progress.percent}%</span>
            </div>
            <div
              className="h-2 rounded-full overflow-hidden"
              style={{ backgroundColor: 'color-mix(in srgb, var(--md-on-primary-container) 16%, transparent)' }}
            >
              <div
                className="h-full rounded-full transition-all duration-300"
                style={{
                  width: `${Math.max(8, progress.percent)}%`,
                  backgroundColor: 'var(--md-primary)',
                }}
              />
            </div>
          </div>
        )}

        <button
          type="button"
          disabled={!ready || launching}
          onClick={() => {
            hapticTick('confirm');
            onLaunch();
          }}
          className="md3-btn-filled w-full h-14 mt-4 text-[15px]"
        >
          <PlayIcon size={20} />
          <span>{launching ? '正在准备游戏环境...' : '启动游戏 (SMAPI)'}</span>
        </button>
      </div>

      {/* 2x2 MD3 Tonal Stat Grid */}
      <div className="grid grid-cols-2 gap-3">
        <StatTile
          icon={<CheckCircleIcon size={20} />}
          value={enabledCount}
          label="已启用 Mod"
          tone="primary"
          onClick={() => onNavigate('mods', { modFilter: 'enabled' })}
        />
        <StatTile
          icon={<InventoryIcon size={20} />}
          value={mods.length}
          label="模组总数"
          tone="neutral"
          onClick={() => onNavigate('mods', { modFilter: 'all' })}
        />
        <StatTile
          icon={<ArchiveIcon size={20} />}
          value={status?.saveCount ?? 0}
          label="存档数量"
          tone="tertiary"
          onClick={() => onNavigate('saves')}
        />
        <StatTile
          icon={<WarningIcon size={20} />}
          value={issueCount}
          label="依赖与异常"
          tone={issueCount > 0 ? 'error' : 'neutral'}
          onClick={() => onNavigate('mods', { modFilter: issueCount > 0 ? 'issues' : 'all' })}
        />
      </div>

      {/* Dependency / Manifest Issue Warning */}
      {issueCount > 0 && (
        <ErrorBanner
          title={`${issueCount} 个模组存在依赖缺失、重复或损坏`}
          subtitle={
            issueMods[0]?.broken
              ? `${issueMods[0].name}: manifest.json 解析失败`
              : issueMods[0]?.missingDependencies.length
                ? `${issueMods[0].name} 缺少前置: ${issueMods[0].missingDependencies.join(', ')}`
                : `${issueMods[0]?.name} 检测到重复 UniqueID`
          }
          actionLabel="去处理"
          onAction={() => onNavigate('mods', { modFilter: 'issues' })}
        />
      )}

      {/* Runtime Environment Summary Card */}
      <div className="md3-card p-4">
        <div className="text-[13px] font-semibold mb-1.5">运行时概览</div>
        <InfoLine
          label="正版游戏本体"
          value={status?.gameInstalled ? `${status.gameVersion} (${status.gameStore === 'galaxy' ? 'Samsung' : 'Play'})` : '未安装'}
        />
        <InfoLine
          label="自编译 SMAPI 核心"
          value={status?.smapiVersion ? `v${status.smapiVersion}` : '待解压'}
        />
        <InfoLine
          label="SDWModFixes 兼容插件"
          value={`${status?.modFixEnabledCount ?? 0} / ${status?.modFixTotalCount ?? 0} 已启用`}
        />
        <InfoLine
          label="Rust 原生加速引擎"
          value={status?.rustCoreVersion || '检测中...'}
          mono
        />
        <InfoLine
          label="数据存储模式"
          value={status?.storageMode === 'shared' ? '共享目录 (/sdcard/ReSDW)' : 'App 私有目录 (免权限)'}
        />
      </div>

      <div
        className="flex items-center gap-2 px-1 text-xs"
        style={{ color: 'var(--md-on-surface-variant)' }}
      >
        <RefreshIcon size={14} />
        <span>独立 :game 进程隔离运行，启动游戏后自动释放界面内存。</span>
      </div>
    </div>
  );
};
