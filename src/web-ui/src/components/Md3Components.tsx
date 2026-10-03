import React from 'react';
import { hapticTick } from '../bridge/nativeBridge';
import { AddIcon, ArrowBackIcon, CheckIcon, CloseIcon, RefreshIcon, WarningIcon } from './Icons';

export const ScreenHeader: React.FC<{
  title: string;
  subtitle?: string;
  onRefresh?: () => void;
  rightSlot?: React.ReactNode;
}> = ({ title, subtitle, onRefresh, rightSlot }) => (
  <div className="flex items-center justify-between gap-3 py-1">
    <div className="min-w-0 flex-1">
      <h1 className="text-[24px] leading-tight font-bold tracking-tight truncate">{title}</h1>
      {subtitle && (
        <p
          className="text-xs mt-1 truncate"
          style={{ color: 'var(--md-on-surface-variant)' }}
        >
          {subtitle}
        </p>
      )}
    </div>
    {rightSlot}
    {onRefresh && (
      <button
        onClick={() => {
          hapticTick('tick');
          onRefresh();
        }}
        className="md3-icon-btn shrink-0"
        aria-label="刷新"
      >
        <RefreshIcon size={20} />
      </button>
    )}
  </div>
);

export const StatTile: React.FC<{
  icon: React.ReactNode;
  value: string | number;
  label: string;
  tone?: 'primary' | 'tertiary' | 'error' | 'neutral';
  onClick?: () => void;
}> = ({ icon, value, label, tone = 'neutral', onClick }) => {
  const styles: Record<string, { bg: string; fg: string }> = {
    primary: { bg: 'var(--md-primary-container)', fg: 'var(--md-on-primary-container)' },
    tertiary: { bg: 'var(--md-tertiary-container)', fg: 'var(--md-on-tertiary-container)' },
    error: { bg: 'var(--md-error-container)', fg: 'var(--md-on-error-container)' },
    neutral: { bg: 'var(--md-surface-highest)', fg: 'var(--md-on-surface)' },
  };
  const { bg, fg } = styles[tone];
  return (
    <button
      type="button"
      onClick={() => {
        if (onClick) {
          hapticTick('tick');
          onClick();
        }
      }}
      className="w-full text-left rounded-[20px] p-4 transition-transform active:scale-[0.97]"
      style={{ backgroundColor: bg, color: fg }}
    >
      <div className="opacity-90">{icon}</div>
      <div className="mt-3 text-[24px] leading-none font-bold tracking-tight">{value}</div>
      <div className="mt-1.5 text-xs font-medium opacity-75 truncate">{label}</div>
    </button>
  );
};

export const LetterAvatar: React.FC<{
  letter: string;
  size?: number;
  active?: boolean;
  danger?: boolean;
}> = ({ letter, size = 40, active = true, danger = false }) => {
  const bg = danger
    ? 'var(--md-error-container)'
    : active
      ? 'var(--md-primary-container)'
      : 'var(--md-surface-highest)';
  const fg = danger
    ? 'var(--md-on-error-container)'
    : active
      ? 'var(--md-on-primary-container)'
      : 'var(--md-on-surface-variant)';
  return (
    <div
      className="shrink-0 flex items-center justify-center font-bold select-none"
      style={{
        width: size,
        height: size,
        borderRadius: size >= 40 ? 14 : 10,
        backgroundColor: bg,
        color: fg,
        fontSize: Math.round(size * 0.4),
      }}
    >
      {(letter || '?').slice(0, 1).toUpperCase()}
    </div>
  );
};

export const M3Switch: React.FC<{
  checked: boolean;
  onChange: (next: boolean) => void;
  disabled?: boolean;
  ariaLabel?: string;
}> = ({ checked, onChange, disabled = false, ariaLabel }) => (
  <button
    type="button"
    role="switch"
    aria-checked={checked}
    aria-label={ariaLabel}
    disabled={disabled}
    onClick={(e) => {
      e.stopPropagation();
      if (disabled) return;
      hapticTick('tick');
      onChange(!checked);
    }}
    className="relative shrink-0 inline-flex items-center rounded-full transition-colors duration-200 disabled:opacity-45"
    style={{
      width: 52,
      height: 32,
      padding: 4,
      backgroundColor: checked ? 'var(--md-primary)' : 'var(--md-surface-highest)',
      border: checked ? '2px solid var(--md-primary)' : '2px solid var(--md-outline)',
    }}
  >
    <span
      className="rounded-full flex items-center justify-center transition-all duration-200"
      style={{
        width: checked ? 24 : 16,
        height: checked ? 24 : 16,
        transform: checked ? 'translateX(18px)' : 'translateX(2px)',
        backgroundColor: checked ? 'var(--md-on-primary)' : 'var(--md-outline)',
        color: checked ? 'var(--md-primary)' : 'var(--md-surface-highest)',
      }}
    >
      {checked ? <CheckIcon size={14} /> : null}
    </span>
  </button>
);

