import 'dart:async';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../l10n/l10n.dart';
import '../models/models.dart';
import '../utils/formatters.dart';

const String kQqGroupInviteUrl = 'https://qm.qq.com/q/gxDHxZ8mE8';
const String kAuthorGithubUrl = 'https://github.com/qbhx224/ReSDW-Launcher';
const String kAlipayDonateQrUrl = 'https://qr.alipay.com/fkx16197prisiqogiooyhf9';

const String kCurrentReleaseVersion = '1.0.2';
const String kCurrentReleaseDate = '2027-01-01';

class ReleaseChangelogItem {
  final String? title;
  final String detail;

  const ReleaseChangelogItem({this.title, required this.detail});
}

class ReleaseChangelogEntry {
  final String version;
  final String date;
  final String sectionTitle;
  final List<ReleaseChangelogItem> items;
  final bool isFallback;

  const ReleaseChangelogEntry({
    required this.version,
    required this.date,
    required this.sectionTitle,
    required this.items,
    this.isFallback = false,
  });
}

List<ReleaseChangelogEntry> _releaseChangelogs(AppLocalizations l10n) => [
  ReleaseChangelogEntry(
    version: '1.0.2',
    date: '2027-01-01',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v102DownloadsTitle,
        detail: l10n.v102DownloadsNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v102GuideProgressTitle,
        detail: l10n.v102GuideProgressNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v102SmapiTitle,
        detail: l10n.v102SmapiNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v102PluginsTitle,
        detail: l10n.v102PluginsNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '1.0.1',
    date: '2026-12-27',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v101BrowserTitle,
        detail: l10n.v101BrowserNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101ImportTitle,
        detail: l10n.v101ImportNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101PluginsTitle,
        detail: l10n.v101PluginsNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101PolishTitle,
        detail: l10n.v101PolishNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '1.0.1-beta.4',
    date: '2026-12-26',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v101Beta4BundleTitle,
        detail: l10n.v101Beta4BundleNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101Beta4PluginsTitle,
        detail: l10n.v101Beta4PluginsNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '1.0.1-beta.3',
    date: '2026-12-25',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v101Beta3ImportTitle,
        detail: l10n.v101Beta3ImportNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101Beta3KeysTitle,
        detail: l10n.v101Beta3KeysNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101Beta3FixesTitle,
        detail: l10n.v101Beta3FixesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '1.0.1-beta.2',
    date: '2026-12-23',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v101Beta2LoadingTitle,
        detail: l10n.v101Beta2LoadingNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101Beta2BrowserTitle,
        detail: l10n.v101Beta2BrowserNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101Beta2FixesTitle,
        detail: l10n.v101Beta2FixesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '1.0.1-beta',
    date: '2026-12-21',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v101BetaChannelTitle,
        detail: l10n.v101BetaChannelNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101BetaUiTitle,
        detail: l10n.v101BetaUiNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v101BetaFixesTitle,
        detail: l10n.v101BetaFixesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '1.0.0',
    date: '2026-12-19',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.v100MilestoneTitle,
        detail: l10n.v100MilestoneNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v100OnboardingPrivacyTitle,
        detail: l10n.v100OnboardingPrivacyNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.v100CommunitySupportTitle,
        detail: l10n.v100CommunitySupportNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.9',
    date: '2026-12-18',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.remoteCoopReleaseTitle,
        detail: l10n.remoteCoopReleaseNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.trilingualReleaseTitle,
        detail: l10n.trilingualReleaseNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.bundleExtrasReleaseTitle,
        detail: l10n.bundleExtrasReleaseNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.uiPolishReleaseTitle,
        detail: l10n.uiPolishReleaseNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.beta9UpdatesReleaseTitle,
        detail: l10n.beta9UpdatesReleaseNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.8',
    date: '2026-12-12',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.aiAnalysisTitle,
        detail: l10n.aiAnalysisNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.safeSavesTitle,
        detail: l10n.safeSavesNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.flatArchivesTitle,
        detail: l10n.flatArchivesNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.settingsUpdatesTitle,
        detail: l10n.settingsUpdatesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.7',
    date: '2026-12-09',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.consistentThemeTitle,
        detail: l10n.consistentThemeNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.saveIntegrityTitle,
        detail: l10n.saveIntegrityNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.offlineListTitle,
        detail: l10n.offlineListNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.recommendedUpdatesTitle,
        detail: l10n.recommendedUpdatesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.6',
    date: '2026-12-08',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.translationsTitle,
        detail: l10n.translationsNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.xnbWarningTitle,
        detail: l10n.xnbWarningNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.updateAlertsTitle,
        detail: l10n.updateAlertsNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.screenKeysTitle,
        detail: l10n.screenKeysNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.coreUpdatesTitle,
        detail: l10n.coreUpdatesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.5',
    date: '2026-12-07',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.rarImportTitle,
        detail: l10n.rarImportNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.importProgressTitle,
        detail: l10n.importProgressNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.aliasesTitle,
        detail: l10n.aliasesNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.launcherStabilityTitle,
        detail: l10n.launcherStabilityNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.coreUpdatesTitle,
        detail: l10n.betaFiveUpdates,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.4',
    date: '2026-12-05',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.autoCheckTitle,
        detail: l10n.autoCheckNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.versionAlertsTitle,
        detail: l10n.versionAlertsNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.modLayoutTitle,
        detail: l10n.modLayoutNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.coreUpdatesTitle,
        detail: l10n.betaFourUpdates,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.3',
    date: '2026-12-04',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.onlineChecksTitle,
        detail: l10n.onlineChecksNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.linkedKeysTitle,
        detail: l10n.linkedKeysNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.overlayTitle,
        detail: l10n.overlayNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.mobilePatchesTitle,
        detail: l10n.mobilePatchesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.2',
    date: '2026-12-02',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        title: l10n.smapiProtectionTitle,
        detail: l10n.smapiProtectionNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.profileConflictsTitle,
        detail: l10n.profileConflictsNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.encodingTitle,
        detail: l10n.encodingNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.modNoticesTitle,
        detail: l10n.modNoticesNotes,
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.1',
    date: '2026-12-01',
    sectionTitle: l10n.firstBetaTitle,
    items: [
      ReleaseChangelogItem(
        title: l10n.adaptiveLayoutTitle,
        detail: l10n.adaptiveLayoutNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.gameSetupTitle,
        detail: l10n.gameSetupNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.modsAndProfiles,
        detail: l10n.modProfilesNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.saveCenterTitle,
        detail: l10n.saveCenterNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.virtualKeysTitle,
        detail: l10n.virtualKeysNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.diagnosticReportTitle,
        detail: l10n.diagnosticReportNotes,
      ),
      ReleaseChangelogItem(
        title: l10n.inAppUpdatesTitle,
        detail: l10n.inAppUpdatesNotes,
      ),
    ],
  ),
];

