// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get invalidModUpdates => 'Invalid mod update response';

  @override
  String get invalidLaunchCheck => 'Invalid launch compatibility response';

  @override
  String get patchNotConfirmed =>
      'Compatibility Plugins did not confirm the change';

  @override
  String get toggleMods => 'Toggle mods';

  @override
  String get deleteMods => 'Delete mods';

  @override
  String get translationNotConfirmed =>
      'Translation failed. The service did not confirm the change.';

  @override
  String get backupMods => 'Back up mods';

  @override
  String get missingBackupPath =>
      'The mod backup response has no valid backupPath';

  @override
  String get invalidModFolder => 'Invalid mod folder response';

  @override
  String get invalidConfig => 'Invalid configuration response';

  @override
  String get missingConfigFields =>
      'Missing configuration fields or normalized text';

  @override
  String get aliasNotSaved => 'Could not save mod alias';

  @override
  String get restoreBackup => 'Restore backup';

  @override
  String get invalidAiDiagnosis => 'Invalid AI diagnosis';

  @override
  String get invalidUpdateResponse => 'Invalid launcher update response';

  @override
  String get invalidInstallerResponse => 'Invalid installer response';

  @override
  String rpcNotConfirmed(Object action) {
    return '$action failed. The service did not confirm the change.';
  }

  @override
  String rpcInvalidCount(Object action, Object field) {
    return 'Invalid response for $action. $field must be a non-negative integer.';
  }

  @override
  String get missingLauncherStatus => 'No launcher status received';

  @override
  String refreshFailed(Object error) {
    return 'Could not refresh status. $error';
  }

  @override
  String launcherSkipped(Object version) {
    return 'Skipped v$version. You can still update from About.';
  }

  @override
  String launchFailed(Object error) {
    return 'Launch failed. $error';
  }

  @override
  String get legacyXnbModsUnsupported => 'Legacy XNB mods unsupported';

  @override
  String get legacyXnbDetail =>
      'Installation blocked. This archive replaces game files.\n\nSince Stardew Valley 1.4, Content Patcher (CP) packs have replaced direct .xnb edits. Legacy XNB files do not work in the SMAPI mods folder and can cause conflicts or crashes.\n\nUse a CP version with a manifest.json file.';

  @override
  String blockedFiles(Object count) {
    return 'Blocked files ($count)';
  }

  @override
  String totalFiles(Object count) {
    return '…$count files in total';
  }

  @override
  String get gotIt => 'Got it';

  @override
  String get translationPack => 'Translation pack';

  @override
  String appliedTranslationTo(Object targetName) {
    return 'Applied translation to “$targetName”';
  }

  @override
  String couldNotApplyTranslation(Object error) {
    return 'Could not apply translation. $error';
  }

  @override
  String get importedProfile => 'Imported profile';

  @override
  String missingProfileMods(Object profileName, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return '“$profileName” is missing $count $_temp0';
  }

  @override
  String installMissingMods(Object matchedCount) {
    return 'Already installed: $matchedCount. Install the mods below or ask the sender to include them in the profile.';
  }

  @override
  String missingModList(Object profileName, Object lines) {
    return 'Missing mods for “$profileName”\n$lines';
  }

  @override
  String get missingModsCopied => 'Missing mods copied';

  @override
  String get copyList => 'Copy list';

  @override
  String get ok => 'OK';

  @override
  String saveSettingsFailed(Object error) {
    return 'Could not save settings. $error';
  }

  @override
  String get preparingToLaunch => 'Preparing to launch…';

  @override
  String get modsMayCrashTheGame => 'Mods may crash the game';

  @override
  String get cancel => 'Cancel';

  @override
  String get launchAnyway => 'Launch anyway';

  @override
  String get disableAndPlay => 'Disable and play';

  @override
  String get modFolderNoLongerExists => 'Mod folder no longer exists';

  @override
  String couldNotOpenMod(Object error) {
    return 'Could not open mod. $error';
  }

  @override
  String get pressBackAgainToExit => 'Press Back again to exit';

  @override
  String get couldNotLoadGameStatus => 'Could not load game status';

  @override
  String get retryStatusHint => 'Check storage permissions or try again';

  @override
  String get retry => 'Retry';

  @override
  String get chooseAModToTranslate => 'Choose a mod to translate';

  @override
  String chooseTranslationTarget(Object sourceName, int fileCount) {
    String _temp0 = intl.Intl.pluralLogic(
      fileCount,
      locale: localeName,
      other: 'files',
      one: 'file',
    );
    return 'Choose a mod for “$sourceName” ($fileCount $_temp0)';
  }

  @override
  String get installedModSearchHint => 'Search installed mods by name or ID…';

  @override
  String get noMatchingInstalledMods => 'No matching installed mods';

  @override
  String importingFile(Object batchPrefix, Object fileName) {
    return 'Importing$batchPrefix: $fileName';
  }

  @override
  String importingArchive(Object batchPrefix) {
    return 'Importing archive$batchPrefix';
  }

  @override
  String get processingArchive => 'Processing archive…';

  @override
  String get largeArchiveHint =>
      'Large archives take time to extract. Keep the launcher open.';

  @override
  String get navMods => 'Mods';

  @override
  String get saves => 'Saves';

  @override
  String get play => 'Play';

  @override
  String get settings => 'Settings';

  @override
  String get game32BitTitle => '32-bit game installed';

  @override
  String get missing64BitGamePackage => 'Missing 64-bit game package';

  @override
  String get missingGameAssets => 'Missing game assets';

  @override
  String get deviceLacks64BitSupport => 'Device lacks 64-bit support';

  @override
  String get cannotReadGamePackage => 'Cannot read game package';

  @override
  String get unsupportedGameVersion => 'Unsupported game version';

  @override
  String game32BitDetail(Object verText) {
    return 'Version$verText is 32-bit (armeabi-v7a). Install the full 64-bit (arm64-v8a) package.';
  }

  @override
  String gameMissingArmDetail(Object verText) {
    return 'Version$verText lacks the 64-bit (arm64-v8a) split. Use a split installer for the entire APKS or XAPK.';
  }

  @override
  String gameMissingContentDetail(Object verText) {
    return 'Version$verText lacks the Content split. Reinstall the full game.';
  }

  @override
  String get device32BitDetail =>
      'SMAPI requires a 64-bit (arm64-v8a) Android device.';

  @override
  String gameUnreadableDetail(Object verText) {
    return 'Cannot read the splits for version$verText. Reinstall the game and refresh.';
  }

  @override
  String gameVersionDetail(Object gameVersion, Object minVer) {
    return 'Version $gameVersion detected. Update to $minVer or later.';
  }

  @override
  String game32BitBadge(Object gameVersion) {
    return 'v$gameVersion · 32-bit only';
  }

  @override
  String gameMissingArmBadge(Object gameVersion) {
    return 'v$gameVersion · Missing 64-bit split';
  }

  @override
  String gameMissingContentBadge(Object gameVersion) {
    return 'v$gameVersion · Missing assets';
  }

  @override
  String get game32BitDevice => '32-bit device';

  @override
  String gameUnreadableBadge(Object gameVersion) {
    return 'v$gameVersion · Unreadable';
  }

  @override
  String gameUpdateBadge(Object gameVersion) {
    return 'v$gameVersion · Update needed';
  }

  @override
  String get morning => 'Morning';

  @override
  String get afternoon => 'Afternoon';

  @override
  String get evening => 'Evening';

  @override
  String get lateNight => 'Late night';

  @override
  String invalidFieldNumber(Object key) {
    return 'Enter a number for “$key”';
  }

  @override
  String get noEditableFields => 'No editable top-level fields. Use code view.';

  @override
  String get configurationCannotBeEmpty => 'Configuration cannot be empty';

  @override
  String saveFailed(Object message) {
    return 'Could not save. $message';
  }

  @override
  String get modSettingsSafeSave => 'Mod settings · Safe save';

  @override
  String get codeView => 'Code view';

  @override
  String get formView => 'Form view';

  @override
  String get enterAValidNumber => 'Enter a valid number';

  @override
  String get working => 'Working…';

  @override
  String get saveConfig => 'Save settings';

  @override
  String get manageMods => 'Manage Mods';

  @override
  String get switchModProfile => 'Switch mod profile';

  @override
  String get importModArchives => 'Import mod archives';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(Object inMinutes) {
    return '$inMinutes min ago';
  }

  @override
  String hoursAgo(Object inHours) {
    return '$inHours hr ago';
  }

  @override
  String monthDay(Object month, Object day) {
    return '$month/$day';
  }

  @override
  String modUpdateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mod updates',
      one: 'mod update',
    );
    return '$count $_temp0';
  }

  @override
  String lastChecked(Object lastChecked) {
    return 'Last checked $lastChecked';
  }

  @override
  String get ignore => 'Ignore';

  @override
  String get website => 'Website';

  @override
  String newModVersion(Object latestVersion, Object source) {
    return 'New v$latestVersion · $source';
  }

  @override
  String modVersionAvailable(Object latestVersion, Object source) {
    return 'v$latestVersion available · $source';
  }

  @override
  String get download => 'Download';

  @override
  String untestedUpdateWarning(Object maxVersion) {
    return 'Untested version. Back up first. Last tested: v$maxVersion.';
  }

  @override
  String get editModAlias => 'Edit mod alias';

  @override
  String originalName(Object originalName) {
    return 'Original name: $originalName';
  }

  @override
  String get customAlias => 'Custom alias';

  @override
  String get leaveBlankToReset => 'Leave blank to reset';

  @override
  String get restoreDefault => 'Restore default';

  @override
  String get save => 'Save';

  @override
  String get contentPack => 'Content pack';

  @override
  String frameworkPack(Object tag) {
    return '$tag pack';
  }

  @override
  String get modUpdateAlerts => 'Mod update alerts';

  @override
  String get skipTheseUpdates => 'Skip these updates';

  @override
  String skipVersionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'updates',
      one: 'update',
    );
    return 'Skip $count $_temp0. Notify me when newer versions arrive.';
  }

  @override
  String get muteTheseMods => 'Mute these mods';

  @override
  String muteModsDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'installed mods',
      one: 'installed mod',
    );
    return 'Applies to $count $_temp0. New or reinstalled mods still get alerts.';
  }

  @override
  String get muteModUpdates => 'Mute mod updates';

  @override
  String get skipThisVersion => 'Skip this version';

  @override
  String skipVersionDetail(Object latestVersion) {
    return 'Skip v$latestVersion and notify me of newer versions';
  }

  @override
  String get muteUpdates => 'Mute updates';

  @override
  String get stopUpdateAlertsForThisMod => 'Stop update alerts for this mod';

  @override
  String couldNotSaveAlerts(Object error) {
    return 'Could not save alerts. $error';
  }

  @override
  String couldNotOpenDownloadPage(Object error) {
    return 'Could not open download page. $error';
  }

  @override
  String get modNoLongerListed => 'Mod no longer listed';

  @override
  String get cannotLocateModTryAgain => 'Cannot locate mod. Try again.';

  @override
  String get selectionAlreadyEnabled => 'All selected mods are already enabled';

  @override
  String get selectionAlreadyDisabled =>
      'All selected mods are already disabled';

  @override
  String modsEnabled(int changed) {
    String _temp0 = intl.Intl.pluralLogic(
      changed,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Enabled $changed $_temp0';
  }

  @override
  String modsDisabled(int changed) {
    String _temp0 = intl.Intl.pluralLogic(
      changed,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Disabled $changed $_temp0';
  }

  @override
  String batchActionFailed(Object error) {
    return 'Batch action failed. $error';
  }

  @override
  String modsBackedUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Backed up $count $_temp0. Restore or share from Settings → Backups.';
  }

  @override
  String batchBackupFailed(Object error) {
    return 'Batch backup failed. $error';
  }

  @override
  String get confirmDeleteMods => 'Delete mods?';

  @override
  String deleteModsDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'selected mods',
      one: 'selected mod',
    );
    return 'Permanently delete $count $_temp0? This cannot be undone.';
  }

  @override
  String deleteCount(Object count) {
    return 'Delete ($count)';
  }

  @override
  String modsDeleted(int deleted) {
    String _temp0 = intl.Intl.pluralLogic(
      deleted,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Deleted $deleted $_temp0';
  }

  @override
  String batchDeletionFailed(Object error) {
    return 'Batch deletion failed. $error';
  }

  @override
  String actionFailed(Object error) {
    return 'Action failed. $error';
  }

  @override
  String dependencyEnabled(Object uniqueId) {
    return 'Enabled dependency: $uniqueId';
  }

  @override
  String dependencyMissing(Object uniqueId) {
    return 'Missing dependency: $uniqueId';
  }

  @override
  String couldNotEnable(Object error) {
    return 'Could not enable. $error';
  }

  @override
  String get defaultNameRestored => 'Default name restored';

  @override
  String aliasSetTo(Object saved) {
    return 'Alias set to “$saved”';
  }

  @override
  String couldNotSaveAlias(Object error) {
    return 'Could not save alias. $error';
  }

  @override
  String get backupComplete => 'Backup complete. See Settings → Backups.';

  @override
  String backupFailed(Object error) {
    return 'Backup failed. $error';
  }

  @override
  String deleteModDetail(Object displayName) {
    return 'Permanently delete “$displayName”? This cannot be undone.';
  }

  @override
  String get delete => 'Delete';

  @override
  String modDeleted(Object displayName) {
    return 'Deleted $displayName';
  }

  @override
  String couldNotDelete(Object error) {
    return 'Could not delete. $error';
  }

  @override
  String savedSettingsFor(Object name) {
    return 'Saved settings for $name';
  }

  @override
  String couldNotLoadSettings(Object error) {
    return 'Could not load settings. $error';
  }

  @override
  String get recent => 'Recent';

  @override
  String get name => 'Name';

  @override
  String get issues => 'Issues';

  @override
  String get update => 'Update';

  @override
  String get sort => 'Sort';

  @override
  String get defaultOrder => 'Default order';

  @override
  String get sortDefaultHint => 'Broken mods first, then enabled mods';

  @override
  String get updatesFirst => 'Updates first';

  @override
  String get sortUpdatesHint => 'Show mods with updates first';

  @override
  String get recentlyInstalled => 'Recently installed';

  @override
  String get sortRecentHint => 'Show new and updated mods first';

  @override
  String get sortByName => 'Sort by name';

  @override
  String get sortNameHint => 'Order mods from A to Z';

  @override
  String get issuesFirst => 'Issues first';

  @override
  String get sortIssuesHint =>
      'Prioritize conflicts, broken mods, missing dependencies and duplicates';

  @override
  String get sortMods => 'Sort mods';

  @override
  String get noModsInstalled => 'No mods installed';

  @override
  String get noMatchingMods => 'No matching mods';

  @override
  String get modImportHint =>
      'Tap + to import one or more .zip, .7z or .rar files. The launcher detects archive types and checks dependencies.';

  @override
  String get noModsHint => 'Clear your search or change filters.';

  @override
  String get exitSelection => 'Exit selection';

  @override
  String selectedCount(Object count) {
    return '$count selected';
  }

  @override
  String get clearAll => 'Clear all';

  @override
  String get selectAll => 'Select all';

  @override
  String get temporaryChanges => 'Custom';

  @override
  String get defaultProfile => 'Default profile';

  @override
  String couldNotOpenPicker(Object error) {
    return 'Could not open picker. $error';
  }

  @override
  String get modSearchHint => 'Search mods or authors';

  @override
  String get filters => 'Filters';

  @override
  String allCount(Object all) {
    return 'All $all';
  }

  @override
  String updateCount(Object updatable) {
    return 'Updates $updatable';
  }

  @override
  String enabledCount(Object enabled) {
    return 'On $enabled';
  }

  @override
  String disabledCount(Object disabled) {
    return 'Off $disabled';
  }

  @override
  String issuesCount(Object issues) {
    return 'Issues $issues';
  }

  @override
  String configurableCount(Object configurableCount) {
    return 'Configurable $configurableCount';
  }

  @override
  String packCount(Object contentPackCount) {
    return 'Packs $contentPackCount';
  }

  @override
  String get reset => 'Reset';

  @override
  String incompatibleCount(Object count) {
    return '$count incompatible';
  }

  @override
  String requiringCompatibilityPatches(Object count) {
    return '$count requiring Compatibility Plugins';
  }

  @override
  String requiringNewerSmapi(Object count) {
    return '$count requiring newer SMAPI';
  }

  @override
  String needingReview(Object count) {
    return '$count needing review';
  }

  @override
  String compatSummary(Object summary) {
    return 'Found $summary';
  }

  @override
  String get showAll => 'Show all';

  @override
  String get compatibilityOnly => 'Compatibility only';

  @override
  String get crashRisk => 'Crash risk';

  @override
  String get incompatible => 'Incompatible';

  @override
  String get untested => 'Untested';

  @override
  String get caution => 'Caution';

  @override
  String get updateSmapi => 'Update SMAPI';

  @override
  String get patchOff => 'Plugin off';

  @override
  String get missingPatch => 'Missing plugin';

  @override
  String get testedAndCompatible => 'Tested and compatible';

  @override
  String get newVersionNotYetTested => 'New version not yet tested';

  @override
  String get mobileCompatibility => 'Mobile compatibility';

  @override
  String requiredSmapiVersion(Object minSmapiVersion) {
    return 'Requires SMAPI $minSmapiVersion or later. Update on the SMAPI tab.';
  }

  @override
  String rollbackHint(Object maxVersion) {
    return 'Newer than the last tested version (v$maxVersion). Roll back if you encounter issues.';
  }

  @override
  String disabled(Object name) {
    return 'Disabled “$name”';
  }

  @override
  String get disableMod => 'Disable mod';

  @override
  String patchApplied(Object action, Object name) {
    return '$action plugin “$name”';
  }

  @override
  String patchAction(Object action, Object name) {
    return '$action: $name';
  }

  @override
  String get applyingCompatibilityChanges => 'Applying compatibility changes';

  @override
  String get enable => 'Enable';

  @override
  String get disable => 'Disable';

  @override
  String get backUp => 'Back up';

  @override
  String get broken => 'Broken';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get dependencyRequired => 'Missing dependency';

  @override
  String skippedV(Object version) {
    return 'Skipped v$version';
  }

  @override
  String get updateAlertsMuted => 'Update alerts muted';

  @override
  String get resumeAlerts => 'Resume alerts';

  @override
  String get originalNameLabel => 'Original name';

  @override
  String get modId => 'Mod ID';

  @override
  String copiedNexusId(Object nexusId) {
    return 'Copied Nexus ID: $nexusId';
  }

  @override
  String get nexusId => 'Nexus ID';

  @override
  String cause(Object brokenReason) {
    return 'Cause: $brokenReason';
  }

  @override
  String missingDependencies(Object dependencies) {
    return 'Missing dependencies: $dependencies';
  }

  @override
  String enableDependency(Object dep) {
    return 'Enable $dep';
  }

  @override
  String get alias => 'Alias';

  @override
  String get configure => 'Configure';

  @override
  String importOverlayTitle(String name) {
    return 'Import resources into \"$name\"';
  }

  @override
  String get importOverlayHint =>
      'Supports image translations, HD portraits, or overlay files (.zip / .7z / .rar / .png / .json). Matching files are overwritten and preserved across mod upgrades.';

  @override
  String get importOverlayTargetDir => 'Target folder inside mod';

  @override
  String get importOverlayModRoot => 'Mod root (keep paths inside archive)';

  @override
  String get importOverlayPickFiles => 'Pick files to overlay';

  @override
  String get launcherTagline => 'Stardew Valley mod launcher for Android';

  @override
  String get modsAndProfiles => 'Mods and profiles';

  @override
  String get onboardingModsDetail =>
      'Import archives, edit settings visually and switch mod sets with profiles.';

  @override
  String get smapiAndCompatibilityPatches => 'SMAPI and Compatibility Plugins';

  @override
  String get onboardingSmapiDetail =>
      'Choose download sources, manage versions, install Android plugins and diagnose log errors.';

  @override
  String get savesAndBackups => 'Saves and backups';

  @override
  String get onboardingSavesDetail =>
      'Back up, restore, share or transfer mods and saves.';

  @override
  String get privacyAndUsage => 'Privacy and usage';

  @override
  String get privacyIntro => 'Learn how the launcher handles your data.';

  @override
  String get filesTheLauncherReads => 'Files the launcher reads';

  @override
  String get privacyMods =>
      'Installed mods, their settings and whether they are enabled';

  @override
  String get privacySaves =>
      'Local save details (farm name, season, date and gold) and backup files';

  @override
  String get privacyLogs =>
      'Game logs and the last crash report for troubleshooting';

  @override
  String get privacyPreferences =>
      'Preferences such as theme, display mode and performance settings';

  @override
  String get whatWeNeverCollect => 'What we never collect';

  @override
  String get privacyIdentity =>
      'Personal information, passwords or contact details';

  @override
  String get privacyDevice =>
      'Device IDs, location, usage statistics or ad data';

  @override
  String get storageAndNetworkAccess => 'Storage and network access';

  @override
  String get privacyStorage =>
      'Mods, saves, preferences, and your own AI API key stay in local app storage and are never uploaded automatically. Necessary data is only sent when you actively run AI diagnosis or enable Remote Co-op.';

  @override
  String get networkUsage =>
      'You can play and manage files offline. The launcher checks for updates on startup; other network requests only happen for SMAPI/plugin downloads, mirror speed tests, mod update checks, optional AI diagnosis, and optional Remote Co-op.';

  @override
  String get gameRequirements => 'Game requirements';

  @override
  String get gameFilesNotice =>
      'This launcher manages and loads mods. It includes no game files.';

  @override
  String get installGameNotice =>
      'Install a supported version of Stardew Valley before playing.';

  @override
  String get acceptTerms => 'I have read and agree to these terms';

  @override
  String get close => 'Close';

  @override
  String get declineAndExit => 'Decline and exit';

  @override
  String get agreeAndContinue => 'Agree and continue';

  @override
  String get setupAndAppearance => 'Setup and appearance';

  @override
  String get checkAgain => 'Check again';

  @override
  String get deviceCheckResults => 'Device check results';

  @override
  String get stardewValley => 'Stardew Valley';

  @override
  String get checkingForTheGame => 'Checking for the game…';

  @override
  String readyV(Object gameVersion) {
    return 'Ready · v$gameVersion';
  }

  @override
  String get latest => 'latest';

  @override
  String get onboardingGameMissing =>
      'Game not found. You can install it later.';

  @override
  String get checkingSetup => 'Checking setup…';

  @override
  String get onboardingSmapiMissing =>
      'SMAPI is missing. Download it later or import a ZIP.';

  @override
  String smapiCheck(Object version, Object patches) {
    return '$version · $patches';
  }

  @override
  String get localDataFolder => 'Local data folder';

  @override
  String get dataFolderReady => 'Ready · Mods and saves are stored separately';

  @override
  String get displayModeHint => 'Display mode (change anytime in Settings)';

  @override
  String get systemDefault => 'System default';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get back => 'Back';

  @override
  String get getStarted => 'Get started';

  @override
  String get next => 'Next';

  @override
  String get summer => 'Summer';

  @override
  String get fall => 'Fall';

  @override
  String get winter => 'Winter';

  @override
  String get spring => 'Spring';

  @override
  String get saveBackedUp => 'Save backed up. See Settings → Backups.';

  @override
  String couldNotShare(Object error) {
    return 'Could not share. $error';
  }

  @override
  String chooseSaveProfile(Object farm) {
    return 'Mod profile for “$farm”';
  }

  @override
  String get saveProfileHint =>
      'The game hides saves from other profiles so you can pick the right farm.';

  @override
  String get playVanilla => 'Disable all mods and play the Vanilla Game';

  @override
  String enableAllMods(Object count) {
    return 'Enable all mods ($count)';
  }

  @override
  String enableMods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Enable $count $_temp0';
  }

  @override
  String profileSelected(Object name) {
    return 'Switched to “$name”';
  }

  @override
  String couldNotApplySetting(Object error) {
    return 'Could not apply setting. $error';
  }

  @override
  String get clearQuickSave => 'Clear quick save?';

  @override
  String clearQuickSaveDetail(Object farm) {
    return 'Only the daytime quick save for “$farm” will be cleared. The morning save will stay intact.';
  }

  @override
  String get clearNow => 'Clear now';

  @override
  String get quickSaveCleared => 'Quick save cleared';

  @override
  String couldNotClear(Object error) {
    return 'Could not clear. $error';
  }

  @override
  String get restoreMorningBackup => 'Restore morning backup?';

  @override
  String restoreMorningDetail(Object farm) {
    return 'Restore “$farm” to the automatic 6 AM backup to recover damaged progress?';
  }

  @override
  String get restoreNow => 'Restore now';

  @override
  String get morningBackupRestored => 'Morning backup restored';

  @override
  String restoreFailed(Object error) {
    return 'Restore failed. $error';
  }

  @override
  String get deleteSave => 'Delete save?';

  @override
  String deleteSaveDetail(Object farm) {
    return 'This will permanently delete $farm. Back up first.';
  }

  @override
  String get deleteForever => 'Delete forever';

  @override
  String get saveDeleted => 'Save deleted';

  @override
  String get noSavesYet => 'No saves yet';

  @override
  String get saveImportHint =>
      'Start a new farm or tap + to import a save archive. Existing progress stays intact.';

  @override
  String get manageSaves => 'Manage Saves';

  @override
  String localSaveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'local saves',
      one: 'local save',
    );
    return '$count $_temp0';
  }

  @override
  String get importSaveArchive => 'Import save archive';

  @override
  String importFailed(Object error) {
    return 'Import failed. $error';
  }

  @override
  String farmName(Object farmName) {
    return '$farmName Farm';
  }

  @override
  String farmDate(Object year, Object label, Object day) {
    return '$label $day, Year $year';
  }

  @override
  String get quickSave => 'Quick save';

  @override
  String get folder => 'Folder';

  @override
  String get size => 'Size';

  @override
  String get lastUpdated => 'Last updated';

  @override
  String get modProfile => 'Mod profile';

  @override
  String get defaultAllMods => 'Default (all mods)';

  @override
  String get changeProfile => 'Switch';

  @override
  String quickSaveTime(Object formattedTime) {
    return 'Quick save · $formattedTime';
  }

  @override
  String quickSaveStats(Object location, Object energy, Object health) {
    return '$location · Energy $energy · HP $health';
  }

  @override
  String get clear => 'Clear';

  @override
  String get morningBackup => 'Morning backup';

  @override
  String morningProgress(Object morningBackupTime) {
    return '$morningBackupTime · 6 AM save';
  }

  @override
  String get automaticBackupFrom6Am => 'Automatic backup from 6 AM';

  @override
  String get restore => 'Restore';

  @override
  String get exportAndShare => 'Share';

  @override
  String get backUpLocally => 'Back up';

  @override
  String get placeKeysInTheEmptyArea => 'Place keys in the empty area';

  @override
  String get onScreenKeysOff => 'On-Screen Keys off';

  @override
  String get inventory => 'Inventory';

  @override
  String get timeDateGold => 'Time · Date · Gold';

  @override
  String get hudTimeExample => 'Tue 2   6:40 AM';

  @override
  String get timeDate => 'Time · Date';

  @override
  String get quests => 'Quests';

  @override
  String get menu => 'Menu';

  @override
  String get energy => 'Energy';

  @override
  String get key => 'Key';

  @override
  String get addCustomKey => 'Add custom key';

  @override
  String editKey(Object label) {
    return 'Edit key “$label”';
  }

  @override
  String get label => 'Label';

  @override
  String get keyLabelHint => 'e.g. Lookup, Inventory';

  @override
  String get keyBinding => 'Key binding';

  @override
  String get bindingHint => 'e.g. P or LeftShift+R';

  @override
  String get shortcutHint => 'Join keys with + or tap a shortcut below';

  @override
  String get yEmote => 'Y (Emote)';

  @override
  String get emote => 'Emote';

  @override
  String get smapiCommand => 'SMAPI command';

  @override
  String get command => 'Command';

  @override
  String get behavior => 'Behavior';

  @override
  String get tap => 'Tap';

  @override
  String get hold => 'Hold';

  @override
  String get toggle => 'Toggle';

  @override
  String get keySize => 'Key size';

  @override
  String get keyColor => 'Key color';

  @override
  String get showKey => 'Show key';

  @override
  String get hideWhenLinkedModIsMissing => 'Hide when linked mod is missing';

  @override
  String linkedMod(Object modId) {
    return 'Linked mod: $modId';
  }

  @override
  String couldNotSavePositions(Object error) {
    return 'Could not save positions. $error';
  }

  @override
  String couldNotSaveKeys(Object error) {
    return 'Could not save keys. $error';
  }

  @override
  String get noEditableProfile => 'No editable profile';

  @override
  String get keyAddedDragToMoveIt => 'Key added. Drag to move it.';

  @override
  String get activeProfile => 'Active profile';

  @override
  String get dragToMoveTapToEdit => 'Drag to move · Tap to edit';

  @override
  String get addKey => 'Add key';

  @override
  String get done => 'Done';

  @override
  String couldNotLoadKeys(Object error) {
    return 'Could not load keys. $error';
  }

  @override
  String couldNotSavePreset(Object error) {
    return 'Could not save preset. $error';
  }

  @override
  String get layoutCodeCopied =>
      'Key layout code copied. Share it to import on another device.';

  @override
  String couldNotCreateCode(Object error) {
    return 'Could not create code. $error';
  }

  @override
  String get importKeyLayout => 'Import key layout';

  @override
  String get shareCode => 'Share code';

  @override
  String layoutCodeHint(Object shareCodePrefix) {
    return 'Paste a code starting with $shareCodePrefix';
  }

  @override
  String get importCodeAction => 'Import';

  @override
  String layoutImported(Object name) {
    return 'Imported and switched to “$name”';
  }

  @override
  String get invalidLayoutCode =>
      'Invalid code. Copy the entire code and try again.';

  @override
  String get newKeyLayout => 'New key layout';

  @override
  String get profileName => 'Profile name';

  @override
  String get layoutNameHint => 'e.g. Everyday keys';

  @override
  String get create => 'Create';

  @override
  String created(Object name) {
    return 'Created “$name”';
  }

  @override
  String couldNotCreateProfile(Object error) {
    return 'Could not create profile. $error';
  }

  @override
  String get protectedProfile => 'You cannot delete the default profile';

  @override
  String get deleteActiveProfile => 'Delete active profile';

  @override
  String confirmDeleteProfile(Object name) {
    return 'Delete “$name”?';
  }

  @override
  String get profileDeleted => 'Profile deleted';

  @override
  String get keyFallback => 'Key';

  @override
  String removedFromThisProfile(Object name) {
    return 'Removed “$name” from this profile';
  }

  @override
  String shortcutAdded(Object name) {
    return 'Added “$name”. Fine-tune its position in landscape.';
  }

  @override
  String removedAllDetectedKeysFor(Object modName) {
    return 'Removed all detected keys for “$modName”';
  }

  @override
  String addedKeyFor(Object modName, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'keys',
      one: 'key',
    );
    return 'Added $count $_temp0 for “$modName”';
  }

  @override
  String get onScreenKeys => 'On-Screen Keys';

  @override
  String get importCode => 'Import code';

  @override
  String get copyCode => 'Copy code';

  @override
  String get keyPositions => 'Key positions';

  @override
  String get landscape => 'Landscape';

  @override
  String get landscapeEditorHint => 'Edit in landscape';

  @override
  String get keyAutoSaveHint =>
      'Changes save automatically and apply when you return to the game.';

  @override
  String get keyLayouts => 'Key layouts';

  @override
  String get createNew => 'New';

  @override
  String get modShortcuts => 'Mod shortcuts';

  @override
  String get rescannedModShortcuts => 'Rescanned mod shortcuts';

  @override
  String get scanAgain => 'Scan again';

  @override
  String get noShortcutsHint =>
      'No shortcuts found. Launch the game once to generate mod settings. GMCM syncs labels and key changes.';

  @override
  String shortcutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'shortcuts',
      one: 'shortcut',
    );
    return 'Found $count $_temp0 in GMCM and mod settings. Tap to add or remove.';
  }

  @override
  String get config => 'Configure';

  @override
  String get removeAll => 'Remove all';

  @override
  String get addAll => 'Add all';

  @override
  String get removeFromThisLayout => 'Remove from this layout';

  @override
  String get addToThisLayout => 'Add to this layout';

  @override
  String get enableOnScreenKeys => 'Enable On-Screen Keys';

  @override
  String get onScreenKeysHint => 'Show shortcuts for mod menus in the game';

  @override
  String get keyOpacity => 'Key opacity';

  @override
  String get overallKeySize => 'Overall key size';

  @override
  String get keyShape => 'Key shape';

  @override
  String get rounded => 'Rounded';

  @override
  String get circle => 'Circle';

  @override
  String get allowDraggingInGame => 'Allow dragging in game';

  @override
  String get dragKeysHint =>
      'Hold and drag keys to move them. Positions save automatically.';

  @override
  String get collapseAtLaunch => 'Collapse at launch';

  @override
  String get collapseOnLaunchHint => 'Tap the keyboard icon to show all keys';

  @override
  String get collapseAfterUse => 'Collapse after use';

  @override
  String get collapseAfterUseHint =>
      'Show only the keyboard icon after releasing a shortcut';

  @override
  String get hideInInventoryAndOptions => 'Hide in inventory and options';

  @override
  String get hideInMenusHint => 'Keep keys clear of game menu buttons';

  @override
  String get hideDuringCutscenes => 'Hide during cutscenes';

  @override
  String get hideOnTitleScreen => 'Hide on title screen';

  @override
  String get appearance => 'Appearance';

  @override
  String get displayMode => 'Display mode';

  @override
  String get colorTheme => 'Color theme';

  @override
  String get azureBay => 'Azure Bay';

  @override
  String get bayThemeHint => 'Default · Cool ocean blues';

  @override
  String get lavaSunset => 'Lava Sunset';

  @override
  String get lavaThemeHint => 'Warm sunset reds and oranges';

  @override
  String get wallpaperColors => 'Wallpaper colors';

  @override
  String get forestMist => 'Forest Mist';

  @override
  String get wallpaperThemeHint => 'Match the system wallpaper palette';

  @override
  String get forestThemeHint => 'Soft gray-green tones';

  @override
  String restoreBackupDetail(Object name, Object type) {
    return 'Restore “$name” ($type) to the current list?';
  }

  @override
  String restoredItem(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'items',
      one: 'item',
    );
    return 'Restored $n $_temp0';
  }

  @override
  String couldNotShareBackup(Object error) {
    return 'Could not share backup. $error';
  }

  @override
  String get deleteBackup => 'Delete backup?';

  @override
  String deleteBackupDetail(Object name, Object size) {
    return 'Permanently delete “$name” ($size)? This cannot be undone.';
  }

  @override
  String deletedBackup(Object name) {
    return 'Deleted backup $name';
  }

  @override
  String get backups => 'Backups';

  @override
  String get reloadBackups => 'Reload backups';

  @override
  String saveBackups(Object saveCount) {
    return 'Saves ($saveCount)';
  }

  @override
  String modBackups(Object modCount) {
    return 'Mods ($modCount)';
  }

  @override
  String get noBackupsYet => 'No backups yet';

  @override
  String get noBackupsHint =>
      'Back up mods or saves to see them here and restore them anytime.';

  @override
  String get mods => 'Mods';

  @override
  String get share => 'Share';

  @override
  String get automaticRecommended => 'Automatic (recommended)';

  @override
  String get mirrorAutoHint => 'Try CNB first, then R2 or GitHub';

  @override
  String get chinaCnb => 'China (CNB)';

  @override
  String get mirrorCnbHint => 'Low latency in mainland China';

  @override
  String get fastMirrorR2 => 'Fast mirror (R2)';

  @override
  String get mirrorR2Hint => 'Cloudflare R2 on our domain, available worldwide';

  @override
  String get github => 'GitHub';

  @override
  String get mirrorGithubHint =>
      'Original repository for international or proxy access';

  @override
  String speedTestFailed(Object error) {
    return 'Speed test failed. $error';
  }

  @override
  String get downloadSources => 'Download sources';

  @override
  String get testing => 'Testing';

  @override
  String get testSpeed => 'Test speed';

  @override
  String get timedOut => 'Timed out';

  @override
  String get cacheCleared =>
      'Temporary and old build caches cleared. They rebuild at next launch.';

  @override
  String cleanupFailed(Object error) {
    return 'Cleanup failed. $error';
  }

  @override
  String get repairGameFiles => 'Repair game files';

  @override
  String get repairGameDetail =>
      'Rebuild core files, graphics and audio. Your mods and saves will stay intact.';

  @override
  String get rebuild => 'Rebuild';

  @override
  String get gameFilesReset =>
      'Reset complete. Files will rebuild at next launch.';

  @override
  String get storageAndCleanup => 'Storage and cleanup';

  @override
  String get appStorage => 'App storage';

  @override
  String get gameFiles => 'Game files';

  @override
  String get graphicsAndAudio => 'Graphics and audio';

  @override
  String get installedMods => 'Installed mods';

  @override
  String get compatibilityPatches => 'Compatibility Plugins';

  @override
  String get gameSaves => 'Game saves';

  @override
  String get backupFiles => 'Backup files';

  @override
  String get temporaryCache => 'Temporary cache';

  @override
  String get location => 'Location';

  @override
  String get clearCache => 'Clear cache';

  @override
  String get upToDate => 'Up to date';

  @override
  String upToDateVersion(Object ver) {
    return 'Up to date (v$ver)';
  }

  @override
  String updateCheckFailed(Object error) {
    return 'Update check failed. $error';
  }

  @override
  String namedReportReady(Object fileName) {
    return 'Report $fileName ready. Choose where to share it.';
  }

  @override
  String get reportReady => 'Report ready. Choose where to share it.';

  @override
  String couldNotExportReport(Object error) {
    return 'Could not export report. $error';
  }

  @override
  String couldNotOpen(Object label, Object error) {
    return 'Could not open $label. $error';
  }

  @override
  String copied(Object label) {
    return 'Copied $label';
  }

  @override
  String copyFailed(Object error) {
    return 'Copy failed. $error';
  }

  @override
  String get about => 'About';

  @override
  String launcherVersion(Object launcherVer) {
    return 'Stardew Valley mod launcher for Android · v$launcherVer';
  }

  @override
  String get appVersion => 'App version';

  @override
  String get smapiVersion => 'SMAPI version';

  @override
  String get installed => 'Installed';

  @override
  String get notInstalled => 'Not installed';

  @override
  String get supportedGame => 'Supported game';

  @override
  String supportedVersion(Object minSupportedGameVersion) {
    return 'Stardew Valley $minSupportedGameVersion+';
  }

  @override
  String get gameTitle => 'Stardew Valley';

  @override
  String updateToV(Object version) {
    return 'Update to v$version';
  }

  @override
  String get checking => 'Checking…';

  @override
  String get checkForUpdates => 'Check updates';

  @override
  String get releaseNotes => 'Release notes';

  @override
  String get developerAndCommunity => 'Developer and community';

  @override
  String author(Object authorName) {
    return 'Developer: $authorName';
  }

  @override
  String get authorRole => 'ReSDW Launcher design, development and support';

  @override
  String get qqBetaGroup => 'QQ Community';

  @override
  String get betaGroupHint => 'Join for community chat and feedback';

  @override
  String get qqGroupLink => 'QQ group link';

  @override
  String get copyInviteLink => 'Copy invite link';

  @override
  String get githubHint => 'Open-source repository · GPLv3';

  @override
  String get githubProfile => 'GitHub repository';

  @override
  String get feedbackAndDiagnostics => 'Feedback and diagnostics';

  @override
  String get diagnosticsHint =>
      'For crashes, mod issues or launch failures, export a redacted report with launcher and SMAPI logs, crash records and device details to share in the community group or GitHub Issues.';

  @override
  String get preparingReport => 'Preparing report…';

  @override
  String get exportDiagnosticReport => 'Export diagnostic report';

  @override
  String get credits => 'Credits';

  @override
  String get creditsDetail =>
      '• Pathoschild, SMAPI and the Android port community\n• SMAPI-Android and Compatibility Plugins\n• Flutter, .NET and Rust contributors';

  @override
  String get manageSaveAndModBackups => 'Manage save and mod backups';

  @override
  String get backupsEmptySubtitle => 'No backups · Manage saves and mods';

  @override
  String backupCount(int backupCount) {
    String _temp0 = intl.Intl.pluralLogic(
      backupCount,
      locale: localeName,
      other: 'backups',
      one: 'backup',
    );
    return '$backupCount $_temp0 · Restore or delete';
  }

  @override
  String mirrorSubtitle(Object mirrorName) {
    return '$mirrorName · Test or switch';
  }

  @override
  String get aiLogAnalysis => 'AI log analysis';

  @override
  String get setUpYourApiAndModel => 'Set up your API and model';

  @override
  String get storageSubtitle => 'Storage, cache and file repair';

  @override
  String launcherUpdateHint(Object version) {
    return 'v$version available · Tap to update';
  }

  @override
  String aboutSubtitle(Object version) {
    return '${version}Updates and release notes';
  }

  @override
  String get settingsSubtitle => 'Appearance, backups, downloads and storage';

  @override
  String get readingSmapiLog => 'Reading SMAPI log…';

  @override
  String couldNotReadLog(Object error) {
    return 'Could not read log. $error';
  }

  @override
  String modDisabledRestart(Object modName) {
    return 'Disabled “$modName”. Restart the game to apply.';
  }

  @override
  String couldNotDisable(Object error) {
    return 'Could not disable. $error';
  }

  @override
  String errorCopiedAndOpened(Object label) {
    return 'Error copied. Paste and send it in $label.';
  }

  @override
  String errorCopied(Object label) {
    return 'Error copied. Open $label to paste and send it.';
  }

  @override
  String failedToOpen(Object label, Object error) {
    return 'Failed to open $label. $error';
  }

  @override
  String get aiKeyRequired => 'Add an API key in Settings → AI log analysis';

  @override
  String get analysisSaved => 'Analysis saved. Try again when the log changes.';

  @override
  String get loadedSavedAiAnalysis => 'Loaded saved AI analysis';

  @override
  String aiAnalysisTime(Object seconds) {
    return 'AI analysis complete ($seconds s)';
  }

  @override
  String aiAnalysisFailed(Object error) {
    return 'AI analysis failed. $error';
  }

  @override
  String get logCopied => 'Log copied';

  @override
  String get lineCopied => 'Line copied';

  @override
  String get readingLastSession => 'Reading last session…';

  @override
  String logCounts(Object errorCount, Object warnCount) {
    return 'Errors: $errorCount · Warnings: $warnCount';
  }

  @override
  String get noModErrorsLastSession => 'No mod errors last session';

  @override
  String get noRecentLog => 'No recent log';

  @override
  String logLineCount(int totalLines) {
    String _temp0 = intl.Intl.pluralLogic(
      totalLines,
      locale: localeName,
      other: 'lines',
      one: 'line',
    );
    return '$totalLines $_temp0 · Analyze or copy the full log';
  }

  @override
  String get copyRedactedLog => 'Copy redacted log';

  @override
  String get analyzingRedactedLog => 'Analyzing redacted log…';

  @override
  String get aiSetupRequired => 'Set up the API in Settings → AI log analysis';

  @override
  String get noLogToAnalyze => 'No log to analyze';

  @override
  String get logAlreadyAnalyzed =>
      'Already analyzed. Try again when the log changes.';

  @override
  String get analyzeWithAi => 'Analyze with AI';

  @override
  String get aiTroubleshooting => 'AI troubleshooting';

  @override
  String get cached => 'Cached';

  @override
  String get doubao => 'Doubao';

  @override
  String get aiFindings => 'AI findings';

  @override
  String suspectedMods(Object count) {
    return 'Suspected mods ($count)';
  }

  @override
  String suggestion(Object action) {
    return 'Suggestion: $action';
  }

  @override
  String get findMod => 'Find mod';

  @override
  String get recommendedSteps => 'Recommended steps';

  @override
  String get logsAndTroubleshooting => 'Logs and troubleshooting';

  @override
  String localChecks(Object count) {
    return 'Local checks ($count)';
  }

  @override
  String howToFix(Object suggestion) {
    return 'How to fix: $suggestion';
  }

  @override
  String get viewMod => 'View mod';

  @override
  String get disableFaultyMod => 'Disable';

  @override
  String get logDetails => 'Log details';

  @override
  String errorCount(Object errorCount) {
    return 'Errors $errorCount';
  }

  @override
  String warningCount(Object warnCount) {
    return 'Warnings $warnCount';
  }

  @override
  String get all => 'All';

  @override
  String get errors => 'Errors';

  @override
  String get warnings => 'Warnings';

  @override
  String get holdALineToCopy => 'Hold a line to copy';

  @override
  String get noMatchingLogEntries => 'No matching log entries';

  @override
  String patchUpToDate(Object name, Object version) {
    return '“$name” is up to date (v$version)';
  }

  @override
  String updated(Object name) {
    return 'Updated “$name”';
  }

  @override
  String patchInstalledMessage(Object name) {
    return 'Installed “$name”';
  }

  @override
  String couldNotDownload(Object name, Object error) {
    return 'Could not download “$name”. $error';
  }

  @override
  String allInstalledPatchesUpToDate(Object count) {
    return 'All installed plugins up to date ($count)';
  }

  @override
  String patchUpdateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'plugin updates',
      one: 'plugin update',
    );
    return '$count $_temp0';
  }

  @override
  String get skipUpdate => 'Later';

  @override
  String updateNowCount(Object count) {
    return 'Update now ($count)';
  }

  @override
  String patchOperationFailed(Object name, Object action, Object error) {
    return '$action failed for “$name”. $error';
  }

  @override
  String patchBatchResult(Object completed, Object total, Object action) {
    return 'Compatibility Plugins · $action: $completed/$total';
  }

  @override
  String couldNotTogglePlugin(Object error) {
    return 'Could not toggle plugin. $error';
  }

  @override
  String get noSettingsForThisPlugin => 'No settings for this plugin';

  @override
  String pluginSettingsSaved(Object name) {
    return 'Saved settings for “$name”';
  }

  @override
  String couldNotReadPatchSettings(Object error) {
    return 'Could not read plugin settings. $error';
  }

  @override
  String get uninstallPatch => 'Uninstall plugin?';

  @override
  String uninstallPatchDetail(Object displayName) {
    return 'Uninstall “$displayName”? This also removes its settings and data, including quick saves or key layouts. Mods and main saves will stay intact.';
  }

  @override
  String get uninstall => 'Uninstall';

  @override
  String uninstalled(Object displayName) {
    return 'Uninstalled “$displayName”';
  }

  @override
  String couldNotUninstall(Object error) {
    return 'Could not uninstall. $error';
  }

  @override
  String cannotOpenFilePicker(Object error) {
    return 'Cannot open file picker. $error';
  }

  @override
  String get checkForPatchUpdates => 'Check for plugin updates';

  @override
  String get reloadCatalog => 'Reload catalog';

  @override
  String installedCount(Object count) {
    return 'Installed ($count)';
  }

  @override
  String get catalog => 'Catalog';

  @override
  String get noPatchesInstalled => 'No plugins installed';

  @override
  String get noPatchesHint =>
      'Choose plugins in the catalog or tap + to import a local archive.';

  @override
  String get browseCatalog => 'Browse catalog';

  @override
  String patchVersion(Object version, Object suffix) {
    return 'v$version$suffix';
  }

  @override
  String get configurable => 'Configurable';

  @override
  String get patchSettings => 'Plugin settings';

  @override
  String get loadingPatchCatalog => 'Loading plugin catalog…';

  @override
  String get cannotConnectToPatchRepository =>
      'Cannot connect to plugin repository';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get noPatchesAvailable => 'No plugins available';

  @override
  String get pullDownToRefreshLater => 'Pull down to refresh later.';

  @override
  String patchSource(Object mirror, Object count) {
    return 'Source: $mirror · $count available';
  }

  @override
  String get updating => 'Updating…';

  @override
  String updatePatchCount(Object count) {
    return 'Update ($count)';
  }

  @override
  String get installing => 'Installing…';

  @override
  String installAllCount(Object count) {
    return 'Install all ($count)';
  }

  @override
  String get downloadPatch => 'Download';

  @override
  String get patchHotReloadHint => 'Applies when you return to the game';

  @override
  String get appliesAtNextLaunch => 'Applies at next launch';

  @override
  String get saving => 'Saving…';

  @override
  String get saveSettings => 'Save settings';

  @override
  String get performanceAndCompatibility => 'Performance and compatibility';

  @override
  String get performanceAndStartup => 'Performance and startup';

  @override
  String get smoothLoading => 'Smooth loading';

  @override
  String get smoothLoadingHint =>
      'Spread out heavy mod loading to reduce frame drops';

  @override
  String get reduceLogging => 'Reduce logging';

  @override
  String get reduceLoggingHint =>
      'Skip redundant debug logs to reduce heat and lag';

  @override
  String get launchPreflight => 'Launch Preflight';

  @override
  String get preflightHint =>
      'Check for duplicates and missing dependencies before launch';

  @override
  String get display => 'Display';

  @override
  String get preventRotationFreezes => 'Prevent rotation freezes';

  @override
  String get rotationHint =>
      'Avoid freezes when rotating on newer Android versions';

  @override
  String get showFpsAndMemory => 'Show FPS and memory';

  @override
  String get performanceOverlayHint =>
      'Show live frame rate and memory use at the top';

  @override
  String get checkingOnlineVersion => 'Checking online version…';

  @override
  String get couldNotFetchSmapiVersion => 'Could not fetch SMAPI version';

  @override
  String get downloadSmapi => 'Download SMAPI';

  @override
  String downloadSmapiDetail(Object version, Object size, Object notes) {
    return 'Download and install SMAPI v$version$size?$notes';
  }

  @override
  String get downloadNow => 'Download now';

  @override
  String get latestVersionInstalled => 'Latest version installed';

  @override
  String smapiUpToDateDetail(Object installed, Object latest) {
    return 'SMAPI v$installed is up to date. Latest: v$latest.';
  }

  @override
  String get downloadAgain => 'Download again';

  @override
  String get smapiUpdateAvailable => 'SMAPI update available';

  @override
  String smapiUpdateDetail(
    Object installed,
    Object latest,
    Object size,
    Object notes,
  ) {
    return 'Installed: v$installed\nLatest: v$latest$size$notes';
  }

  @override
  String get updateNow => 'Update now';

  @override
  String get connecting => 'Connecting…';

  @override
  String installedSmapiV(Object ver) {
    return 'Installed SMAPI v$ver';
  }

  @override
  String get smapiInstalled => 'SMAPI installed';

  @override
  String downloadFailed(Object error) {
    return 'Download failed. $error';
  }

  @override
  String get ready => 'Ready';

  @override
  String get smapiModLoader => 'SMAPI Mod Loader';

  @override
  String get smapiInstalledHint => 'Update online or import an archive';

  @override
  String get smapiMissingHint => 'Download the latest version or import a ZIP';

  @override
  String get downloadingSmapi => 'Downloading SMAPI…';

  @override
  String get gameVersion => 'Game version';

  @override
  String get notFound => 'Not found';

  @override
  String patchesEnabled(Object enabledFixes, Object totalFixes) {
    return '$enabledFixes / $totalFixes enabled';
  }

  @override
  String get androidApi => 'Android API';

  @override
  String get getSmapi => 'Get SMAPI';

  @override
  String get updateAvailable => 'Update available';

  @override
  String get importZip => 'Import ZIP';

  @override
  String get repair => 'Repair';

  @override
  String get rebuildGameFiles => 'Rebuild game files?';

  @override
  String get rebuildGameDetail =>
      'Extract game files again and rebuild the cache to fix startup or file issues after an update. Your mods and saves will stay intact.';

  @override
  String get repairNow => 'Repair now';

  @override
  String get rebuildGameScheduled =>
      'Reset complete. Files will be ready at next launch.';

  @override
  String get screenKeysSubtitle => 'Customize floating keys and layouts';

  @override
  String get downloadOrImportCompatibilityPatches =>
      'Download or import Compatibility Plugins';

  @override
  String patchesSubtitle(Object enabledFixes, Object count) {
    return '$enabledFixes / $count enabled · Get more online';
  }

  @override
  String get performanceSubtitle =>
      'Smoother play, launch checks and device fixes';

  @override
  String diagnosticCounts(Object errCount, Object warnCount) {
    return 'Errors: $errCount · Warnings: $warnCount';
  }

  @override
  String get logSubtitle => 'View logs or get help with crashes';

  @override
  String get smapiSubtitle => 'Plugins, game options and troubleshooting';

  @override
  String get checkingGame => 'Checking game…';

  @override
  String gameAndSmapiVersion(Object version, Object smapi) {
    return 'Stardew Valley $version$smapi';
  }

  @override
  String get stardewValleyNotFound => 'Stardew Valley not found';

  @override
  String get playStardewValley => 'Play Stardew Valley';

  @override
  String get firstSmapiDownload => 'First launch downloads the latest SMAPI';

  @override
  String get readyToPlay => 'Ready to play';

  @override
  String get firstLaunchWait =>
      'First launch prepares game files. Please wait.';

  @override
  String get activeModProfile => 'Active mod profile';

  @override
  String get customUnsaved => 'Custom (unsaved)';

  @override
  String get switchProfile => 'Switch';

  @override
  String get preparingGame => 'Preparing game…';

  @override
  String get startGame => 'Start Game';

  @override
  String get enabled => 'Enabled';

  @override
  String get totalMods => 'Total mods';

  @override
  String get saveCount => 'Saves';

  @override
  String get issueAlerts => 'Issues';

  @override
  String get detecting => 'Checking';

  @override
  String get gameSetup => 'Game setup';

  @override
  String get setupNeeded => 'Setup needed';

  @override
  String get smapiCore => 'SMAPI core';

  @override
  String modsToReview(int issueCount) {
    String _temp0 = intl.Intl.pluralLogic(
      issueCount,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return '$issueCount $_temp0 to review';
  }

  @override
  String brokenModDetail(Object name) {
    return '$name: Damaged or unreadable files';
  }

  @override
  String missingModDependencies(Object name, Object dependencies) {
    return '$name needs: $dependencies';
  }

  @override
  String duplicateModDetail(Object name) {
    return 'Duplicate installation: $name';
  }

  @override
  String get view => 'View';

  @override
  String installGameHint(Object minGameVer) {
    return 'Install Stardew Valley $minGameVer or later, then refresh';
  }

  @override
  String get refresh => 'Refresh';

  @override
  String get deepSeekHint => 'e.g. deepseek-chat or deepseek-reasoner';

  @override
  String get kimiHint => 'e.g. kimi-k2.5 or moonshot-v1-8k';

  @override
  String get siliconflow => 'SiliconFlow';

  @override
  String get siliconFlowHint => 'e.g. Qwen/Qwen2.5-7B-Instruct (free)';

  @override
  String get zhipuGlm => 'Zhipu GLM';

  @override
  String get zhipuHint => 'e.g. glm-4-flash (free)';

  @override
  String get customProvider => 'Custom';

  @override
  String get fetchModelsOrEnterAModel => 'Fetch models or enter a model name';

  @override
  String get enterAnEndpointStartingWithHttps =>
      'Enter an endpoint starting with https://';

  @override
  String get apiKeyRequiredForModels => 'Enter an API key to fetch models';

  @override
  String selectedModel(Object first) {
    return 'Selected model: $first';
  }

  @override
  String get endpointMustStartWithHttps => 'Endpoint must start with https://';

  @override
  String get aiSettingsSaved => 'AI settings saved';

  @override
  String get aiAnalysisSettings => 'AI analysis settings';

  @override
  String get aiSettingsDetail =>
      'Add your API key to analyze logs in SMAPI → Logs and troubleshooting. The key stays in private app storage and is excluded from reports.';

  @override
  String get baseUrl => 'Base URL';

  @override
  String get baseUrlPreset => 'Base URL (preset)';

  @override
  String savedLeaveBlankToKeep(Object maskedApiKey) {
    return 'Saved ($maskedApiKey). Leave blank to keep.';
  }

  @override
  String get enterSkOrProviderKey => 'Enter sk-… or provider key';

  @override
  String get clearSavedKey => 'Clear saved key';

  @override
  String get modelName => 'Model name';

  @override
  String get loading => 'Loading';

  @override
  String get getModels => 'Get models';

  @override
  String chooseFromModel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'models',
      one: 'model',
    );
    return 'Choose from $count $_temp0';
  }

  @override
  String get savingAi => 'Saving…';

  @override
  String chooseModel(Object count) {
    return 'Choose model ($count)';
  }

  @override
  String get searchModels => 'Search models…';

  @override
  String get noMatchingModels => 'No matching models';

  @override
  String get authorName => 'Qianbei Hanxue';

  @override
  String get releaseHighlights => 'What’s new';

  @override
  String get remoteCoopReleaseTitle => 'Remote Co-op (Beta, off by default)';

  @override
  String get remoteCoopReleaseNotes =>
      'Enable under Settings → Remote Co-op (Beta) to host or join remote rooms directly from the Start page without VPN conflicts (dual no_tun EasyTier networking). Includes relay latency probing, Smart / Prefer Custom / Custom Only node strategies, a built-in Docker self-hosting guide, environment preflight checks, and one-tap redacted Co-op Diagnostics with live farm UDP probing.';

  @override
  String get trilingualReleaseTitle =>
      'Full Trilingual Localization (zh-Hans / zh-Hant / en)';

  @override
  String get trilingualReleaseNotes =>
      'Complete localization across the launcher UI, onboarding, system dialogs, text selection menus, AI log diagnosis prompts/cache, screen-key presets, startup loading overlay, and all 19 Compatibility Plugins, following system locale by default with instant switching.';

  @override
  String get bundleExtrasReleaseTitle => 'Mod Profile Bundle Extras';

  @override
  String get bundleExtrasReleaseNotes =>
      'Exporting a .zip mod profile now supports optional linked saves (unchecked by default), screen-key presets, and allowlisted Compatibility Plugin settings with live size estimation. Imports isolate Mods/ and Extras/, skip conflicting saves without overwriting, preserve existing mod configs, and roll back cleanly on failure while staying backward-compatible.';

  @override
  String get uiPolishReleaseTitle => 'UI Consistency & Ergonomics';

  @override
  String get uiPolishReleaseNotes =>
      'Unified MD3 styling across all sub-pages, search bars, dialogs, and compact landscape 5-tab navigation; added automatic single-line marquee for overflowing titles, removed the redundant Logs refresh button, and improved accessibility labels.';

  @override
  String get beta9UpdatesReleaseTitle => 'Recommended Companion Updates';

  @override
  String get beta9UpdatesReleaseNotes =>
      'Update SMAPI Core to 4.5.2.11 and update Multiplayer Enhancements (MobileCoopEnhancer) to 2.1.0 (required for Remote Co-op) plus other plugins under Compatibility Plugins for full multilingual support.';

  @override
  String get aiAnalysisTitle => 'Custom AI analysis and a simpler layout';

  @override
  String get aiAnalysisNotes =>
      'Choose DeepSeek, Kimi, SiliconFlow, Zhipu GLM or an OpenAI-compatible endpoint in Settings. Fetch models automatically and reuse saved results for identical logs to save tokens. Open Doubao or DeepSeek directly from logs.';

  @override
  String get safeSavesTitle => 'Safer saves, backups and launches';

  @override
  String get safeSavesNotes =>
      'Morning restores preserve hidden farms and extra mod files. Import checks identify missing save files. Backups are verified before replacement. Mods cannot be toggled or deleted during launch.';

  @override
  String get flatArchivesTitle => 'Flat archives and low-memory extraction';

  @override
  String get flatArchivesNotes =>
      'Archives with manifest.json at the root now install correctly. Rust reads fields regardless of case. Extracting game assets in 64 KiB chunks reduces crashes on low-memory devices.';

  @override
  String get settingsUpdatesTitle => 'Simpler settings and recommended updates';

  @override
  String get settingsUpdatesNotes =>
      'Settings subtitles fit on one line. The Backups page now has filters for saves and mods. Update SMAPI to 4.5.2.10 and get Heavy Mod Optimization 2.2.1, Multiplayer Enhancements 2.0.2, On-Screen Keys 2.2.1, Smart Save 2.0.2 and Sunberry Village Fix 1.0.0 in Compatibility Plugins.';

  @override
  String get consistentThemeTitle => 'Consistent themes and search fixes';

  @override
  String get consistentThemeNotes =>
      'Standardized Material 3 colors and 14dp input fields. Improved AI icon contrast in dark mode. Fixed double search borders and clear focus when tapping outside or dismissing the keyboard.';

  @override
  String get saveIntegrityTitle => 'More reliable saves and core';

  @override
  String get saveIntegrityNotes =>
      'Save and morning restores now replace files in stages, roll back on failure and coordinate with the game process to avoid corruption and concurrent writes.';

  @override
  String get offlineListTitle => 'Offline compatibility list (2026.12.09.1)';

  @override
  String get offlineListNotes =>
      'Added warnings for 11 mods confirmed incompatible with mobile and an automatic MobilePhoneFix recommendation for Mobile Phone.';

  @override
  String get recommendedUpdatesTitle => 'Recommended SMAPI and plugin updates';

  @override
  String get recommendedUpdatesNotes =>
      'Update SMAPI to 4.5.2.9. In Compatibility Plugins, get Smart Save 2.0.1, CJB Item Spawner Mobile 2.0.1, Mod UI Scaling 2.0.4 and MobilePhoneFix 1.0.0.';

  @override
  String get translationsTitle => 'Import and keep mod translations';

  @override
  String get translationsNotes =>
      'Import i18n archives or individual JSON files. The launcher matches installed mods or lets you choose. Updates preserve translations. Removing a mod removes its translations.';

  @override
  String get xnbWarningTitle => 'Legacy XNB warnings';

  @override
  String get xnbWarningNotes =>
      'The launcher blocks old .xnb replacements and XNB-only archives and suggests Content Patcher packs. CP mods with manifest.json still work.';

  @override
  String get updateAlertsTitle => 'Update alerts and a simpler home screen';

  @override
  String get updateAlertsNotes =>
      'Removed the permanent update row from Game setup. The banner remains. Skip current updates or mute alerts for installed mods. New and reinstalled mods still receive alerts.';

  @override
  String get screenKeysTitle => 'Improved On-Screen Keys';

  @override
  String get screenKeysNotes =>
      'Removed redundant presets and skipped the Vanilla Game profile. New and default layouts include Emote (Y) and SMAPI command. On-Screen Keys 2.2.0 adjusts label widths, avoids the toolbar and collapses when menus open.';

  @override
  String get coreUpdatesTitle => 'Recommended core and plugin updates';

  @override
  String get coreUpdatesNotes =>
      'Update SMAPI to 4.5.2.8. Refresh Compatibility Plugins for On-Screen Keys 2.2.0 and Extra Machine and Animal Config Fix 1.0.0.';

  @override
  String get rarImportTitle => 'Direct RAR imports';

  @override
  String get rarImportNotes =>
      'Import RAR4 or RAR5 mods, saves and profiles from the picker or shared files. Rust handles extraction.';

  @override
  String get importProgressTitle => 'Progress for large imports';

  @override
  String get importProgressNotes =>
      'A progress bar and percentage show reading and extraction progress for large archives and batch imports.';

  @override
  String get aliasesTitle => 'Mod aliases and Nexus IDs';

  @override
  String get aliasesNotes =>
      'Set custom mod aliases for searching and sorting. Expand a card to view and copy the Nexus ID.';

  @override
  String get launcherStabilityTitle => 'Update dialog and startup fixes';

  @override
  String get launcherStabilityNotes =>
      'Improved update button layout, fixed launch issues in some HarmonyOS NEXT containers and improved background freeze prevention and diagnostics.';

  @override
  String get betaFiveUpdates =>
      'Update SMAPI to 4.5.2.7 for StardewUI, BirbCore, Secret Notes Framework and farm layout fixes. Get Mod UI Scaling 2.0.3 and Mod UI Touch and Keyboard Support 1.2.0.';

  @override
  String get autoCheckTitle => 'Automatic mod update checks';

  @override
  String get autoCheckNotes =>
      'The launcher checks installed mods on startup and shows alerts on the home screen. Expand a mod to download, skip a version or mute updates. You can restore alerts anytime.';

  @override
  String get versionAlertsTitle => 'New version compatibility alerts';

  @override
  String get versionAlertsNotes =>
      'The launcher records tested versions for popular mods and warns before updates and after installation if a newer release has yet to be tested on mobile.';

  @override
  String get modLayoutTitle => 'Easier mod management';

  @override
  String get modLayoutNotes =>
      'Unified the title and add button styles and simplified actions on expanded cards.';

  @override
  String get betaFourUpdates =>
      'Update SMAPI to 4.5.2.6 to reduce heat and lag. Refresh Compatibility Plugins for Heavy Mod Optimization 2.1.0 to reduce crashes in long sessions.';

  @override
  String get onlineChecksTitle => 'Online mod compatibility checks';

  @override
  String get onlineChecksNotes =>
      'An offline list with online updates flags incompatible mods and missing plugins. Disable mods or install and enable plugins from their cards. Before launch, review high-risk mods and disable them together.';

  @override
  String get linkedKeysTitle => 'On-Screen Keys and mod profiles';

  @override
  String get linkedKeysNotes =>
      'Each profile has a key layout. Removing or disabling mods clears their keys. Tap scanned shortcuts to add or remove them. Drag the main switch to move the entire group. Keys can collapse after use and on launch.';

  @override
  String get overlayTitle => 'Mod list and performance overlay';

  @override
  String get overlayNotes =>
      'Added framework badges such as AT, CP and FS. Moved the overlay to the top center so it no longer covers skip, close or back buttons.';

  @override
  String get mobilePatchesTitle => 'SMAPI 4.5.2.5 and new plugins';

  @override
  String get mobilePatchesNotes =>
      'Added support for Nexus SpaceCore 1.28.4, Furniture Framework, Tractor Mod and LookupAnything. New plugins support touch and keyboard input, CJB Item Spawner and LookupAnything on mobile.';

  @override
  String get smapiProtectionTitle => 'Safer SMAPI updates';

  @override
  String get smapiProtectionNotes =>
      'Updating or reinstalling SMAPI no longer deletes SkiaSharp.dll, which prevented StardewUI and other mods from loading. Missing files are restored automatically.';

  @override
  String get profileConflictsTitle => 'Resuming games and profile conflicts';

  @override
  String get profileConflictsNotes =>
      'Start Game now resumes a background session with the same profile. A message explains when the profile has changed.';

  @override
  String get encodingTitle => 'Encoding and error fixes';

  @override
  String get encodingNotes =>
      'GBK and GB18030 mod manifests now display Chinese correctly without false corruption reports. Error dialogs omit unnecessary technical prefixes.';

  @override
  String get modNoticesTitle => 'Mod list and notification fixes';

  @override
  String get modNoticesNotes =>
      'Improved initials and badges for AT, CP and translated mods. Notifications now appear above dialogs and the code editor.';

  @override
  String get firstBetaTitle => 'First beta highlights';

  @override
  String get adaptiveLayoutTitle => 'Separate processes and adaptive layouts';

  @override
  String get adaptiveLayoutNotes =>
      'The launcher and game run separately to conserve game memory. Phones and tablets support system brightness and wallpaper colors.';

  @override
  String get gameSetupTitle => 'Game and SMAPI setup';

  @override
  String get gameSetupNotes =>
      'Detect Stardew Valley 1.6.15.3 or later and extract its assets. Install and update SMAPI from CNB, R2 or GitHub.';

  @override
  String get modProfilesNotes =>
      'Share .zip or .7z mods from QQ, WeChat or a file manager. Switch profiles, toggle multiple mods, edit settings and check missing dependencies.';

  @override
  String get saveCenterTitle => 'Saves and backups';

  @override
  String get saveCenterNotes =>
      'Import, export, share or hide saves and bind farms to profiles. Back up saves and mods and restore them in Settings → Backups.';

  @override
  String get virtualKeysTitle => 'Compatibility Plugins and On-Screen Keys';

  @override
  String get virtualKeysNotes =>
      'Browse SVE map fixes, FTM performance improvements and On-Screen Keys. Edit plugin settings and arrange keys visually.';

  @override
  String get diagnosticReportTitle => 'Logs and diagnostics';

  @override
  String get diagnosticReportNotes =>
      'Review common SMAPI errors and AI prompts. Export a redacted report from About to share with the beta group.';

  @override
  String get inAppUpdatesTitle => 'In-app updates';

  @override
  String get inAppUpdatesNotes =>
      'Check three sources, read release notes and verify downloads before installing updates.';

  @override
  String get betaRequirements =>
      'Requires 64-bit (ARM64) Android 9 or later with Stardew Valley 1.6.15.3 or later installed.';

  @override
  String get noLocalNotes =>
      'No local release notes. Check for updates to fetch the latest notes.';

  @override
  String betaDate(Object date) {
    return 'Beta · $date';
  }

  @override
  String get limitedBeta => 'Beta';

  @override
  String stableDate(Object date) {
    return 'Stable · $date';
  }

  @override
  String get stableRelease => 'Stable';

  @override
  String get currentReleaseNotes => 'Current release notes';

  @override
  String get beforeTesting => 'Before testing';

  @override
  String get downloadVerifiedWithSha256 => 'Download verified with SHA-256';

  @override
  String get systemInstallerOpened => 'System installer opened';

  @override
  String cannotOpenInstallPermissions(Object error) {
    return 'Cannot open install permissions. $error';
  }

  @override
  String get installPermissionHint =>
      'Enable “Allow from this source” in system settings';

  @override
  String get noBrowserDownloadAvailable => 'No browser download available';

  @override
  String cannotOpenBrowser(Object error) {
    return 'Cannot open browser. $error';
  }

  @override
  String get launcherUpdateAvailable => 'Launcher update available';

  @override
  String get defaultReleaseNotes => 'Performance improvements and bug fixes.';

  @override
  String get downloadingUpdate => 'Downloading update…';

  @override
  String get installInstructions =>
      'SHA-256 verified.\nTap Allow installs, enable installation from this source, then return and tap Continue.';

  @override
  String downloadProgress(Object percent) {
    return 'Downloading $percent%';
  }

  @override
  String get downloading => 'Downloading…';

  @override
  String get allowInstalls => 'Allow installs';

  @override
  String get continueInstall => 'Continue';

  @override
  String get later => 'Later';

  @override
  String get browser => 'Browser';

  @override
  String get skipVersion => 'Skip version';

  @override
  String get clearSearch => 'Clear search';

  @override
  String switchedProfile(Object name, int enabledCount) {
    String _temp0 = intl.Intl.pluralLogic(
      enabledCount,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Switched to “$name” ($enabledCount $_temp0 enabled)';
  }

  @override
  String couldNotSwitch(Object error) {
    return 'Could not switch. $error';
  }

  @override
  String get newModProfile => 'New mod profile';

  @override
  String get profileNameHint => 'e.g. CJB only or Expansions';

  @override
  String get createProfileHint =>
      'Save currently enabled mods for quick switching';

  @override
  String savedProfile(Object name) {
    return 'Saved profile “$name”';
  }

  @override
  String shareProfileTitle(Object name) {
    return 'Share “$name”';
  }

  @override
  String get bundleRequired => 'Profile and enabled Mods';

  @override
  String get bundlePrivacy =>
      'Mod files may contain personal settings. Share only with people you trust.';

  @override
  String get bundleSaves => 'Linked saves';

  @override
  String get bundleKeys => 'On-screen key preset';

  @override
  String bundlePlugins(Object count) {
    return 'Plugin settings ($count)';
  }

  @override
  String get bundleExport => 'Export bundle';

  @override
  String bundleSummary(Object added, Object merged, Object skipped) {
    return 'Saves imported: $added. Name conflicts skipped: $skipped. Plugin settings merged: $merged.';
  }

  @override
  String get bundleKeysAdded => 'New on-screen key preset linked.';

  @override
  String get bundleKeysSkipped =>
      'Preset skipped. Check your Compatibility Plugins.';

  @override
  String get shareProfileHint =>
      'Bundle the mods or share just the profile list.';

  @override
  String get includeModsRecommended => 'Include mods (recommended)';

  @override
  String profileBundleSize(int packModCount, Object packSize) {
    String _temp0 = intl.Intl.pluralLogic(
      packModCount,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return '$packModCount $_temp0 · About $packSize · Ready to import';
  }

  @override
  String get profileListOnly => 'Profile list only';

  @override
  String get profileListHint =>
      'Small file with mods and versions. Import warns about missing mods.';

  @override
  String profileMissingCount(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return '“$name” needs $count $_temp0';
  }

  @override
  String get missingProfileModsHint =>
      'Install these mods to enable them automatically when switching to this profile.';

  @override
  String updatedWithEnabledMods(Object name) {
    return 'Updated “$name” with enabled mods';
  }

  @override
  String updateFailed(Object error) {
    return 'Update failed. $error';
  }

  @override
  String deletedProfile(Object name) {
    return 'Deleted profile “$name”';
  }

  @override
  String modProfiles(Object count) {
    return 'Mod Profiles ($count)';
  }

  @override
  String get profileScrollHint => 'Scroll to see all profiles, share or import';

  @override
  String get profilesHint =>
      'Use different mods per save without extra storage';

  @override
  String get temporaryProfileHint =>
      'Unsaved changes. Tap New or update a profile from its menu.';

  @override
  String profileVanilla(Object suffix) {
    return 'All mods disabled$suffix';
  }

  @override
  String profileAllMods(Object count, Object suffix) {
    return 'All mods ($count)$suffix';
  }

  @override
  String profileMissingMods(Object enabled, Object missing, Object suffix) {
    return 'Enabled $enabled · Missing $missing$suffix';
  }

  @override
  String profileEnabledMods(Object count, Object suffix) {
    return 'Enabled $count$suffix';
  }

  @override
  String get shareProfile => 'Share profile';

  @override
  String get moreActions => 'More actions';

  @override
  String viewMissingMods(Object count) {
    return 'Missing mods ($count)';
  }

  @override
  String get editProfile => 'Edit profile';

  @override
  String get useEnabledMods => 'Use enabled mods';

  @override
  String get deleteProfile => 'Delete profile';

  @override
  String get enterAProfileName => 'Enter a profile name';

  @override
  String savedProfileCount(Object name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mods',
      one: 'mod',
    );
    return 'Saved “$name” ($count $_temp0)';
  }

  @override
  String get editModProfile => 'Edit mod profile';

  @override
  String selectedMods(Object selected, Object total) {
    return 'Selected $selected / $total mods';
  }

  @override
  String get useActive => 'Use active';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get language => 'Language';

  @override
  String get smartSave => 'Smart Save';

  @override
  String get lookupAnything => 'LookupAnything';

  @override
  String get listSeparator => ', ';

  @override
  String get enablePatch => 'Enable';

  @override
  String get patchEnabled => 'Enabled';

  @override
  String get patchInstalled => 'Installed and enabled';

  @override
  String get install => 'Install';

  @override
  String get smapiReady => 'SMAPI ready';

  @override
  String patchCount(int count) {
    return 'Compatibility Plugins: $count';
  }

  @override
  String get getPatches => 'Get plugins in SMAPI → Compatibility Plugins';

  @override
  String get modType => 'Mod';

  @override
  String get saveType => 'Save';

  @override
  String get currentProfileSuffix => ' · Active';

  @override
  String get disabledSuffix => ' · Off';

  @override
  String get automatic => 'Auto';

  @override
  String releaseChanges(String notes) {
    return '\n\nChanges\n$notes';
  }

  @override
  String get vanillaGame => 'Vanilla Game';

  @override
  String get apiKey => 'API key';

  @override
  String batchSuffix(int index, int total) {
    return ' ($index/$total)';
  }

  @override
  String downloadSize(String size) {
    return ' ($size)';
  }

  @override
  String fieldError(String field, String error) {
    return '$field: $error';
  }

  @override
  String releaseItemHeading(String title) {
    return '$title: ';
  }

  @override
  String get systemMode => 'System';

  @override
  String get patchesPageTitle => 'Plugins';

  @override
  String get patchCategoryAll => 'All';

  @override
  String get patchCategoryControlsUi => 'Controls & UI';

  @override
  String get patchCategoryUtilityCoop => 'Utility & Co-op';

  @override
  String get patchCategoryFramework => 'Frameworks';

  @override
  String get patchCategoryModFix => 'Mod Fixes';

  @override
  String get noPatchesInCategory => 'No plugins in this category';

  @override
  String get noPatchesInCategoryHint =>
      'Switch categories or browse the catalog to install plugins.';

  @override
  String get modDownloadsTitle => 'Downloads';

  @override
  String get downloadSaveLocation => 'Save location';

  @override
  String get changeDirectory => 'Change folder';

  @override
  String get resetDefaultDir => 'Reset default';

  @override
  String get downloadDirReset =>
      'Reset to default folder (Download/ReSDW Downloads)';

  @override
  String get noModDownloadsYet => 'No downloads yet';

  @override
  String get noModDownloadsHint =>
      'Mods, translations, and HD portrait packs downloaded in the built-in Nexus browser appear here and keep a saved copy.';

  @override
  String get downloadStatusQueued => 'Queued…';

  @override
  String get downloadStatusFailed => 'Download failed';

  @override
  String get downloadStatusCancelled => 'Cancelled';

  @override
  String get installAsPortraitPack => 'Install as HD portraits';

  @override
  String get installAsTranslation => 'Install as translation';

  @override
  String get installAsStandardMod => 'Install as standard mod';

  @override
  String get removeDownloadRecord => 'Remove record';

  @override
  String get alsoDeleteDownloadedFile => 'Also delete saved archive file';

  @override
  String get clearCompletedDownloads => 'Clear finished records';

  @override
  String get alsoDeleteDownloadedFiles =>
      'Also delete corresponding saved archive files';

  @override
  String downloadInstalledDetail(String detail) {
    return 'Installed: $detail';
  }

  @override
  String downloadInstalledCount(String name, int count) {
    return 'Installed $name ($count item(s))';
  }

  @override
  String downloadInstallFailed(String error) {
    return 'Install failed: $error';
  }

  @override
  String get selectTargetModForTranslation => 'Select target mod';

  @override
  String get needsPrep => 'Needs prep';

  @override
  String get preparing => 'Preparing';

  @override
  String get coopTitle => 'Remote Co-op';

  @override
  String get coopCreate => 'Create Room';

  @override
  String get coopJoin => 'Join Room';

  @override
  String get coopPort => 'Game port';

  @override
  String get coopPortError => 'Enter a port from 1024 to 65535';

  @override
  String get coopInvite => 'Invite code';

  @override
  String get coopPaste => 'Paste invite';

  @override
  String get coopInvalid => 'Invalid invite. Copy the full code again.';

  @override
  String get coopCopy => 'Copy invite';

  @override
  String get coopCopied => 'Invite copied';

  @override
  String get coopPortBusy =>
      'UDP port in use. Choose another port or try the default 24642.';

  @override
  String get coopNoCustom =>
      'No custom nodes reachable. Check their addresses or change the strategy.';

  @override
  String get coopWaitFriends => 'Waiting for friends';

  @override
  String get coopFriends => 'Friends connected';

  @override
  String get coopPreflight => 'Co-op requirements';

  @override
  String get coopSmapiOk => 'SMAPI installed';

  @override
  String get coopInstalled => 'MobileCoopEnhancer installed';

  @override
  String get coopEnabled => 'Plugin enabled';

  @override
  String get coopRemoteOn => 'Remote Co-op enabled';

  @override
  String get coopFix =>
      'Check your SMAPI installation. In SMAPI → Compatibility Plugins, update and enable MobileCoopEnhancer and turn on Remote Co-op.';

  @override
  String get coopRecheck => 'Check again';

  @override
  String get coopStrategy => 'Node selection';

  @override
  String get coopSmart => 'Smart';

  @override
  String get coopPrefer => 'Prefer custom nodes';

  @override
  String get coopOnly => 'Custom nodes only';

  @override
  String get coopHandshake =>
      'Tests measure the handshake with each node. Latency between players may differ.';

  @override
  String get coopDiagnose => 'Co-op diagnostics';

  @override
  String get coopRetest => 'Run again';

  @override
  String get coopReport => 'Copy diagnostic report';

  @override
  String get coopReportDone => 'Redacted report copied';

  @override
  String get coopVirtual => 'Virtual IP';

  @override
  String get coopFound => 'Host farm detected';

  @override
  String get coopMissing =>
      'Network connected, but no farm detected. Ask the host to start the game and open a farm in Co-op.';

  @override
  String get coopSkip => 'Connect to the host to check for a farm.';

  @override
  String get coopIdleHint => 'Create or join a room first.';

  @override
  String get coopVersion => 'Version';

  @override
  String get coopPrivate =>
      'Generate a room invite code to share with friends. It remains valid until you close the room—do not share it publicly.';

  @override
  String get coopRelays => 'Relay nodes';

  @override
  String get coopProbe => 'Test latency';

  @override
  String get coopCustom => 'Custom node URIs (one per line)';

  @override
  String get coopSaved => 'Custom nodes saved';

  @override
  String get coopRelayError => 'Enter up to 16 valid TCP or WSS addresses';

  @override
  String get coopOffline => 'No response';

  @override
  String get coopSelecting => 'Selecting nodes';

  @override
  String get coopConnecting => 'Connecting';

  @override
  String get coopNetwork => 'Network ready';

  @override
  String get coopWaiting => 'Waiting for host';

  @override
  String get coopConnected => 'Connected to host';

  @override
  String get coopFarm =>
      'Wait for the host to open the farm. Check the Join tab in the game for availability.';

  @override
  String get coopHostHint => 'Start the game and host a farm in Co-op.';

  @override
  String get coopRetrying => 'Reconnecting';

  @override
  String get coopFailed =>
      'Connection failed. Check your network and nodes, then try again.';

  @override
  String get coopStopping => 'Disconnecting';

  @override
  String get coopDisconnect => 'Disconnect';

  @override
  String get coopP2p => 'P2P Direct';

  @override
  String get coopRelay => 'Relayed';

  @override
  String get coopPeers => 'Connected peers';

  @override
  String get coopRoom => 'Room';

  @override
  String get coopHost => 'Host';

  @override
  String get coopGuest => 'Guest';

  @override
  String get coopClipboard => 'Clipboard unavailable';

  @override
  String get coopOnline => 'Online';

  @override
  String get coopBuiltIn => 'Built-in';

  @override
  String get coopCache => 'Cached';

  @override
  String get coopUserNode => 'Custom';

  @override
  String get coopFeatureTitle => 'Remote Co-op (Beta)';

  @override
  String get coopFeatureSubtitle => 'Show co-op entry on Start page';

  @override
  String get coopEntryIdleSubtitle => 'Create or join a remote room';

  @override
  String get coopCreateDesc =>
      'Generate a room invite code to share with friends. It remains valid until you close the room—do not share it publicly.';

  @override
  String get coopJoinDesc =>
      'Paste the host\'s invite code to connect automatically using their relay nodes—no manual relay setup needed.';

  @override
  String get coopPreflightWarnTitle => 'Co-op environment not ready';

  @override
  String get coopPreflightWarnBody =>
      'SMAPI or the MobileCoopEnhancer plugin is not ready. Continuing may prevent the remote farm from appearing in-game.';

  @override
  String get coopOpenSmapi => 'Open SMAPI & Plugins';

  @override
  String get coopContinueAnyway => 'Continue anyway';

  @override
  String get coopAdvanced => 'Advanced options';

  @override
  String get coopShowInvite => 'Show invite';

  @override
  String get coopHideInvite => 'Hide invite';

  @override
  String get coopSelfHostGuide => 'Self-host guide';

  @override
  String get coopSelfHostTitle => 'Self-host an EasyTier node';

  @override
  String get coopSelfHostBody =>
      'On any server with a public IP (1 vCPU / 1 GB RAM is plenty), open TCP/UDP port 11010 and run the Docker command below:\n\nThen add this URI under Custom nodes:\ntcp://your-server-ip-or-domain:11010\n\nFor strict firewalls, reverse-proxy via Nginx/Caddy as wss://your-domain:443.';

  @override
  String get coopCopyCommand => 'Copy Docker command';

  @override
  String get coopCommandCopied => 'Docker command copied';

  @override
  String get supportDevelopment => 'Support development';

  @override
  String get supportDevelopmentHint => 'Voluntary tip via Alipay or WeChat';

  @override
  String get donateSubtitle =>
      'ReSDW is permanently free and open-source. Tips are completely optional.';

  @override
  String get donateAlipay => 'Alipay';

  @override
  String get donateWeChat => 'WeChat';

  @override
  String get donateAlipayHint =>
      'Tap below to open Alipay directly, or save the QR code to scan.';

  @override
  String get donateWeChatHint =>
      'Tap below to save the code to Photos and open WeChat Scanner, then pick the first image.';

  @override
  String get donateOpenAlipay => 'Open Alipay';

  @override
  String get donateSaveAndOpenWeChat => 'Save & open WeChat Scan';

  @override
  String get donateSaveQr => 'Save QR code';

  @override
  String get donateAlipayOpened => 'Opening Alipay...';

  @override
  String get donateAlipayFallback =>
      'Alipay not detected; opened in browser instead.';

  @override
  String get donateWeChatOpened =>
      'Saved to Photos. Pick the first image in WeChat Scanner.';

  @override
  String get donateWeChatSavedOnly =>
      'Saved to Photos. WeChat not detected—open Scanner manually.';

  @override
  String get donateQrSaved => 'QR code saved to Photos (Pictures/ReSDW)';

  @override
  String donateActionFailed(Object error) {
    return 'Action failed: $error';
  }

  @override
  String get donateDisclaimer =>
      'ReSDW is permanently free and open-source with no paywalled features. Make sure you use an official build.';

  @override
  String get v100MilestoneTitle => 'v1.0.0 stable release & open source';

  @override
  String get v100MilestoneNotes =>
      'ReSDW Launcher reaches v1.0.0 stable and opens its source under GPLv3 at github.com/qbhx224/ReSDW-Launcher, alongside SMAPI 4.5.2.5 and updated trilingual Compatibility Plugins.';

  @override
  String get v100OnboardingPrivacyTitle =>
      'Onboarding & privacy notice refinement';

  @override
  String get v100OnboardingPrivacyNotes =>
      'Moved the onboarding language switcher to a top-right button on page 1, removed the duplicate language setting on page 3, and updated the privacy notice to cover update checks, AI diagnosis, and Remote Co-op.';

  @override
  String get v100CommunitySupportTitle => 'Official links & voluntary support';

  @override
  String get v100CommunitySupportNotes =>
      'Updated About page links and feedback wording for the official release, and added an optional Support Development sheet with direct Alipay launch and WeChat Scanner helper.';

  @override
  String betaTapRemaining(int count) {
    return 'Tap $count more times to open the Beta channel';
  }

  @override
  String get betaChannelTitle => 'Unlock Beta Channel';

  @override
  String get betaChannelDesc =>
      'For testers only. Grants early access to beta launcher builds, SMAPI cores, and Compatibility Plugins. Back up your saves before enabling.';

  @override
  String get betaPasscodeLabel => 'Beta passcode';

  @override
  String get betaPasscodeHint => 'Enter the invite passcode';

  @override
  String get betaPasscodeEmpty => 'Please enter a passcode';

  @override
  String get betaUnlockAction => 'Verify & Enable';

  @override
  String get betaChannelUnlocked => 'Beta channel enabled';

  @override
  String get betaChannelActiveTitle => 'Beta Channel Active';

  @override
  String get betaChannelBanner => 'Receiving updates from the Beta channel';

  @override
  String get betaChannelExitConfirm =>
      'You will switch back to the stable update channel. If you installed a beta SMAPI core, you can restore the stable core from the SMAPI page.';

  @override
  String get betaExitAction => 'Leave Beta';

  @override
  String get betaChannelExited => 'Switched back to the stable channel';

  @override
  String get fontSize => 'Launcher font size';

  @override
  String get fontSizeReset => 'Reset';

  @override
  String get fontSizePreviewTitle => 'Font size preview';

  @override
  String get fontSizePreviewBody =>
      'Applies to ReSDW Launcher text only and does not change in-game Stardew Valley fonts.';

  @override
  String get v101BetaChannelTitle => 'Beta Channel & SMAPI 4.5.2.5-beta1';

  @override
  String get v101BetaChannelNotes =>
      'Tap the app icon 5 times on the About page to join or leave the passcode-gated Beta channel. Pairs with SMAPI 4.5.2.5-beta1 (PC 1.6 menu shims, Music OGG streaming, 45s decoded texture cache, slimmer core package, and game-thread resume dispatch) plus the Custom Museum Framework compatibility plugin.';

  @override
  String get v101BetaUiTitle => 'Font size slider & global auto-marquee';

  @override
  String get v101BetaUiNotes =>
      'Added a 0.80x–2.00x launcher font scale slider with live preview in Appearance, and upgraded AutoMarqueeText across all single-line labels so overflowing text scrolls automatically.';

  @override
  String get v101BetaFixesTitle => 'Save import & polish fixes';

  @override
  String get v101BetaFixesNotes =>
      'Improved main save name detection when importing from renamed or timestamped backup folders, fixed stable release-note badges, and added the Custom Museum Framework compatibility rule.';

  @override
  String get browseModsOnline => 'Browse Mods Online';

  @override
  String get updatingFromGitHub =>
      'Downloading & installing update from GitHub…';

  @override
  String directUpdateInstalled(String name) {
    return 'Updated $name';
  }

  @override
  String get v101Beta2LoadingTitle => 'Redesigned Dark Loading Dashboard';

  @override
  String get v101Beta2LoadingNotes =>
      'Rebuilt the game startup overlay into a dark two-column dashboard with phase badge, determinate progress bar, elapsed timer, warning/error pills, and a 100-line color-coded SMAPI log. Pairs with SMAPI 4.5.2.5-beta2 structured startup metrics and releases all buffers on dismiss.';

  @override
  String get v101Beta2BrowserTitle =>
      'Built-in Mod Browser & GitHub Direct Updates';

  @override
  String get v101Beta2BrowserNotes =>
      'Added a lightweight MD3-themed Mod Browser with live ColorScheme sync, tap-to-jump by Nexus mod ID or URL, long-press URL copy, automatic .zip/.7z/.rar download interception & installation, and an offline/timeout fallback card. GitHub Release mods now support one-tap direct updates.';

  @override
  String get v101Beta2FixesTitle => 'Compatibility Baseline & Polish';

  @override
  String get v101Beta2FixesNotes =>
      'Updated the bundled mod compatibility baseline to 2026.12.22.2, added application/x-zip-compressed share intent support, and resolved compiler warnings.';

  @override
  String get syncModConfigTitle => 'Sync to mod config.json';

  @override
  String syncModConfigSubtitle(String bindingKey) {
    return 'Update $bindingKey when keys change';
  }

  @override
  String syncedModConfigToast(String value) {
    return 'Synced to mod config: $value';
  }

  @override
  String get syncModConfigSkippedToast =>
      'Key saved (no matching field in mod config.json)';

  @override
  String get importMenuTitle => 'Choose import type';

  @override
  String get importOptionModTitle => 'Install Mod';

  @override
  String get importOptionModSub =>
      'Standard mod archives (with manifest.json) with smart auto-detection';

  @override
  String get importOptionPortraitTitle => 'Import HD Portraits';

  @override
  String get importOptionPortraitSub =>
      'Dedicated Portraiture pack organizer with pack listing & deletion';

  @override
  String get importOptionTranslationTitle => 'Import Translation';

  @override
  String get importOptionTranslationSub =>
      'Text i18n or image translation overlays with upgrade preservation';

  @override
  String get importOptionOverlayTitle => 'Overlay Assets into a Mod';

  @override
  String get importOptionOverlaySub =>
      'Pick a target mod first, then replace textures, maps, or audio files';

  @override
  String get portraitSheetDesc =>
      'Extracts cleanly into Portraiture/Portraits/<pack>/ (press P in-game to cycle styles). Standard CP content packs install as regular mods.';

  @override
  String get portraitMissingTitle => 'Portraiture not installed';

  @override
  String get portraitMissingBody =>
      'Loose HD portrait packs require the Portraiture mod (Nexus #999). Install it first, then return here to organize multiple portrait sets.';

  @override
  String get portraitDisabledWarning =>
      'Portraiture is currently disabled. Enable it in the Mods list after importing so your portraits load in game.';

  @override
  String get portraitDownloadAction => 'Download Portraiture';

  @override
  String get portraitPackNameLabel => 'Portrait set name (optional)';

  @override
  String get portraitPackNameHint =>
      'Leave blank to infer from archive or folder name';

  @override
  String get portraitPickFilesAction => 'Select portrait archive or PNGs';

  @override
  String portraitInstalledPacks(int count) {
    return 'Installed portrait sets ($count)';
  }

  @override
  String portraitImageCount(int count) {
    return '$count portrait images';
  }

  @override
  String get portraitDeleteTitle => 'Delete portrait set?';

  @override
  String portraitDeleteConfirm(String name) {
    return 'Delete “$name” and all its portrait images? This cannot be undone.';
  }

  @override
  String portraitDeletedToast(String name) {
    return 'Deleted portrait set “$name”';
  }

  @override
  String get pickOverlayTargetTitle => 'Select target mod for asset overlay';

  @override
  String get v101Beta3ImportTitle =>
      'Categorized Mod Import & HD Portrait Manager';

  @override
  String get v101Beta3ImportNotes =>
      'Upgraded the Mods \'+\' button into a 4-option import menu (Install Mod, Import HD Portraits, Import Translation, Overlay Assets). Added a dedicated Portraiture manager with prerequisite checks, clean pack folder organization, pack deletion, upgrade preservation, and distinct import toasts.';

  @override
  String get v101Beta3KeysTitle => 'On-Screen Key Presets & Mod Config Sync';

  @override
  String get v101Beta3KeysNotes =>
      'Added VolumeUp, VolumeDown, and additional common keys to on-screen key presets and validation. Editing a mod-linked key in the landscape editor now optionally syncs changes back to the mod\'s config.json while preserving controller bindings.';

  @override
  String get v101Beta3FixesTitle =>
      'Profile Bundle & SMAPI 4.5.2.5-beta3 Fixes';

  @override
  String get v101Beta3FixesNotes =>
      'Fixed profile bundle privacy filtering from accidentally skipping legitimate mod assets, and paired with SMAPI 4.5.2.5-beta3 fixing a farm-chooser crash when localized farm descriptions omit an ASCII underscore.';

  @override
  String get v101Beta4BundleTitle => 'Multi-Mod Translation Bundles & UI Fixes';

  @override
  String get v101Beta4BundleNotes =>
      'Automatically splits multi-component translation archives (such as SVE) and applies each sub-pack to its matching mod\'s i18n folder; fixed the Home issue banner mislabeling incompatible or patch-needed mods as duplicates; expanding a mod card now collapses the previously expanded card.';

  @override
  String get v101Beta4PluginsTitle =>
      'Wear More Rings & Custom Backpack Support';

  @override
  String get v101Beta4PluginsNotes =>
      'Updated compatibility rules for WearMoreRingsFix (supporting original PC Wear More Rings) and the new Beta plugin CustomBackpackFix (supporting Custom Backpack Framework and packs such as Pack Collection).';

  @override
  String get v101BrowserTitle => 'Built-in Mod Browser & One-Tap Install';

  @override
  String get v101BrowserNotes =>
      'Added a built-in Nexus Mods browser with quick mod-ID jump, automatic archive download interception, and one-tap install that preserves existing mod configs.';

  @override
  String get v101ImportTitle =>
      'Categorized Import, Portrait Manager & Bundle Splitting';

  @override
  String get v101ImportNotes =>
      'Redesigned import into Mod / Translation / HD Portraits / Resource Overlay flows; added a dedicated Portraiture pack manager; automatically splits multi-component translation bundles (such as SVE) into matching i18n folders.';

  @override
  String get v101PluginsTitle => 'SMAPI 4.5.2.6 & 22 Compatibility Plugins';

  @override
  String get v101PluginsNotes =>
      'Upgraded SMAPI to 4.5.2.6 (PC 1.6 menu shims, OGG music streaming, bounded 45s texture cache, structured startup metrics, and trimmed core archive); promoted WearMoreRingsFix, CustomBackpackFix, and CustomMuseumFrameworkFix to stable, and fixed CJB trash-can and multiplayer local-mod detection bugs.';

  @override
  String get v101PolishTitle => 'Font Scaling, New Loading Dashboard & Polish';

  @override
  String get v101PolishNotes =>
      'Added a 0.8x–2.0x global font scale slider, global AutoMarqueeText, and large-font layout fixes; revamped the theme-aware native loading dashboard; added comment-preserving config.json hotkey sync and Mod-page pull-to-refresh compat sync.';

  @override
  String patchFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String patchFilterModFixes(int count) {
    return 'Mod Fixes ($count)';
  }

  @override
  String patchFilterEnhancements(int count) {
    return 'Enhancements ($count)';
  }

  @override
  String get showAllPatches => 'Show all';

  @override
  String get translateConfigKeys => 'Translate options';

  @override
  String get showOriginalConfigKeys => 'Show original keys';

  @override
  String get starterGuideTitle => 'Starter Guide';

  @override
  String get starterGuideSubtitle => 'Take a step-by-step tour of the launcher';

  @override
  String get guideSkip => 'Skip';

  @override
  String get guidePrevious => 'Back';

  @override
  String get guideNext => 'Next';

  @override
  String get guideFinish => 'Get started';

  @override
  String guideStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get guideStepStartTitle => 'Launch & Mod Profiles';

  @override
  String get guideStepStartDesc =>
      'Once the game and SMAPI are ready, tap here to play. Use the profile bar above to switch mod sets or launch vanilla anytime.';

  @override
  String get guideStepSmapiCoreTitle => 'Install & Update SMAPI';

  @override
  String get guideStepSmapiCoreDesc =>
      'Download or update SMAPI online in one tap, import a local SMAPI archive, or repair game files if something goes wrong.';

  @override
  String get guideStepSmapiToolsTitle => 'Compatibility Plugins & Logs';

  @override
  String get guideStepSmapiToolsDesc =>
      'Install and update Android Compatibility Plugins for PC mods here. If the game crashes, open Logs & Troubleshooting for error details or AI diagnosis.';

  @override
  String get guideStepModsTitle => 'Browse & Import Mods';

  @override
  String get guideStepModsDesc =>
      'Use these buttons to browse Nexus Mods with background downloads, manage active downloads, or import local mod, translation, and portrait archives.';

  @override
  String get guideStepSavesTitle => 'Import & Back Up Saves';

  @override
  String get guideStepSavesDesc =>
      'Tap here to import a save archive. Expand any save card to back up, export, or launch directly with a specific mod profile.';

  @override
  String get guideStepSettingsTitle => 'Settings & Replay Tour';

  @override
  String get guideStepSettingsDesc =>
      'Adjust theme, font size, download mirrors, AI diagnosis, and Remote Co-op here. Open About anytime to replay this starter guide.';

  @override
  String get onboardingPluginsTitle => 'Recommended Plugins';

  @override
  String get onboardingPluginsAdvice =>
      'These Compatibility Plugins are independent of the game and install automatically in the background when you enter the launcher. You can toggle or remove them anytime under SMAPI → Compatibility Plugins. Mod-specific fixes are suggested automatically when matching mods are installed.';

  @override
  String get onboardingPluginsRecommendedSection =>
      'Recommended (selected by default)';

  @override
  String get onboardingPluginsOptionalSection => 'Optional add-ons';

  @override
  String get onboardingPluginInstalledTag => 'Installed';

  @override
  String get onboardingPluginScreenKeyTitle => 'Screen Key Overlay';

  @override
  String get onboardingPluginScreenKeyDesc =>
      'Add customizable on-screen hotkeys for PC mods that require keyboard shortcuts.';

  @override
  String get onboardingPluginMenuAutoFitTitle => 'Menu Auto-Fit';

  @override
  String get onboardingPluginMenuAutoFitDesc =>
      'Automatically scales oversized PC mod menus to fit centered on phone screens.';

  @override
  String get onboardingPluginMobileUiTitle => 'Mobile Mod UI Fix';

  @override
  String get onboardingPluginMobileUiDesc =>
      'Adds soft-keyboard input, touch scrolling, clipboard, and missing back buttons to mod UIs.';

  @override
  String get onboardingPluginTitleExitTitle => 'Title Exit Button';

  @override
  String get onboardingPluginTitleExitDesc =>
      'Adds a Stardew-style exit button on the title screen to return cleanly to the launcher.';

  @override
  String get onboardingPluginSmartSaveTitle => 'Smart Save Backup';

  @override
  String get onboardingPluginSmartSaveDesc =>
      'Quick-save anytime during the day without overwriting your 6:00 AM main save.';

  @override
  String get onboardingPluginHeavyPerfTitle => 'Heavy Mod Perf Fix';

  @override
  String get onboardingPluginHeavyPerfDesc =>
      'Optimizes heavy mod updates and frees idle texture memory to reduce crashes.';

  @override
  String get onboardingPluginCoopTitle => 'Mobile Co-op Enhancer';

  @override
  String get onboardingPluginCoopDesc =>
      'Optional: unlocks the Co-op menu for LAN and remote multiplayer sessions.';

  @override
  String get onboardingPluginJoypadTitle => 'Virtual Joypad Enhancer';

  @override
  String get onboardingPluginJoypadDesc =>
      'Optional: upgraded virtual joystick and action wheel with 360° slingshot aiming.';

  @override
  String onboardingInstallAndStart(int count) {
    return 'Install & start ($count)';
  }

  @override
  String onboardingPluginsInstallingToast(int count) {
    return 'Installing $count selected Compatibility Plugins in background…';
  }

  @override
  String onboardingPluginsInstalledToast(int count) {
    return 'Installed $count Compatibility Plugins';
  }

  @override
  String onboardingPluginsPartialToast(int installed, int failed) {
    return 'Installed $installed plugins, $failed failed (retry anytime under Compatibility Plugins)';
  }

  @override
  String backingUpFile(Object batchPrefix, Object fileName) {
    return 'Backing up$batchPrefix: $fileName';
  }

  @override
  String backingUpArchive(Object batchPrefix) {
    return 'Backing up$batchPrefix…';
  }

  @override
  String exportingFile(Object batchPrefix, Object fileName) {
    return 'Exporting$batchPrefix: $fileName';
  }

  @override
  String exportingArchive(Object batchPrefix) {
    return 'Packing mod pack$batchPrefix…';
  }

  @override
  String restoringFile(Object fileName) {
    return 'Restoring: $fileName';
  }

  @override
  String get restoringArchive => 'Restoring backup…';

  @override
  String get processingTask => 'Processing files, please wait…';

  @override
  String get largePackHint =>
      'Large archives take longer to compress and pack. Please wait and keep the launcher open.';

  @override
  String get v102DownloadsTitle =>
      'Background Mod Downloads, 3-Layer Stack & Immersive Translation';

  @override
  String get v102DownloadsNotes =>
      'Built-in browser downloads now run in a background queue with dedup, custom folder, Installed UniqueID matching, and Android 16+ Live Updates progress capsules; Mod Downloads uses an independent 3-layer native back stack; Simplified Chinese UI adds immersive dual-language Nexus translation.';

  @override
  String get v102GuideProgressTitle =>
      'Starter Spotlight Guide, Global Pack Progress & Config Upgrades';

  @override
  String get v102GuideProgressNotes =>
      'Added a Recommended Compatibility Plugins picker to onboarding and a 6-step cross-tab spotlight tour (replayable under About); added a global real-time progress overlay for mod backups, bundle exports, and restores; config editor adds string-bool switches, bilingual keys, and fallback i18n preservation on mod upgrades.';

  @override
  String get v102SmapiTitle =>
      'SMAPI 4.5.2.7 Universal PC-to-Android Rewriter & Host Hardening';

  @override
  String get v102SmapiNotes =>
      'Upgraded SMAPI to 4.5.2.7 with universal PC-to-Android IL rewrite rules, desktop shims, and public shim visibility for higher PC mod compatibility; hardened plugin rewriter timing and save archive ordering.';

  @override
  String get v102PluginsTitle =>
      'SDV-Radiance Optimizer, Virtual Cursor & Compatibility Plugins Update';

  @override
  String get v102PluginsNotes =>
      'Shipped SDV-Radiance mobile optimizer and Virtual Joypad Enhancer (with coexisting virtual mouse cursor); added long-press emote customization and full AT touch support in MobileModUiFix; hardened Shared and 9 core Compatibility Plugins.';
}
