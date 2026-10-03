import type { DarkModeId, Md3ColorScheme, SystemThemePayload, ThemeId } from '../bridge/types';

// Exact Material Design 3 palettes ported verbatim from SDWManager/Theme.kt

export const SageLightColors: Md3ColorScheme = {
  primary: '#477A5B',
  onPrimary: '#FFFFFF',
  primaryContainer: '#C9E9CF',
  onPrimaryContainer: '#102D1B',
  secondary: '#886A35',
  onSecondary: '#FFFFFF',
  secondaryContainer: '#F5DFAC',
  onSecondaryContainer: '#2A1C04',
  tertiary: '#7F5A67',
  onTertiary: '#FFFFFF',
  tertiaryContainer: '#F6D8E4',
  onTertiaryContainer: '#2B161F',
  error: '#BA1A1A',
  onError: '#FFFFFF',
  errorContainer: '#FFDAD6',
  onErrorContainer: '#410002',
  background: '#F7F4EC',
  onBackground: '#1B1C18',
  surface: '#F7F4EC',
  onSurface: '#1B1C18',
  surfaceVariant: '#E5E4D9',
  onSurfaceVariant: '#45483F',
  outline: '#75786D',
  outlineVariant: '#C5C8BC',
  surfaceContainerLowest: '#FFFFFF',
  surfaceContainerLow: '#F1EEE6',
  surfaceContainer: '#EBE8E1',
  surfaceContainerHigh: '#E5E3DB',
  surfaceContainerHighest: '#DFDDD5',
};

export const SageDarkColors: Md3ColorScheme = {
  primary: '#A5D3AA',
  onPrimary: '#12391F',
  primaryContainer: '#2D5E3D',
  onPrimaryContainer: '#C9E9CF',
  secondary: '#E3C27D',
  onSecondary: '#3F2D08',
  secondaryContainer: '#5A461B',
  onSecondaryContainer: '#F5DFAC',
  tertiary: '#EABAC9',
  onTertiary: '#442A35',
  tertiaryContainer: '#613F4C',
  onTertiaryContainer: '#F6D8E4',
  error: '#FFB4AB',
  onError: '#690005',
  errorContainer: '#93000A',
  onErrorContainer: '#FFDAD6',
  background: '#121411',
  onBackground: '#E3E3DB',
  surface: '#121411',
  onSurface: '#E3E3DB',
  surfaceVariant: '#45483F',
  onSurfaceVariant: '#C5C8BC',
  outline: '#8F9287',
  outlineVariant: '#45483F',
  surfaceContainerLowest: '#0D0F0C',
  surfaceContainerLow: '#1A1C19',
  surfaceContainer: '#1E201D',
  surfaceContainerHigh: '#282B27',
  surfaceContainerHighest: '#333632',
};

export const BayLightColors: Md3ColorScheme = {
  primary: '#2E6FA8',
  onPrimary: '#FFFFFF',
  primaryContainer: '#CDE5FF',
  onPrimaryContainer: '#001E33',
  secondary: '#52606F',
  onSecondary: '#FFFFFF',
  secondaryContainer: '#D5E4F6',
  onSecondaryContainer: '#0F1D2A',
  tertiary: '#67597B',
  onTertiary: '#FFFFFF',
  tertiaryContainer: '#EEDDFF',
  onTertiaryContainer: '#231635',
  error: '#BA1A1A',
  onError: '#FFFFFF',
  errorContainer: '#FFDAD6',
  onErrorContainer: '#410002',
  background: '#F5FAFF',
  onBackground: '#171C21',
  surface: '#F5FAFF',
  onSurface: '#171C21',
  surfaceVariant: '#DDE3EA',
  onSurfaceVariant: '#41484E',
  outline: '#71787E',
  outlineVariant: '#C1C7CE',
  surfaceContainerLowest: '#FFFFFF',
  surfaceContainerLow: '#EFF4FA',
  surfaceContainer: '#E9EEF4',
  surfaceContainerHigh: '#E3E9EF',
  surfaceContainerHighest: '#DDE3E9',
};

export const BayDarkColors: Md3ColorScheme = {
  primary: '#94CCFF',
  onPrimary: '#003352',
  primaryContainer: '#004A75',
  onPrimaryContainer: '#CDE5FF',
  secondary: '#B9C8DA',
  onSecondary: '#243140',
  secondaryContainer: '#3A4858',
  onSecondaryContainer: '#D5E4F6',
  tertiary: '#D1C0E6',
  onTertiary: '#392B4B',
  tertiaryContainer: '#504162',
  onTertiaryContainer: '#EEDDFF',
  error: '#FFB4AB',
  onError: '#690005',
  errorContainer: '#93000A',
  onErrorContainer: '#FFDAD6',
  background: '#101418',
  onBackground: '#DFE2E8',
  surface: '#101418',
  onSurface: '#DFE2E8',
  surfaceVariant: '#41484E',
  onSurfaceVariant: '#C1C7CE',
  outline: '#8B9298',
  outlineVariant: '#41484E',
  surfaceContainerLowest: '#0B0F13',
  surfaceContainerLow: '#181C21',
  surfaceContainer: '#1C2025',
  surfaceContainerHigh: '#262B30',
  surfaceContainerHighest: '#31353B',
};