final RegExp _leadingBulletRe = RegExp(r'^[\s•·\-\*]+');

ReleaseChangelogEntry resolveReleaseChangelog({
  required AppLocalizations l10n,
  required String activeVersion,
  int? activeVersionCode,
  OnlineLauncherInfo? onlineInfo,
}) {
  final normalizedVersion = activeVersion.trim().isNotEmpty
      ? activeVersion.trim()
      : kCurrentReleaseVersion;

  ReleaseChangelogEntry? localMatch;
  for (final entry in _releaseChangelogs(l10n)) {
    if (entry.version.toLowerCase() == normalizedVersion.toLowerCase()) {
      localMatch = entry;
      break;
    }
  }

  if (localMatch != null) return localMatch;

  if (onlineInfo != null && onlineInfo.changelog.trim().isNotEmpty) {
    final onlineVer = onlineInfo.version.trim();
    final sameVersion =
        onlineVer.isNotEmpty && onlineVer.toLowerCase() == normalizedVersion.toLowerCase();
    final sameCode =
        activeVersionCode != null && activeVersionCode > 0 && onlineInfo.versionCode == activeVersionCode;
    if (sameVersion || sameCode) {
      final parsedItems = onlineInfo.changelog
          .split(RegExp(r'\r?\n'))
          .map((line) => line.replaceFirst(_leadingBulletRe, '').trim())
          .where((line) => line.isNotEmpty)
          .map((line) => ReleaseChangelogItem(detail: line))
          .toList(growable: false);
      if (parsedItems.isNotEmpty) {
        final date = onlineInfo.publishedAt.trim();
        return ReleaseChangelogEntry(
          version: normalizedVersion,
          date: date,
          sectionTitle: l10n.releaseHighlights,
          items: parsedItems,
        );
      }
    }
  }

  return ReleaseChangelogEntry(
    version: normalizedVersion,
    date: '',
    sectionTitle: l10n.releaseHighlights,
    items: [
      ReleaseChangelogItem(
        detail: l10n.noLocalNotes,
      ),
    ],
    isFallback: true,
  );
}

