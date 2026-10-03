import React, { useState } from 'react';
import type { BackupListItem, SaveItem } from '../bridge/types';
import { callNative, hapticTick } from '../bridge/nativeBridge';
import {
  ArchiveIcon,
  DeleteIcon,
  ExpandMoreIcon,
  FolderIcon,
  RestoreIcon,
} from '../components/Icons';
import {
  EmptyStateCard,
  FabButton,
  InfoLine,
  LetterAvatar,
  Md3Sheet,
  ScreenHeader,
} from '../components/Md3Components';

interface Props {
  saves: SaveItem[];
  backups: BackupListItem[];
  onRefresh: () => void;
  onToast: (msg: string) => void;
}

const SEASON_CN: Record<string, string> = {
  spring: '春季',
  summer: '夏季',
  fall: '秋季',
  winter: '冬季',
};

export const SavesPage: React.FC<Props> = ({ saves, backups, onRefresh, onToast }) => {
  const [section, setSection] = useState<'saves' | 'backups'>('saves');
  const [expanded, setExpanded] = useState<Record<string, boolean>>({});
  const [confirmDeleteSave, setConfirmDeleteSave] = useState<SaveItem | null>(null);

  const handleBackup = async (folderName: string) => {
    try {
      const res = await callNative<{ ok: boolean; backupPath?: string }>('backupSave', { folderName });
      hapticTick('confirm');
      onToast(res.ok ? `已归档备份：${res.backupPath}` : '备份失败');
      onRefresh();
    } catch (e) {
      onToast(`备份失败：${(e as Error).message}`);
    }
  };

  const handleDeleteSave = async () => {
    if (!confirmDeleteSave) return;
    const target = confirmDeleteSave;
    setConfirmDeleteSave(null);
    try {
      await callNative('deleteSave', { folderName: target.folderName });
      onToast(`已删除存档：${target.farmName || target.folderName}`);
      onRefresh();
    } catch (e) {
      onToast(`删除失败：${(e as Error).message}`);
    }
  };

  const handleRestore = async (bk: BackupListItem) => {
    try {
      const res = await callNative<{ ok: boolean }>('restoreBackup', {
        fileName: bk.fileName,
        type: bk.type,
      });
      hapticTick('confirm');
      onToast(res.ok ? `已通过元数据校验并恢复：${bk.name}` : '恢复失败');
      onRefresh();
    } catch (e) {
      onToast(`恢复失败：${(e as Error).message}`);
    }
  };

  const handleImport = async () => {
    try {
      await callNative('pickAndImportSave');
      onRefresh();
    } catch (e) {
      onToast(`导入失败：${(e as Error).message}`);
    }
  };

  return (
    <div className="space-y-3.5">
      <div
        className="sticky top-0 z-20 -mx-5 px-5 pt-4 pb-3 space-y-3"
        style={{ backgroundColor: 'var(--md-background)' }}
      >
        <ScreenHeader
          title="存档管理"
          subtitle={`共 ${saves.length} 个本地存档 · ${backups.length} 个备份快照`}
          onRefresh={onRefresh}
        />

        {/* MD3 Segmented Switch */}
        <div
          className="grid grid-cols-2 p-1 rounded-full"
          style={{ backgroundColor: 'var(--md-surface-container)' }}
        >
          {(
            [
              ['saves', `当前存档 (${saves.length})`],
              ['backups', `备份快照 (${backups.length})`],
            ] as const
          ).map(([id, label]) => {
            const active = section === id;
            return (
              <button
                key={id}
                type="button"
                onClick={() => {
                  hapticTick('tick');
                  setSection(id);
                }}
                className="py-2 rounded-full text-xs font-semibold transition-all"
                style={{
                  backgroundColor: active ? 'var(--md-primary-container)' : 'transparent',
                  color: active ? 'var(--md-on-primary-container)' : 'var(--md-on-surface-variant)',
                }}
              >
                {label}
              </button>
            );
          })}
        </div>
      </div>

      {section === 'saves' ? (
        saves.length === 0 ? (
          <EmptyStateCard
            icon={<FolderIcon size={28} />}
            title="尚未发现本地存档"
            subtitle="启动游戏创建新农场，或点击右下角 + 安全导入存档 ZIP（默认不覆盖已有进度）。"
          />
        ) : (
          <div className="space-y-3">
            {saves.map((s) => {
              const isOpen = Boolean(expanded[s.folderName]);
              return (
                <div key={s.folderName} className="md3-card p-3.5">
                  <div
                    className="flex items-center gap-3 cursor-pointer"
                    onClick={() => {
                      hapticTick('tick');
                      setExpanded((prev) => ({ ...prev, [s.folderName]: !prev[s.folderName] }));
                    }}
                  >
                    <LetterAvatar letter={s.farmName || s.folderName} size={42} active />
                    <div className="min-w-0 flex-1">
                      <div className="text-[14px] font-semibold truncate">
                        {s.farmName || s.folderName}
                        <span
                          className="font-normal text-xs ml-1.5"
                          style={{ color: 'var(--md-on-surface-variant)' }}
                        >
                          · {s.playerName}
                        </span>
                      </div>
                      <div
                        className="text-[11px] mt-0.5 flex items-center gap-2 flex-wrap"
                        style={{ color: 'var(--md-on-surface-variant)' }}
                      >
                        <span>
                          第 {s.year} 年 {SEASON_CN[s.season?.toLowerCase()] || s.season} {s.day} 日
                        </span>
                        <span className="font-semibold" style={{ color: 'var(--md-primary)' }}>
                          {s.money.toLocaleString()} G
                        </span>
                      </div>
                    </div>
                    <span
                      className="transition-transform duration-200"
                      style={{
                        color: 'var(--md-on-surface-variant)',
                        transform: isOpen ? 'rotate(180deg)' : 'rotate(0deg)',
                      }}
                    >
                      <ExpandMoreIcon size={20} />
                    </span>
                  </div>

                  {isOpen && (
                    <div
                      className="mt-3 pt-3 border-t space-y-1.5"
                      style={{ borderColor: 'var(--md-outline-variant)' }}
                    >
                      <InfoLine label="目录名称" value={s.folderName} mono />
                      <InfoLine label="存档大小" value={`${(s.sizeBytes / 1024 / 1024).toFixed(2)} MB`} />
                      <InfoLine label="最后修改" value={s.lastModified} />
                      <div className="flex justify-end gap-1 pt-2">
                        <button
                          type="button"
                          onClick={() => handleBackup(s.folderName)}
                          className="md3-btn-text px-3 py-1.5 text-xs"
                        >
                          <ArchiveIcon size={15} />
                          <span>一键备份</span>
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            hapticTick('tick');
                            setConfirmDeleteSave(s);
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
        )
      ) : backups.length === 0 ? (
        <EmptyStateCard
          icon={<ArchiveIcon size={28} />}
          title="暂无备份快照"
          subtitle="在「当前存档」或「Mod 管理」点击一键备份后，带校验元数据的 ZIP 快照将归档在这里。"
        />
      ) : (
        <div className="space-y-3">
          {backups.map((bk) => (
            <div key={bk.fileName} className="md3-card p-3.5 flex items-center justify-between gap-3">
              <div className="min-w-0 flex-1">
                <div className="flex items-center gap-1.5 flex-wrap">
                  <span
                    className="px-2 py-0.5 rounded-md text-[10px] font-semibold"
                    style={{
                      backgroundColor:
                        bk.type === 'mod' ? 'var(--md-tertiary-container)' : 'var(--md-primary-container)',
                      color:
                        bk.type === 'mod' ? 'var(--md-on-tertiary-container)' : 'var(--md-on-primary-container)',
                    }}
                  >
                    {bk.type === 'mod' ? '模组' : '存档'}
                  </span>
                  <span className="text-[13px] font-semibold truncate">{bk.name}</span>
                  {bk.verified && (
                    <span
                      className="px-1.5 py-0.5 rounded-md text-[10px] font-medium"
                      style={{
                        backgroundColor: 'var(--md-secondary-container)',
                        color: 'var(--md-on-secondary-container)',
                      }}
                    >
                      已校验
                    </span>
                  )}
                </div>
                <div
                  className="text-[11px] mt-1 truncate"
                  style={{ color: 'var(--md-on-surface-variant)' }}
                >
                  {(bk.sizeBytes / 1024 / 1024).toFixed(2)} MB
                  {bk.gameVersion ? ` · v${bk.gameVersion}` : ''} · {bk.fileName}
                </div>
              </div>
              <button
                type="button"
                onClick={() => handleRestore(bk)}
                className="md3-btn-tonal px-3.5 py-2 text-xs shrink-0"
              >
                <RestoreIcon size={15} />
                <span>恢复</span>
              </button>
            </div>
          ))}
        </div>
      )}

      <FabButton onClick={handleImport} label="安全导入存档 ZIP" />

      {confirmDeleteSave && (
        <Md3Sheet
          title="确认删除存档"
          subtitle={confirmDeleteSave.farmName || confirmDeleteSave.folderName}
          onClose={() => setConfirmDeleteSave(null)}
        >
          <p className="text-xs leading-relaxed" style={{ color: 'var(--md-on-surface-variant)' }}>
            将永久删除存档目录 <code className="font-mono">{confirmDeleteSave.folderName}</code>。建议先点击「一键备份」保留快照。
          </p>
          <div className="flex justify-end gap-2 pt-2">
            <button type="button" onClick={() => setConfirmDeleteSave(null)} className="md3-btn-text px-4 py-2 text-xs">
              取消
            </button>
            <button
              type="button"
              onClick={handleDeleteSave}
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