export const LavaLightColors: Md3ColorScheme = {
  primary: '#C44A2B',
  onPrimary: '#FFFFFF',
  primaryContainer: '#FFDBD1',
  onPrimaryContainer: '#390B00',
  secondary: '#77574D',
  onSecondary: '#FFFFFF',
  secondaryContainer: '#FFDBD1',
  onSecondaryContainer: '#2C150E',
  tertiary: '#6B5E2F',
  onTertiary: '#FFFFFF',
  tertiaryContainer: '#F5E2A8',
  onTertiaryContainer: '#221B00',
  error: '#BA1A1A',
  onError: '#FFFFFF',
  errorContainer: '#FFDAD6',
  onErrorContainer: '#410002',
  background: '#FFF8F6',
  onBackground: '#231916',
  surface: '#FFF8F6',
  onSurface: '#231916',
  surfaceVariant: '#F5DED7',
  onSurfaceVariant: '#53433E',
  outline: '#85736C',
  outlineVariant: '#D8C2BA',
  surfaceContainerLowest: '#FFFFFF',
  surfaceContainerLow: '#FFF1EC',
  surfaceContainer: '#F9EBE6',
  surfaceContainerHigh: '#F3E5E0',
  surfaceContainerHighest: '#EDDFDA',
};

export const LavaDarkColors: Md3ColorScheme = {
  primary: '#FFB59E',
  onPrimary: '#561E0A',
  primaryContainer: '#7C3218',
  onPrimaryContainer: '#FFDBD1',
  secondary: '#E7BDB0',
  onSecondary: '#442A21',
  secondaryContainer: '#5D4036',
  onSecondaryContainer: '#FFDBD1',
  tertiary: '#D8C68D',
  onTertiary: '#393005',
  tertiaryContainer: '#50451A',
  onTertiaryContainer: '#F5E2A8',
  error: '#FFB4AB',
  onError: '#690005',
  errorContainer: '#93000A',
  onErrorContainer: '#FFDAD6',
  background: '#1D110C',
  onBackground: '#F1DFD9',
  surface: '#1D110C',
  onSurface: '#F1DFD9',
  surfaceVariant: '#53433E',
  onSurfaceVariant: '#D8C2BA',
  outline: '#A08C84',
  outlineVariant: '#53433E',
  surfaceContainerLowest: '#170C07',
  surfaceContainerLow: '#261813',
  surfaceContainer: '#2B1C17',
  surfaceContainerHigh: '#362620',
  surfaceContainerHighest: '#41312B',
};

export function resolveMd3Scheme(
  theme: ThemeId,
  darkMode: DarkModeId,
  sys: SystemThemePayload | null
): { scheme: Md3ColorScheme; isDark: boolean } {
  const normalizedTheme: ThemeId = theme === 'bay' || theme === 'lava' ? theme : 'md3';
  const systemDark = sys?.systemDark ?? window.matchMedia?.('(prefers-color-scheme: dark)').matches ?? false;
  const isDark = darkMode === 'dark' ? true : darkMode === 'light' ? false : systemDark;

  if (normalizedTheme === 'md3' && sys?.supported) {
    const dyn = isDark ? sys.dark : sys.light;
    if (dyn && dyn.primary && dyn.background) {
      return { scheme: dyn, isDark };
    }
  }

  if (normalizedTheme === 'bay') {
    return { scheme: isDark ? BayDarkColors : BayLightColors, isDark };
  }
  if (normalizedTheme === 'lava') {
    return { scheme: isDark ? LavaDarkColors : LavaLightColors, isDark };
  }
  return { scheme: isDark ? SageDarkColors : SageLightColors, isDark };
}

export function applyMd3ThemeToDom(scheme: Md3ColorScheme, isDark: boolean): void {
  const root = document.documentElement;
  root.dataset.mode = isDark ? 'dark' : 'light';
  const map: Record<keyof Md3ColorScheme, string> = {
    primary: '--md-primary',
    onPrimary: '--md-on-primary',
    primaryContainer: '--md-primary-container',
    onPrimaryContainer: '--md-on-primary-container',
    secondary: '--md-secondary',
    onSecondary: '--md-on-secondary',
    secondaryContainer: '--md-secondary-container',
    onSecondaryContainer: '--md-on-secondary-container',
    tertiary: '--md-tertiary',
    onTertiary: '--md-on-tertiary',
    tertiaryContainer: '--md-tertiary-container',
    onTertiaryContainer: '--md-on-tertiary-container',
    error: '--md-error',
    onError: '--md-on-error',
    errorContainer: '--md-error-container',
    onErrorContainer: '--md-on-error-container',
    background: '--md-background',
    onBackground: '--md-on-background',
    surface: '--md-surface',
    onSurface: '--md-on-surface',
    surfaceVariant: '--md-surface-variant',
    onSurfaceVariant: '--md-on-surface-variant',
    outline: '--md-outline',
    outlineVariant: '--md-outline-variant',
    surfaceContainerLowest: '--md-surface-lowest',
    surfaceContainerLow: '--md-surface-low',
    surfaceContainer: '--md-surface-container',
    surfaceContainerHigh: '--md-surface-high',
    surfaceContainerHighest: '--md-surface-highest',
  };
  (Object.keys(map) as (keyof Md3ColorScheme)[]).forEach((k) => {
    root.style.setProperty(map[k], scheme[k]);
  });
}