Future<void> showCurrentChangelogDialog(
  BuildContext context, {
  String? activeVersion,
  int? activeVersionCode,
  OnlineLauncherInfo? onlineInfo,
}) {
  final cs = Theme.of(context).colorScheme;
  final l10n = context.l10n;
  final displayVer = (activeVersion != null && activeVersion.trim().isNotEmpty)
      ? activeVersion.trim()
      : kCurrentReleaseVersion;
  final entry = resolveReleaseChangelog(
    l10n: l10n,
    activeVersion: displayVer,
    activeVersionCode: activeVersionCode,
    onlineInfo: onlineInfo,
  );
  final isBetaVer = displayVer.toLowerCase().contains('beta');
  final metaLabel = isBetaVer
      ? (entry.date.isNotEmpty ? l10n.betaDate(entry.date) : l10n.limitedBeta)
      : (entry.date.isNotEmpty ? l10n.stableDate(entry.date) : l10n.stableRelease);

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.article_outlined, color: cs.primary, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l10n.currentReleaseNotes, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'v${entry.version}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ),
                  Text(
                    metaLabel,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                entry.sectionTitle,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final item in entry.items) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: cs.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: TextStyle(fontSize: 12.5, color: cs.onSurface, height: 1.5),
                            children: [
                              if (item.title != null && item.title!.isNotEmpty)
                                TextSpan(
                                  text: l10n.releaseItemHeading(item.title!),
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              TextSpan(
                                text: item.detail,
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton.tonal(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.ok),
        ),
      ],
    ),
  );
}

Future<void> showLauncherUpdateDialog(
  BuildContext context, {
  required OnlineLauncherInfo info,
  bool allowIgnore = false,
  Future<void> Function(int versionCode)? onIgnoreVersion,
  required void Function(String msg) onToast,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _LauncherUpdateDialog(
      info: info,
      allowIgnore: allowIgnore,
      onIgnoreVersion: onIgnoreVersion,
      onToast: onToast,
    ),
  );
}

class _LauncherUpdateDialog extends StatefulWidget {
  final OnlineLauncherInfo info;
  final bool allowIgnore;
  final Future<void> Function(int versionCode)? onIgnoreVersion;
  final void Function(String msg) onToast;

  const _LauncherUpdateDialog({
    required this.info,
    required this.allowIgnore,
    required this.onIgnoreVersion,
    required this.onToast,
  });

  @override
  State<_LauncherUpdateDialog> createState() => _LauncherUpdateDialogState();
}

class _LauncherUpdateDialogState extends State<_LauncherUpdateDialog> with LocalizedState<_LauncherUpdateDialog> {
  StreamSubscription<NativeEvent>? _sub;
  bool _downloading = false;
  int _percent = 0;
  String _statusText = '';
  String? _errorText;
  bool _needsInstallPermission = false;
  String? _downloadedApkPath;
  String _fallbackUrl = '';

