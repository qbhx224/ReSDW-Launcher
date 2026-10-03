import React from 'react';

interface IconProps {
  className?: string;
  size?: number;
}

const Base: React.FC<IconProps & { children: React.ReactNode }> = ({
  className = '',
  size = 22,
  children,
}) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    strokeWidth={1.9}
    strokeLinecap="round"
    strokeLinejoin="round"
    className={`shrink-0 ${className}`}
  >
    {children}
  </svg>
);

export const InventoryIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M21 8V21H3V8" />
    <path d="M1 3H23V8H1V3Z" />
    <path d="M10 12H14" />
  </Base>
);

export const FolderIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M3 7a2 2 0 0 1 2-2h4.5l2 2H19a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7z" />
  </Base>
);

export const PlayIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <polygon points="7 5 19 12 7 19 7 5" fill="currentColor" stroke="currentColor" strokeWidth={1.5} />
  </Base>
);

export const DescriptionIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z" />
    <polyline points="14 2 14 8 20 8" />
    <line x1="8" y1="13" x2="16" y2="13" />
    <line x1="8" y1="17" x2="13" y2="17" />
  </Base>
);

export const SettingsIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <circle cx="12" cy="12" r="3" />
    <path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09a1.65 1.65 0 0 0-1-1.51 1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09a1.65 1.65 0 0 0 1.51-1 1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33h.08a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82v.08a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z" />
  </Base>
);

export const CheckCircleIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <circle cx="12" cy="12" r="9" />
    <path d="M8.5 12.2l2.3 2.3 4.7-4.8" />
  </Base>
);

export const ArchiveIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <rect x="3" y="4" width="18" height="4" rx="1" />
    <path d="M5 8v10a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8" />
    <line x1="10" y1="12" x2="14" y2="12" />
  </Base>
);

export const WarningIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M10.3 3.9 1.8 18.4A2 2 0 0 0 3.5 21h17a2 2 0 0 0 1.7-2.6L13.7 3.9a2 2 0 0 0-3.4 0z" />
    <line x1="12" y1="9.5" x2="12" y2="13.5" />
    <circle cx="12" cy="17" r="0.6" fill="currentColor" />
  </Base>
);

export const RefreshIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M21 12a9 9 0 1 1-2.64-6.36" />
    <polyline points="21 3 21 9 15 9" />
  </Base>
);

export const SearchIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <circle cx="11" cy="11" r="7" />
    <line x1="20" y1="20" x2="16.2" y2="16.2" />
  </Base>
);

export const FilterIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <line x1="4" y1="6" x2="20" y2="6" />
    <line x1="7" y1="12" x2="17" y2="12" />
    <line x1="10" y1="18" x2="14" y2="18" />
  </Base>
);

export const AddIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <line x1="12" y1="5" x2="12" y2="19" />
    <line x1="5" y1="12" x2="19" y2="12" />
  </Base>
);

export const CloseIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <line x1="6" y1="6" x2="18" y2="18" />
    <line x1="18" y1="6" x2="6" y2="18" />
  </Base>
);

export const ExpandMoreIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <polyline points="6 9 12 15 18 9" />
  </Base>
);

export const ChevronRightIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <polyline points="9 6 15 12 9 18" />
  </Base>
);

export const ArrowBackIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <line x1="19" y1="12" x2="5" y2="12" />
    <polyline points="12 19 5 12 12 5" />
  </Base>
);

export const DeleteIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <polyline points="3 6 5 6 21 6" />
    <path d="M8 6V4a1 1 0 0 1 1-1h6a1 1 0 0 1 1 1v2" />
    <path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6" />
  </Base>
);

export const TuneIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <line x1="4" y1="6" x2="10" y2="6" />
    <line x1="14" y1="6" x2="20" y2="6" />
    <circle cx="12" cy="6" r="2" />
    <line x1="4" y1="12" x2="14" y2="12" />
    <line x1="18" y1="12" x2="20" y2="12" />
    <circle cx="16" cy="12" r="2" />
    <line x1="4" y1="18" x2="7" y2="18" />
    <line x1="11" y1="18" x2="20" y2="18" />
    <circle cx="9" cy="18" r="2" />
  </Base>
);

export const ExtensionIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M14 3a2 2 0 0 1 2 2v2h3a2 2 0 0 1 2 2v3h-2a2 2 0 1 0 0 4h2v3a2 2 0 0 1-2 2h-3v-2a2 2 0 1 0-4 0v2H5a2 2 0 0 1-2-2v-3h2a2 2 0 1 0 0-4H3V9a2 2 0 0 1 2-2h3V5a2 2 0 0 1 2-2h4z" />
  </Base>
);

export const PaletteIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M12 3a9 9 0 1 0 0 18h1.2a2.2 2.2 0 0 0 1.5-3.8 1.5 1.5 0 0 1 1-2.5H17a4 4 0 0 0 4-4c0-4.4-4-7.7-9-7.7z" />
    <circle cx="7.5" cy="11.5" r="1" fill="currentColor" />
    <circle cx="10.5" cy="7.5" r="1" fill="currentColor" />
    <circle cx="15" cy="8.5" r="1" fill="currentColor" />
  </Base>
);

export const StorageIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <rect x="3" y="4" width="18" height="6" rx="2" />
    <rect x="3" y="14" width="18" height="6" rx="2" />
    <circle cx="7" cy="7" r="0.8" fill="currentColor" />
    <circle cx="7" cy="17" r="0.8" fill="currentColor" />
  </Base>
);

export const InfoIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <circle cx="12" cy="12" r="9" />
    <line x1="12" y1="16" x2="12" y2="11" />
    <circle cx="12" cy="8" r="0.6" fill="currentColor" />
  </Base>
);

export const CopyIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <rect x="9" y="9" width="11" height="11" rx="2" />
    <path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1" />
  </Base>
);

export const UploadIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
    <polyline points="17 8 12 3 7 8" />
    <line x1="12" y1="3" x2="12" y2="15" />
  </Base>
);

export const RestoreIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <path d="M3 12a9 9 0 1 0 3-6.7L3 8" />
    <polyline points="3 3 3 8 8 8" />
    <polyline points="12 7 12 12 15 14" />
  </Base>
);

export const CheckIcon: React.FC<IconProps> = (p) => (
  <Base {...p}>
    <polyline points="5 12.5 9.8 17 19 7.5" />
  </Base>
);
