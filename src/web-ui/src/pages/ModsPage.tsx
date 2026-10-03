import React, { useEffect, useMemo, useState } from 'react';
import type { ConfigField, ModItem, StructuredConfig } from '../bridge/types';
import { callNative, hapticTick } from '../bridge/nativeBridge';
import {
  ArchiveIcon,
  CloseIcon,
  DeleteIcon,
  ExpandMoreIcon,
  FilterIcon,
  InventoryIcon,
  SearchIcon,
  TuneIcon,
  WarningIcon,
} from '../components/Icons';
import {
  EmptyStateCard,
  FabButton,
  InfoLine,
  LetterAvatar,
  M3Switch,
  Md3Sheet,
  ScreenHeader,
} from '../components/Md3Components';

export type ModFilterMode = 'all' | 'enabled' | 'disabled' | 'issues';

interface Props {
  mods: ModItem[];
  initialFilter?: ModFilterMode;
  onRefresh: () => void;
  onToast: (msg: string) => void;
}

export const ModsPage: React.FC<Props> = ({ mods, initialFilter = 'all', onRefresh, onToast }) => {
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState<ModFilterMode>(initialFilter);
  const [showFilters, setShowFilters] = useState(initialFilter !== 'all');
  const [expandedMap, setExpandedMap] = useState<Record<string, boolean>>({});
  const [editingMod, setEditingMod] = useState<ModItem | null>(null);
  const [configText, setConfigText] = useState('');
  const [configFields, setConfigFields] = useState<ConfigField[]>([]);
  const [configMode, setConfigMode] = useState<'form' | 'raw'>('form');
  const [savingConfig, setSavingConfig] = useState(false);
  const [confirmDeleteMod, setConfirmDeleteMod] = useState<ModItem | null>(null);

  useEffect(() => {
    setFilter(initialFilter);
    if (initialFilter !== 'all') setShowFilters(true);
  }, [initialFilter]);

  const issueCount = useMemo(
    () => mods.filter((m) => m.broken || m.isDuplicate || m.missingDependencies.length > 0).length,
    [mods]
  );

  const enabledCount = useMemo(
    () => mods.filter((m) => m.enabled && !m.broken).length,
    [mods]
  );

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return mods.filter((m) => {
      if (filter === 'enabled' && !m.enabled) return false;
      if (filter === 'disabled' && m.enabled) return false;
      if (filter === 'issues' && !m.broken && !m.isDuplicate && m.missingDependencies.length === 0) return false;
      if (!q) return true;
      return (
        m.name.toLowerCase().includes(q) ||
        m.uniqueId.toLowerCase().includes(q) ||
        m.author.toLowerCase().includes(q) ||
        m.description.toLowerCase().includes(q)
      );
    });
  }, [mods, query, filter]);

  const handleToggle = async (mod: ModItem) => {
    try {
      await callNative('toggleMod', { folderPath: mod.folderPath, enable: !mod.enabled });
      onToast(`${mod.name} 已${mod.enabled ? '禁用' : '启用'}`);
      onRefresh();
    } catch (e) {
      onToast(`切换失败：${(e as Error).message}`);
    }
  };

  const handleEnableDep = async (uniqueId: string) => {
    try {
      const res = await callNative<{ ok: boolean }>('enableModById', { uniqueId });
      onToast(res.ok ? `已一键启用依赖：${uniqueId}` : `未在禁用列表中找到 ${uniqueId}`);
      onRefresh();
    } catch (e) {
      onToast(`启用依赖失败：${(e as Error).message}`);
    }
  };

  const handleBackupMod = async (mod: ModItem) => {
    try {
      const res = await callNative<{ ok: boolean; backupPath?: string }>('backupMod', { folderPath: mod.folderPath });
      onToast(res.ok ? `已备份模组：${res.backupPath}` : '备份失败');
      onRefresh();
    } catch (e) {
      onToast(`备份失败：${(e as Error).message}`);
    }
  };

  const handleDeleteConfirm = async () => {
    if (!confirmDeleteMod) return;
    const target = confirmDeleteMod;
    setConfirmDeleteMod(null);
    try {
      await callNative('deleteMods', { folderPaths: [target.folderPath] });
      onToast(`已安全删除 ${target.name}`);
      onRefresh();
    } catch (e) {
      onToast(`删除失败：${(e as Error).message}`);
    }
  };

  const handleImport = async () => {
    try {
      await callNative('pickAndImportMod');
      onRefresh();
    } catch (e) {
      onToast(`导入失败：${(e as Error).message}`);
    }
  };

  const openConfig = async (mod: ModItem) => {
    try {
      const res = await callNative<StructuredConfig>('readModConfigStructured', {
        folderPath: mod.folderPath,
      });
      if (!res.ok) throw new Error(res.error || '无法读取 config.json');
      setEditingMod(mod);
      setConfigText(res.content || '{}');
      setConfigFields(res.fields || []);
      setConfigMode((res.fields?.length || 0) > 0 ? 'form' : 'raw');
    } catch (e) {
      onToast((e as Error).message);
    }
  };

  const updateFieldValue = (key: string, nextVal: unknown) => {
    const nextFields = configFields.map((f) => (f.key === key ? { ...f, value: nextVal } : f));
    setConfigFields(nextFields);
    try {
      const parsed = JSON.parse(configText || '{}');
      const target = nextFields.find((f) => f.key === key);
      if (target?.type === 'json' && typeof nextVal === 'string') {
        parsed[key] = JSON.parse(nextVal);
      } else {
        parsed[key] = nextVal;
      }
      setConfigText(JSON.stringify(parsed, null, 2));
    } catch {
      // Mid-edit invalid JSON
    }
  };

  const saveConfig = async () => {
    if (!editingMod) return;
    try {
      JSON.parse(configText);
    } catch {
      onToast('JSON 语法有误，请检查后再保存');
      return;
    }
    setSavingConfig(true);
    try {
      await callNative('writeModConfig', {
        folderPath: editingMod.folderPath,
        content: configText,
      });
      hapticTick('confirm');
      onToast('config.json 已原子保存');
      setEditingMod(null);
    } catch (e) {
      onToast(`保存失败：${(e as Error).message}`);
    } finally {
      setSavingConfig(false);
    }
  };

  const toggleExpand = (path: string) => {
    hapticTick('tick');
    setExpandedMap((prev) => ({ ...prev, [path]: !prev[path] }));
  };

  return (
    <div className="space-y-3.5">
      {/* Sticky Header + Outlined Search Bar + Collapsible FilterChips */}
      <div
        className="sticky top-0 z-20 -mx-5 px-5 pt-4 pb-3 space-y-3"
        style={{ backgroundColor: 'var(--md-background)' }}
      >
        <ScreenHeader
          title="Mod 管理"
          subtitle={`共 ${mods.length} 个模组 · ${enabledCount} 个已启用`}
          onRefresh={onRefresh}
        />

        <div className="md3-input-wrap">
          <span style={{ color: 'var(--md-on-surface-variant)' }}>
            <SearchIcon size={20} />
          </span>
          <input
            type="text"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="搜索 Mod 名称、作者或 UniqueID"
            className="flex-1 bg-transparent text-[13px] outline-none min-w-0"
            style={{ color: 'var(--md-on-surface)' }}
          />
          {query && (
            <button
              type="button"
              onClick={() => setQuery('')}
              className="md3-icon-btn !w-8 !h-8"
              aria-label="清除搜索"
            >
              <CloseIcon size={18} />
            </button>
          )}
          <button
            type="button"
            onClick={() => {
              hapticTick('tick');
              setShowFilters((v) => !v);
            }}
            className="md3-icon-btn !w-9 !h-9"
            style={{ color: filter !== 'all' ? 'var(--md-primary)' : 'var(--md-on-surface-variant)' }}
            aria-label="筛选"
          >
            <FilterIcon size={20} />
          </button>
        </div>

        {showFilters && (
          <div className="flex gap-2 overflow-x-auto no-scrollbar pb-0.5">
            {(
              [
                ['all', '全部'],
                ['enabled', '已启用'],
                ['disabled', '已禁用'],
                ['issues', issueCount > 0 ? `问题 ${issueCount}` : '问题'],
              ] as [ModFilterMode, string][]
            ).map(([mode, label]) => {
              const active = filter === mode;
              return (
                <button
                  key={mode}
                  type="button"
                  onClick={() => {
                    hapticTick('tick');
                    setFilter(mode);
                  }}
                  className="px-3.5 py-1.5 rounded-[10px] text-xs font-medium whitespace-nowrap transition-colors"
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
        )}
      </div>

      {/* Mod Cards */}
      {filtered.length === 0 ? (
        <EmptyStateCard
          icon={<InventoryIcon size={28} />}
          title={query || filter !== 'all' ? '没有匹配的模组' : '还没有安装模组'}
          subtitle={
            query || filter !== 'all'
              ? '尝试清空搜索词或切换到「全部」查看已安装模组。'
              : '点击右下角 + 按钮即可从 ZIP / 7z 压缩包原子安装模组。'
          }
        />
      ) : (
        <div className="space-y-3">
          {filtered.map((mod) => {
            const expanded = Boolean(expandedMap[mod.folderPath]);
            const hasIssue = Boolean(mod.broken || mod.isDuplicate || mod.missingDependencies.length > 0);
            const disabledDeps = mod.disabledDependencies || [];
            return (
              <div
                key={mod.folderPath}
                className="md3-card p-3.5"
                style={{
                  opacity: mod.enabled || mod.broken ? 1 : 0.72,
                  outline: mod.broken ? '1px solid var(--md-error)' : undefined,
                }}
              >
                <div
                  className="flex items-center gap-3 cursor-pointer"
                  onClick={() => toggleExpand(mod.folderPath)}
                >
                  <LetterAvatar
                    letter={mod.name}
                    size={40}
                    active={mod.enabled}
                    danger={Boolean(mod.broken)}
                  />
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-1.5">
                      <span className="text-[14px] font-semibold truncate">{mod.name}</span>
                      {hasIssue && (
                        <span style={{ color: 'var(--md-error)' }}>
                          <WarningIcon size={15} />
                        </span>
                      )}
                    </div>
                    <div
                      className="text-[11px] mt-0.5 flex items-center gap-1.5 truncate"
                      style={{ color: 'var(--md-on-surface-variant)' }}
                    >
                      <span>{mod.broken ? 'Manifest 损坏' : `v${mod.version}`}</span>
                      <span>·</span>
                      <span className="truncate">{mod.author}</span>
                      {mod.isContentPack && (
                        <span
                          className="px-1.5 py-0.2 rounded-md text-[10px] font-medium shrink-0"
                          style={{
                            backgroundColor: 'var(--md-tertiary-container)',
                            color: 'var(--md-on-tertiary-container)',
                          }}
                        >
                          内容包
                        </span>
                      )}
                    </div>
                  </div>

                  {!mod.broken && (
                    <M3Switch
                      checked={mod.enabled}
                      onChange={() => handleToggle(mod)}
                      ariaLabel={`切换 ${mod.name}`}
                    />
                  )}
                  <span
                    className="transition-transform duration-200"
                    style={{
                      color: 'var(--md-on-surface-variant)',
                      transform: expanded ? 'rotate(180deg)' : 'rotate(0deg)',
                    }}
                  >
                    <ExpandMoreIcon size={20} />
                  </span>
                </div>

                {/* Inline Issue Callout (visible even before expand if broken or missing deps) */}
                {hasIssue && (
                  <div
                    className="mt-2.5 rounded-[12px] px-3 py-2 text-[11px] space-y-1.5"
                    style={{
                      backgroundColor: 'var(--md-error-container)',
                      color: 'var(--md-on-error-container)',
                    }}
                  >
                    {mod.broken && <div>manifest.json 损坏：{mod.brokenReason}</div>}
                    {mod.isDuplicate && <div>检测到重复 UniqueID，建议删除重复版本</div>}
                    {mod.missingDependencies.length > 0 && (
                      <div>缺少前置模组：{mod.missingDependencies.join(', ')}</div>
                    )}
                    {disabledDeps.length > 0 && (
                      <div className="flex flex-wrap gap-1.5 pt-0.5">
                        {disabledDeps.map((depId) => (
                          <button
                            key={depId}
                            type="button"
                            onClick={() => handleEnableDep(depId)}
                            className="px-2.5 py-1 rounded-full text-[11px] font-semibold"
                            style={{
                              backgroundColor: 'var(--md-primary)',
                              color: 'var(--md-on-primary)',
                            }}
                          >
                            一键启用 {depId}
                          </button>
                        ))}
                      </div>
                    )}
                  </div>
                )}

                {/* Expanded Details & Action Buttons */}
                {expanded && (
                  <div
                    className="mt-3 pt-3 border-t space-y-2.5"
                    style={{ borderColor: 'var(--md-outline-variant)' }}
                  >
                    {mod.description && (
                      <p className="text-xs leading-relaxed" style={{ color: 'var(--md-on-surface-variant)' }}>
                        {mod.description}
                      </p>
                    )}
                    <InfoLine label="UniqueID" value={mod.uniqueId} mono />
                    <div className="flex items-center justify-end gap-1 pt-1 flex-wrap">
                      {mod.hasConfig && (
                        <button
                          type="button"
                          onClick={() => openConfig(mod)}
                          className="md3-btn-text px-3 py-1.5 text-xs"
                        >
                          <TuneIcon size={15} />
                          <span>配置</span>
                        </button>
                      )}
                      {!mod.broken && (
                        <button
                          type="button"
                          onClick={() => handleBackupMod(mod)}
                          className="md3-btn-text px-3 py-1.5 text-xs"
                        >
                          <ArchiveIcon size={15} />
                          <span>备份</span>
                        </button>
                      )}
                      <button
                        type="button"
                        onClick={() => {
                          hapticTick('tick');
                          setConfirmDeleteMod(mod);
                        }}
                        className="md3-btn-text px-3 py-1.5 text-xs"
                        style={{ color: 'var(--md-error)' }}
                      >
                        <DeleteIcon size={15} />
                        <span>删除</span>
                      </button>
                    </div>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}

      <FabButton onClick={handleImport} label="导入 Mod ZIP / 7z" />

      {/* MD3 Config BottomSheet */}
      {editingMod && (
        <Md3Sheet
          title={editingMod.name}
          subtitle="config.json（原子落盘保护）"
          onClose={() => setEditingMod(null)}
          headerRight={
            configFields.length > 0 ? (
              <button
                type="button"
                onClick={() => setConfigMode(configMode === 'form' ? 'raw' : 'form')}
                className="md3-btn-tonal px-3 py-1 text-[11px]"
              >
                {configMode === 'form' ? '原始 JSON' : '表单视图'}
              </button>
            ) : null
          }
        >
          {configMode === 'form' && configFields.length > 0 ? (
            <div className="overflow-y-auto space-y-2 pr-0.5 flex-1">
              {configFields.map((f) => (
                <div
                  key={f.key}
                  className="rounded-[14px] px-3.5 py-2.5 flex items-center justify-between gap-3"
                  style={{ backgroundColor: 'var(--md-surface-container)' }}
                >
                  <span className="text-xs font-mono truncate">{f.key}</span>
                  {f.type === 'bool' ? (
                    <M3Switch
                      checked={Boolean(f.value)}
                      onChange={(v) => updateFieldValue(f.key, v)}
                    />
                  ) : f.type === 'number' ? (
                    <input
                      type="number"
                      value={String(f.value ?? 0)}
                      onChange={(e) => updateFieldValue(f.key, Number(e.target.value))}
                      className="w-28 px-2.5 py-1.5 text-xs font-mono rounded-[10px] outline-none text-right"
                      style={{
                        backgroundColor: 'var(--md-surface-lowest)',
                        color: 'var(--md-on-surface)',
                        border: '1px solid var(--md-outline-variant)',
                      }}
                    />
                  ) : (
                    <input
                      type="text"
                      value={String(f.value ?? '')}
                      onChange={(e) => updateFieldValue(f.key, e.target.value)}
                      className="w-40 px-2.5 py-1.5 text-xs font-mono rounded-[10px] outline-none"
                      style={{
                        backgroundColor: 'var(--md-surface-lowest)',
                        color: 'var(--md-on-surface)',
                        border: '1px solid var(--md-outline-variant)',
                      }}
                    />
                  )}
                </div>
              ))}
            </div>
          ) : (
            <textarea
              value={configText}
              onChange={(e) => setConfigText(e.target.value)}
              rows={12}
              className="w-full p-3.5 text-xs font-mono rounded-[16px] outline-none"
              style={{
                backgroundColor: 'var(--md-surface-lowest)',
                color: 'var(--md-on-surface)',
                border: '1px solid var(--md-outline-variant)',
              }}
            />
          )}

          <div className="flex justify-end gap-2 pt-1">
            <button type="button" onClick={() => setEditingMod(null)} className="md3-btn-text px-4 py-2 text-xs">
              取消
            </button>
            <button
              type="button"
              disabled={savingConfig}
              onClick={saveConfig}
              className="md3-btn-filled px-5 py-2.5 text-xs !rounded-full"
            >
              {savingConfig ? '保存中...' : '保存配置'}
            </button>
          </div>
        </Md3Sheet>
      )}

      {/* Confirm Delete Sheet */}
      {confirmDeleteMod && (
        <Md3Sheet
          title="确认移除模组"
          subtitle={confirmDeleteMod.name}
          onClose={() => setConfirmDeleteMod(null)}
        >
          <p className="text-xs leading-relaxed" style={{ color: 'var(--md-on-surface-variant)' }}>
            将安全删除目录 <code className="font-mono">{confirmDeleteMod.folderPath}</code>，此操作不可撤销（如有需要可先点击「备份」）。
          </p>
          <div className="flex justify-end gap-2 pt-2">
            <button type="button" onClick={() => setConfirmDeleteMod(null)} className="md3-btn-text px-4 py-2 text-xs">
              取消
            </button>
            <button
              type="button"
              onClick={handleDeleteConfirm}
              className="px-5 py-2.5 text-xs font-semibold rounded-full"
              style={{ backgroundColor: 'var(--md-error)', color: 'var(--md-on-error)' }}
            >
              确认删除
            </button>
          </div>
        </Md3Sheet>
      )}
    </div>
  );
};
