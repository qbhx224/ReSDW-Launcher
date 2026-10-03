import React, { useRef, useState } from 'react';
import type { NavStyleId } from '../bridge/types';
import { hapticTick } from '../bridge/nativeBridge';

export interface NavItemDef {
  id: string;
  label: string;
  icon: React.ReactNode;
  badge?: number;
}

interface Props {
  items: NavItemDef[];
  activeId: string;
  navStyle: NavStyleId;
  onSelect: (id: string) => void;
}

/**
 * SDWManager-inspired Floating Capsule Bottom Navigation Bar:
 * - Supports both "liquid" (specular liquid-glass capsule with drag-to-switch & spring feedback)
 *   and "classic" (frosted translucent surfaceContainerHigh bar + smooth sliding primaryContainer pill).
 */
export const FloatingBottomBar: React.FC<Props> = ({ items, activeId, navStyle, onSelect }) => {
  const activeIndex = Math.max(0, items.findIndex((i) => i.id === activeId));
  const barRef = useRef<HTMLDivElement | null>(null);
  const [dragPos, setDragPos] = useState<number | null>(null);
  const [pressing, setPressing] = useState(false);

  const count = items.length;
  const visualPos = dragPos ?? activeIndex;
  const isLiquid = navStyle === 'liquid';

  const calcIndexFromClientX = (clientX: number): number => {
    const rect = barRef.current?.getBoundingClientRect();
    if (!rect || rect.width <= 0) return activeIndex;
    const innerWidth = rect.width - 8;
    const x = Math.max(0, Math.min(innerWidth, clientX - rect.left - 4));
    const tabW = innerWidth / count;
    return Math.max(0, Math.min(count - 1, x / tabW - 0.5));
  };

  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!isLiquid) return;
    setPressing(true);
    e.currentTarget.setPointerCapture?.(e.pointerId);
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!pressing || !isLiquid) return;
    setDragPos(calcIndexFromClientX(e.clientX));
  };

  const handlePointerEnd = () => {
    if (!pressing) return;
    setPressing(false);
    if (dragPos !== null) {
      const targetIdx = Math.max(0, Math.min(count - 1, Math.round(dragPos)));
      setDragPos(null);
      if (items[targetIdx] && items[targetIdx].id !== activeId) {
        hapticTick('tick');
        onSelect(items[targetIdx].id);
      }
    }
  };

  const pillWidthPct = 100 / count;

  return (
    <div
      className="md:hidden fixed bottom-0 left-0 right-0 z-40 px-3.5 pb-3 pt-4 pointer-events-none"
      style={{
        background:
          'linear-gradient(to top, var(--md-background) 38%, color-mix(in srgb, var(--md-background) 65%, transparent) 72%, transparent 100%)',
      }}
    >
      <div
        ref={barRef}
        onPointerDown={handlePointerDown}
        onPointerMove={handlePointerMove}
        onPointerUp={handlePointerEnd}
        onPointerCancel={handlePointerEnd}
        className={`pointer-events-auto relative h-[62px] rounded-[26px] p-1 select-none touch-pan-y transition-transform duration-200 ${
          isLiquid ? 'floating-nav-liquid' : 'floating-nav-classic'
        }`}
        style={{
          transform: pressing && isLiquid ? 'scale(1.015)' : 'scale(1)',
        }}
      >
        {/* Sliding Capsule Indicator */}
        <div
          className="absolute top-1 bottom-1 left-1 right-1 pointer-events-none"
        >
          <div
            className={`h-full rounded-[22px] ${
              isLiquid ? 'liquid-capsule-pill' : ''
            }`}
            style={{
              width: `${pillWidthPct}%`,
              backgroundColor: isLiquid ? undefined : 'var(--md-primary-container)',
              transform: `translateX(${visualPos * 100}%) scale(${pressing && isLiquid ? 1.05 : 1})`,
              transition:
                dragPos !== null
                  ? 'transform 45ms linear'
                  : 'transform 260ms cubic-bezier(0.2, 0.9, 0.2, 1)',
            }}
          />
        </div>

        {/* Tab Buttons */}
        <div className="relative z-10 grid h-full" style={{ gridTemplateColumns: `repeat(${count}, minmax(0, 1fr))` }}>
          {items.map((item, idx) => {
            const selected = Math.round(visualPos) === idx;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => {
                  if (item.id !== activeId) {
                    hapticTick('tick');
                    onSelect(item.id);
                  }
                }}
                className="relative flex flex-col items-center justify-center gap-0.5 rounded-[22px] transition-colors duration-200"
                style={{
                  color: selected ? 'var(--md-primary)' : 'var(--md-on-surface-variant)',
                }}
              >
                <div
                  className="relative transition-transform duration-200"
                  style={{ transform: selected && pressing ? 'scale(1.12)' : 'scale(1)' }}
                >
                  {item.icon}
                  {item.badge != null && item.badge > 0 && (
                    <span
                      className="absolute -top-1 -right-2 min-w-[15px] h-[15px] px-1 rounded-full text-[9px] font-bold flex items-center justify-center"
                      style={{
                        backgroundColor: 'var(--md-error)',
                        color: 'var(--md-on-error)',
                      }}
                    >
                      {item.badge > 99 ? '99+' : item.badge}
                    </span>
                  )}
                </div>
                <span className={`text-[11px] leading-tight truncate ${selected ? 'font-semibold' : 'font-medium'}`}>
                  {item.label}
                </span>
              </button>
            );
          })}
        </div>
      </div>
    </div>
  );
};