export const EmptyStateCard: React.FC<{
  icon: React.ReactNode;
  title: string;
  subtitle: string;
  action?: React.ReactNode;
}> = ({ icon, title, subtitle, action }) => (
  <div className="md3-card px-6 py-8 flex flex-col items-center text-center">
    <div
      className="w-16 h-16 rounded-[20px] flex items-center justify-center"
      style={{ backgroundColor: 'var(--md-primary-container)', color: 'var(--md-primary)' }}
    >
      {icon}
    </div>
    <div className="mt-4 text-[15px] font-semibold">{title}</div>
    <p className="mt-1.5 text-xs leading-relaxed max-w-xs" style={{ color: 'var(--md-on-surface-variant)' }}>
      {subtitle}
    </p>
    {action && <div className="mt-4">{action}</div>}
  </div>
);

export const ErrorBanner: React.FC<{
  title: string;
  subtitle?: string;
  actionLabel?: string;
  onAction?: () => void;
}> = ({ title, subtitle, actionLabel, onAction }) => (
  <div
    className="rounded-[16px] px-4 py-3.5 flex items-start gap-3"
    style={{ backgroundColor: 'var(--md-error-container)', color: 'var(--md-on-error-container)' }}
  >
    <WarningIcon size={20} className="mt-0.5" />
    <div className="min-w-0 flex-1">
      <div className="text-[13px] font-semibold">{title}</div>
      {subtitle && <div className="text-xs mt-0.5 opacity-85 line-clamp-2">{subtitle}</div>}
    </div>
    {actionLabel && onAction && (
      <button
        type="button"
        onClick={() => {
          hapticTick('tick');
          onAction();
        }}
        className="text-xs font-semibold px-2.5 py-1 rounded-full shrink-0"
        style={{ backgroundColor: 'color-mix(in srgb, currentColor 12%, transparent)' }}
      >
        {actionLabel}
      </button>
    )}
  </div>
);

export const InfoLine: React.FC<{ label: string; value: string; mono?: boolean }> = ({
  label,
  value,
  mono = false,
}) => (
  <div className="flex items-center justify-between gap-3 py-1.5 text-xs">
    <span style={{ color: 'var(--md-on-surface-variant)' }} className="shrink-0">
      {label}
    </span>
    <span className={`font-medium text-right truncate ${mono ? 'font-mono text-[11px]' : ''}`}>
      {value}
    </span>
  </div>
);

export const SubPageLayout: React.FC<{
  title: string;
  subtitle?: string;
  onBack: () => void;
  rightSlot?: React.ReactNode;
  children: React.ReactNode;
}> = ({ title, subtitle, onBack, rightSlot, children }) => (
  <div className="animate-subpage space-y-4">
    <div
      className="sticky top-0 z-20 -mx-5 px-5 pt-4 pb-3 flex items-center gap-2"
      style={{ backgroundColor: 'var(--md-background)' }}
    >
      <button
        type="button"
        onClick={() => {
          hapticTick('tick');
          onBack();
        }}
        className="md3-icon-btn -ml-2"
        aria-label="返回"
      >
        <ArrowBackIcon size={22} />
      </button>
      <div className="min-w-0 flex-1">
        <h2 className="text-lg font-bold leading-tight truncate">{title}</h2>
        {subtitle && (
          <p className="text-[11px] truncate" style={{ color: 'var(--md-on-surface-variant)' }}>
            {subtitle}
          </p>
        )}
      </div>
      {rightSlot}
    </div>
    {children}
  </div>
);

export const FabButton: React.FC<{
  onClick: () => void;
  label: string;
  icon?: React.ReactNode;
}> = ({ onClick, label, icon }) => (
  <button
    type="button"
    onClick={() => {
      hapticTick('confirm');
      onClick();
    }}
    aria-label={label}
    title={label}
    className="fixed right-5 bottom-[96px] md:bottom-7 z-30 w-14 h-14 rounded-[18px] flex items-center justify-center shadow-lg transition-transform active:scale-95"
    style={{
      backgroundColor: 'var(--md-primary)',
      color: 'var(--md-on-primary)',
    }}
  >
    {icon || <AddIcon size={24} />}
  </button>
);

export const Md3Sheet: React.FC<{
  title: string;
  subtitle?: string;
  onClose: () => void;
  headerRight?: React.ReactNode;
  children: React.ReactNode;
}> = ({ title, subtitle, onClose, headerRight, children }) => (
  <div
    className="fixed inset-0 z-50 flex items-end md:items-center justify-center bg-black/55 backdrop-blur-[2px] p-0 md:p-4"
    onClick={onClose}
  >
    <div
      className="animate-sheet w-full md:max-w-lg rounded-t-[28px] md:rounded-[28px] p-5 max-h-[86vh] flex flex-col gap-3 shadow-2xl"
      style={{ backgroundColor: 'var(--md-surface-low)', color: 'var(--md-on-surface)' }}
      onClick={(e) => e.stopPropagation()}
    >
      <div className="w-9 h-1 rounded-full mx-auto mb-1 md:hidden" style={{ backgroundColor: 'var(--md-outline-variant)' }} />
      <div className="flex items-center justify-between gap-2">
        <div className="min-w-0">
          <div className="font-bold text-base truncate">{title}</div>
          {subtitle && (
            <div className="text-[11px] truncate" style={{ color: 'var(--md-on-surface-variant)' }}>
              {subtitle}
            </div>
          )}
        </div>
        <div className="flex items-center gap-1 shrink-0">
          {headerRight}
          <button type="button" onClick={onClose} className="md3-icon-btn" aria-label="关闭">
            <CloseIcon size={20} />
          </button>
        </div>
      </div>
      {children}
    </div>
  </div>
);