  @override
  void initState() {
    super.initState();
    _fallbackUrl = widget.info.downloadUrl;
    _sub = LauncherApi.instance.events.listen((ev) {
      if (!mounted) return;
      if (ev.name == 'downloadProgress' && ev.payload['targetId'] == 'launcher') {
        setState(() {
          _percent = (ev.payload['percent'] as num?)?.toInt() ?? _percent;
          _statusText = (ev.payload['message'] ?? '').toString();
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _startUpdate() async {
    if (_downloading) return;
    LauncherApi.instance.haptic();
    setState(() {
      _downloading = true;
      _percent = 0;
      _statusText = l10n.connecting;
      _errorText = null;
      _needsInstallPermission = false;
    });
    try {
      final res = await LauncherApi.instance.system.downloadAndInstallLauncherUpdate();
      if (!mounted) return;
      if (res.fallbackUrl.isNotEmpty) {
        _fallbackUrl = res.fallbackUrl;
      }
      if (res.needsPermission) {
        setState(() {
          _downloading = false;
          _needsInstallPermission = true;
          _downloadedApkPath = res.apkPath;
          _statusText = l10n.downloadVerifiedWithSha256;
        });
      } else {
        setState(() => _downloading = false);
        widget.onToast(l10n.systemInstallerOpened);
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = formatRpcError(e, l10n);
      });
    }
  }

  Future<void> _openPermissionSettings() async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openInstallPermissionSettings();
    } catch (e) {
      widget.onToast(l10n.cannotOpenInstallPermissions(formatRpcError(e, l10n)));
    }
  }

  Future<void> _retryInstallDownloaded() async {
    final path = _downloadedApkPath;
    if (path == null || path.isEmpty) {
      await _startUpdate();
      return;
    }
    LauncherApi.instance.haptic();
    try {
      final res = await LauncherApi.instance.system.installDownloadedLauncherApk(path);
      if (!mounted) return;
      if (res.needsPermission) {
        widget.onToast(l10n.installPermissionHint);
      } else {
        widget.onToast(l10n.systemInstallerOpened);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = formatRpcError(e, l10n));
    }
  }

  Future<void> _openInBrowser() async {
    final url = _fallbackUrl.isNotEmpty ? _fallbackUrl : widget.info.downloadUrl;
    if (url.isEmpty) {
      widget.onToast(l10n.noBrowserDownloadAvailable);
      return;
    }
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openUrl(url);
    } catch (e) {
      widget.onToast(l10n.cannotOpenBrowser(formatRpcError(e, l10n)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final info = widget.info;
    final sizeText = formatBytes(info.sizeBytes, showBytes: false, hideZero: true, kbDecimals: 0);
    final metaParts = <String>[
      if (sizeText.isNotEmpty) sizeText,
      if (info.publishedAt.isNotEmpty) info.publishedAt,
    ];

    return PopScope(
      canPop: !_downloading,
      child: AlertDialog(
        title: Row(
          children: [
            Icon(Icons.system_update_rounded, color: cs.primary, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l10n.launcherUpdateAvailable, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        content: SizedBox(
          width: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'v${info.installedVersion.isNotEmpty ? info.installedVersion : kCurrentReleaseVersion} → v${info.version}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ),
                  if (info.version.toLowerCase().contains('beta'))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: cs.tertiaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'BETA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cs.onTertiaryContainer,
                        ),
                      ),
                    ),
                  if (metaParts.isNotEmpty)
                    Text(
                      metaParts.join(' · '),
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      info.changelog.trim().isNotEmpty ? info.changelog.trim() : l10n.defaultReleaseNotes,
                      style: TextStyle(fontSize: 12.5, color: cs.onSurface, height: 1.55),
                    ),
                  ),
                ),
              ),
              if (_downloading) ...[
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: _percent > 0 ? (_percent / 100.0).clamp(0.0, 1.0) : null,
                  borderRadius: BorderRadius.circular(999),
                ),
                const SizedBox(height: 6),
                Text(
                  _statusText.isNotEmpty ? _statusText : l10n.downloadingUpdate,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
              if (_needsInstallPermission) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    l10n.installInstructions,
                    style: TextStyle(fontSize: 12.5, color: cs.onSecondaryContainer, height: 1.5),
                  ),
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: TextStyle(fontSize: 12, color: cs.error, height: 1.45),
                ),
              ],
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: _buildDialogActions(context, cs, info),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogActions(BuildContext context, ColorScheme cs, OnlineLauncherInfo info) {
    if (_downloading) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.tonal(
          onPressed: null,
          child: Text(_percent > 0 ? l10n.downloadProgress(_percent) : l10n.downloading),
        ),
      );
    }

    if (_needsInstallPermission) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _openPermissionSettings,
                  child: Text(l10n.allowInstalls),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _retryInstallDownloaded,
                  child: Text(l10n.continueInstall),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: cs.onSurfaceVariant,
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontSize: 12.5),
            ),
            child: Text(l10n.later),
          ),
        ],
      );
    }

    final showIgnore =
        widget.allowIgnore && widget.onIgnoreVersion != null && info.versionCode > 0;
    final showBrowser = _fallbackUrl.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(widget.allowIgnore ? l10n.later : l10n.close),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _startUpdate,
                child: Text(l10n.updateNow),
              ),
            ),
          ],
        ),
        if (showBrowser || showIgnore) ...[
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              if (showBrowser)
                TextButton.icon(
                  onPressed: _openInBrowser,
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: Text(l10n.browser),
                  style: TextButton.styleFrom(
                    foregroundColor: cs.onSurfaceVariant,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                ),
              if (showBrowser && showIgnore)
                Text('·', style: TextStyle(fontSize: 12.5, color: cs.outline)),
              if (showIgnore)
                TextButton(
                  onPressed: () async {
                    await widget.onIgnoreVersion!(info.versionCode);
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: cs.onSurfaceVariant,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                  child: Text(l10n.skipVersion),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
