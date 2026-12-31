import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ];

  /// No description provided for @invalidModUpdates.
  ///
  /// In zh, this message translates to:
  /// **'模组更新检查回包无效'**
  String get invalidModUpdates;

  /// No description provided for @invalidLaunchCheck.
  ///
  /// In zh, this message translates to:
  /// **'启动兼容性检查回包无效'**
  String get invalidLaunchCheck;

  /// No description provided for @patchNotConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁操作未确认成功'**
  String get patchNotConfirmed;

  /// No description provided for @toggleMods.
  ///
  /// In zh, this message translates to:
  /// **'批量开关模组'**
  String get toggleMods;

  /// No description provided for @deleteMods.
  ///
  /// In zh, this message translates to:
  /// **'批量删除模组'**
  String get deleteMods;

  /// No description provided for @translationNotConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'应用汉化失败：服务未确认操作成功'**
  String get translationNotConfirmed;

  /// No description provided for @backupMods.
  ///
  /// In zh, this message translates to:
  /// **'批量备份模组'**
  String get backupMods;

  /// No description provided for @missingBackupPath.
  ///
  /// In zh, this message translates to:
  /// **'批量备份模组回包缺少有效的 backupPath'**
  String get missingBackupPath;

  /// No description provided for @invalidModFolder.
  ///
  /// In zh, this message translates to:
  /// **'模组目录检查回包无效'**
  String get invalidModFolder;

  /// No description provided for @invalidConfig.
  ///
  /// In zh, this message translates to:
  /// **'配置解析回包无效'**
  String get invalidConfig;

  /// No description provided for @missingConfigFields.
  ///
  /// In zh, this message translates to:
  /// **'配置解析回包缺少字段或规范化文本'**
  String get missingConfigFields;

  /// No description provided for @aliasNotSaved.
  ///
  /// In zh, this message translates to:
  /// **'保存模组别名失败'**
  String get aliasNotSaved;

  /// No description provided for @restoreBackup.
  ///
  /// In zh, this message translates to:
  /// **'恢复备份'**
  String get restoreBackup;

  /// No description provided for @invalidAiDiagnosis.
  ///
  /// In zh, this message translates to:
  /// **'AI 诊断返回了无效结果'**
  String get invalidAiDiagnosis;

  /// No description provided for @invalidUpdateResponse.
  ///
  /// In zh, this message translates to:
  /// **'启动器更新响应格式异常'**
  String get invalidUpdateResponse;

  /// No description provided for @invalidInstallerResponse.
  ///
  /// In zh, this message translates to:
  /// **'安装包调起响应格式异常'**
  String get invalidInstallerResponse;

  /// No description provided for @rpcNotConfirmed.
  ///
  /// In zh, this message translates to:
  /// **'{action}回包无效：服务未确认操作成功'**
  String rpcNotConfirmed(Object action);

  /// No description provided for @rpcInvalidCount.
  ///
  /// In zh, this message translates to:
  /// **'{action}回包无效：{field} 必须是非负整数'**
  String rpcInvalidCount(Object action, Object field);

  /// No description provided for @missingLauncherStatus.
  ///
  /// In zh, this message translates to:
  /// **'未收到启动器状态'**
  String get missingLauncherStatus;

  /// No description provided for @refreshFailed.
  ///
  /// In zh, this message translates to:
  /// **'刷新状态失败：{error}'**
  String refreshFailed(Object error);

  /// No description provided for @launcherSkipped.
  ///
  /// In zh, this message translates to:
  /// **'已忽略 v{version}，可在「关于软件」随时更新'**
  String launcherSkipped(Object version);

  /// No description provided for @launchFailed.
  ///
  /// In zh, this message translates to:
  /// **'启动失败：{error}'**
  String launchFailed(Object error);

  /// No description provided for @legacyXnbModsUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'不支持旧版 XNB Mod'**
  String get legacyXnbModsUnsupported;

  /// No description provided for @legacyXnbDetail.
  ///
  /// In zh, this message translates to:
  /// **'检测到旧版 XNB 替换文件，已拒绝安装。\n\n自《星露谷物语》1.4 起，通过直接替换游戏 .xnb 文件修改内容的方式已被 Content Patcher（CP）内容包替代。旧版 XNB 文件既无法在 SMAPI 模组目录生效，也容易引发版本冲突或闪退。\n\n建议改用带有 manifest.json 的 CP（Content Patcher）版 Mod。'**
  String get legacyXnbDetail;

  /// No description provided for @blockedFiles.
  ///
  /// In zh, this message translates to:
  /// **'已拦截的文件（{count}）：'**
  String blockedFiles(Object count);

  /// No description provided for @totalFiles.
  ///
  /// In zh, this message translates to:
  /// **'…等共 {count} 个文件'**
  String totalFiles(Object count);

  /// No description provided for @gotIt.
  ///
  /// In zh, this message translates to:
  /// **'我知道了'**
  String get gotIt;

  /// No description provided for @translationPack.
  ///
  /// In zh, this message translates to:
  /// **'汉化包'**
  String get translationPack;

  /// No description provided for @appliedTranslationTo.
  ///
  /// In zh, this message translates to:
  /// **'已为「{targetName}」应用汉化'**
  String appliedTranslationTo(Object targetName);

  /// No description provided for @couldNotApplyTranslation.
  ///
  /// In zh, this message translates to:
  /// **'应用汉化失败：{error}'**
  String couldNotApplyTranslation(Object error);

  /// No description provided for @importedProfile.
  ///
  /// In zh, this message translates to:
  /// **'导入的方案'**
  String get importedProfile;

  /// No description provided for @missingProfileMods.
  ///
  /// In zh, this message translates to:
  /// **'方案「{profileName}」缺少 {count} 个模组'**
  String missingProfileMods(Object profileName, int count);

  /// No description provided for @installMissingMods.
  ///
  /// In zh, this message translates to:
  /// **'本机已有 {matchedCount} 个，请补装下面这些模组（或让好友用「打包模组一起分享」）'**
  String installMissingMods(Object matchedCount);

  /// No description provided for @missingModList.
  ///
  /// In zh, this message translates to:
  /// **'方案「{profileName}」缺少的模组清单：\n{lines}'**
  String missingModList(Object profileName, Object lines);

  /// No description provided for @missingModsCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制缺失模组清单'**
  String get missingModsCopied;

  /// No description provided for @copyList.
  ///
  /// In zh, this message translates to:
  /// **'复制清单'**
  String get copyList;

  /// No description provided for @ok.
  ///
  /// In zh, this message translates to:
  /// **'知道了'**
  String get ok;

  /// No description provided for @saveSettingsFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存设置失败：{error}'**
  String saveSettingsFailed(Object error);

  /// No description provided for @preparingToLaunch.
  ///
  /// In zh, this message translates to:
  /// **'正在准备启动游戏...'**
  String get preparingToLaunch;

  /// No description provided for @modsMayCrashTheGame.
  ///
  /// In zh, this message translates to:
  /// **'检测到高危不兼容模组'**
  String get modsMayCrashTheGame;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @launchAnyway.
  ///
  /// In zh, this message translates to:
  /// **'仍要启动'**
  String get launchAnyway;

  /// No description provided for @disableAndPlay.
  ///
  /// In zh, this message translates to:
  /// **'禁用并启动'**
  String get disableAndPlay;

  /// No description provided for @modFolderNoLongerExists.
  ///
  /// In zh, this message translates to:
  /// **'该模组目录已不存在'**
  String get modFolderNoLongerExists;

  /// No description provided for @couldNotOpenMod.
  ///
  /// In zh, this message translates to:
  /// **'查看模组失败：{error}'**
  String couldNotOpenMod(Object error);

  /// No description provided for @pressBackAgainToExit.
  ///
  /// In zh, this message translates to:
  /// **'再按一次返回退出'**
  String get pressBackAgainToExit;

  /// No description provided for @couldNotLoadGameStatus.
  ///
  /// In zh, this message translates to:
  /// **'未能读取启动环境状态'**
  String get couldNotLoadGameStatus;

  /// No description provided for @retryStatusHint.
  ///
  /// In zh, this message translates to:
  /// **'请检查存储权限或点击重试重新加载'**
  String get retryStatusHint;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;

  /// No description provided for @chooseAModToTranslate.
  ///
  /// In zh, this message translates to:
  /// **'选择要汉化的模组'**
  String get chooseAModToTranslate;

  /// No description provided for @chooseTranslationTarget.
  ///
  /// In zh, this message translates to:
  /// **'「{sourceName}」（{fileCount} 个文件），请点选目标模组'**
  String chooseTranslationTarget(Object sourceName, int fileCount);

  /// No description provided for @installedModSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索已安装的模组名称或 ID…'**
  String get installedModSearchHint;

  /// No description provided for @noMatchingInstalledMods.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的已安装模组'**
  String get noMatchingInstalledMods;

  /// No description provided for @importingFile.
  ///
  /// In zh, this message translates to:
  /// **'正在导入{batchPrefix}：{fileName}'**
  String importingFile(Object batchPrefix, Object fileName);

  /// No description provided for @importingArchive.
  ///
  /// In zh, this message translates to:
  /// **'正在导入压缩包{batchPrefix}'**
  String importingArchive(Object batchPrefix);

  /// No description provided for @processingArchive.
  ///
  /// In zh, this message translates to:
  /// **'正在处理压缩包内容…'**
  String get processingArchive;

  /// No description provided for @largeArchiveHint.
  ///
  /// In zh, this message translates to:
  /// **'大型压缩包解压耗时较长，请耐心等待，期间请勿关闭启动器'**
  String get largeArchiveHint;

  /// No description provided for @navMods.
  ///
  /// In zh, this message translates to:
  /// **'Mod'**
  String get navMods;

  /// No description provided for @saves.
  ///
  /// In zh, this message translates to:
  /// **'存档'**
  String get saves;

  /// No description provided for @play.
  ///
  /// In zh, this message translates to:
  /// **'启动'**
  String get play;

  /// No description provided for @settings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settings;

  /// No description provided for @game32BitTitle.
  ///
  /// In zh, this message translates to:
  /// **'游戏安装包为 32 位版本'**
  String get game32BitTitle;

  /// No description provided for @missing64BitGamePackage.
  ///
  /// In zh, this message translates to:
  /// **'游戏安装包缺少 64 位分包'**
  String get missing64BitGamePackage;

  /// No description provided for @missingGameAssets.
  ///
  /// In zh, this message translates to:
  /// **'游戏安装包缺少资源分包'**
  String get missingGameAssets;

  /// No description provided for @deviceLacks64BitSupport.
  ///
  /// In zh, this message translates to:
  /// **'当前设备不支持 64 位运行'**
  String get deviceLacks64BitSupport;

  /// No description provided for @cannotReadGamePackage.
  ///
  /// In zh, this message translates to:
  /// **'无法读取游戏安装包'**
  String get cannotReadGamePackage;

  /// No description provided for @unsupportedGameVersion.
  ///
  /// In zh, this message translates to:
  /// **'当前游戏版本不支持启动'**
  String get unsupportedGameVersion;

  /// No description provided for @game32BitDetail.
  ///
  /// In zh, this message translates to:
  /// **'检测到版本{verText} 为 32 位（armeabi-v7a）包，请重新安装 64 位（arm64-v8a）完整安装包'**
  String game32BitDetail(Object verText);

  /// No description provided for @gameMissingArmDetail.
  ///
  /// In zh, this message translates to:
  /// **'检测到版本{verText}，但缺少 64 位（arm64-v8a）分包，请使用分包安装器完整安装 APKS / XAPK'**
  String gameMissingArmDetail(Object verText);

  /// No description provided for @gameMissingContentDetail.
  ///
  /// In zh, this message translates to:
  /// **'检测到版本{verText}，但缺少游戏资源分包（Content），请重新完整安装游戏本体'**
  String gameMissingContentDetail(Object verText);

  /// No description provided for @device32BitDetail.
  ///
  /// In zh, this message translates to:
  /// **'需要 64 位（arm64-v8a）安卓设备才能启动 SMAPI'**
  String get device32BitDetail;

  /// No description provided for @gameUnreadableDetail.
  ///
  /// In zh, this message translates to:
  /// **'检测到版本{verText}，但未能读取游戏分包内容，请重新安装游戏本体后刷新'**
  String gameUnreadableDetail(Object verText);

  /// No description provided for @gameVersionDetail.
  ///
  /// In zh, this message translates to:
  /// **'检测到版本 {gameVersion}，请更新至 {minVer} 及以上'**
  String gameVersionDetail(Object gameVersion, Object minVer);

  /// No description provided for @game32BitBadge.
  ///
  /// In zh, this message translates to:
  /// **'v{gameVersion} · 仅 32 位'**
  String game32BitBadge(Object gameVersion);

  /// No description provided for @gameMissingArmBadge.
  ///
  /// In zh, this message translates to:
  /// **'v{gameVersion} · 缺 64 位分包'**
  String gameMissingArmBadge(Object gameVersion);

  /// No description provided for @gameMissingContentBadge.
  ///
  /// In zh, this message translates to:
  /// **'v{gameVersion} · 缺资源分包'**
  String gameMissingContentBadge(Object gameVersion);

  /// No description provided for @game32BitDevice.
  ///
  /// In zh, this message translates to:
  /// **'设备非 64 位'**
  String get game32BitDevice;

  /// No description provided for @gameUnreadableBadge.
  ///
  /// In zh, this message translates to:
  /// **'v{gameVersion} · 无法读取'**
  String gameUnreadableBadge(Object gameVersion);

  /// No description provided for @gameUpdateBadge.
  ///
  /// In zh, this message translates to:
  /// **'v{gameVersion} · 需更新'**
  String gameUpdateBadge(Object gameVersion);

  /// No description provided for @morning.
  ///
  /// In zh, this message translates to:
  /// **'上午'**
  String get morning;

  /// No description provided for @afternoon.
  ///
  /// In zh, this message translates to:
  /// **'下午'**
  String get afternoon;

  /// No description provided for @evening.
  ///
  /// In zh, this message translates to:
  /// **'晚上'**
  String get evening;

  /// No description provided for @lateNight.
  ///
  /// In zh, this message translates to:
  /// **'凌晨'**
  String get lateNight;

  /// No description provided for @invalidFieldNumber.
  ///
  /// In zh, this message translates to:
  /// **'「{key}」请输入有效数字'**
  String invalidFieldNumber(Object key);

  /// No description provided for @noEditableFields.
  ///
  /// In zh, this message translates to:
  /// **'这份配置没有可编辑的顶层字段，请使用代码视图'**
  String get noEditableFields;

  /// No description provided for @configurationCannotBeEmpty.
  ///
  /// In zh, this message translates to:
  /// **'配置内容不能为空'**
  String get configurationCannotBeEmpty;

  /// No description provided for @saveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存失败：{message}'**
  String saveFailed(Object message);

  /// No description provided for @modSettingsSafeSave.
  ///
  /// In zh, this message translates to:
  /// **'模组配置（保存时自动防损坏）'**
  String get modSettingsSafeSave;

  /// No description provided for @codeView.
  ///
  /// In zh, this message translates to:
  /// **'代码视图'**
  String get codeView;

  /// No description provided for @formView.
  ///
  /// In zh, this message translates to:
  /// **'常规视图'**
  String get formView;

  /// No description provided for @enterAValidNumber.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效数字'**
  String get enterAValidNumber;

  /// No description provided for @working.
  ///
  /// In zh, this message translates to:
  /// **'处理中...'**
  String get working;

  /// No description provided for @saveConfig.
  ///
  /// In zh, this message translates to:
  /// **'保存配置'**
  String get saveConfig;

  /// No description provided for @manageMods.
  ///
  /// In zh, this message translates to:
  /// **'Mod 管理'**
  String get manageMods;

  /// No description provided for @switchModProfile.
  ///
  /// In zh, this message translates to:
  /// **'切换模组方案'**
  String get switchModProfile;

  /// No description provided for @importModArchives.
  ///
  /// In zh, this message translates to:
  /// **'导入 Mod 压缩包'**
  String get importModArchives;

  /// No description provided for @justNow.
  ///
  /// In zh, this message translates to:
  /// **'刚刚'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{inMinutes} 分钟前'**
  String minutesAgo(Object inMinutes);

  /// No description provided for @hoursAgo.
  ///
  /// In zh, this message translates to:
  /// **'{inHours} 小时前'**
  String hoursAgo(Object inHours);

  /// No description provided for @monthDay.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日'**
  String monthDay(Object month, Object day);

  /// No description provided for @modUpdateCount.
  ///
  /// In zh, this message translates to:
  /// **'发现 {count} 个模组有新版本'**
  String modUpdateCount(int count);

  /// No description provided for @lastChecked.
  ///
  /// In zh, this message translates to:
  /// **'上次检查 {lastChecked}'**
  String lastChecked(Object lastChecked);

  /// No description provided for @ignore.
  ///
  /// In zh, this message translates to:
  /// **'忽略'**
  String get ignore;

  /// No description provided for @website.
  ///
  /// In zh, this message translates to:
  /// **'官网'**
  String get website;

  /// No description provided for @newModVersion.
  ///
  /// In zh, this message translates to:
  /// **'发现新版 v{latestVersion} · {source}'**
  String newModVersion(Object latestVersion, Object source);

  /// No description provided for @modVersionAvailable.
  ///
  /// In zh, this message translates to:
  /// **'新版 v{latestVersion} 可用 · {source}'**
  String modVersionAvailable(Object latestVersion, Object source);

  /// No description provided for @download.
  ///
  /// In zh, this message translates to:
  /// **'前往下载'**
  String get download;

  /// No description provided for @untestedUpdateWarning.
  ///
  /// In zh, this message translates to:
  /// **'新版尚未实测适配（已测至 v{maxVersion}），更新前建议先备份'**
  String untestedUpdateWarning(Object maxVersion);

  /// No description provided for @editModAlias.
  ///
  /// In zh, this message translates to:
  /// **'修改 Mod 别名'**
  String get editModAlias;

  /// No description provided for @originalName.
  ///
  /// In zh, this message translates to:
  /// **'原名称：{originalName}'**
  String originalName(Object originalName);

  /// No description provided for @customAlias.
  ///
  /// In zh, this message translates to:
  /// **'自定义别名'**
  String get customAlias;

  /// No description provided for @leaveBlankToReset.
  ///
  /// In zh, this message translates to:
  /// **'如：自动化、美化家具（留空恢复默认）'**
  String get leaveBlankToReset;

  /// No description provided for @restoreDefault.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get restoreDefault;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @contentPack.
  ///
  /// In zh, this message translates to:
  /// **'内容包'**
  String get contentPack;

  /// No description provided for @frameworkPack.
  ///
  /// In zh, this message translates to:
  /// **'{tag} 内容包'**
  String frameworkPack(Object tag);

  /// No description provided for @modUpdateAlerts.
  ///
  /// In zh, this message translates to:
  /// **'忽略模组更新提醒'**
  String get modUpdateAlerts;

  /// No description provided for @skipTheseUpdates.
  ///
  /// In zh, this message translates to:
  /// **'忽略这次更新'**
  String get skipTheseUpdates;

  /// No description provided for @skipVersionCount.
  ///
  /// In zh, this message translates to:
  /// **'跳过当前 {count} 个模组的最新版本，有更高版本再提醒'**
  String skipVersionCount(int count);

  /// No description provided for @muteTheseMods.
  ///
  /// In zh, this message translates to:
  /// **'永不提醒这些模组'**
  String get muteTheseMods;

  /// No description provided for @muteModsDetail.
  ///
  /// In zh, this message translates to:
  /// **'仅针对当前这 {count} 个已装模组，删除重装或新装模组仍会提醒'**
  String muteModsDetail(int count);

  /// No description provided for @muteModUpdates.
  ///
  /// In zh, this message translates to:
  /// **'忽略此模组更新'**
  String get muteModUpdates;

  /// No description provided for @skipThisVersion.
  ///
  /// In zh, this message translates to:
  /// **'这次不更新'**
  String get skipThisVersion;

  /// No description provided for @skipVersionDetail.
  ///
  /// In zh, this message translates to:
  /// **'跳过 v{latestVersion}，有更高版本再提醒'**
  String skipVersionDetail(Object latestVersion);

  /// No description provided for @muteUpdates.
  ///
  /// In zh, this message translates to:
  /// **'忽略更新'**
  String get muteUpdates;

  /// No description provided for @stopUpdateAlertsForThisMod.
  ///
  /// In zh, this message translates to:
  /// **'以后不再提醒此模组更新'**
  String get stopUpdateAlertsForThisMod;

  /// No description provided for @couldNotSaveAlerts.
  ///
  /// In zh, this message translates to:
  /// **'保存更新提醒失败：{error}'**
  String couldNotSaveAlerts(Object error);

  /// No description provided for @couldNotOpenDownloadPage.
  ///
  /// In zh, this message translates to:
  /// **'打开下载页失败：{error}'**
  String couldNotOpenDownloadPage(Object error);

  /// No description provided for @modNoLongerListed.
  ///
  /// In zh, this message translates to:
  /// **'该模组已不在当前列表中'**
  String get modNoLongerListed;

  /// No description provided for @cannotLocateModTryAgain.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法定位该模组，请重试'**
  String get cannotLocateModTryAgain;

  /// No description provided for @selectionAlreadyEnabled.
  ///
  /// In zh, this message translates to:
  /// **'所选模组均已启用'**
  String get selectionAlreadyEnabled;

  /// No description provided for @selectionAlreadyDisabled.
  ///
  /// In zh, this message translates to:
  /// **'所选模组均已禁用'**
  String get selectionAlreadyDisabled;

  /// No description provided for @modsEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已批量启用 {changed} 个模组'**
  String modsEnabled(int changed);

  /// No description provided for @modsDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已批量禁用 {changed} 个模组'**
  String modsDisabled(int changed);

  /// No description provided for @batchActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'批量操作失败：{error}'**
  String batchActionFailed(Object error);

  /// No description provided for @modsBackedUp.
  ///
  /// In zh, this message translates to:
  /// **'已备份 {count} 个模组，可在「设置 → 备份管理」恢复或分享'**
  String modsBackedUp(int count);

  /// No description provided for @batchBackupFailed.
  ///
  /// In zh, this message translates to:
  /// **'批量备份失败：{error}'**
  String batchBackupFailed(Object error);

  /// No description provided for @confirmDeleteMods.
  ///
  /// In zh, this message translates to:
  /// **'确认删除模组'**
  String get confirmDeleteMods;

  /// No description provided for @deleteModsDetail.
  ///
  /// In zh, this message translates to:
  /// **'将永久删除已选中的 {count} 个模组，删除后无法恢复。'**
  String deleteModsDetail(int count);

  /// No description provided for @deleteCount.
  ///
  /// In zh, this message translates to:
  /// **'删除 ({count})'**
  String deleteCount(Object count);

  /// No description provided for @modsDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除 {deleted} 个模组'**
  String modsDeleted(int deleted);

  /// No description provided for @batchDeletionFailed.
  ///
  /// In zh, this message translates to:
  /// **'批量删除失败：{error}'**
  String batchDeletionFailed(Object error);

  /// No description provided for @actionFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败：{error}'**
  String actionFailed(Object error);

  /// No description provided for @dependencyEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已开启所需前置：{uniqueId}'**
  String dependencyEnabled(Object uniqueId);

  /// No description provided for @dependencyMissing.
  ///
  /// In zh, this message translates to:
  /// **'未找到所需前置：{uniqueId}'**
  String dependencyMissing(Object uniqueId);

  /// No description provided for @couldNotEnable.
  ///
  /// In zh, this message translates to:
  /// **'开启失败：{error}'**
  String couldNotEnable(Object error);

  /// No description provided for @defaultNameRestored.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认名称'**
  String get defaultNameRestored;

  /// No description provided for @aliasSetTo.
  ///
  /// In zh, this message translates to:
  /// **'已将别名设为「{saved}」'**
  String aliasSetTo(Object saved);

  /// No description provided for @couldNotSaveAlias.
  ///
  /// In zh, this message translates to:
  /// **'保存别名失败：{error}'**
  String couldNotSaveAlias(Object error);

  /// No description provided for @backupComplete.
  ///
  /// In zh, this message translates to:
  /// **'备份完成，可在「设置 → 备份管理」查看'**
  String get backupComplete;

  /// No description provided for @backupFailed.
  ///
  /// In zh, this message translates to:
  /// **'备份失败：{error}'**
  String backupFailed(Object error);

  /// No description provided for @deleteModDetail.
  ///
  /// In zh, this message translates to:
  /// **'将永久删除「{displayName}」，删除后无法恢复。'**
  String deleteModDetail(Object displayName);

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// No description provided for @modDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除 {displayName}'**
  String modDeleted(Object displayName);

  /// No description provided for @couldNotDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除失败：{error}'**
  String couldNotDelete(Object error);

  /// No description provided for @savedSettingsFor.
  ///
  /// In zh, this message translates to:
  /// **'已保存 {name} 配置'**
  String savedSettingsFor(Object name);

  /// No description provided for @couldNotLoadSettings.
  ///
  /// In zh, this message translates to:
  /// **'读取配置失败：{error}'**
  String couldNotLoadSettings(Object error);

  /// No description provided for @recent.
  ///
  /// In zh, this message translates to:
  /// **'最近'**
  String get recent;

  /// No description provided for @name.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get name;

  /// No description provided for @issues.
  ///
  /// In zh, this message translates to:
  /// **'异常'**
  String get issues;

  /// No description provided for @update.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get update;

  /// No description provided for @sort.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get sort;

  /// No description provided for @defaultOrder.
  ///
  /// In zh, this message translates to:
  /// **'默认顺序'**
  String get defaultOrder;

  /// No description provided for @sortDefaultHint.
  ///
  /// In zh, this message translates to:
  /// **'损坏置顶，已开启的模组排在前面'**
  String get sortDefaultHint;

  /// No description provided for @updatesFirst.
  ///
  /// In zh, this message translates to:
  /// **'有更新优先'**
  String get updatesFirst;

  /// No description provided for @sortUpdatesHint.
  ///
  /// In zh, this message translates to:
  /// **'有新版本的模组排在前面'**
  String get sortUpdatesHint;

  /// No description provided for @recentlyInstalled.
  ///
  /// In zh, this message translates to:
  /// **'最近安装'**
  String get recentlyInstalled;

  /// No description provided for @sortRecentHint.
  ///
  /// In zh, this message translates to:
  /// **'最新导入或刚更新的模组排在最前'**
  String get sortRecentHint;

  /// No description provided for @sortByName.
  ///
  /// In zh, this message translates to:
  /// **'按名称排序'**
  String get sortByName;

  /// No description provided for @sortNameHint.
  ///
  /// In zh, this message translates to:
  /// **'按模组名称 A–Z 字母顺序排列'**
  String get sortNameHint;

  /// No description provided for @issuesFirst.
  ///
  /// In zh, this message translates to:
  /// **'异常优先'**
  String get issuesFirst;

  /// No description provided for @sortIssuesHint.
  ///
  /// In zh, this message translates to:
  /// **'优先显示兼容问题、损坏、缺前置或重复的模组'**
  String get sortIssuesHint;

  /// No description provided for @sortMods.
  ///
  /// In zh, this message translates to:
  /// **'模组排序方式'**
  String get sortMods;

  /// No description provided for @noModsInstalled.
  ///
  /// In zh, this message translates to:
  /// **'还没有安装模组'**
  String get noModsInstalled;

  /// No description provided for @noMatchingMods.
  ///
  /// In zh, this message translates to:
  /// **'没有找到匹配的模组'**
  String get noMatchingMods;

  /// No description provided for @modImportHint.
  ///
  /// In zh, this message translates to:
  /// **'点击右上角 + 号可单选或多选批量导入压缩包（支持 .zip / .7z / .rar），系统会自动识别类型并检查前置。'**
  String get modImportHint;

  /// No description provided for @noModsHint.
  ///
  /// In zh, this message translates to:
  /// **'请尝试清空搜索内容或切换筛选条件。'**
  String get noModsHint;

  /// No description provided for @exitSelection.
  ///
  /// In zh, this message translates to:
  /// **'退出多选'**
  String get exitSelection;

  /// No description provided for @selectedCount.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 项'**
  String selectedCount(Object count);

  /// No description provided for @clearAll.
  ///
  /// In zh, this message translates to:
  /// **'全不选'**
  String get clearAll;

  /// No description provided for @selectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get selectAll;

  /// No description provided for @temporaryChanges.
  ///
  /// In zh, this message translates to:
  /// **'临时调整'**
  String get temporaryChanges;

  /// No description provided for @defaultProfile.
  ///
  /// In zh, this message translates to:
  /// **'默认方案'**
  String get defaultProfile;

  /// No description provided for @couldNotOpenPicker.
  ///
  /// In zh, this message translates to:
  /// **'打开选择器失败：{error}'**
  String couldNotOpenPicker(Object error);

  /// No description provided for @modSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索模组、别名、作者'**
  String get modSearchHint;

  /// No description provided for @filters.
  ///
  /// In zh, this message translates to:
  /// **'筛选条件'**
  String get filters;

  /// No description provided for @allCount.
  ///
  /// In zh, this message translates to:
  /// **'全部 {all}'**
  String allCount(Object all);

  /// No description provided for @updateCount.
  ///
  /// In zh, this message translates to:
  /// **'可更新 {updatable}'**
  String updateCount(Object updatable);

  /// No description provided for @enabledCount.
  ///
  /// In zh, this message translates to:
  /// **'已开 {enabled}'**
  String enabledCount(Object enabled);

  /// No description provided for @disabledCount.
  ///
  /// In zh, this message translates to:
  /// **'已关 {disabled}'**
  String disabledCount(Object disabled);

  /// No description provided for @issuesCount.
  ///
  /// In zh, this message translates to:
  /// **'异常 {issues}'**
  String issuesCount(Object issues);

  /// No description provided for @configurableCount.
  ///
  /// In zh, this message translates to:
  /// **'可调配置 {configurableCount}'**
  String configurableCount(Object configurableCount);

  /// No description provided for @packCount.
  ///
  /// In zh, this message translates to:
  /// **'内容包 {contentPackCount}'**
  String packCount(Object contentPackCount);

  /// No description provided for @reset.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get reset;

  /// No description provided for @incompatibleCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个不兼容模组'**
  String incompatibleCount(Object count);

  /// No description provided for @requiringCompatibilityPatches.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个模组需配兼容性补丁'**
  String requiringCompatibilityPatches(Object count);

  /// No description provided for @requiringNewerSmapi.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个模组需升级 SMAPI'**
  String requiringNewerSmapi(Object count);

  /// No description provided for @needingReview.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个模组需留意'**
  String needingReview(Object count);

  /// No description provided for @compatSummary.
  ///
  /// In zh, this message translates to:
  /// **'发现 {summary}'**
  String compatSummary(Object summary);

  /// No description provided for @showAll.
  ///
  /// In zh, this message translates to:
  /// **'显示全部'**
  String get showAll;

  /// No description provided for @compatibilityOnly.
  ///
  /// In zh, this message translates to:
  /// **'只看兼容问题'**
  String get compatibilityOnly;

  /// No description provided for @crashRisk.
  ///
  /// In zh, this message translates to:
  /// **'高危不兼容'**
  String get crashRisk;

  /// No description provided for @incompatible.
  ///
  /// In zh, this message translates to:
  /// **'不兼容'**
  String get incompatible;

  /// No description provided for @untested.
  ///
  /// In zh, this message translates to:
  /// **'新版未实测'**
  String get untested;

  /// No description provided for @caution.
  ///
  /// In zh, this message translates to:
  /// **'注意'**
  String get caution;

  /// No description provided for @updateSmapi.
  ///
  /// In zh, this message translates to:
  /// **'需升级 SMAPI'**
  String get updateSmapi;

  /// No description provided for @patchOff.
  ///
  /// In zh, this message translates to:
  /// **'补丁未开'**
  String get patchOff;

  /// No description provided for @missingPatch.
  ///
  /// In zh, this message translates to:
  /// **'缺补丁'**
  String get missingPatch;

  /// No description provided for @testedAndCompatible.
  ///
  /// In zh, this message translates to:
  /// **'已实测兼容'**
  String get testedAndCompatible;

  /// No description provided for @newVersionNotYetTested.
  ///
  /// In zh, this message translates to:
  /// **'新版本尚未实测适配'**
  String get newVersionNotYetTested;

  /// No description provided for @mobileCompatibility.
  ///
  /// In zh, this message translates to:
  /// **'手机端兼容状态'**
  String get mobileCompatibility;

  /// No description provided for @requiredSmapiVersion.
  ///
  /// In zh, this message translates to:
  /// **'需要 SMAPI 核心 ≥ {minSmapiVersion}，请前往 SMAPI 页一键更新。'**
  String requiredSmapiVersion(Object minSmapiVersion);

  /// No description provided for @rollbackHint.
  ///
  /// In zh, this message translates to:
  /// **'当前版本高于已实测版本（v{maxVersion}），升级后如遇异常建议先回退。'**
  String rollbackHint(Object maxVersion);

  /// No description provided for @disabled.
  ///
  /// In zh, this message translates to:
  /// **'已禁用「{name}」'**
  String disabled(Object name);

  /// No description provided for @disableMod.
  ///
  /// In zh, this message translates to:
  /// **'禁用此模组'**
  String get disableMod;

  /// No description provided for @patchApplied.
  ///
  /// In zh, this message translates to:
  /// **'已{action}兼容性补丁「{name}」'**
  String patchApplied(Object action, Object name);

  /// No description provided for @patchAction.
  ///
  /// In zh, this message translates to:
  /// **'一键{action}：{name}'**
  String patchAction(Object action, Object name);

  /// No description provided for @applyingCompatibilityChanges.
  ///
  /// In zh, this message translates to:
  /// **'正在应用兼容性操作'**
  String get applyingCompatibilityChanges;

  /// No description provided for @enable.
  ///
  /// In zh, this message translates to:
  /// **'启用'**
  String get enable;

  /// No description provided for @disable.
  ///
  /// In zh, this message translates to:
  /// **'禁用'**
  String get disable;

  /// No description provided for @backUp.
  ///
  /// In zh, this message translates to:
  /// **'备份'**
  String get backUp;

  /// No description provided for @broken.
  ///
  /// In zh, this message translates to:
  /// **'损坏'**
  String get broken;

  /// No description provided for @duplicate.
  ///
  /// In zh, this message translates to:
  /// **'重复'**
  String get duplicate;

  /// No description provided for @dependencyRequired.
  ///
  /// In zh, this message translates to:
  /// **'缺前置'**
  String get dependencyRequired;

  /// No description provided for @skippedV.
  ///
  /// In zh, this message translates to:
  /// **'已跳过 v{version} 更新'**
  String skippedV(Object version);

  /// No description provided for @updateAlertsMuted.
  ///
  /// In zh, this message translates to:
  /// **'已忽略此模组更新'**
  String get updateAlertsMuted;

  /// No description provided for @resumeAlerts.
  ///
  /// In zh, this message translates to:
  /// **'恢复提醒'**
  String get resumeAlerts;

  /// No description provided for @originalNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'原名称'**
  String get originalNameLabel;

  /// No description provided for @modId.
  ///
  /// In zh, this message translates to:
  /// **'模组编号'**
  String get modId;

  /// No description provided for @copiedNexusId.
  ///
  /// In zh, this message translates to:
  /// **'已复制 Nexus 尾号：{nexusId}'**
  String copiedNexusId(Object nexusId);

  /// No description provided for @nexusId.
  ///
  /// In zh, this message translates to:
  /// **'Nexus 尾号'**
  String get nexusId;

  /// No description provided for @cause.
  ///
  /// In zh, this message translates to:
  /// **'问题原因：{brokenReason}'**
  String cause(Object brokenReason);

  /// No description provided for @missingDependencies.
  ///
  /// In zh, this message translates to:
  /// **'缺少前置：{dependencies}'**
  String missingDependencies(Object dependencies);

  /// No description provided for @enableDependency.
  ///
  /// In zh, this message translates to:
  /// **'一键启用 {dep}'**
  String enableDependency(Object dep);

  /// No description provided for @alias.
  ///
  /// In zh, this message translates to:
  /// **'别名'**
  String get alias;

  /// No description provided for @configure.
  ///
  /// In zh, this message translates to:
  /// **'编辑配置'**
  String get configure;

  /// No description provided for @importOverlayTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入资源到「{name}」'**
  String importOverlayTitle(String name);

  /// No description provided for @importOverlayHint.
  ///
  /// In zh, this message translates to:
  /// **'支持图片汉化包、高清头像或覆盖文件（.zip / .7z / .rar / .png / .json），同名文件将自动覆盖并在升级此模组时保留。'**
  String get importOverlayHint;

  /// No description provided for @importOverlayTargetDir.
  ///
  /// In zh, this message translates to:
  /// **'解压目标目录'**
  String get importOverlayTargetDir;

  /// No description provided for @importOverlayModRoot.
  ///
  /// In zh, this message translates to:
  /// **'模组根目录（自动按包内路径覆盖）'**
  String get importOverlayModRoot;

  /// No description provided for @importOverlayPickFiles.
  ///
  /// In zh, this message translates to:
  /// **'选择文件并覆盖导入'**
  String get importOverlayPickFiles;

  /// No description provided for @launcherTagline.
  ///
  /// In zh, this message translates to:
  /// **'星露谷物语安卓模组启动器'**
  String get launcherTagline;

  /// No description provided for @modsAndProfiles.
  ///
  /// In zh, this message translates to:
  /// **'模组与方案管理'**
  String get modsAndProfiles;

  /// No description provided for @onboardingModsDetail.
  ///
  /// In zh, this message translates to:
  /// **'支持压缩包一键导入、可视化编辑配置，并按方案快速切换模组组合'**
  String get onboardingModsDetail;

  /// No description provided for @smapiAndCompatibilityPatches.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 与兼容性补丁'**
  String get smapiAndCompatibilityPatches;

  /// No description provided for @onboardingSmapiDetail.
  ///
  /// In zh, this message translates to:
  /// **'内置多线路下载与版本管理，提供安卓兼容性补丁与错误日志诊断'**
  String get onboardingSmapiDetail;

  /// No description provided for @savesAndBackups.
  ///
  /// In zh, this message translates to:
  /// **'存档与备份管理'**
  String get savesAndBackups;

  /// No description provided for @onboardingSavesDetail.
  ///
  /// In zh, this message translates to:
  /// **'随时备份或恢复模组与存档，支持导出分享与快速迁移'**
  String get onboardingSavesDetail;

  /// No description provided for @privacyAndUsage.
  ///
  /// In zh, this message translates to:
  /// **'隐私与使用说明'**
  String get privacyAndUsage;

  /// No description provided for @privacyIntro.
  ///
  /// In zh, this message translates to:
  /// **'开始使用前，先了解一下你的数据如何保存'**
  String get privacyIntro;

  /// No description provided for @filesTheLauncherReads.
  ///
  /// In zh, this message translates to:
  /// **'应用会读取哪些本地文件'**
  String get filesTheLauncherReads;

  /// No description provided for @privacyMods.
  ///
  /// In zh, this message translates to:
  /// **'你安装的模组信息、配置文件与开关状态'**
  String get privacyMods;

  /// No description provided for @privacySaves.
  ///
  /// In zh, this message translates to:
  /// **'本地存档信息（农场名、季节日期与金币）及备份文件'**
  String get privacySaves;

  /// No description provided for @privacyLogs.
  ///
  /// In zh, this message translates to:
  /// **'游戏运行日志与上次闪退原因，方便排查模组报错'**
  String get privacyLogs;

  /// No description provided for @privacyPreferences.
  ///
  /// In zh, this message translates to:
  /// **'主题、深浅色与流畅度开关等个人偏好设置'**
  String get privacyPreferences;

  /// No description provided for @whatWeNeverCollect.
  ///
  /// In zh, this message translates to:
  /// **'我们绝不收集的内容'**
  String get whatWeNeverCollect;

  /// No description provided for @privacyIdentity.
  ///
  /// In zh, this message translates to:
  /// **'任何个人身份信息、账号密码或联系方式'**
  String get privacyIdentity;

  /// No description provided for @privacyDevice.
  ///
  /// In zh, this message translates to:
  /// **'手机唯一标识、定位信息、使用行为统计或广告数据'**
  String get privacyDevice;

  /// No description provided for @storageAndNetworkAccess.
  ///
  /// In zh, this message translates to:
  /// **'安全与联网说明'**
  String get storageAndNetworkAccess;

  /// No description provided for @privacyStorage.
  ///
  /// In zh, this message translates to:
  /// **'模组、存档、偏好与你填写的 AI 密钥均保存在本机私有空间，不会自动上传至服务器；仅在你主动使用 AI 排错或异地联机时才发送必要数据'**
  String get privacyStorage;

  /// No description provided for @networkUsage.
  ///
  /// In zh, this message translates to:
  /// **'日常游玩与本地管理均可离线使用；启动时会静默检查版本更新，其余仅在下载 SMAPI 与补丁、线路测速、检查 Mod 更新，或你主动使用 AI 排错与异地联机时访问网络'**
  String get networkUsage;

  /// No description provided for @gameRequirements.
  ///
  /// In zh, this message translates to:
  /// **'游戏本体说明'**
  String get gameRequirements;

  /// No description provided for @gameFilesNotice.
  ///
  /// In zh, this message translates to:
  /// **'本启动器仅用于加载和管理模组，不包含任何游戏本体文件'**
  String get gameFilesNotice;

  /// No description provided for @installGameNotice.
  ///
  /// In zh, this message translates to:
  /// **'开始游玩前，请确保手机已安装受支持版本的《星露谷物语》'**
  String get installGameNotice;

  /// No description provided for @acceptTerms.
  ///
  /// In zh, this message translates to:
  /// **'我已阅读并同意以上隐私与使用说明'**
  String get acceptTerms;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close;

  /// No description provided for @declineAndExit.
  ///
  /// In zh, this message translates to:
  /// **'不同意并退出'**
  String get declineAndExit;

  /// No description provided for @agreeAndContinue.
  ///
  /// In zh, this message translates to:
  /// **'同意并继续'**
  String get agreeAndContinue;

  /// No description provided for @setupAndAppearance.
  ///
  /// In zh, this message translates to:
  /// **'环境检查与外观'**
  String get setupAndAppearance;

  /// No description provided for @checkAgain.
  ///
  /// In zh, this message translates to:
  /// **'重新检查'**
  String get checkAgain;

  /// No description provided for @deviceCheckResults.
  ///
  /// In zh, this message translates to:
  /// **'以下是当前设备的运行环境检查结果：'**
  String get deviceCheckResults;

  /// No description provided for @stardewValley.
  ///
  /// In zh, this message translates to:
  /// **'《星露谷物语》本体'**
  String get stardewValley;

  /// No description provided for @checkingForTheGame.
  ///
  /// In zh, this message translates to:
  /// **'正在检测游戏本体...'**
  String get checkingForTheGame;

  /// No description provided for @readyV.
  ///
  /// In zh, this message translates to:
  /// **'已就绪 · v{gameVersion}'**
  String readyV(Object gameVersion);

  /// No description provided for @latest.
  ///
  /// In zh, this message translates to:
  /// **'最新'**
  String get latest;

  /// No description provided for @onboardingGameMissing.
  ///
  /// In zh, this message translates to:
  /// **'暂未检测到游戏本体，可先跳过稍后再装'**
  String get onboardingGameMissing;

  /// No description provided for @checkingSetup.
  ///
  /// In zh, this message translates to:
  /// **'正在检测运行环境...'**
  String get checkingSetup;

  /// No description provided for @onboardingSmapiMissing.
  ///
  /// In zh, this message translates to:
  /// **'未安装 SMAPI（进入后可一键在线下载或本地导入 ZIP）'**
  String get onboardingSmapiMissing;

  /// No description provided for @smapiCheck.
  ///
  /// In zh, this message translates to:
  /// **'{version} · {patches}'**
  String smapiCheck(Object version, Object patches);

  /// No description provided for @localDataFolder.
  ///
  /// In zh, this message translates to:
  /// **'本地数据目录'**
  String get localDataFolder;

  /// No description provided for @dataFolderReady.
  ///
  /// In zh, this message translates to:
  /// **'已就绪 · 模组与存档独立存放，互不干扰'**
  String get dataFolderReady;

  /// No description provided for @displayModeHint.
  ///
  /// In zh, this message translates to:
  /// **'深浅色模式（后续可在设置随时修改）'**
  String get displayModeHint;

  /// No description provided for @systemDefault.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get systemDefault;

  /// No description provided for @light.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get dark;

  /// No description provided for @back.
  ///
  /// In zh, this message translates to:
  /// **'上一步'**
  String get back;

  /// No description provided for @getStarted.
  ///
  /// In zh, this message translates to:
  /// **'开始使用'**
  String get getStarted;

  /// No description provided for @next.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get next;

  /// No description provided for @summer.
  ///
  /// In zh, this message translates to:
  /// **'夏季'**
  String get summer;

  /// No description provided for @fall.
  ///
  /// In zh, this message translates to:
  /// **'秋季'**
  String get fall;

  /// No description provided for @winter.
  ///
  /// In zh, this message translates to:
  /// **'冬季'**
  String get winter;

  /// No description provided for @spring.
  ///
  /// In zh, this message translates to:
  /// **'春季'**
  String get spring;

  /// No description provided for @saveBackedUp.
  ///
  /// In zh, this message translates to:
  /// **'存档已备份，可在「设置 → 备份管理」查看'**
  String get saveBackedUp;

  /// No description provided for @couldNotShare.
  ///
  /// In zh, this message translates to:
  /// **'导出分享失败：{error}'**
  String couldNotShare(Object error);

  /// No description provided for @chooseSaveProfile.
  ///
  /// In zh, this message translates to:
  /// **'给「{farm}」选模组方案'**
  String chooseSaveProfile(Object farm);

  /// No description provided for @saveProfileHint.
  ///
  /// In zh, this message translates to:
  /// **'进游戏时会自动藏起其他方案的存档，不用担心手滑进错档。'**
  String get saveProfileHint;

  /// No description provided for @playVanilla.
  ///
  /// In zh, this message translates to:
  /// **'关掉全部模组，玩原版游戏'**
  String get playVanilla;

  /// No description provided for @enableAllMods.
  ///
  /// In zh, this message translates to:
  /// **'开启全部 {count} 个模组'**
  String enableAllMods(Object count);

  /// No description provided for @enableMods.
  ///
  /// In zh, this message translates to:
  /// **'开启 {count} 个模组'**
  String enableMods(int count);

  /// No description provided for @profileSelected.
  ///
  /// In zh, this message translates to:
  /// **'已设为「{name}」'**
  String profileSelected(Object name);

  /// No description provided for @couldNotApplySetting.
  ///
  /// In zh, this message translates to:
  /// **'设置失败：{error}'**
  String couldNotApplySetting(Object error);

  /// No description provided for @clearQuickSave.
  ///
  /// In zh, this message translates to:
  /// **'清除当日即时存档'**
  String get clearQuickSave;

  /// No description provided for @clearQuickSaveDetail.
  ///
  /// In zh, this message translates to:
  /// **'仅清除「{farm}」的日间即时存档，不会影响当天早晨的主存档进度。'**
  String clearQuickSaveDetail(Object farm);

  /// No description provided for @clearNow.
  ///
  /// In zh, this message translates to:
  /// **'确认清除'**
  String get clearNow;

  /// No description provided for @quickSaveCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清除该存档的即时存档'**
  String get quickSaveCleared;

  /// No description provided for @couldNotClear.
  ///
  /// In zh, this message translates to:
  /// **'清除失败：{error}'**
  String couldNotClear(Object error);

  /// No description provided for @restoreMorningBackup.
  ///
  /// In zh, this message translates to:
  /// **'恢复清晨防损备份'**
  String get restoreMorningBackup;

  /// No description provided for @restoreMorningDetail.
  ///
  /// In zh, this message translates to:
  /// **'将把「{farm}」恢复到当天早晨 6:00 的自动安全备份，可用于挽救异常损坏的进度。是否继续？'**
  String restoreMorningDetail(Object farm);

  /// No description provided for @restoreNow.
  ///
  /// In zh, this message translates to:
  /// **'立即恢复'**
  String get restoreNow;

  /// No description provided for @morningBackupRestored.
  ///
  /// In zh, this message translates to:
  /// **'已恢复清晨防损备份'**
  String get morningBackupRestored;

  /// No description provided for @restoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'恢复失败：{error}'**
  String restoreFailed(Object error);

  /// No description provided for @deleteSave.
  ///
  /// In zh, this message translates to:
  /// **'确认删除存档'**
  String get deleteSave;

  /// No description provided for @deleteSaveDetail.
  ///
  /// In zh, this message translates to:
  /// **'将永久删除 {farm}，建议先备份。'**
  String deleteSaveDetail(Object farm);

  /// No description provided for @deleteForever.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get deleteForever;

  /// No description provided for @saveDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除存档'**
  String get saveDeleted;

  /// No description provided for @noSavesYet.
  ///
  /// In zh, this message translates to:
  /// **'还没有游戏存档'**
  String get noSavesYet;

  /// No description provided for @saveImportHint.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏创建新农场，或点击右上角 + 号导入存档压缩包（不会覆盖现有进度）。'**
  String get saveImportHint;

  /// No description provided for @manageSaves.
  ///
  /// In zh, this message translates to:
  /// **'存档管理'**
  String get manageSaves;

  /// No description provided for @localSaveCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 个本地存档'**
  String localSaveCount(int count);

  /// No description provided for @importSaveArchive.
  ///
  /// In zh, this message translates to:
  /// **'导入存档压缩包'**
  String get importSaveArchive;

  /// No description provided for @importFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入失败：{error}'**
  String importFailed(Object error);

  /// No description provided for @farmName.
  ///
  /// In zh, this message translates to:
  /// **'{farmName}农场'**
  String farmName(Object farmName);

  /// No description provided for @farmDate.
  ///
  /// In zh, this message translates to:
  /// **'第{year}年 {label}{day}日'**
  String farmDate(Object year, Object label, Object day);

  /// No description provided for @quickSave.
  ///
  /// In zh, this message translates to:
  /// **'即时存档'**
  String get quickSave;

  /// No description provided for @folder.
  ///
  /// In zh, this message translates to:
  /// **'文件夹名'**
  String get folder;

  /// No description provided for @size.
  ///
  /// In zh, this message translates to:
  /// **'占用空间'**
  String get size;

  /// No description provided for @lastUpdated.
  ///
  /// In zh, this message translates to:
  /// **'最近更新'**
  String get lastUpdated;

  /// No description provided for @modProfile.
  ///
  /// In zh, this message translates to:
  /// **'使用的模组方案'**
  String get modProfile;

  /// No description provided for @defaultAllMods.
  ///
  /// In zh, this message translates to:
  /// **'默认方案（全部模组）'**
  String get defaultAllMods;

  /// No description provided for @changeProfile.
  ///
  /// In zh, this message translates to:
  /// **'换方案'**
  String get changeProfile;

  /// No description provided for @quickSaveTime.
  ///
  /// In zh, this message translates to:
  /// **'日间即时存档 · {formattedTime}'**
  String quickSaveTime(Object formattedTime);

  /// No description provided for @quickSaveStats.
  ///
  /// In zh, this message translates to:
  /// **'{location} · 体力 {energy} · 生命 {health}'**
  String quickSaveStats(Object location, Object energy, Object health);

  /// No description provided for @clear.
  ///
  /// In zh, this message translates to:
  /// **'清除'**
  String get clear;

  /// No description provided for @morningBackup.
  ///
  /// In zh, this message translates to:
  /// **'清晨自动备份'**
  String get morningBackup;

  /// No description provided for @morningProgress.
  ///
  /// In zh, this message translates to:
  /// **'{morningBackupTime} · 早晨 6:00 进度'**
  String morningProgress(Object morningBackupTime);

  /// No description provided for @automaticBackupFrom6Am.
  ///
  /// In zh, this message translates to:
  /// **'当天早晨 6:00 自动保留的安全进度'**
  String get automaticBackupFrom6Am;

  /// No description provided for @restore.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get restore;

  /// No description provided for @exportAndShare.
  ///
  /// In zh, this message translates to:
  /// **'导出分享'**
  String get exportAndShare;

  /// No description provided for @backUpLocally.
  ///
  /// In zh, this message translates to:
  /// **'本地备份'**
  String get backUpLocally;

  /// No description provided for @placeKeysInTheEmptyArea.
  ///
  /// In zh, this message translates to:
  /// **'空白处为可自由摆放按键的游戏画面'**
  String get placeKeysInTheEmptyArea;

  /// No description provided for @onScreenKeysOff.
  ///
  /// In zh, this message translates to:
  /// **'屏幕按键已关闭'**
  String get onScreenKeysOff;

  /// No description provided for @inventory.
  ///
  /// In zh, this message translates to:
  /// **'物品栏'**
  String get inventory;

  /// No description provided for @timeDateGold.
  ///
  /// In zh, this message translates to:
  /// **'时间 · 日期 · 金币'**
  String get timeDateGold;

  /// No description provided for @hudTimeExample.
  ///
  /// In zh, this message translates to:
  /// **'星期二 2日   上午 6:40'**
  String get hudTimeExample;

  /// No description provided for @timeDate.
  ///
  /// In zh, this message translates to:
  /// **'时间 · 日期'**
  String get timeDate;

  /// No description provided for @quests.
  ///
  /// In zh, this message translates to:
  /// **'任务'**
  String get quests;

  /// No description provided for @menu.
  ///
  /// In zh, this message translates to:
  /// **'菜单'**
  String get menu;

  /// No description provided for @energy.
  ///
  /// In zh, this message translates to:
  /// **'体力条'**
  String get energy;

  /// No description provided for @key.
  ///
  /// In zh, this message translates to:
  /// **'按键'**
  String get key;

  /// No description provided for @addCustomKey.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义按键'**
  String get addCustomKey;

  /// No description provided for @editKey.
  ///
  /// In zh, this message translates to:
  /// **'编辑按键「{label}」'**
  String editKey(Object label);

  /// No description provided for @label.
  ///
  /// In zh, this message translates to:
  /// **'显示文字'**
  String get label;

  /// No description provided for @keyLabelHint.
  ///
  /// In zh, this message translates to:
  /// **'如：作弊、查物、背包'**
  String get keyLabelHint;

  /// No description provided for @keyBinding.
  ///
  /// In zh, this message translates to:
  /// **'对应按键'**
  String get keyBinding;

  /// No description provided for @bindingHint.
  ///
  /// In zh, this message translates to:
  /// **'如：P 或 LeftShift+R'**
  String get bindingHint;

  /// No description provided for @shortcutHint.
  ///
  /// In zh, this message translates to:
  /// **'组合键用 + 连接，也可直接点下方常用键'**
  String get shortcutHint;

  /// No description provided for @yEmote.
  ///
  /// In zh, this message translates to:
  /// **'Y (表情)'**
  String get yEmote;

  /// No description provided for @emote.
  ///
  /// In zh, this message translates to:
  /// **'表情'**
  String get emote;

  /// No description provided for @smapiCommand.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 命令'**
  String get smapiCommand;

  /// No description provided for @command.
  ///
  /// In zh, this message translates to:
  /// **'命令'**
  String get command;

  /// No description provided for @behavior.
  ///
  /// In zh, this message translates to:
  /// **'触发方式'**
  String get behavior;

  /// No description provided for @tap.
  ///
  /// In zh, this message translates to:
  /// **'点一下'**
  String get tap;

  /// No description provided for @hold.
  ///
  /// In zh, this message translates to:
  /// **'按住不放'**
  String get hold;

  /// No description provided for @toggle.
  ///
  /// In zh, this message translates to:
  /// **'点按锁定'**
  String get toggle;

  /// No description provided for @keySize.
  ///
  /// In zh, this message translates to:
  /// **'按键大小'**
  String get keySize;

  /// No description provided for @keyColor.
  ///
  /// In zh, this message translates to:
  /// **'按键颜色'**
  String get keyColor;

  /// No description provided for @showKey.
  ///
  /// In zh, this message translates to:
  /// **'显示此按键'**
  String get showKey;

  /// No description provided for @hideWhenLinkedModIsMissing.
  ///
  /// In zh, this message translates to:
  /// **'没装对应模组时自动隐藏'**
  String get hideWhenLinkedModIsMissing;

  /// No description provided for @linkedMod.
  ///
  /// In zh, this message translates to:
  /// **'关联模组：{modId}'**
  String linkedMod(Object modId);

  /// No description provided for @couldNotSavePositions.
  ///
  /// In zh, this message translates to:
  /// **'保存按键位置失败：{error}'**
  String couldNotSavePositions(Object error);

  /// No description provided for @couldNotSaveKeys.
  ///
  /// In zh, this message translates to:
  /// **'保存按键设置失败：{error}'**
  String couldNotSaveKeys(Object error);

  /// No description provided for @noEditableProfile.
  ///
  /// In zh, this message translates to:
  /// **'当前没有可编辑的方案'**
  String get noEditableProfile;

  /// No description provided for @keyAddedDragToMoveIt.
  ///
  /// In zh, this message translates to:
  /// **'已添加按键，拖动即可调整位置'**
  String get keyAddedDragToMoveIt;

  /// No description provided for @activeProfile.
  ///
  /// In zh, this message translates to:
  /// **'当前方案'**
  String get activeProfile;

  /// No description provided for @dragToMoveTapToEdit.
  ///
  /// In zh, this message translates to:
  /// **'拖动调整位置 · 点一下编辑按键'**
  String get dragToMoveTapToEdit;

  /// No description provided for @addKey.
  ///
  /// In zh, this message translates to:
  /// **'添加按键'**
  String get addKey;

  /// No description provided for @done.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get done;

  /// No description provided for @couldNotLoadKeys.
  ///
  /// In zh, this message translates to:
  /// **'读取按键设置失败：{error}'**
  String couldNotLoadKeys(Object error);

  /// No description provided for @couldNotSavePreset.
  ///
  /// In zh, this message translates to:
  /// **'保存预设失败：{error}'**
  String couldNotSavePreset(Object error);

  /// No description provided for @layoutCodeCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制按键分享码，发给好友即可导入'**
  String get layoutCodeCopied;

  /// No description provided for @couldNotCreateCode.
  ///
  /// In zh, this message translates to:
  /// **'生成分享码失败：{error}'**
  String couldNotCreateCode(Object error);

  /// No description provided for @importKeyLayout.
  ///
  /// In zh, this message translates to:
  /// **'导入按键分享码'**
  String get importKeyLayout;

  /// No description provided for @shareCode.
  ///
  /// In zh, this message translates to:
  /// **'分享码'**
  String get shareCode;

  /// No description provided for @layoutCodeHint.
  ///
  /// In zh, this message translates to:
  /// **'粘贴好友分享的按键代码（以 {shareCodePrefix} 开头）'**
  String layoutCodeHint(Object shareCodePrefix);

  /// No description provided for @importCodeAction.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get importCodeAction;

  /// No description provided for @layoutImported.
  ///
  /// In zh, this message translates to:
  /// **'已导入并切换至「{name}」'**
  String layoutImported(Object name);

  /// No description provided for @invalidLayoutCode.
  ///
  /// In zh, this message translates to:
  /// **'分享码无效，请检查是否复制完整'**
  String get invalidLayoutCode;

  /// No description provided for @newKeyLayout.
  ///
  /// In zh, this message translates to:
  /// **'新建按键方案'**
  String get newKeyLayout;

  /// No description provided for @profileName.
  ///
  /// In zh, this message translates to:
  /// **'方案名称'**
  String get profileName;

  /// No description provided for @layoutNameHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：我的日常键位'**
  String get layoutNameHint;

  /// No description provided for @create.
  ///
  /// In zh, this message translates to:
  /// **'创建'**
  String get create;

  /// No description provided for @created.
  ///
  /// In zh, this message translates to:
  /// **'已创建方案「{name}」'**
  String created(Object name);

  /// No description provided for @couldNotCreateProfile.
  ///
  /// In zh, this message translates to:
  /// **'创建失败：{error}'**
  String couldNotCreateProfile(Object error);

  /// No description provided for @protectedProfile.
  ///
  /// In zh, this message translates to:
  /// **'当前默认方案受保护，不能删除'**
  String get protectedProfile;

  /// No description provided for @deleteActiveProfile.
  ///
  /// In zh, this message translates to:
  /// **'删除当前方案'**
  String get deleteActiveProfile;

  /// No description provided for @confirmDeleteProfile.
  ///
  /// In zh, this message translates to:
  /// **'确定删除方案「{name}」吗？'**
  String confirmDeleteProfile(Object name);

  /// No description provided for @profileDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除方案'**
  String get profileDeleted;

  /// No description provided for @keyFallback.
  ///
  /// In zh, this message translates to:
  /// **'键'**
  String get keyFallback;

  /// No description provided for @removedFromThisProfile.
  ///
  /// In zh, this message translates to:
  /// **'已从当前方案移除「{name}」'**
  String removedFromThisProfile(Object name);

  /// No description provided for @shortcutAdded.
  ///
  /// In zh, this message translates to:
  /// **'已添加「{name}」，可进入横屏微调位置'**
  String shortcutAdded(Object name);

  /// No description provided for @removedAllDetectedKeysFor.
  ///
  /// In zh, this message translates to:
  /// **'已从当前方案移除「{modName}」的全部扫描快捷键'**
  String removedAllDetectedKeysFor(Object modName);

  /// No description provided for @addedKeyFor.
  ///
  /// In zh, this message translates to:
  /// **'已为「{modName}」添加 {count} 个快捷键'**
  String addedKeyFor(Object modName, int count);

  /// No description provided for @onScreenKeys.
  ///
  /// In zh, this message translates to:
  /// **'屏幕按键'**
  String get onScreenKeys;

  /// No description provided for @importCode.
  ///
  /// In zh, this message translates to:
  /// **'导入分享码'**
  String get importCode;

  /// No description provided for @copyCode.
  ///
  /// In zh, this message translates to:
  /// **'复制分享码'**
  String get copyCode;

  /// No description provided for @keyPositions.
  ///
  /// In zh, this message translates to:
  /// **'按键位置'**
  String get keyPositions;

  /// No description provided for @landscape.
  ///
  /// In zh, this message translates to:
  /// **'横屏调整'**
  String get landscape;

  /// No description provided for @landscapeEditorHint.
  ///
  /// In zh, this message translates to:
  /// **'点击进入横屏，精确调整位置'**
  String get landscapeEditorHint;

  /// No description provided for @keyAutoSaveHint.
  ///
  /// In zh, this message translates to:
  /// **'修改会自动保存，回到游戏立即生效，不用重启'**
  String get keyAutoSaveHint;

  /// No description provided for @keyLayouts.
  ///
  /// In zh, this message translates to:
  /// **'按键方案'**
  String get keyLayouts;

  /// No description provided for @createNew.
  ///
  /// In zh, this message translates to:
  /// **'新建'**
  String get createNew;

  /// No description provided for @modShortcuts.
  ///
  /// In zh, this message translates to:
  /// **'模组快捷键扫描'**
  String get modShortcuts;

  /// No description provided for @rescannedModShortcuts.
  ///
  /// In zh, this message translates to:
  /// **'已重新扫描模组快捷键'**
  String get rescannedModShortcuts;

  /// No description provided for @scanAgain.
  ///
  /// In zh, this message translates to:
  /// **'重新扫描'**
  String get scanAgain;

  /// No description provided for @noShortcutsHint.
  ///
  /// In zh, this message translates to:
  /// **'未扫到模组快捷键：请先启动一次游戏让模组生成配置（装了 GMCM 会自动同步中文名称与改键）'**
  String get noShortcutsHint;

  /// No description provided for @shortcutCount.
  ///
  /// In zh, this message translates to:
  /// **'已从 GMCM 与模组配置扫描出 {count} 个快捷键，点选可加入或移除'**
  String shortcutCount(int count);

  /// No description provided for @config.
  ///
  /// In zh, this message translates to:
  /// **'配置'**
  String get config;

  /// No description provided for @removeAll.
  ///
  /// In zh, this message translates to:
  /// **'全部移除'**
  String get removeAll;

  /// No description provided for @addAll.
  ///
  /// In zh, this message translates to:
  /// **'全部添加'**
  String get addAll;

  /// No description provided for @removeFromThisLayout.
  ///
  /// In zh, this message translates to:
  /// **'点击从当前方案移除'**
  String get removeFromThisLayout;

  /// No description provided for @addToThisLayout.
  ///
  /// In zh, this message translates to:
  /// **'点击加入当前方案'**
  String get addToThisLayout;

  /// No description provided for @enableOnScreenKeys.
  ///
  /// In zh, this message translates to:
  /// **'开启屏幕按键'**
  String get enableOnScreenKeys;

  /// No description provided for @onScreenKeysHint.
  ///
  /// In zh, this message translates to:
  /// **'在游戏画面上显示快捷按键，方便打开模组菜单'**
  String get onScreenKeysHint;

  /// No description provided for @keyOpacity.
  ///
  /// In zh, this message translates to:
  /// **'按键透明度'**
  String get keyOpacity;

  /// No description provided for @overallKeySize.
  ///
  /// In zh, this message translates to:
  /// **'整体按键大小'**
  String get overallKeySize;

  /// No description provided for @keyShape.
  ///
  /// In zh, this message translates to:
  /// **'按键形状'**
  String get keyShape;

  /// No description provided for @rounded.
  ///
  /// In zh, this message translates to:
  /// **'圆角方块'**
  String get rounded;

  /// No description provided for @circle.
  ///
  /// In zh, this message translates to:
  /// **'圆形'**
  String get circle;

  /// No description provided for @allowDraggingInGame.
  ///
  /// In zh, this message translates to:
  /// **'允许在游戏里长按拖动调位'**
  String get allowDraggingInGame;

  /// No description provided for @dragKeysHint.
  ///
  /// In zh, this message translates to:
  /// **'游玩时长按按键即可直接调整位置并自动保存'**
  String get dragKeysHint;

  /// No description provided for @collapseAtLaunch.
  ///
  /// In zh, this message translates to:
  /// **'进游戏默认隐藏'**
  String get collapseAtLaunch;

  /// No description provided for @collapseOnLaunchHint.
  ///
  /// In zh, this message translates to:
  /// **'只显示小键盘图标，点击后再展开所有按键'**
  String get collapseOnLaunchHint;

  /// No description provided for @collapseAfterUse.
  ///
  /// In zh, this message translates to:
  /// **'按下快捷键后自动收起'**
  String get collapseAfterUse;

  /// No description provided for @collapseAfterUseHint.
  ///
  /// In zh, this message translates to:
  /// **'单击快捷键松手后，只显示小键盘图标'**
  String get collapseAfterUseHint;

  /// No description provided for @hideInInventoryAndOptions.
  ///
  /// In zh, this message translates to:
  /// **'打开背包和选项时自动隐藏'**
  String get hideInInventoryAndOptions;

  /// No description provided for @hideInMenusHint.
  ///
  /// In zh, this message translates to:
  /// **'避免按键挡住游戏原本的菜单按钮'**
  String get hideInMenusHint;

  /// No description provided for @hideDuringCutscenes.
  ///
  /// In zh, this message translates to:
  /// **'播放剧情时自动隐藏'**
  String get hideDuringCutscenes;

  /// No description provided for @hideOnTitleScreen.
  ///
  /// In zh, this message translates to:
  /// **'标题界面自动隐藏'**
  String get hideOnTitleScreen;

  /// No description provided for @appearance.
  ///
  /// In zh, this message translates to:
  /// **'外观与主题'**
  String get appearance;

  /// No description provided for @displayMode.
  ///
  /// In zh, this message translates to:
  /// **'深浅色模式'**
  String get displayMode;

  /// No description provided for @colorTheme.
  ///
  /// In zh, this message translates to:
  /// **'主题配色'**
  String get colorTheme;

  /// No description provided for @azureBay.
  ///
  /// In zh, this message translates to:
  /// **'蔚蓝海湾'**
  String get azureBay;

  /// No description provided for @bayThemeHint.
  ///
  /// In zh, this message translates to:
  /// **'默认推荐 · 清透舒爽的海蓝色主题'**
  String get bayThemeHint;

  /// No description provided for @lavaSunset.
  ///
  /// In zh, this message translates to:
  /// **'熔岩晚霞'**
  String get lavaSunset;

  /// No description provided for @lavaThemeHint.
  ///
  /// In zh, this message translates to:
  /// **'温暖明快的落日橙红主题'**
  String get lavaThemeHint;

  /// No description provided for @wallpaperColors.
  ///
  /// In zh, this message translates to:
  /// **'跟随壁纸配色'**
  String get wallpaperColors;

  /// No description provided for @forestMist.
  ///
  /// In zh, this message translates to:
  /// **'林间晨雾'**
  String get forestMist;

  /// No description provided for @wallpaperThemeHint.
  ///
  /// In zh, this message translates to:
  /// **'自动提取手机壁纸颜色，与系统融为一体'**
  String get wallpaperThemeHint;

  /// No description provided for @forestThemeHint.
  ///
  /// In zh, this message translates to:
  /// **'柔和清新的林间暖灰绿'**
  String get forestThemeHint;

  /// No description provided for @restoreBackupDetail.
  ///
  /// In zh, this message translates to:
  /// **'将把「{name}」（{type}）恢复到当前列表中，是否继续？'**
  String restoreBackupDetail(Object name, Object type);

  /// No description provided for @restoredItem.
  ///
  /// In zh, this message translates to:
  /// **'已恢复 {n} 项内容'**
  String restoredItem(int n);

  /// No description provided for @couldNotShareBackup.
  ///
  /// In zh, this message translates to:
  /// **'分享失败：{error}'**
  String couldNotShareBackup(Object error);

  /// No description provided for @deleteBackup.
  ///
  /// In zh, this message translates to:
  /// **'删除备份'**
  String get deleteBackup;

  /// No description provided for @deleteBackupDetail.
  ///
  /// In zh, this message translates to:
  /// **'将永久删除备份「{name}」({size})，删除后无法恢复。'**
  String deleteBackupDetail(Object name, Object size);

  /// No description provided for @deletedBackup.
  ///
  /// In zh, this message translates to:
  /// **'已删除备份 {name}'**
  String deletedBackup(Object name);

  /// No description provided for @backups.
  ///
  /// In zh, this message translates to:
  /// **'备份管理'**
  String get backups;

  /// No description provided for @reloadBackups.
  ///
  /// In zh, this message translates to:
  /// **'重新读取备份'**
  String get reloadBackups;

  /// No description provided for @saveBackups.
  ///
  /// In zh, this message translates to:
  /// **'存档 ({saveCount})'**
  String saveBackups(Object saveCount);

  /// No description provided for @modBackups.
  ///
  /// In zh, this message translates to:
  /// **'模组 ({modCount})'**
  String modBackups(Object modCount);

  /// No description provided for @noBackupsYet.
  ///
  /// In zh, this message translates to:
  /// **'还没有备份记录'**
  String get noBackupsYet;

  /// No description provided for @noBackupsHint.
  ///
  /// In zh, this message translates to:
  /// **'在「Mod 管理」或「存档管理」里点击备份后，文件都会保存在这里，随时可以恢复。'**
  String get noBackupsHint;

  /// No description provided for @mods.
  ///
  /// In zh, this message translates to:
  /// **'模组'**
  String get mods;

  /// No description provided for @share.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get share;

  /// No description provided for @automaticRecommended.
  ///
  /// In zh, this message translates to:
  /// **'自动选择（推荐）'**
  String get automaticRecommended;

  /// No description provided for @mirrorAutoHint.
  ///
  /// In zh, this message translates to:
  /// **'优先国内 CNB，失败自动切至 R2 或 GitHub'**
  String get mirrorAutoHint;

  /// No description provided for @chinaCnb.
  ///
  /// In zh, this message translates to:
  /// **'国内直连 (CNB)'**
  String get chinaCnb;

  /// No description provided for @mirrorCnbHint.
  ///
  /// In zh, this message translates to:
  /// **'中国大陆服务器，延迟最低、下载极快'**
  String get mirrorCnbHint;

  /// No description provided for @fastMirrorR2.
  ///
  /// In zh, this message translates to:
  /// **'官方加速 (R2)'**
  String get fastMirrorR2;

  /// No description provided for @mirrorR2Hint.
  ///
  /// In zh, this message translates to:
  /// **'自有域名 Cloudflare R2，海内外均稳定'**
  String get mirrorR2Hint;

  /// No description provided for @github.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 官方'**
  String get github;

  /// No description provided for @mirrorGithubHint.
  ///
  /// In zh, this message translates to:
  /// **'官方原始仓库，适合海外或代理环境'**
  String get mirrorGithubHint;

  /// No description provided for @speedTestFailed.
  ///
  /// In zh, this message translates to:
  /// **'测速失败：{error}'**
  String speedTestFailed(Object error);

  /// No description provided for @downloadSources.
  ///
  /// In zh, this message translates to:
  /// **'下载线路与测速'**
  String get downloadSources;

  /// No description provided for @testing.
  ///
  /// In zh, this message translates to:
  /// **'测速中'**
  String get testing;

  /// No description provided for @testSpeed.
  ///
  /// In zh, this message translates to:
  /// **'一键测速'**
  String get testSpeed;

  /// No description provided for @timedOut.
  ///
  /// In zh, this message translates to:
  /// **'超时'**
  String get timedOut;

  /// No description provided for @cacheCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清理临时缓存与旧重编译缓存，下次进游戏会自动重建'**
  String get cacheCleared;

  /// No description provided for @cleanupFailed.
  ///
  /// In zh, this message translates to:
  /// **'清理失败：{error}'**
  String cleanupFailed(Object error);

  /// No description provided for @repairGameFiles.
  ///
  /// In zh, this message translates to:
  /// **'修复游戏文件'**
  String get repairGameFiles;

  /// No description provided for @repairGameDetail.
  ///
  /// In zh, this message translates to:
  /// **'将重新准备游戏核心运行文件与画面音效，不会删除你的模组和存档。'**
  String get repairGameDetail;

  /// No description provided for @rebuild.
  ///
  /// In zh, this message translates to:
  /// **'重新准备'**
  String get rebuild;

  /// No description provided for @gameFilesReset.
  ///
  /// In zh, this message translates to:
  /// **'已重置完成，下次启动游戏会自动重新准备文件'**
  String get gameFilesReset;

  /// No description provided for @storageAndCleanup.
  ///
  /// In zh, this message translates to:
  /// **'存储与清理'**
  String get storageAndCleanup;

  /// No description provided for @appStorage.
  ///
  /// In zh, this message translates to:
  /// **'应用空间占用'**
  String get appStorage;

  /// No description provided for @gameFiles.
  ///
  /// In zh, this message translates to:
  /// **'游戏运行文件'**
  String get gameFiles;

  /// No description provided for @graphicsAndAudio.
  ///
  /// In zh, this message translates to:
  /// **'游戏画面与音效'**
  String get graphicsAndAudio;

  /// No description provided for @installedMods.
  ///
  /// In zh, this message translates to:
  /// **'已装模组'**
  String get installedMods;

  /// No description provided for @compatibilityPatches.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁'**
  String get compatibilityPatches;

  /// No description provided for @gameSaves.
  ///
  /// In zh, this message translates to:
  /// **'游戏存档'**
  String get gameSaves;

  /// No description provided for @backupFiles.
  ///
  /// In zh, this message translates to:
  /// **'备份文件'**
  String get backupFiles;

  /// No description provided for @temporaryCache.
  ///
  /// In zh, this message translates to:
  /// **'临时缓存'**
  String get temporaryCache;

  /// No description provided for @location.
  ///
  /// In zh, this message translates to:
  /// **'存放位置'**
  String get location;

  /// No description provided for @clearCache.
  ///
  /// In zh, this message translates to:
  /// **'清理缓存'**
  String get clearCache;

  /// No description provided for @upToDate.
  ///
  /// In zh, this message translates to:
  /// **'当前已是最新版本'**
  String get upToDate;

  /// No description provided for @upToDateVersion.
  ///
  /// In zh, this message translates to:
  /// **'当前已是最新版本 (v{ver})'**
  String upToDateVersion(Object ver);

  /// No description provided for @updateCheckFailed.
  ///
  /// In zh, this message translates to:
  /// **'检查更新失败：{error}'**
  String updateCheckFailed(Object error);

  /// No description provided for @namedReportReady.
  ///
  /// In zh, this message translates to:
  /// **'已生成诊断包 {fileName}，请选择分享目标'**
  String namedReportReady(Object fileName);

  /// No description provided for @reportReady.
  ///
  /// In zh, this message translates to:
  /// **'已生成诊断包，请选择分享目标'**
  String get reportReady;

  /// No description provided for @couldNotExportReport.
  ///
  /// In zh, this message translates to:
  /// **'导出诊断包失败：{error}'**
  String couldNotExportReport(Object error);

  /// No description provided for @couldNotOpen.
  ///
  /// In zh, this message translates to:
  /// **'打开{label}失败：{error}'**
  String couldNotOpen(Object label, Object error);

  /// No description provided for @copied.
  ///
  /// In zh, this message translates to:
  /// **'已复制{label}'**
  String copied(Object label);

  /// No description provided for @copyFailed.
  ///
  /// In zh, this message translates to:
  /// **'复制失败：{error}'**
  String copyFailed(Object error);

  /// No description provided for @about.
  ///
  /// In zh, this message translates to:
  /// **'关于软件'**
  String get about;

  /// No description provided for @launcherVersion.
  ///
  /// In zh, this message translates to:
  /// **'星露谷物语安卓模组启动器 · v{launcherVer}'**
  String launcherVersion(Object launcherVer);

  /// No description provided for @appVersion.
  ///
  /// In zh, this message translates to:
  /// **'软件版本'**
  String get appVersion;

  /// No description provided for @smapiVersion.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 版本'**
  String get smapiVersion;

  /// No description provided for @installed.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get installed;

  /// No description provided for @notInstalled.
  ///
  /// In zh, this message translates to:
  /// **'未安装'**
  String get notInstalled;

  /// No description provided for @supportedGame.
  ///
  /// In zh, this message translates to:
  /// **'支持游戏'**
  String get supportedGame;

  /// No description provided for @supportedVersion.
  ///
  /// In zh, this message translates to:
  /// **'《星露谷物语》{minSupportedGameVersion}+'**
  String supportedVersion(Object minSupportedGameVersion);

  /// No description provided for @gameTitle.
  ///
  /// In zh, this message translates to:
  /// **'《星露谷物语》'**
  String get gameTitle;

  /// No description provided for @updateToV.
  ///
  /// In zh, this message translates to:
  /// **'更新 v{version}'**
  String updateToV(Object version);

  /// No description provided for @checking.
  ///
  /// In zh, this message translates to:
  /// **'检查中...'**
  String get checking;

  /// No description provided for @checkForUpdates.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get checkForUpdates;

  /// No description provided for @releaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'更新日志'**
  String get releaseNotes;

  /// No description provided for @developerAndCommunity.
  ///
  /// In zh, this message translates to:
  /// **'作者与交流'**
  String get developerAndCommunity;

  /// No description provided for @author.
  ///
  /// In zh, this message translates to:
  /// **'作者：{authorName}'**
  String author(Object authorName);

  /// No description provided for @authorRole.
  ///
  /// In zh, this message translates to:
  /// **'ReSDW Launcher 设计与开发维护'**
  String get authorRole;

  /// No description provided for @qqBetaGroup.
  ///
  /// In zh, this message translates to:
  /// **'QQ 交流群'**
  String get qqBetaGroup;

  /// No description provided for @betaGroupHint.
  ///
  /// In zh, this message translates to:
  /// **'点击直达加群 · 交流玩法与问题反馈'**
  String get betaGroupHint;

  /// No description provided for @qqGroupLink.
  ///
  /// In zh, this message translates to:
  /// **'QQ 群链接'**
  String get qqGroupLink;

  /// No description provided for @copyInviteLink.
  ///
  /// In zh, this message translates to:
  /// **'复制加群链接'**
  String get copyInviteLink;

  /// No description provided for @githubHint.
  ///
  /// In zh, this message translates to:
  /// **'开源项目仓库 · GPLv3 协议'**
  String get githubHint;

  /// No description provided for @githubProfile.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 仓库'**
  String get githubProfile;

  /// No description provided for @feedbackAndDiagnostics.
  ///
  /// In zh, this message translates to:
  /// **'问题反馈与诊断'**
  String get feedbackAndDiagnostics;

  /// No description provided for @diagnosticsHint.
  ///
  /// In zh, this message translates to:
  /// **'遇到闪退、模组异常或启动失败时，可一键打包脱敏后的启动器日志、崩溃记录、SMAPI 日志与环境摘要，方便在交流群或 GitHub Issues 反馈。'**
  String get diagnosticsHint;

  /// No description provided for @preparingReport.
  ///
  /// In zh, this message translates to:
  /// **'正在打包诊断信息...'**
  String get preparingReport;

  /// No description provided for @exportDiagnosticReport.
  ///
  /// In zh, this message translates to:
  /// **'一键导出诊断包'**
  String get exportDiagnosticReport;

  /// No description provided for @credits.
  ///
  /// In zh, this message translates to:
  /// **'鸣谢'**
  String get credits;

  /// No description provided for @creditsDetail.
  ///
  /// In zh, this message translates to:
  /// **'• Pathoschild SMAPI 与安卓移植社区\n• SMAPI-Android 与兼容性补丁\n• Flutter、.NET 与 Rust 开源生态'**
  String get creditsDetail;

  /// No description provided for @manageSaveAndModBackups.
  ///
  /// In zh, this message translates to:
  /// **'管理存档与模组备份'**
  String get manageSaveAndModBackups;

  /// No description provided for @backupsEmptySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'暂无备份 · 管理存档与模组备份'**
  String get backupsEmptySubtitle;

  /// No description provided for @backupCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {backupCount} 份备份 · 恢复或删除'**
  String backupCount(int backupCount);

  /// No description provided for @mirrorSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{mirrorName} · 线路测速与切换'**
  String mirrorSubtitle(Object mirrorName);

  /// No description provided for @aiLogAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'AI 日志排错'**
  String get aiLogAnalysis;

  /// No description provided for @setUpYourApiAndModel.
  ///
  /// In zh, this message translates to:
  /// **'配置 API 接口与模型参数'**
  String get setUpYourApiAndModel;

  /// No description provided for @storageSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'空间占用、缓存清理与文件修复'**
  String get storageSubtitle;

  /// No description provided for @launcherUpdateHint.
  ///
  /// In zh, this message translates to:
  /// **'新版本 v{version} · 点击更新'**
  String launcherUpdateHint(Object version);

  /// No description provided for @aboutSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{version}检查更新与更新日志'**
  String aboutSubtitle(Object version);

  /// No description provided for @settingsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'界面外观、备份管理、下载线路与空间清理'**
  String get settingsSubtitle;

  /// No description provided for @readingSmapiLog.
  ///
  /// In zh, this message translates to:
  /// **'正在读取 SMAPI 日志...'**
  String get readingSmapiLog;

  /// No description provided for @couldNotReadLog.
  ///
  /// In zh, this message translates to:
  /// **'读取日志失败：{error}'**
  String couldNotReadLog(Object error);

  /// No description provided for @modDisabledRestart.
  ///
  /// In zh, this message translates to:
  /// **'已禁用「{modName}」，重启游戏生效'**
  String modDisabledRestart(Object modName);

  /// No description provided for @couldNotDisable.
  ///
  /// In zh, this message translates to:
  /// **'禁用失败：{error}'**
  String couldNotDisable(Object error);

  /// No description provided for @errorCopiedAndOpened.
  ///
  /// In zh, this message translates to:
  /// **'已复制报错内容并打开 {label}，直接粘贴发送即可'**
  String errorCopiedAndOpened(Object label);

  /// No description provided for @errorCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制报错内容，打开 {label} 后直接粘贴发送即可'**
  String errorCopied(Object label);

  /// No description provided for @failedToOpen.
  ///
  /// In zh, this message translates to:
  /// **'打开 {label} 失败：{error}'**
  String failedToOpen(Object label, Object error);

  /// No description provided for @aiKeyRequired.
  ///
  /// In zh, this message translates to:
  /// **'请先前往「设置 → AI 日志排错」配置 API Key'**
  String get aiKeyRequired;

  /// No description provided for @analysisSaved.
  ///
  /// In zh, this message translates to:
  /// **'本次日志已诊断并保存，下次日志更新后可再次诊断'**
  String get analysisSaved;

  /// No description provided for @loadedSavedAiAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'已加载本次日志的 AI 诊断记录'**
  String get loadedSavedAiAnalysis;

  /// No description provided for @aiAnalysisTime.
  ///
  /// In zh, this message translates to:
  /// **'AI 诊断完成（{seconds} 秒）'**
  String aiAnalysisTime(Object seconds);

  /// No description provided for @aiAnalysisFailed.
  ///
  /// In zh, this message translates to:
  /// **'AI 诊断失败：{error}'**
  String aiAnalysisFailed(Object error);

  /// No description provided for @logCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制运行记录'**
  String get logCopied;

  /// No description provided for @lineCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制这一行'**
  String get lineCopied;

  /// No description provided for @readingLastSession.
  ///
  /// In zh, this message translates to:
  /// **'正在读取最近一次运行记录...'**
  String get readingLastSession;

  /// No description provided for @logCounts.
  ///
  /// In zh, this message translates to:
  /// **'检测到 {errorCount} 条错误，{warnCount} 条提醒'**
  String logCounts(Object errorCount, Object warnCount);

  /// No description provided for @noModErrorsLastSession.
  ///
  /// In zh, this message translates to:
  /// **'上次玩游戏没有发现模组报错'**
  String get noModErrorsLastSession;

  /// No description provided for @noRecentLog.
  ///
  /// In zh, this message translates to:
  /// **'暂无最近一次运行日志'**
  String get noRecentLog;

  /// No description provided for @logLineCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {totalLines} 行日志 · 支持一键 AI 排错或复制全文'**
  String logLineCount(int totalLines);

  /// No description provided for @copyRedactedLog.
  ///
  /// In zh, this message translates to:
  /// **'复制脱敏日志'**
  String get copyRedactedLog;

  /// No description provided for @analyzingRedactedLog.
  ///
  /// In zh, this message translates to:
  /// **'正在分析脱敏日志...'**
  String get analyzingRedactedLog;

  /// No description provided for @aiSetupRequired.
  ///
  /// In zh, this message translates to:
  /// **'未配置 API（前往 设置 → AI 日志排错）'**
  String get aiSetupRequired;

  /// No description provided for @noLogToAnalyze.
  ///
  /// In zh, this message translates to:
  /// **'暂无可分析日志'**
  String get noLogToAnalyze;

  /// No description provided for @logAlreadyAnalyzed.
  ///
  /// In zh, this message translates to:
  /// **'本次日志已诊断 · 下次日志更新后可再次分析'**
  String get logAlreadyAnalyzed;

  /// No description provided for @analyzeWithAi.
  ///
  /// In zh, this message translates to:
  /// **'一键 AI 诊断'**
  String get analyzeWithAi;

  /// No description provided for @aiTroubleshooting.
  ///
  /// In zh, this message translates to:
  /// **'AI 智能排错'**
  String get aiTroubleshooting;

  /// No description provided for @cached.
  ///
  /// In zh, this message translates to:
  /// **'已缓存'**
  String get cached;

  /// No description provided for @doubao.
  ///
  /// In zh, this message translates to:
  /// **'豆包'**
  String get doubao;

  /// No description provided for @aiFindings.
  ///
  /// In zh, this message translates to:
  /// **'AI 诊断结论'**
  String get aiFindings;

  /// No description provided for @suspectedMods.
  ///
  /// In zh, this message translates to:
  /// **'可疑模组（{count}）'**
  String suspectedMods(Object count);

  /// No description provided for @suggestion.
  ///
  /// In zh, this message translates to:
  /// **'建议：{action}'**
  String suggestion(Object action);

  /// No description provided for @findMod.
  ///
  /// In zh, this message translates to:
  /// **'定位模组'**
  String get findMod;

  /// No description provided for @recommendedSteps.
  ///
  /// In zh, this message translates to:
  /// **'建议操作步骤'**
  String get recommendedSteps;

  /// No description provided for @logsAndTroubleshooting.
  ///
  /// In zh, this message translates to:
  /// **'运行日志与排错'**
  String get logsAndTroubleshooting;

  /// No description provided for @localChecks.
  ///
  /// In zh, this message translates to:
  /// **'本地快速诊断（发现 {count} 项）'**
  String localChecks(Object count);

  /// No description provided for @howToFix.
  ///
  /// In zh, this message translates to:
  /// **'怎么解决：{suggestion}'**
  String howToFix(Object suggestion);

  /// No description provided for @viewMod.
  ///
  /// In zh, this message translates to:
  /// **'查看模组'**
  String get viewMod;

  /// No description provided for @disableFaultyMod.
  ///
  /// In zh, this message translates to:
  /// **'关掉它'**
  String get disableFaultyMod;

  /// No description provided for @logDetails.
  ///
  /// In zh, this message translates to:
  /// **'日志明细'**
  String get logDetails;

  /// No description provided for @errorCount.
  ///
  /// In zh, this message translates to:
  /// **'错误 {errorCount}'**
  String errorCount(Object errorCount);

  /// No description provided for @warningCount.
  ///
  /// In zh, this message translates to:
  /// **'提醒 {warnCount}'**
  String warningCount(Object warnCount);

  /// No description provided for @all.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get all;

  /// No description provided for @errors.
  ///
  /// In zh, this message translates to:
  /// **'仅看错误'**
  String get errors;

  /// No description provided for @warnings.
  ///
  /// In zh, this message translates to:
  /// **'仅看提醒'**
  String get warnings;

  /// No description provided for @holdALineToCopy.
  ///
  /// In zh, this message translates to:
  /// **'长按任意一行可复制'**
  String get holdALineToCopy;

  /// No description provided for @noMatchingLogEntries.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的日志内容'**
  String get noMatchingLogEntries;

  /// No description provided for @patchUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」已是最新版 (v{version})'**
  String patchUpToDate(Object name, Object version);

  /// No description provided for @updated.
  ///
  /// In zh, this message translates to:
  /// **'已更新「{name}」'**
  String updated(Object name);

  /// No description provided for @patchInstalledMessage.
  ///
  /// In zh, this message translates to:
  /// **'已安装「{name}」'**
  String patchInstalledMessage(Object name);

  /// No description provided for @couldNotDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载「{name}」失败：{error}'**
  String couldNotDownload(Object name, Object error);

  /// No description provided for @allInstalledPatchesUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'已安装的 {count} 个补丁均已是最新版本'**
  String allInstalledPatchesUpToDate(Object count);

  /// No description provided for @patchUpdateCount.
  ///
  /// In zh, this message translates to:
  /// **'发现 {count} 个补丁可更新'**
  String patchUpdateCount(int count);

  /// No description provided for @skipUpdate.
  ///
  /// In zh, this message translates to:
  /// **'暂不更新'**
  String get skipUpdate;

  /// No description provided for @updateNowCount.
  ///
  /// In zh, this message translates to:
  /// **'立即更新 ({count})'**
  String updateNowCount(Object count);

  /// No description provided for @patchOperationFailed.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」{action}失败：{error}'**
  String patchOperationFailed(Object name, Object action, Object error);

  /// No description provided for @patchBatchResult.
  ///
  /// In zh, this message translates to:
  /// **'已完成 {completed} / {total} 个兼容性补丁{action}'**
  String patchBatchResult(Object completed, Object total, Object action);

  /// No description provided for @couldNotTogglePlugin.
  ///
  /// In zh, this message translates to:
  /// **'切换插件失败：{error}'**
  String couldNotTogglePlugin(Object error);

  /// No description provided for @noSettingsForThisPlugin.
  ///
  /// In zh, this message translates to:
  /// **'此插件暂无可调整的配置项'**
  String get noSettingsForThisPlugin;

  /// No description provided for @pluginSettingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存「{name}」设置'**
  String pluginSettingsSaved(Object name);

  /// No description provided for @couldNotReadPatchSettings.
  ///
  /// In zh, this message translates to:
  /// **'读取补丁设置失败：{error}'**
  String couldNotReadPatchSettings(Object error);

  /// No description provided for @uninstallPatch.
  ///
  /// In zh, this message translates to:
  /// **'卸载兼容性补丁'**
  String get uninstallPatch;

  /// No description provided for @uninstallPatchDetail.
  ///
  /// In zh, this message translates to:
  /// **'确定卸载「{displayName}」吗？该插件的配置及关联数据（如快存备份或快捷键预设）也会一并清理，不会影响你的模组与主存档。'**
  String uninstallPatchDetail(Object displayName);

  /// No description provided for @uninstall.
  ///
  /// In zh, this message translates to:
  /// **'卸载'**
  String get uninstall;

  /// No description provided for @uninstalled.
  ///
  /// In zh, this message translates to:
  /// **'已卸载「{displayName}」'**
  String uninstalled(Object displayName);

  /// No description provided for @couldNotUninstall.
  ///
  /// In zh, this message translates to:
  /// **'卸载失败：{error}'**
  String couldNotUninstall(Object error);

  /// No description provided for @cannotOpenFilePicker.
  ///
  /// In zh, this message translates to:
  /// **'无法打开文件选择器：{error}'**
  String cannotOpenFilePicker(Object error);

  /// No description provided for @checkForPatchUpdates.
  ///
  /// In zh, this message translates to:
  /// **'检查已安装补丁更新'**
  String get checkForPatchUpdates;

  /// No description provided for @reloadCatalog.
  ///
  /// In zh, this message translates to:
  /// **'刷新在线列表'**
  String get reloadCatalog;

  /// No description provided for @installedCount.
  ///
  /// In zh, this message translates to:
  /// **'已安装 ({count})'**
  String installedCount(Object count);

  /// No description provided for @catalog.
  ///
  /// In zh, this message translates to:
  /// **'在线下载中心'**
  String get catalog;

  /// No description provided for @noPatchesInstalled.
  ///
  /// In zh, this message translates to:
  /// **'暂未安装兼容性补丁'**
  String get noPatchesInstalled;

  /// No description provided for @noPatchesHint.
  ///
  /// In zh, this message translates to:
  /// **'前往「在线下载中心」自由挑选需要的补丁，或点击右上角 + 号导入本地压缩包。'**
  String get noPatchesHint;

  /// No description provided for @browseCatalog.
  ///
  /// In zh, this message translates to:
  /// **'前往在线下载中心'**
  String get browseCatalog;

  /// No description provided for @patchVersion.
  ///
  /// In zh, this message translates to:
  /// **'v{version}{suffix}'**
  String patchVersion(Object version, Object suffix);

  /// No description provided for @configurable.
  ///
  /// In zh, this message translates to:
  /// **'可设置'**
  String get configurable;

  /// No description provided for @patchSettings.
  ///
  /// In zh, this message translates to:
  /// **'补丁设置'**
  String get patchSettings;

  /// No description provided for @loadingPatchCatalog.
  ///
  /// In zh, this message translates to:
  /// **'正在获取在线补丁清单...'**
  String get loadingPatchCatalog;

  /// No description provided for @cannotConnectToPatchRepository.
  ///
  /// In zh, this message translates to:
  /// **'无法连接补丁仓库'**
  String get cannotConnectToPatchRepository;

  /// No description provided for @reconnect.
  ///
  /// In zh, this message translates to:
  /// **'重试连接'**
  String get reconnect;

  /// No description provided for @noPatchesAvailable.
  ///
  /// In zh, this message translates to:
  /// **'在线清单暂无可用补丁'**
  String get noPatchesAvailable;

  /// No description provided for @pullDownToRefreshLater.
  ///
  /// In zh, this message translates to:
  /// **'请稍后下拉刷新重试。'**
  String get pullDownToRefreshLater;

  /// No description provided for @patchSource.
  ///
  /// In zh, this message translates to:
  /// **'线路：{mirror} · {count} 个'**
  String patchSource(Object mirror, Object count);

  /// No description provided for @updating.
  ///
  /// In zh, this message translates to:
  /// **'更新中...'**
  String get updating;

  /// No description provided for @updatePatchCount.
  ///
  /// In zh, this message translates to:
  /// **'一键更新 ({count})'**
  String updatePatchCount(Object count);

  /// No description provided for @installing.
  ///
  /// In zh, this message translates to:
  /// **'安装中...'**
  String get installing;

  /// No description provided for @installAllCount.
  ///
  /// In zh, this message translates to:
  /// **'全部安装 ({count})'**
  String installAllCount(Object count);

  /// No description provided for @downloadPatch.
  ///
  /// In zh, this message translates to:
  /// **'下载'**
  String get downloadPatch;

  /// No description provided for @patchHotReloadHint.
  ///
  /// In zh, this message translates to:
  /// **'保存后切回游戏即生效'**
  String get patchHotReloadHint;

  /// No description provided for @appliesAtNextLaunch.
  ///
  /// In zh, this message translates to:
  /// **'保存后下次启动游戏生效'**
  String get appliesAtNextLaunch;

  /// No description provided for @saving.
  ///
  /// In zh, this message translates to:
  /// **'保存中...'**
  String get saving;

  /// No description provided for @saveSettings.
  ///
  /// In zh, this message translates to:
  /// **'保存设置'**
  String get saveSettings;

  /// No description provided for @performanceAndCompatibility.
  ///
  /// In zh, this message translates to:
  /// **'流畅度与兼容设置'**
  String get performanceAndCompatibility;

  /// No description provided for @performanceAndStartup.
  ///
  /// In zh, this message translates to:
  /// **'性能与启动检查'**
  String get performanceAndStartup;

  /// No description provided for @smoothLoading.
  ///
  /// In zh, this message translates to:
  /// **'加载防卡顿优化'**
  String get smoothLoading;

  /// No description provided for @smoothLoadingHint.
  ///
  /// In zh, this message translates to:
  /// **'分散大型模组加载压力，减少切图和游玩时的掉帧'**
  String get smoothLoadingHint;

  /// No description provided for @reduceLogging.
  ///
  /// In zh, this message translates to:
  /// **'减少后台日志开销'**
  String get reduceLogging;

  /// No description provided for @reduceLoggingHint.
  ///
  /// In zh, this message translates to:
  /// **'过滤多余调试记录，降低手机发热与卡顿'**
  String get reduceLoggingHint;

  /// No description provided for @launchPreflight.
  ///
  /// In zh, this message translates to:
  /// **'启动前体检'**
  String get launchPreflight;

  /// No description provided for @preflightHint.
  ///
  /// In zh, this message translates to:
  /// **'进游戏前自动排查缺少前置或重复安装的模组'**
  String get preflightHint;

  /// No description provided for @display.
  ///
  /// In zh, this message translates to:
  /// **'画面与显示'**
  String get display;

  /// No description provided for @preventRotationFreezes.
  ///
  /// In zh, this message translates to:
  /// **'横屏显示防卡死'**
  String get preventRotationFreezes;

  /// No description provided for @rotationHint.
  ///
  /// In zh, this message translates to:
  /// **'避免部分新系统手机在旋转屏幕时画面卡住'**
  String get rotationHint;

  /// No description provided for @showFpsAndMemory.
  ///
  /// In zh, this message translates to:
  /// **'游戏内显示帧率与内存'**
  String get showFpsAndMemory;

  /// No description provided for @performanceOverlayHint.
  ///
  /// In zh, this message translates to:
  /// **'在游戏画面顶部显示实时帧率（FPS）与内存占用'**
  String get performanceOverlayHint;

  /// No description provided for @checkingOnlineVersion.
  ///
  /// In zh, this message translates to:
  /// **'正在检查云端版本...'**
  String get checkingOnlineVersion;

  /// No description provided for @couldNotFetchSmapiVersion.
  ///
  /// In zh, this message translates to:
  /// **'未能获取云端 SMAPI 版本信息'**
  String get couldNotFetchSmapiVersion;

  /// No description provided for @downloadSmapi.
  ///
  /// In zh, this message translates to:
  /// **'下载 SMAPI 核心'**
  String get downloadSmapi;

  /// No description provided for @downloadSmapiDetail.
  ///
  /// In zh, this message translates to:
  /// **'即将从云端下载最新 SMAPI v{version}{size} 并自动安装。{notes}'**
  String downloadSmapiDetail(Object version, Object size, Object notes);

  /// No description provided for @downloadNow.
  ///
  /// In zh, this message translates to:
  /// **'立即下载'**
  String get downloadNow;

  /// No description provided for @latestVersionInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版本'**
  String get latestVersionInstalled;

  /// No description provided for @smapiUpToDateDetail.
  ///
  /// In zh, this message translates to:
  /// **'当前 SMAPI 核心 v{installed} 已是云端最新版本（v{latest}），无需更新。'**
  String smapiUpToDateDetail(Object installed, Object latest);

  /// No description provided for @downloadAgain.
  ///
  /// In zh, this message translates to:
  /// **'重新下载'**
  String get downloadAgain;

  /// No description provided for @smapiUpdateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'发现新版 SMAPI'**
  String get smapiUpdateAvailable;

  /// No description provided for @smapiUpdateDetail.
  ///
  /// In zh, this message translates to:
  /// **'当前版本：v{installed}\n云端最新：v{latest}{size}{notes}'**
  String smapiUpdateDetail(
    Object installed,
    Object latest,
    Object size,
    Object notes,
  );

  /// No description provided for @updateNow.
  ///
  /// In zh, this message translates to:
  /// **'立即更新'**
  String get updateNow;

  /// No description provided for @connecting.
  ///
  /// In zh, this message translates to:
  /// **'正在连接下载线路...'**
  String get connecting;

  /// No description provided for @installedSmapiV.
  ///
  /// In zh, this message translates to:
  /// **'已安装最新 SMAPI v{ver}'**
  String installedSmapiV(Object ver);

  /// No description provided for @smapiInstalled.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 下载安装完成'**
  String get smapiInstalled;

  /// No description provided for @downloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载失败：{error}'**
  String downloadFailed(Object error);

  /// No description provided for @ready.
  ///
  /// In zh, this message translates to:
  /// **'已就绪'**
  String get ready;

  /// No description provided for @smapiModLoader.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 模组核心'**
  String get smapiModLoader;

  /// No description provided for @smapiInstalledHint.
  ///
  /// In zh, this message translates to:
  /// **'支持在线升级或导入本地压缩包'**
  String get smapiInstalledHint;

  /// No description provided for @smapiMissingHint.
  ///
  /// In zh, this message translates to:
  /// **'请先在线下载最新版或导入 ZIP'**
  String get smapiMissingHint;

  /// No description provided for @downloadingSmapi.
  ///
  /// In zh, this message translates to:
  /// **'正在下载最新 SMAPI...'**
  String get downloadingSmapi;

  /// No description provided for @gameVersion.
  ///
  /// In zh, this message translates to:
  /// **'游戏版本'**
  String get gameVersion;

  /// No description provided for @notFound.
  ///
  /// In zh, this message translates to:
  /// **'未检测到'**
  String get notFound;

  /// No description provided for @patchesEnabled.
  ///
  /// In zh, this message translates to:
  /// **'{enabledFixes} / {totalFixes} 已开启'**
  String patchesEnabled(Object enabledFixes, Object totalFixes);

  /// No description provided for @androidApi.
  ///
  /// In zh, this message translates to:
  /// **'系统版本接口'**
  String get androidApi;

  /// No description provided for @getSmapi.
  ///
  /// In zh, this message translates to:
  /// **'下载核心'**
  String get getSmapi;

  /// No description provided for @updateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'有新版本'**
  String get updateAvailable;

  /// No description provided for @importZip.
  ///
  /// In zh, this message translates to:
  /// **'导入 ZIP'**
  String get importZip;

  /// No description provided for @repair.
  ///
  /// In zh, this message translates to:
  /// **'修复文件'**
  String get repair;

  /// No description provided for @rebuildGameFiles.
  ///
  /// In zh, this message translates to:
  /// **'重新准备游戏文件'**
  String get rebuildGameFiles;

  /// No description provided for @rebuildGameDetail.
  ///
  /// In zh, this message translates to:
  /// **'将重新提取游戏本体文件并重建运行缓存，适合解决更新游戏后进不去或文件异常的情况。你的模组和存档完全不会丢失。'**
  String get rebuildGameDetail;

  /// No description provided for @repairNow.
  ///
  /// In zh, this message translates to:
  /// **'确认修复'**
  String get repairNow;

  /// No description provided for @rebuildGameScheduled.
  ///
  /// In zh, this message translates to:
  /// **'已重置完成，下次启动游戏时会自动重新准备'**
  String get rebuildGameScheduled;

  /// No description provided for @screenKeysSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义游戏内悬浮按键与预设方案'**
  String get screenKeysSubtitle;

  /// No description provided for @downloadOrImportCompatibilityPatches.
  ///
  /// In zh, this message translates to:
  /// **'前往下载中心挑选或导入兼容性补丁'**
  String get downloadOrImportCompatibilityPatches;

  /// No description provided for @patchesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'已开启 {enabledFixes} / {count} 个 · 支持在线下载'**
  String patchesSubtitle(Object enabledFixes, Object count);

  /// No description provided for @performanceSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'防卡顿优化、启动检查与机型适配'**
  String get performanceSubtitle;

  /// No description provided for @diagnosticCounts.
  ///
  /// In zh, this message translates to:
  /// **'发现 {errCount} 条错误 · {warnCount} 条提醒'**
  String diagnosticCounts(Object errCount, Object warnCount);

  /// No description provided for @logSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看运行记录，闪退时可一键求助'**
  String get logSubtitle;

  /// No description provided for @smapiSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁、运行选项与问题排查'**
  String get smapiSubtitle;

  /// No description provided for @checkingGame.
  ///
  /// In zh, this message translates to:
  /// **'正在检查游戏状态...'**
  String get checkingGame;

  /// No description provided for @gameAndSmapiVersion.
  ///
  /// In zh, this message translates to:
  /// **'星露谷 {version}{smapi}'**
  String gameAndSmapiVersion(Object version, Object smapi);

  /// No description provided for @stardewValleyNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未检测到《星露谷物语》'**
  String get stardewValleyNotFound;

  /// No description provided for @playStardewValley.
  ///
  /// In zh, this message translates to:
  /// **'启动星露谷物语'**
  String get playStardewValley;

  /// No description provided for @firstSmapiDownload.
  ///
  /// In zh, this message translates to:
  /// **'首次启动将自动在线下载最新 SMAPI 核心'**
  String get firstSmapiDownload;

  /// No description provided for @readyToPlay.
  ///
  /// In zh, this message translates to:
  /// **'游戏环境已就绪，点击下方按钮即可游玩'**
  String get readyToPlay;

  /// No description provided for @firstLaunchWait.
  ///
  /// In zh, this message translates to:
  /// **'首次启动会自动准备游戏文件，请稍候片刻'**
  String get firstLaunchWait;

  /// No description provided for @activeModProfile.
  ///
  /// In zh, this message translates to:
  /// **'当前模组方案'**
  String get activeModProfile;

  /// No description provided for @customUnsaved.
  ///
  /// In zh, this message translates to:
  /// **'临时调整（未存方案）'**
  String get customUnsaved;

  /// No description provided for @switchProfile.
  ///
  /// In zh, this message translates to:
  /// **'切换'**
  String get switchProfile;

  /// No description provided for @preparingGame.
  ///
  /// In zh, this message translates to:
  /// **'正在准备游戏...'**
  String get preparingGame;

  /// No description provided for @startGame.
  ///
  /// In zh, this message translates to:
  /// **'开始游戏'**
  String get startGame;

  /// No description provided for @enabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用 Mod'**
  String get enabled;

  /// No description provided for @totalMods.
  ///
  /// In zh, this message translates to:
  /// **'模组总数'**
  String get totalMods;

  /// No description provided for @saveCount.
  ///
  /// In zh, this message translates to:
  /// **'存档数量'**
  String get saveCount;

  /// No description provided for @issueAlerts.
  ///
  /// In zh, this message translates to:
  /// **'异常提醒'**
  String get issueAlerts;

  /// No description provided for @detecting.
  ///
  /// In zh, this message translates to:
  /// **'检测中'**
  String get detecting;

  /// No description provided for @gameSetup.
  ///
  /// In zh, this message translates to:
  /// **'运行环境'**
  String get gameSetup;

  /// No description provided for @setupNeeded.
  ///
  /// In zh, this message translates to:
  /// **'待配置'**
  String get setupNeeded;

  /// No description provided for @smapiCore.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 核心'**
  String get smapiCore;

  /// No description provided for @modsToReview.
  ///
  /// In zh, this message translates to:
  /// **'{issueCount} 个模组需要处理'**
  String modsToReview(int issueCount);

  /// No description provided for @brokenModDetail.
  ///
  /// In zh, this message translates to:
  /// **'{name}：文件损坏，无法读取'**
  String brokenModDetail(Object name);

  /// No description provided for @missingModDependencies.
  ///
  /// In zh, this message translates to:
  /// **'{name} 缺少前置：{dependencies}'**
  String missingModDependencies(Object name, Object dependencies);

  /// No description provided for @duplicateModDetail.
  ///
  /// In zh, this message translates to:
  /// **'{name} 存在重复安装的同名模组'**
  String duplicateModDetail(Object name);

  /// No description provided for @view.
  ///
  /// In zh, this message translates to:
  /// **'查看'**
  String get view;

  /// No description provided for @installGameHint.
  ///
  /// In zh, this message translates to:
  /// **'请先安装 {minGameVer} 及以上版本《星露谷物语》，再点击右侧刷新'**
  String installGameHint(Object minGameVer);

  /// No description provided for @refresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get refresh;

  /// No description provided for @deepSeekHint.
  ///
  /// In zh, this message translates to:
  /// **'如 deepseek-chat / deepseek-reasoner'**
  String get deepSeekHint;

  /// No description provided for @kimiHint.
  ///
  /// In zh, this message translates to:
  /// **'如 kimi-k2.5 / moonshot-v1-8k'**
  String get kimiHint;

  /// No description provided for @siliconflow.
  ///
  /// In zh, this message translates to:
  /// **'硅基流动'**
  String get siliconflow;

  /// No description provided for @siliconFlowHint.
  ///
  /// In zh, this message translates to:
  /// **'如 Qwen/Qwen2.5-7B-Instruct（免费）'**
  String get siliconFlowHint;

  /// No description provided for @zhipuGlm.
  ///
  /// In zh, this message translates to:
  /// **'智谱 GLM'**
  String get zhipuGlm;

  /// No description provided for @zhipuHint.
  ///
  /// In zh, this message translates to:
  /// **'如 glm-4-flash（免费）'**
  String get zhipuHint;

  /// No description provided for @customProvider.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get customProvider;

  /// No description provided for @fetchModelsOrEnterAModel.
  ///
  /// In zh, this message translates to:
  /// **'点击右侧「获取模型」或手动填写模型名'**
  String get fetchModelsOrEnterAModel;

  /// No description provided for @enterAnEndpointStartingWithHttps.
  ///
  /// In zh, this message translates to:
  /// **'请先填写以 https:// 开头的接口地址'**
  String get enterAnEndpointStartingWithHttps;

  /// No description provided for @apiKeyRequiredForModels.
  ///
  /// In zh, this message translates to:
  /// **'请先填写 API Key 再获取模型列表'**
  String get apiKeyRequiredForModels;

  /// No description provided for @selectedModel.
  ///
  /// In zh, this message translates to:
  /// **'已获取并选中模型：{first}'**
  String selectedModel(Object first);

  /// No description provided for @endpointMustStartWithHttps.
  ///
  /// In zh, this message translates to:
  /// **'接口地址必须以 https:// 开头'**
  String get endpointMustStartWithHttps;

  /// No description provided for @aiSettingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存 AI 排错接口配置'**
  String get aiSettingsSaved;

  /// No description provided for @aiAnalysisSettings.
  ///
  /// In zh, this message translates to:
  /// **'AI 日志排错配置'**
  String get aiAnalysisSettings;

  /// No description provided for @aiSettingsDetail.
  ///
  /// In zh, this message translates to:
  /// **'配置自己的 API Key 后，可在「SMAPI → 运行日志与排错」中直接出排错报告。Key 仅存在本机私有目录，不会上传或打入诊断包。'**
  String get aiSettingsDetail;

  /// No description provided for @baseUrl.
  ///
  /// In zh, this message translates to:
  /// **'接口地址（Base URL）'**
  String get baseUrl;

  /// No description provided for @baseUrlPreset.
  ///
  /// In zh, this message translates to:
  /// **'接口地址（官方预设已锁定）'**
  String get baseUrlPreset;

  /// No description provided for @savedLeaveBlankToKeep.
  ///
  /// In zh, this message translates to:
  /// **'已保存（{maskedApiKey}），留空则保持不变'**
  String savedLeaveBlankToKeep(Object maskedApiKey);

  /// No description provided for @enterSkOrProviderKey.
  ///
  /// In zh, this message translates to:
  /// **'请输入 sk-... 或厂商 API Key'**
  String get enterSkOrProviderKey;

  /// No description provided for @clearSavedKey.
  ///
  /// In zh, this message translates to:
  /// **'清除已保存的 Key'**
  String get clearSavedKey;

  /// No description provided for @modelName.
  ///
  /// In zh, this message translates to:
  /// **'模型名称（Model）'**
  String get modelName;

  /// No description provided for @loading.
  ///
  /// In zh, this message translates to:
  /// **'获取中'**
  String get loading;

  /// No description provided for @getModels.
  ///
  /// In zh, this message translates to:
  /// **'获取模型'**
  String get getModels;

  /// No description provided for @chooseFromModel.
  ///
  /// In zh, this message translates to:
  /// **'从已获取的 {count} 个模型中选择'**
  String chooseFromModel(int count);

  /// No description provided for @savingAi.
  ///
  /// In zh, this message translates to:
  /// **'正在保存...'**
  String get savingAi;

  /// No description provided for @chooseModel.
  ///
  /// In zh, this message translates to:
  /// **'选择模型（{count}）'**
  String chooseModel(Object count);

  /// No description provided for @searchModels.
  ///
  /// In zh, this message translates to:
  /// **'搜索模型名…'**
  String get searchModels;

  /// No description provided for @noMatchingModels.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的模型'**
  String get noMatchingModels;

  /// No description provided for @authorName.
  ///
  /// In zh, this message translates to:
  /// **'千杯寒雪'**
  String get authorName;

  /// No description provided for @releaseHighlights.
  ///
  /// In zh, this message translates to:
  /// **'本版本更新内容'**
  String get releaseHighlights;

  /// No description provided for @remoteCoopReleaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'异地联机（Beta，默认关闭）'**
  String get remoteCoopReleaseTitle;

  /// No description provided for @remoteCoopReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'在「设置 → 异地联机 (Beta)」开启后，可在启动页免 VPN 建立或加入远程房间（EasyTier 双端 no_tun 组网，不冲突系统代理/加速器）；内置 3 个国内公共节点、支持智能选点 / 优先自定义 / 仅自定义策略与自建节点 Docker 指南，配套前置环境检查与一键脱敏「联机诊断」（含农场 UDP 探测）。'**
  String get remoteCoopReleaseNotes;

  /// No description provided for @trilingualReleaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'简体 / 繁体 / 英文三语本地化'**
  String get trilingualReleaseTitle;

  /// No description provided for @trilingualReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'启动器界面、引导页、系统弹窗、文本长按菜单、AI 日志诊断提示词与缓存、屏幕按键默认方案、游戏加载遮罩及全部 19 个兼容性补丁全面支持简体中文、繁體中文与 English，默认跟随系统语言，可在「外观与主题」及引导页随时切换。'**
  String get trilingualReleaseNotes;

  /// No description provided for @bundleExtrasReleaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 方案打包分享增强'**
  String get bundleExtrasReleaseTitle;

  /// No description provided for @bundleExtrasReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'Mod 方案导出 .zip 新增可选附带关联存档（默认不勾选）、屏幕按键方案与白名单兼容性补丁配置，支持导出前体积估算；导入时隔离 Mods/ 与 Extras/、同名存档默认跳过不覆盖、保留已有 Mod 配置并支持失败回滚，完全兼容旧版导入。'**
  String get bundleExtrasReleaseNotes;

  /// No description provided for @uiPolishReleaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'全局 UI 一致性与交互精修'**
  String get uiPolishReleaseTitle;

  /// No description provided for @uiPolishReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'统一二级页面、搜索框、选择框与横屏 5 Tab 侧栏适配，长标题自动单行滚动展示，日志页去除多余顶部刷新按钮保留下拉刷新，修复无障碍按钮语义与长文本截断。'**
  String get uiPolishReleaseNotes;

  /// No description provided for @beta9UpdatesReleaseTitle.
  ///
  /// In zh, this message translates to:
  /// **'配套更新建议'**
  String get beta9UpdatesReleaseTitle;

  /// No description provided for @beta9UpdatesReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'升级后建议在「SMAPI」页将核心更新至 4.5.2.11，并在「兼容性补丁」中将「多人联机增强」更新至 2.1.0（异地联机必需）及同步更新其他补丁以获得完整多语言支持。'**
  String get beta9UpdatesReleaseNotes;

  /// No description provided for @aiAnalysisTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义 AI 日志排错与体验重排'**
  String get aiAnalysisTitle;

  /// No description provided for @aiAnalysisNotes.
  ///
  /// In zh, this message translates to:
  /// **'设置页新增「AI 日志排错」，支持配置 DeepSeek、Kimi、硅基流动、智谱 GLM 或自定义 OpenAI 兼容接口并自动拉取模型列表；按日志指纹持久化缓存诊断结果省 token，日志页支持优先唤起豆包 / DeepSeek 客户端。'**
  String get aiAnalysisNotes;

  /// No description provided for @safeSavesTitle.
  ///
  /// In zh, this message translates to:
  /// **'存档安全、备份原子化与启动防误触'**
  String get safeSavesTitle;

  /// No description provided for @safeSavesNotes.
  ///
  /// In zh, this message translates to:
  /// **'隐藏农场恢复清晨备份改为原地恢复并保留 Mod 附加文件；首次导入自动校验主存档文件并点名提示残缺项；手动存档/模组备份改为临时文件写入校验后原子落盘；启动准备期间拦截手动启停或删除模组。'**
  String get safeSavesNotes;

  /// No description provided for @flatArchivesTitle.
  ///
  /// In zh, this message translates to:
  /// **'平铺压缩包安装与低内存流式解压'**
  String get flatArchivesTitle;

  /// No description provided for @flatArchivesNotes.
  ///
  /// In zh, this message translates to:
  /// **'修复根目录直接放 manifest.json 的平铺模组压缩包无法安装的问题；Rust 扫描器改为全字段大小写无关解析，首次准备游戏资源改为 64 KiB 流式分块解压，显著降低低内存设备闪退风险。'**
  String get flatArchivesNotes;

  /// No description provided for @settingsUpdatesTitle.
  ///
  /// In zh, this message translates to:
  /// **'界面精简与配套核心/补丁升级建议'**
  String get settingsUpdatesTitle;

  /// No description provided for @settingsUpdatesNotes.
  ///
  /// In zh, this message translates to:
  /// **'优化设置页全部二级标题单行展示，备份管理页仅保留「存档」与「模组」筛选；升级后建议同步更新 SMAPI 核心至 4.5.2.10，并在「兼容性补丁」更新「重型模组优化」2.2.1、「多人联机增强」2.0.2、「屏幕按键」2.2.1、「智能存档」2.0.2 与新增的「Sunberry Village 修复」1.0.0。'**
  String get settingsUpdatesNotes;

  /// No description provided for @consistentThemeTitle.
  ///
  /// In zh, this message translates to:
  /// **'界面主题统一与搜索交互修复'**
  String get consistentThemeTitle;

  /// No description provided for @consistentThemeNotes.
  ///
  /// In zh, this message translates to:
  /// **'统一全站 Material 3 语义色与 14dp 输入框风格，优化深色模式下日志 AI 图标对比度；修复模组页搜索框双边框残留，并在点击空白区域或收起软键盘时自动退出输入焦点。'**
  String get consistentThemeNotes;

  /// No description provided for @saveIntegrityTitle.
  ///
  /// In zh, this message translates to:
  /// **'存档与核心可靠性加固'**
  String get saveIntegrityTitle;

  /// No description provided for @saveIntegrityNotes.
  ///
  /// In zh, this message translates to:
  /// **'存档恢复与晨档还原改用分段原子覆盖与失败回滚机制，并协同游戏进程互斥锁，避免异常中断造成存档损坏或配置写入冲突。'**
  String get saveIntegrityNotes;

  /// No description provided for @offlineListTitle.
  ///
  /// In zh, this message translates to:
  /// **'内置离线兼容库更新（2026.12.09.1）'**
  String get offlineListTitle;

  /// No description provided for @offlineListNotes.
  ///
  /// In zh, this message translates to:
  /// **'补充 11 款实测确认不兼容手机版的模组提示，并新增 Mobile Phone 模组与「手机模组适配（MobilePhoneFix）」的自动推荐关联。'**
  String get offlineListNotes;

  /// No description provided for @recommendedUpdatesTitle.
  ///
  /// In zh, this message translates to:
  /// **'配套核心与兼容性补丁升级建议'**
  String get recommendedUpdatesTitle;

  /// No description provided for @recommendedUpdatesNotes.
  ///
  /// In zh, this message translates to:
  /// **'升级后建议前往「SMAPI」页更新至 4.5.2.9 核心，并在「兼容性补丁」更新「智能存档」2.0.1、「CJB 物品生成手机适配」2.0.1、「模组界面自动缩放」2.0.4 与新增的「手机模组适配」1.0.0。'**
  String get recommendedUpdatesNotes;

  /// No description provided for @translationsTitle.
  ///
  /// In zh, this message translates to:
  /// **'智能 Mod 汉化导入与保留'**
  String get translationsTitle;

  /// No description provided for @translationsNotes.
  ///
  /// In zh, this message translates to:
  /// **'支持直接导入纯 i18n 汉化压缩包或单个 .json 汉化文件，自动识别并匹配已装 Mod（多候选可手动选择）；Mod 原地升级时自动保留汉化，删除时同步清理。'**
  String get translationsNotes;

  /// No description provided for @xnbWarningTitle.
  ///
  /// In zh, this message translates to:
  /// **'旧版 XNB Mod 拦截提醒'**
  String get xnbWarningTitle;

  /// No description provided for @xnbWarningNotes.
  ///
  /// In zh, this message translates to:
  /// **'导入早期 .xnb 替换文件或纯 XNB 压缩包时自动拒绝并弹窗提示改用 Content Patcher（CP）内容包，不影响正常带 manifest.json 的 CP 模组。'**
  String get xnbWarningNotes;

  /// No description provided for @updateAlertsTitle.
  ///
  /// In zh, this message translates to:
  /// **'更新提醒与主页精简'**
  String get updateAlertsTitle;

  /// No description provided for @updateAlertsNotes.
  ///
  /// In zh, this message translates to:
  /// **'移除主页「运行环境」常驻的 Mod 更新行，保留顶部新版本横幅；Mod 管理页更新横幅支持一键「忽略这次更新」或「永不提醒这些模组」（删除重装或新装 Mod 仍会正常提醒）。'**
  String get updateAlertsNotes;

  /// No description provided for @screenKeysTitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕按键全面优化'**
  String get screenKeysTitle;

  /// No description provided for @screenKeysNotes.
  ///
  /// In zh, this message translates to:
  /// **'移除冗余预设并忽略「原版游戏」方案；默认方案及新建方案自动预置「表情（Y）」与「SMAPI 命令」按钮，配合新版「屏幕按键」2.2.0 实现中文自适应宽度、自动避让工具栏与打开菜单自动收起。'**
  String get screenKeysNotes;

  /// No description provided for @coreUpdatesTitle.
  ///
  /// In zh, this message translates to:
  /// **'配套核心与补丁升级建议'**
  String get coreUpdatesTitle;

  /// No description provided for @coreUpdatesNotes.
  ///
  /// In zh, this message translates to:
  /// **'升级后建议前往「SMAPI」页更新至 4.5.2.8 核心，并在「兼容性补丁」刷新更新「屏幕按键」2.2.0 与新增的「额外机器与动物配置修复」1.0.0。'**
  String get coreUpdatesNotes;

  /// No description provided for @rarImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'支持 RAR 压缩包直接导入'**
  String get rarImportTitle;

  /// No description provided for @rarImportNotes.
  ///
  /// In zh, this message translates to:
  /// **'支持在启动器内选文件或通过外部分享直接导入 .rar（RAR4/RAR5）格式的 Mod、存档与方案压缩包，采用原生 Rust 引擎高速解压。'**
  String get rarImportNotes;

  /// No description provided for @importProgressTitle.
  ///
  /// In zh, this message translates to:
  /// **'大文件导入进度条与等待提示'**
  String get importProgressTitle;

  /// No description provided for @importProgressNotes.
  ///
  /// In zh, this message translates to:
  /// **'导入大型压缩包或批量导入时，界面底部实时显示读取与解压进度条及百分比，不再以为卡死。'**
  String get importProgressNotes;

  /// No description provided for @aliasesTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 自定义别名与 Nexus 尾号'**
  String get aliasesTitle;

  /// No description provided for @aliasesNotes.
  ///
  /// In zh, this message translates to:
  /// **'可为任意 Mod 设置自定义中文别名（支持按别名搜索与排序），展开 Mod 卡片可直接查看并一键复制 Nexus 尾号。'**
  String get aliasesNotes;

  /// No description provided for @launcherStabilityTitle.
  ///
  /// In zh, this message translates to:
  /// **'优化更新弹窗与启动稳定性'**
  String get launcherStabilityTitle;

  /// No description provided for @launcherStabilityNotes.
  ///
  /// In zh, this message translates to:
  /// **'优化发现新版本弹窗的按钮布局，修复部分华为鸿蒙 NEXT 容器环境下的启动兼容问题，增强后台防卡死与异常诊断日志收集。'**
  String get launcherStabilityNotes;

  /// No description provided for @betaFiveUpdates.
  ///
  /// In zh, this message translates to:
  /// **'升级后建议前往「SMAPI」页更新至 4.5.2.7 核心（修复 StardewUI / BirbCore / 秘密纸条框架与多农场排版），并在「兼容性补丁」中更新「模组界面自动缩放」2.0.3 与「Mod 界面触控与键盘适配」1.2.0。'**
  String get betaFiveUpdates;

  /// No description provided for @autoCheckTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动检测 Mod 更新'**
  String get autoCheckTitle;

  /// No description provided for @autoCheckNotes.
  ///
  /// In zh, this message translates to:
  /// **'打开启动器会自动检查已装 Mod 是否有新版，首页直接展示提醒，不用一个个手动去查；展开可更新的 Mod 可一键前往下载页，也能选择「这次不更新」或「忽略更新」（随时可恢复提醒）。'**
  String get autoCheckNotes;

  /// No description provided for @versionAlertsTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 新版适配提醒'**
  String get versionAlertsTitle;

  /// No description provided for @versionAlertsNotes.
  ///
  /// In zh, this message translates to:
  /// **'为已验证适配的常用 Mod 记录已测版本；如果 Mod 推出尚未在手机上测试的新版，更新前和安装后都会给出温和提示，避免贸然升级遇到闪退或界面异常。'**
  String get versionAlertsNotes;

  /// No description provided for @modLayoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 管理页排版更顺手'**
  String get modLayoutTitle;

  /// No description provided for @modLayoutNotes.
  ///
  /// In zh, this message translates to:
  /// **'统一「Mod 管理」标题大小与右上角加号按钮样式，展开卡片后的操作栏更精简紧凑。'**
  String get modLayoutNotes;

  /// No description provided for @betaFourUpdates.
  ///
  /// In zh, this message translates to:
  /// **'升级后建议前往「SMAPI」页更新至 4.5.2.6 核心（明显减轻发热与卡顿），并在「兼容性补丁」刷新更新「重型模组优化」2.1.0（降低长时间游玩闪退风险）。'**
  String get betaFourUpdates;

  /// No description provided for @onlineChecksTitle.
  ///
  /// In zh, this message translates to:
  /// **'在线 Mod 兼容性检查'**
  String get onlineChecksTitle;

  /// No description provided for @onlineChecksNotes.
  ///
  /// In zh, this message translates to:
  /// **'内置离线基线并支持云端热更：模组页自动标出不兼容或缺少配套补丁的模组，展开可一键禁用模组、一键安装或开启对应兼容性补丁；启动前对高危强退模组弹出确认提醒并支持一键禁用并启动。'**
  String get onlineChecksNotes;

  /// No description provided for @linkedKeysTitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕按键与模组方案联动'**
  String get linkedKeysTitle;

  /// No description provided for @linkedKeysNotes.
  ///
  /// In zh, this message translates to:
  /// **'模组方案与按键方案自动一对一关联，卸载或关闭模组自动清理对应按键；扫描出的快捷键支持点选切换增删；横屏与游戏内编辑模式均支持拖动总开关整组平移；新增按下后自动收起并默认进游戏收起。'**
  String get linkedKeysNotes;

  /// No description provided for @overlayTitle.
  ///
  /// In zh, this message translates to:
  /// **'模组列表与性能悬浮条优化'**
  String get overlayTitle;

  /// No description provided for @overlayNotes.
  ///
  /// In zh, this message translates to:
  /// **'新增内容包框架徽章（AT / CP / FS 等）；将游戏内性能悬浮条移至屏幕顶部居中，避开右上角剧情跳过按钮与所有关闭/返回按钮。'**
  String get overlayNotes;

  /// No description provided for @mobilePatchesTitle.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 4.5.2.5 与新补丁配套'**
  String get mobilePatchesTitle;

  /// No description provided for @mobilePatchesNotes.
  ///
  /// In zh, this message translates to:
  /// **'配合 SMAPI 4.5.2.5 支持官方 Nexus 版 SpaceCore 1.28.4、Furniture Framework、Tractor Mod、LookupAnything，并上线「Mod 界面触控与键盘适配」「CJB 物品生成手机适配」「LookupAnything 手机适配」。'**
  String get mobilePatchesNotes;

  /// No description provided for @smapiProtectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 核心更新保护'**
  String get smapiProtectionTitle;

  /// No description provided for @smapiProtectionNotes.
  ///
  /// In zh, this message translates to:
  /// **'修复更新或重装 SMAPI 核心时误删 SkiaSharp.dll 导致 StardewUI 等模组无法加载的问题，已受影响的设备将自动补全。'**
  String get smapiProtectionNotes;

  /// No description provided for @profileConflictsTitle.
  ///
  /// In zh, this message translates to:
  /// **'后台切回与方案冲突修复'**
  String get profileConflictsTitle;

  /// No description provided for @profileConflictsNotes.
  ///
  /// In zh, this message translates to:
  /// **'修复游戏仍在后台运行时点击「开始游戏」误报冲突的问题：未切换方案时直接切回前台游戏，切换方案时给出明确提示。'**
  String get profileConflictsNotes;

  /// No description provided for @encodingTitle.
  ///
  /// In zh, this message translates to:
  /// **'编码兼容与报错优化'**
  String get encodingTitle;

  /// No description provided for @encodingNotes.
  ///
  /// In zh, this message translates to:
  /// **'修复非 UTF-8（GBK / GB18030）编码的汉化模组 manifest.json 被误判为损坏及中文乱码的问题；同步精简错误提示弹窗，去掉冗余技术前缀。'**
  String get encodingNotes;

  /// No description provided for @modNoticesTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 列表与提示交互优化'**
  String get modNoticesTitle;

  /// No description provided for @modNoticesNotes.
  ///
  /// In zh, this message translates to:
  /// **'优化带 [AT] / [CP] / 【汉化】 前缀的模组头像首字显示与内容包框架徽章；优化弹窗与代码编辑视图下的顶层提示浮窗显示。'**
  String get modNoticesNotes;

  /// No description provided for @firstBetaTitle.
  ///
  /// In zh, this message translates to:
  /// **'首次测试版主要功能'**
  String get firstBetaTitle;

  /// No description provided for @adaptiveLayoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'双进程架构与自适应界面'**
  String get adaptiveLayoutTitle;

  /// No description provided for @adaptiveLayoutNotes.
  ///
  /// In zh, this message translates to:
  /// **'启动器与游戏分进程运行，不额外占用游戏内存；支持跟随系统深浅色与壁纸动态取色，手机和平板均可正常排版。'**
  String get adaptiveLayoutNotes;

  /// No description provided for @gameSetupTitle.
  ///
  /// In zh, this message translates to:
  /// **'一键部署游戏与 SMAPI'**
  String get gameSetupTitle;

  /// No description provided for @gameSetupNotes.
  ///
  /// In zh, this message translates to:
  /// **'自动识别已安装的《星露谷物语》1.6.15.3+ 本体并提取运行资源；内置 CNB / R2 / GitHub 三线路，可一键在线安装和更新 SMAPI 核心。'**
  String get gameSetupNotes;

  /// No description provided for @modProfilesNotes.
  ///
  /// In zh, this message translates to:
  /// **'支持直接从 QQ、微信或文件管理器把 .zip / .7z 模组包分享到启动器导入；支持多套模组方案切换、批量启停、直接编辑模组配置与缺失依赖提醒。'**
  String get modProfilesNotes;

  /// No description provided for @saveCenterTitle.
  ///
  /// In zh, this message translates to:
  /// **'存档管理与备份中心'**
  String get saveCenterTitle;

  /// No description provided for @saveCenterNotes.
  ///
  /// In zh, this message translates to:
  /// **'支持导入、导出、分享、隐藏存档，以及给指定存档绑定模组方案启动；模组和存档均可一键备份并在「设置 → 备份管理」随时恢复。'**
  String get saveCenterNotes;

  /// No description provided for @virtualKeysTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁与虚拟按键'**
  String get virtualKeysTitle;

  /// No description provided for @virtualKeysNotes.
  ///
  /// In zh, this message translates to:
  /// **'内置兼容性补丁商店（SVE 地图修正、FTM 性能优化、屏幕虚拟按键等），支持可视化配置插件参数与调整按键布局。'**
  String get virtualKeysNotes;

  /// No description provided for @diagnosticReportTitle.
  ///
  /// In zh, this message translates to:
  /// **'日志排障与测试诊断包'**
  String get diagnosticReportTitle;

  /// No description provided for @diagnosticReportNotes.
  ///
  /// In zh, this message translates to:
  /// **'内置 SMAPI 日志常见报错中文解读和 AI 诊断提示词；遇到问题可在「关于软件」一键导出脱敏诊断包发到测试群反馈。'**
  String get diagnosticReportNotes;

  /// No description provided for @inAppUpdatesTitle.
  ///
  /// In zh, this message translates to:
  /// **'应用内检查更新'**
  String get inAppUpdatesTitle;

  /// No description provided for @inAppUpdatesNotes.
  ///
  /// In zh, this message translates to:
  /// **'支持三线路检测新版本、查看更新日志并在应用内校验下载覆盖安装。'**
  String get inAppUpdatesNotes;

  /// No description provided for @betaRequirements.
  ///
  /// In zh, this message translates to:
  /// **'仅支持 64 位（ARM64）Android 9 及以上设备，需先在手机上安装《星露谷物语》1.6.15.3 及以上版本。'**
  String get betaRequirements;

  /// No description provided for @noLocalNotes.
  ///
  /// In zh, this message translates to:
  /// **'当前版本暂无本地更新日志，可点击「检查更新」联网获取最新说明。'**
  String get noLocalNotes;

  /// No description provided for @betaDate.
  ///
  /// In zh, this message translates to:
  /// **'测试版 · {date}'**
  String betaDate(Object date);

  /// No description provided for @limitedBeta.
  ///
  /// In zh, this message translates to:
  /// **'测试版'**
  String get limitedBeta;

  /// No description provided for @stableDate.
  ///
  /// In zh, this message translates to:
  /// **'正式版 · {date}'**
  String stableDate(Object date);

  /// No description provided for @stableRelease.
  ///
  /// In zh, this message translates to:
  /// **'正式版'**
  String get stableRelease;

  /// No description provided for @currentReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'当前版本更新日志'**
  String get currentReleaseNotes;

  /// No description provided for @beforeTesting.
  ///
  /// In zh, this message translates to:
  /// **'测试须知'**
  String get beforeTesting;

  /// No description provided for @downloadVerifiedWithSha256.
  ///
  /// In zh, this message translates to:
  /// **'安装包已下载并通过 SHA-256 校验'**
  String get downloadVerifiedWithSha256;

  /// No description provided for @systemInstallerOpened.
  ///
  /// In zh, this message translates to:
  /// **'已调起系统安装器'**
  String get systemInstallerOpened;

  /// No description provided for @cannotOpenInstallPermissions.
  ///
  /// In zh, this message translates to:
  /// **'无法打开安装权限设置：{error}'**
  String cannotOpenInstallPermissions(Object error);

  /// No description provided for @installPermissionHint.
  ///
  /// In zh, this message translates to:
  /// **'请先在系统设置中开启「允许来自此来源的应用」'**
  String get installPermissionHint;

  /// No description provided for @noBrowserDownloadAvailable.
  ///
  /// In zh, this message translates to:
  /// **'当前暂无可用的浏览器下载链接'**
  String get noBrowserDownloadAvailable;

  /// No description provided for @cannotOpenBrowser.
  ///
  /// In zh, this message translates to:
  /// **'打开浏览器失败：{error}'**
  String cannotOpenBrowser(Object error);

  /// No description provided for @launcherUpdateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'发现启动器新版本'**
  String get launcherUpdateAvailable;

  /// No description provided for @defaultReleaseNotes.
  ///
  /// In zh, this message translates to:
  /// **'包含性能优化与问题修复。'**
  String get defaultReleaseNotes;

  /// No description provided for @downloadingUpdate.
  ///
  /// In zh, this message translates to:
  /// **'正在下载更新...'**
  String get downloadingUpdate;

  /// No description provided for @installInstructions.
  ///
  /// In zh, this message translates to:
  /// **'安装包已下载并通过 SHA-256 校验。\n请先点击「去开启权限」允许安装未知应用，返回后再点击「继续安装」。'**
  String get installInstructions;

  /// No description provided for @downloadProgress.
  ///
  /// In zh, this message translates to:
  /// **'下载中 {percent}%'**
  String downloadProgress(Object percent);

  /// No description provided for @downloading.
  ///
  /// In zh, this message translates to:
  /// **'下载中...'**
  String get downloading;

  /// No description provided for @allowInstalls.
  ///
  /// In zh, this message translates to:
  /// **'去开启权限'**
  String get allowInstalls;

  /// No description provided for @continueInstall.
  ///
  /// In zh, this message translates to:
  /// **'继续安装'**
  String get continueInstall;

  /// No description provided for @later.
  ///
  /// In zh, this message translates to:
  /// **'稍后'**
  String get later;

  /// No description provided for @browser.
  ///
  /// In zh, this message translates to:
  /// **'浏览器下载'**
  String get browser;

  /// No description provided for @skipVersion.
  ///
  /// In zh, this message translates to:
  /// **'忽略此版本'**
  String get skipVersion;

  /// No description provided for @clearSearch.
  ///
  /// In zh, this message translates to:
  /// **'清除搜索'**
  String get clearSearch;

  /// No description provided for @switchedProfile.
  ///
  /// In zh, this message translates to:
  /// **'已切换到「{name}」（开启 {enabledCount} 个模组）'**
  String switchedProfile(Object name, int enabledCount);

  /// No description provided for @couldNotSwitch.
  ///
  /// In zh, this message translates to:
  /// **'切换失败：{error}'**
  String couldNotSwitch(Object error);

  /// No description provided for @newModProfile.
  ///
  /// In zh, this message translates to:
  /// **'新建模组方案'**
  String get newModProfile;

  /// No description provided for @profileNameHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：只开 CJB / 大型扩展'**
  String get profileNameHint;

  /// No description provided for @createProfileHint.
  ///
  /// In zh, this message translates to:
  /// **'会记住现在开启的模组，以后一键切换'**
  String get createProfileHint;

  /// No description provided for @savedProfile.
  ///
  /// In zh, this message translates to:
  /// **'已保存方案「{name}」'**
  String savedProfile(Object name);

  /// No description provided for @shareProfileTitle.
  ///
  /// In zh, this message translates to:
  /// **'分享「{name}」'**
  String shareProfileTitle(Object name);

  /// No description provided for @bundleRequired.
  ///
  /// In zh, this message translates to:
  /// **'Mod 方案与已启用的 Mod'**
  String get bundleRequired;

  /// No description provided for @bundlePrivacy.
  ///
  /// In zh, this message translates to:
  /// **'Mod 文件可能含个人配置，请仅与信任的人分享。'**
  String get bundlePrivacy;

  /// No description provided for @bundleSaves.
  ///
  /// In zh, this message translates to:
  /// **'关联存档'**
  String get bundleSaves;

  /// No description provided for @bundleKeys.
  ///
  /// In zh, this message translates to:
  /// **'屏幕按键方案'**
  String get bundleKeys;

  /// No description provided for @bundlePlugins.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁配置（{count}）'**
  String bundlePlugins(Object count);

  /// No description provided for @bundleExport.
  ///
  /// In zh, this message translates to:
  /// **'导出整合包'**
  String get bundleExport;

  /// No description provided for @bundleSummary.
  ///
  /// In zh, this message translates to:
  /// **'已导入存档 {added} 个，跳过同名存档 {skipped} 个。已合并兼容性补丁配置 {merged} 项。'**
  String bundleSummary(Object added, Object merged, Object skipped);

  /// No description provided for @bundleKeysAdded.
  ///
  /// In zh, this message translates to:
  /// **'已关联新的屏幕按键方案。'**
  String get bundleKeysAdded;

  /// No description provided for @bundleKeysSkipped.
  ///
  /// In zh, this message translates to:
  /// **'未导入屏幕按键方案，请检查兼容性补丁。'**
  String get bundleKeysSkipped;

  /// No description provided for @shareProfileHint.
  ///
  /// In zh, this message translates to:
  /// **'可以直接把模组打成整合包发给好友，或者只发轻量的方案清单。'**
  String get shareProfileHint;

  /// No description provided for @includeModsRecommended.
  ///
  /// In zh, this message translates to:
  /// **'打包模组一起分享（推荐）'**
  String get includeModsRecommended;

  /// No description provided for @profileBundleSize.
  ///
  /// In zh, this message translates to:
  /// **'包含 {packModCount} 个模组 · 约 {packSize}，好友导入一键装齐'**
  String profileBundleSize(int packModCount, Object packSize);

  /// No description provided for @profileListOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅分享方案清单'**
  String get profileListOnly;

  /// No description provided for @profileListHint.
  ///
  /// In zh, this message translates to:
  /// **'轻量文件，只记录模组列表与版本，好友缺模组时自动提醒'**
  String get profileListHint;

  /// No description provided for @profileMissingCount.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」缺少 {count} 个模组'**
  String profileMissingCount(Object name, int count);

  /// No description provided for @missingProfileModsHint.
  ///
  /// In zh, this message translates to:
  /// **'以下模组尚未安装到手机，补装后切换此方案会自动启用。'**
  String get missingProfileModsHint;

  /// No description provided for @updatedWithEnabledMods.
  ///
  /// In zh, this message translates to:
  /// **'已用当前开启的模组更新「{name}」'**
  String updatedWithEnabledMods(Object name);

  /// No description provided for @updateFailed.
  ///
  /// In zh, this message translates to:
  /// **'更新失败：{error}'**
  String updateFailed(Object error);

  /// No description provided for @deletedProfile.
  ///
  /// In zh, this message translates to:
  /// **'已删除方案「{name}」'**
  String deletedProfile(Object name);

  /// No description provided for @modProfiles.
  ///
  /// In zh, this message translates to:
  /// **'模组方案 ({count})'**
  String modProfiles(Object count);

  /// No description provided for @profileScrollHint.
  ///
  /// In zh, this message translates to:
  /// **'上下滑动查看全部方案，可分享或导入'**
  String get profileScrollHint;

  /// No description provided for @profilesHint.
  ///
  /// In zh, this message translates to:
  /// **'不同存档可搭配不同模组，不额外占空间'**
  String get profilesHint;

  /// No description provided for @temporaryProfileHint.
  ///
  /// In zh, this message translates to:
  /// **'当前为临时调整，点「新建」存成新方案，或点方案右侧菜单更新'**
  String get temporaryProfileHint;

  /// No description provided for @profileVanilla.
  ///
  /// In zh, this message translates to:
  /// **'关掉全部模组，玩原版游戏{suffix}'**
  String profileVanilla(Object suffix);

  /// No description provided for @profileAllMods.
  ///
  /// In zh, this message translates to:
  /// **'开启全部 {count} 个模组{suffix}'**
  String profileAllMods(Object count, Object suffix);

  /// No description provided for @profileMissingMods.
  ///
  /// In zh, this message translates to:
  /// **'开启 {enabled} 个 · 缺 {missing} 个未装{suffix}'**
  String profileMissingMods(Object enabled, Object missing, Object suffix);

  /// No description provided for @profileEnabledMods.
  ///
  /// In zh, this message translates to:
  /// **'开启 {count} 个模组{suffix}'**
  String profileEnabledMods(Object count, Object suffix);

  /// No description provided for @shareProfile.
  ///
  /// In zh, this message translates to:
  /// **'分享方案'**
  String get shareProfile;

  /// No description provided for @moreActions.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get moreActions;

  /// No description provided for @viewMissingMods.
  ///
  /// In zh, this message translates to:
  /// **'查看缺失模组 ({count})'**
  String viewMissingMods(Object count);

  /// No description provided for @editProfile.
  ///
  /// In zh, this message translates to:
  /// **'修改方案'**
  String get editProfile;

  /// No description provided for @useEnabledMods.
  ///
  /// In zh, this message translates to:
  /// **'用当前模组更新'**
  String get useEnabledMods;

  /// No description provided for @deleteProfile.
  ///
  /// In zh, this message translates to:
  /// **'删除方案'**
  String get deleteProfile;

  /// No description provided for @enterAProfileName.
  ///
  /// In zh, this message translates to:
  /// **'方案名称不能为空'**
  String get enterAProfileName;

  /// No description provided for @savedProfileCount.
  ///
  /// In zh, this message translates to:
  /// **'已保存「{name}」（共 {count} 个模组）'**
  String savedProfileCount(Object name, int count);

  /// No description provided for @editModProfile.
  ///
  /// In zh, this message translates to:
  /// **'修改模组方案'**
  String get editModProfile;

  /// No description provided for @selectedMods.
  ///
  /// In zh, this message translates to:
  /// **'已选 {selected} / {total} 个模组'**
  String selectedMods(Object selected, Object total);

  /// No description provided for @useActive.
  ///
  /// In zh, this message translates to:
  /// **'用当前开启的'**
  String get useActive;

  /// No description provided for @saveChanges.
  ///
  /// In zh, this message translates to:
  /// **'保存修改'**
  String get saveChanges;

  /// No description provided for @language.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get language;

  /// No description provided for @smartSave.
  ///
  /// In zh, this message translates to:
  /// **'智能存档'**
  String get smartSave;

  /// No description provided for @lookupAnything.
  ///
  /// In zh, this message translates to:
  /// **'LookupAnything'**
  String get lookupAnything;

  /// No description provided for @listSeparator.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get listSeparator;

  /// No description provided for @enablePatch.
  ///
  /// In zh, this message translates to:
  /// **'开启'**
  String get enablePatch;

  /// No description provided for @patchEnabled.
  ///
  /// In zh, this message translates to:
  /// **'开启'**
  String get patchEnabled;

  /// No description provided for @patchInstalled.
  ///
  /// In zh, this message translates to:
  /// **'安装并开启'**
  String get patchInstalled;

  /// No description provided for @install.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get install;

  /// No description provided for @smapiReady.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 核心已就绪'**
  String get smapiReady;

  /// No description provided for @patchCount.
  ///
  /// In zh, this message translates to:
  /// **'已安装 {count} 个兼容性补丁'**
  String patchCount(int count);

  /// No description provided for @getPatches.
  ///
  /// In zh, this message translates to:
  /// **'可在「SMAPI → 兼容性补丁」按需下载'**
  String get getPatches;

  /// No description provided for @modType.
  ///
  /// In zh, this message translates to:
  /// **'模组'**
  String get modType;

  /// No description provided for @saveType.
  ///
  /// In zh, this message translates to:
  /// **'存档'**
  String get saveType;

  /// No description provided for @currentProfileSuffix.
  ///
  /// In zh, this message translates to:
  /// **' · 当前使用'**
  String get currentProfileSuffix;

  /// No description provided for @disabledSuffix.
  ///
  /// In zh, this message translates to:
  /// **' · 已关闭'**
  String get disabledSuffix;

  /// No description provided for @automatic.
  ///
  /// In zh, this message translates to:
  /// **'自动'**
  String get automatic;

  /// No description provided for @releaseChanges.
  ///
  /// In zh, this message translates to:
  /// **'\n\n更新说明：\n{notes}'**
  String releaseChanges(String notes);

  /// No description provided for @vanillaGame.
  ///
  /// In zh, this message translates to:
  /// **'原版游戏'**
  String get vanillaGame;

  /// No description provided for @apiKey.
  ///
  /// In zh, this message translates to:
  /// **'API Key'**
  String get apiKey;

  /// No description provided for @batchSuffix.
  ///
  /// In zh, this message translates to:
  /// **'（{index}/{total}）'**
  String batchSuffix(int index, int total);

  /// No description provided for @downloadSize.
  ///
  /// In zh, this message translates to:
  /// **'（{size}）'**
  String downloadSize(String size);

  /// No description provided for @fieldError.
  ///
  /// In zh, this message translates to:
  /// **'「{field}」{error}'**
  String fieldError(String field, String error);

  /// No description provided for @releaseItemHeading.
  ///
  /// In zh, this message translates to:
  /// **'{title}：'**
  String releaseItemHeading(String title);

  /// No description provided for @systemMode.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get systemMode;

  /// No description provided for @patchesPageTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁'**
  String get patchesPageTitle;

  /// No description provided for @patchCategoryAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get patchCategoryAll;

  /// No description provided for @patchCategoryControlsUi.
  ///
  /// In zh, this message translates to:
  /// **'操作与界面'**
  String get patchCategoryControlsUi;

  /// No description provided for @patchCategoryUtilityCoop.
  ///
  /// In zh, this message translates to:
  /// **'实用与联机'**
  String get patchCategoryUtilityCoop;

  /// No description provided for @patchCategoryFramework.
  ///
  /// In zh, this message translates to:
  /// **'框架与扩展'**
  String get patchCategoryFramework;

  /// No description provided for @patchCategoryModFix.
  ///
  /// In zh, this message translates to:
  /// **'玩法 Mod 适配'**
  String get patchCategoryModFix;

  /// No description provided for @noPatchesInCategory.
  ///
  /// In zh, this message translates to:
  /// **'当前分类下暂无补丁'**
  String get noPatchesInCategory;

  /// No description provided for @noPatchesInCategoryHint.
  ///
  /// In zh, this message translates to:
  /// **'切换其他分类查看，或前往在线下载中心按需安装。'**
  String get noPatchesInCategoryHint;

  /// No description provided for @modDownloadsTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载管理'**
  String get modDownloadsTitle;

  /// No description provided for @downloadSaveLocation.
  ///
  /// In zh, this message translates to:
  /// **'保存位置'**
  String get downloadSaveLocation;

  /// No description provided for @changeDirectory.
  ///
  /// In zh, this message translates to:
  /// **'更改目录'**
  String get changeDirectory;

  /// No description provided for @resetDefaultDir.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get resetDefaultDir;

  /// No description provided for @downloadDirReset.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认保存位置（Download/ReSDW Downloads）'**
  String get downloadDirReset;

  /// No description provided for @noModDownloadsYet.
  ///
  /// In zh, this message translates to:
  /// **'暂无下载任务'**
  String get noModDownloadsYet;

  /// No description provided for @noModDownloadsHint.
  ///
  /// In zh, this message translates to:
  /// **'在内置 Nexus 浏览器中下载 Mod、汉化或高清肖像包时，会自动加入后台下载列表并保留压缩包副本。'**
  String get noModDownloadsHint;

  /// No description provided for @downloadStatusQueued.
  ///
  /// In zh, this message translates to:
  /// **'排队等待下载…'**
  String get downloadStatusQueued;

  /// No description provided for @downloadStatusFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载失败'**
  String get downloadStatusFailed;

  /// No description provided for @downloadStatusCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get downloadStatusCancelled;

  /// No description provided for @installAsPortraitPack.
  ///
  /// In zh, this message translates to:
  /// **'作为高清肖像安装'**
  String get installAsPortraitPack;

  /// No description provided for @installAsTranslation.
  ///
  /// In zh, this message translates to:
  /// **'作为汉化包安装'**
  String get installAsTranslation;

  /// No description provided for @installAsStandardMod.
  ///
  /// In zh, this message translates to:
  /// **'作为普通 Mod 安装'**
  String get installAsStandardMod;

  /// No description provided for @removeDownloadRecord.
  ///
  /// In zh, this message translates to:
  /// **'删除下载记录'**
  String get removeDownloadRecord;

  /// No description provided for @alsoDeleteDownloadedFile.
  ///
  /// In zh, this message translates to:
  /// **'同时删除本地压缩包文件'**
  String get alsoDeleteDownloadedFile;

  /// No description provided for @clearCompletedDownloads.
  ///
  /// In zh, this message translates to:
  /// **'清理已完成记录'**
  String get clearCompletedDownloads;

  /// No description provided for @alsoDeleteDownloadedFiles.
  ///
  /// In zh, this message translates to:
  /// **'同时删除对应的本地压缩包文件'**
  String get alsoDeleteDownloadedFiles;

  /// No description provided for @downloadInstalledDetail.
  ///
  /// In zh, this message translates to:
  /// **'安装完成：{detail}'**
  String downloadInstalledDetail(String detail);

  /// No description provided for @downloadInstalledCount.
  ///
  /// In zh, this message translates to:
  /// **'已安装 {name}（共 {count} 项）'**
  String downloadInstalledCount(String name, int count);

  /// No description provided for @downloadInstallFailed.
  ///
  /// In zh, this message translates to:
  /// **'安装失败：{error}'**
  String downloadInstallFailed(String error);

  /// No description provided for @selectTargetModForTranslation.
  ///
  /// In zh, this message translates to:
  /// **'选择要应用到的目标 Mod'**
  String get selectTargetModForTranslation;

  /// No description provided for @needsPrep.
  ///
  /// In zh, this message translates to:
  /// **'待准备'**
  String get needsPrep;

  /// No description provided for @preparing.
  ///
  /// In zh, this message translates to:
  /// **'准备中'**
  String get preparing;

  /// No description provided for @coopTitle.
  ///
  /// In zh, this message translates to:
  /// **'异地联机'**
  String get coopTitle;

  /// No description provided for @coopCreate.
  ///
  /// In zh, this message translates to:
  /// **'创建房间'**
  String get coopCreate;

  /// No description provided for @coopJoin.
  ///
  /// In zh, this message translates to:
  /// **'加入房间'**
  String get coopJoin;

  /// No description provided for @coopPort.
  ///
  /// In zh, this message translates to:
  /// **'游戏端口'**
  String get coopPort;

  /// No description provided for @coopPortError.
  ///
  /// In zh, this message translates to:
  /// **'请输入 1024 至 65535 之间的端口'**
  String get coopPortError;

  /// No description provided for @coopInvite.
  ///
  /// In zh, this message translates to:
  /// **'邀请串'**
  String get coopInvite;

  /// No description provided for @coopPaste.
  ///
  /// In zh, this message translates to:
  /// **'粘贴邀请串'**
  String get coopPaste;

  /// No description provided for @coopInvalid.
  ///
  /// In zh, this message translates to:
  /// **'邀请串无效，请重新复制'**
  String get coopInvalid;

  /// No description provided for @coopCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制邀请串'**
  String get coopCopy;

  /// No description provided for @coopCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制邀请串'**
  String get coopCopied;

  /// No description provided for @coopPortBusy.
  ///
  /// In zh, this message translates to:
  /// **'UDP 端口已占用，请更换端口或使用默认端口 24642。'**
  String get coopPortBusy;

  /// No description provided for @coopNoCustom.
  ///
  /// In zh, this message translates to:
  /// **'没有可用的自定义节点，请检查地址或切换策略。'**
  String get coopNoCustom;

  /// No description provided for @coopWaitFriends.
  ///
  /// In zh, this message translates to:
  /// **'等待好友加入'**
  String get coopWaitFriends;

  /// No description provided for @coopFriends.
  ///
  /// In zh, this message translates to:
  /// **'好友已连接'**
  String get coopFriends;

  /// No description provided for @coopPreflight.
  ///
  /// In zh, this message translates to:
  /// **'联机环境检查'**
  String get coopPreflight;

  /// No description provided for @coopSmapiOk.
  ///
  /// In zh, this message translates to:
  /// **'已安装 SMAPI'**
  String get coopSmapiOk;

  /// No description provided for @coopInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已安装 MobileCoopEnhancer'**
  String get coopInstalled;

  /// No description provided for @coopEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用兼容性补丁'**
  String get coopEnabled;

  /// No description provided for @coopRemoteOn.
  ///
  /// In zh, this message translates to:
  /// **'已开启异地联机'**
  String get coopRemoteOn;

  /// No description provided for @coopFix.
  ///
  /// In zh, this message translates to:
  /// **'请检查 SMAPI 安装状态，在 SMAPI → 兼容性补丁中更新并启用多人联机增强，同时开启异地联机。'**
  String get coopFix;

  /// No description provided for @coopRecheck.
  ///
  /// In zh, this message translates to:
  /// **'重新检查'**
  String get coopRecheck;

  /// No description provided for @coopStrategy.
  ///
  /// In zh, this message translates to:
  /// **'节点选择策略'**
  String get coopStrategy;

  /// No description provided for @coopSmart.
  ///
  /// In zh, this message translates to:
  /// **'智能选择'**
  String get coopSmart;

  /// No description provided for @coopPrefer.
  ///
  /// In zh, this message translates to:
  /// **'优先自定义节点'**
  String get coopPrefer;

  /// No description provided for @coopOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅自定义节点'**
  String get coopOnly;

  /// No description provided for @coopHandshake.
  ///
  /// In zh, this message translates to:
  /// **'测速仅反映接入节点的握手耗时，不代表玩家间的实际联机延迟。'**
  String get coopHandshake;

  /// No description provided for @coopDiagnose.
  ///
  /// In zh, this message translates to:
  /// **'联机诊断'**
  String get coopDiagnose;

  /// No description provided for @coopRetest.
  ///
  /// In zh, this message translates to:
  /// **'重新检测'**
  String get coopRetest;

  /// No description provided for @coopReport.
  ///
  /// In zh, this message translates to:
  /// **'复制诊断报告'**
  String get coopReport;

  /// No description provided for @coopReportDone.
  ///
  /// In zh, this message translates to:
  /// **'已复制脱敏诊断报告'**
  String get coopReportDone;

  /// No description provided for @coopVirtual.
  ///
  /// In zh, this message translates to:
  /// **'虚拟 IP'**
  String get coopVirtual;

  /// No description provided for @coopFound.
  ///
  /// In zh, this message translates to:
  /// **'已检测到房主农场'**
  String get coopFound;

  /// No description provided for @coopMissing.
  ///
  /// In zh, this message translates to:
  /// **'网络已通，但未检测到房主农场——请确认房主已启动游戏并在合作模式开启农场。'**
  String get coopMissing;

  /// No description provided for @coopSkip.
  ///
  /// In zh, this message translates to:
  /// **'连接房主后可检测农场'**
  String get coopSkip;

  /// No description provided for @coopIdleHint.
  ///
  /// In zh, this message translates to:
  /// **'请先创建或加入房间'**
  String get coopIdleHint;

  /// No description provided for @coopVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get coopVersion;

  /// No description provided for @coopPrivate.
  ///
  /// In zh, this message translates to:
  /// **'生成房间邀请串，分享给好友即可建立联机网络。房间关闭前邀请串持续有效，请勿公开分享。'**
  String get coopPrivate;

  /// No description provided for @coopRelays.
  ///
  /// In zh, this message translates to:
  /// **'中继节点'**
  String get coopRelays;

  /// No description provided for @coopProbe.
  ///
  /// In zh, this message translates to:
  /// **'重新测速'**
  String get coopProbe;

  /// No description provided for @coopCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义节点 URI（每行一个）'**
  String get coopCustom;

  /// No description provided for @coopSaved.
  ///
  /// In zh, this message translates to:
  /// **'自定义节点已保存'**
  String get coopSaved;

  /// No description provided for @coopRelayError.
  ///
  /// In zh, this message translates to:
  /// **'最多可保存 16 个有效的 TCP 或 WSS 地址'**
  String get coopRelayError;

  /// No description provided for @coopOffline.
  ///
  /// In zh, this message translates to:
  /// **'未测得延迟'**
  String get coopOffline;

  /// No description provided for @coopSelecting.
  ///
  /// In zh, this message translates to:
  /// **'正在选择节点'**
  String get coopSelecting;

  /// No description provided for @coopConnecting.
  ///
  /// In zh, this message translates to:
  /// **'正在建立网络'**
  String get coopConnecting;

  /// No description provided for @coopNetwork.
  ///
  /// In zh, this message translates to:
  /// **'网络已建立'**
  String get coopNetwork;

  /// No description provided for @coopWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等待房主'**
  String get coopWaiting;

  /// No description provided for @coopConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接房主'**
  String get coopConnected;

  /// No description provided for @coopFarm.
  ///
  /// In zh, this message translates to:
  /// **'等待房主开启农场，在游戏的「加入」页查看是否可加入。'**
  String get coopFarm;

  /// No description provided for @coopHostHint.
  ///
  /// In zh, this message translates to:
  /// **'启动游戏，在合作模式中开启农场。'**
  String get coopHostHint;

  /// No description provided for @coopRetrying.
  ///
  /// In zh, this message translates to:
  /// **'正在重新连接'**
  String get coopRetrying;

  /// No description provided for @coopFailed.
  ///
  /// In zh, this message translates to:
  /// **'联机失败，请检查网络和节点后重试'**
  String get coopFailed;

  /// No description provided for @coopStopping.
  ///
  /// In zh, this message translates to:
  /// **'正在断开'**
  String get coopStopping;

  /// No description provided for @coopDisconnect.
  ///
  /// In zh, this message translates to:
  /// **'断开房间'**
  String get coopDisconnect;

  /// No description provided for @coopP2p.
  ///
  /// In zh, this message translates to:
  /// **'P2P 直连'**
  String get coopP2p;

  /// No description provided for @coopRelay.
  ///
  /// In zh, this message translates to:
  /// **'中继连接'**
  String get coopRelay;

  /// No description provided for @coopPeers.
  ///
  /// In zh, this message translates to:
  /// **'已连成员'**
  String get coopPeers;

  /// No description provided for @coopRoom.
  ///
  /// In zh, this message translates to:
  /// **'房间'**
  String get coopRoom;

  /// No description provided for @coopHost.
  ///
  /// In zh, this message translates to:
  /// **'房主'**
  String get coopHost;

  /// No description provided for @coopGuest.
  ///
  /// In zh, this message translates to:
  /// **'客机'**
  String get coopGuest;

  /// No description provided for @coopClipboard.
  ///
  /// In zh, this message translates to:
  /// **'无法访问剪贴板'**
  String get coopClipboard;

  /// No description provided for @coopOnline.
  ///
  /// In zh, this message translates to:
  /// **'在线'**
  String get coopOnline;

  /// No description provided for @coopBuiltIn.
  ///
  /// In zh, this message translates to:
  /// **'内置'**
  String get coopBuiltIn;

  /// No description provided for @coopCache.
  ///
  /// In zh, this message translates to:
  /// **'缓存'**
  String get coopCache;

  /// No description provided for @coopUserNode.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get coopUserNode;

  /// No description provided for @coopFeatureTitle.
  ///
  /// In zh, this message translates to:
  /// **'异地联机 (Beta)'**
  String get coopFeatureTitle;

  /// No description provided for @coopFeatureSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'开启后在启动页显示联机入口'**
  String get coopFeatureSubtitle;

  /// No description provided for @coopEntryIdleSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'创建或加入远程房间'**
  String get coopEntryIdleSubtitle;

  /// No description provided for @coopCreateDesc.
  ///
  /// In zh, this message translates to:
  /// **'生成房间邀请串，分享给好友即可建立联机网络。房间关闭前邀请串持续有效，请勿公开分享。'**
  String get coopCreateDesc;

  /// No description provided for @coopJoinDesc.
  ///
  /// In zh, this message translates to:
  /// **'粘贴房主分享的邀请串即可自动使用房主节点加入网络，无需手动配置中继节点。'**
  String get coopJoinDesc;

  /// No description provided for @coopPreflightWarnTitle.
  ///
  /// In zh, this message translates to:
  /// **'联机环境尚未就绪'**
  String get coopPreflightWarnTitle;

  /// No description provided for @coopPreflightWarnBody.
  ///
  /// In zh, this message translates to:
  /// **'检测到 SMAPI 或多人联机增强插件未就绪，继续操作可能无法在游戏内看到或加入异地农场。'**
  String get coopPreflightWarnBody;

  /// No description provided for @coopOpenSmapi.
  ///
  /// In zh, this message translates to:
  /// **'前往 SMAPI 与补丁'**
  String get coopOpenSmapi;

  /// No description provided for @coopContinueAnyway.
  ///
  /// In zh, this message translates to:
  /// **'仍然继续'**
  String get coopContinueAnyway;

  /// No description provided for @coopAdvanced.
  ///
  /// In zh, this message translates to:
  /// **'高级选项'**
  String get coopAdvanced;

  /// No description provided for @coopShowInvite.
  ///
  /// In zh, this message translates to:
  /// **'显示邀请串'**
  String get coopShowInvite;

  /// No description provided for @coopHideInvite.
  ///
  /// In zh, this message translates to:
  /// **'隐藏邀请串'**
  String get coopHideInvite;

  /// No description provided for @coopSelfHostGuide.
  ///
  /// In zh, this message translates to:
  /// **'如何自建节点？'**
  String get coopSelfHostGuide;

  /// No description provided for @coopSelfHostTitle.
  ///
  /// In zh, this message translates to:
  /// **'自建 EasyTier 节点指南'**
  String get coopSelfHostTitle;

  /// No description provided for @coopSelfHostBody.
  ///
  /// In zh, this message translates to:
  /// **'准备一台带公网 IP 的云服务器（1核1G即可），安全组放行 TCP/UDP 11010 端口后运行下方 Docker 命令：\n\n启动后在自定义节点中填入：\ntcp://你的服务器IP或域名:11010\n\n若需穿透严格校园网/公司网，可用 Nginx/Caddy 反代为 wss://你的域名:443。'**
  String get coopSelfHostBody;

  /// No description provided for @coopCopyCommand.
  ///
  /// In zh, this message translates to:
  /// **'复制 Docker 命令'**
  String get coopCopyCommand;

  /// No description provided for @coopCommandCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制 Docker 命令'**
  String get coopCommandCopied;

  /// No description provided for @supportDevelopment.
  ///
  /// In zh, this message translates to:
  /// **'支持开发'**
  String get supportDevelopment;

  /// No description provided for @supportDevelopmentHint.
  ///
  /// In zh, this message translates to:
  /// **'自愿赞赏 · 支付宝直达或微信赞赏码'**
  String get supportDevelopmentHint;

  /// No description provided for @donateSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'ReSDW 永久免费开源，欢迎自愿请作者喝杯咖啡'**
  String get donateSubtitle;

  /// No description provided for @donateAlipay.
  ///
  /// In zh, this message translates to:
  /// **'支付宝'**
  String get donateAlipay;

  /// No description provided for @donateWeChat.
  ///
  /// In zh, this message translates to:
  /// **'微信赞赏'**
  String get donateWeChat;

  /// No description provided for @donateAlipayHint.
  ///
  /// In zh, this message translates to:
  /// **'点击下方按钮直接调起支付宝付款，或保存二维码扫码'**
  String get donateAlipayHint;

  /// No description provided for @donateWeChatHint.
  ///
  /// In zh, this message translates to:
  /// **'点击下方按钮自动保存赞赏码到相册并打开微信扫一扫，选择相册第 1 张即可'**
  String get donateWeChatHint;

  /// No description provided for @donateOpenAlipay.
  ///
  /// In zh, this message translates to:
  /// **'打开支付宝打赏'**
  String get donateOpenAlipay;

  /// No description provided for @donateSaveAndOpenWeChat.
  ///
  /// In zh, this message translates to:
  /// **'保存并打开微信扫一扫'**
  String get donateSaveAndOpenWeChat;

  /// No description provided for @donateSaveQr.
  ///
  /// In zh, this message translates to:
  /// **'保存二维码'**
  String get donateSaveQr;

  /// No description provided for @donateAlipayOpened.
  ///
  /// In zh, this message translates to:
  /// **'正在打开支付宝...'**
  String get donateAlipayOpened;

  /// No description provided for @donateAlipayFallback.
  ///
  /// In zh, this message translates to:
  /// **'未检测到支付宝，已改用浏览器打开'**
  String get donateAlipayFallback;

  /// No description provided for @donateWeChatOpened.
  ///
  /// In zh, this message translates to:
  /// **'赞赏码已保存到相册，请在扫一扫中选择相册第 1 张'**
  String get donateWeChatOpened;

  /// No description provided for @donateWeChatSavedOnly.
  ///
  /// In zh, this message translates to:
  /// **'赞赏码已保存到相册，未检测到微信请手动打开扫一扫'**
  String get donateWeChatSavedOnly;

  /// No description provided for @donateQrSaved.
  ///
  /// In zh, this message translates to:
  /// **'二维码已保存到系统相册（Pictures/ReSDW）'**
  String get donateQrSaved;

  /// No description provided for @donateActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败：{error}'**
  String donateActionFailed(Object error);

  /// No description provided for @donateDisclaimer.
  ///
  /// In zh, this message translates to:
  /// **'本软件永久免费开源，无任何付费功能限制；请认准官方渠道，谨防二次打包替换收款码。'**
  String get donateDisclaimer;

  /// No description provided for @v100MilestoneTitle.
  ///
  /// In zh, this message translates to:
  /// **'v1.0.0 正式版发布与开源'**
  String get v100MilestoneTitle;

  /// No description provided for @v100MilestoneNotes.
  ///
  /// In zh, this message translates to:
  /// **'启动器正式进入 1.0.0 稳定阶段并以 GPLv3 开源发布至 GitHub（qbhx224/ReSDW-Launcher），同步上线 SMAPI 4.5.2.5 与全套三语兼容性补丁基线。'**
  String get v100MilestoneNotes;

  /// No description provided for @v100OnboardingPrivacyTitle.
  ///
  /// In zh, this message translates to:
  /// **'引导页与隐私说明完善'**
  String get v100OnboardingPrivacyTitle;

  /// No description provided for @v100OnboardingPrivacyNotes.
  ///
  /// In zh, this message translates to:
  /// **'引导页第 1 页语言切换移至右上角按钮并移除第 3 页重复语言设置；隐私告示同步补全更新检查、AI 排错与异地联机的真实联网说明。'**
  String get v100OnboardingPrivacyNotes;

  /// No description provided for @v100CommunitySupportTitle.
  ///
  /// In zh, this message translates to:
  /// **'关于页与自愿赞赏'**
  String get v100CommunitySupportTitle;

  /// No description provided for @v100CommunitySupportNotes.
  ///
  /// In zh, this message translates to:
  /// **'关于软件页面更新为正式开源仓库与交流群文案，并新增自愿支持开发弹窗（支持支付宝一键直达与微信赞赏码自动存图跳扫一扫）。'**
  String get v100CommunitySupportNotes;

  /// No description provided for @betaTapRemaining.
  ///
  /// In zh, this message translates to:
  /// **'再点击 {count} 次打开内测通道'**
  String betaTapRemaining(int count);

  /// No description provided for @betaChannelTitle.
  ///
  /// In zh, this message translates to:
  /// **'解锁 Beta 测试通道'**
  String get betaChannelTitle;

  /// No description provided for @betaChannelDesc.
  ///
  /// In zh, this message translates to:
  /// **'仅限内测人员使用，可提前获取测试版启动器、SMAPI 核心与兼容性补丁。开启前建议先备份存档。'**
  String get betaChannelDesc;

  /// No description provided for @betaPasscodeLabel.
  ///
  /// In zh, this message translates to:
  /// **'内测口令'**
  String get betaPasscodeLabel;

  /// No description provided for @betaPasscodeHint.
  ///
  /// In zh, this message translates to:
  /// **'请输入测试群公布的内测口令'**
  String get betaPasscodeHint;

  /// No description provided for @betaPasscodeEmpty.
  ///
  /// In zh, this message translates to:
  /// **'请输入内测口令'**
  String get betaPasscodeEmpty;

  /// No description provided for @betaUnlockAction.
  ///
  /// In zh, this message translates to:
  /// **'验证并开启'**
  String get betaUnlockAction;

  /// No description provided for @betaChannelUnlocked.
  ///
  /// In zh, this message translates to:
  /// **'已开启 Beta 测试通道'**
  String get betaChannelUnlocked;

  /// No description provided for @betaChannelActiveTitle.
  ///
  /// In zh, this message translates to:
  /// **'Beta 测试通道已开启'**
  String get betaChannelActiveTitle;

  /// No description provided for @betaChannelBanner.
  ///
  /// In zh, this message translates to:
  /// **'当前处于 Beta 测试通道'**
  String get betaChannelBanner;

  /// No description provided for @betaChannelExitConfirm.
  ///
  /// In zh, this message translates to:
  /// **'退出后将切回稳定版更新源。若已安装测试版 SMAPI，可前往 SMAPI 页面一键恢复稳定版核心。'**
  String get betaChannelExitConfirm;

  /// No description provided for @betaExitAction.
  ///
  /// In zh, this message translates to:
  /// **'退出测试'**
  String get betaExitAction;

  /// No description provided for @betaChannelExited.
  ///
  /// In zh, this message translates to:
  /// **'已退出 Beta 测试通道，切回稳定版'**
  String get betaChannelExited;

  /// No description provided for @fontSize.
  ///
  /// In zh, this message translates to:
  /// **'界面字体大小'**
  String get fontSize;

  /// No description provided for @fontSizeReset.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get fontSizeReset;

  /// No description provided for @fontSizePreviewTitle.
  ///
  /// In zh, this message translates to:
  /// **'字体大小预览'**
  String get fontSizePreviewTitle;

  /// No description provided for @fontSizePreviewBody.
  ///
  /// In zh, this message translates to:
  /// **'调整仅作用于启动器界面文字，不影响《星露谷物语》游戏内字体。'**
  String get fontSizePreviewBody;

  /// No description provided for @v101BetaChannelTitle.
  ///
  /// In zh, this message translates to:
  /// **'Beta 测试通道与 SMAPI 4.5.2.5-beta1'**
  String get v101BetaChannelTitle;

  /// No description provided for @v101BetaChannelNotes.
  ///
  /// In zh, this message translates to:
  /// **'关于软件页连续点击 5 次应用图标可凭内测口令开启/退出 Beta 通道；同步适配 SMAPI 4.5.2.5-beta1（PC 1.6 菜单垫片、音乐 OGG 流式解码、45 秒解码纹理缓存、精简核心包及回前台主线程安全调度）与 Custom Museum Framework 兼容性补丁。'**
  String get v101BetaChannelNotes;

  /// No description provided for @v101BetaUiTitle.
  ///
  /// In zh, this message translates to:
  /// **'字体大小滑块与全局自动滚动'**
  String get v101BetaUiTitle;

  /// No description provided for @v101BetaUiNotes.
  ///
  /// In zh, this message translates to:
  /// **'外观设置新增 0.80x–2.00x 启动器字体大小滑块与实时预览；重构并全量接入 AutoMarqueeText，单行文字超出可用宽度时自动往返滚动。'**
  String get v101BetaUiNotes;

  /// No description provided for @v101BetaFixesTitle.
  ///
  /// In zh, this message translates to:
  /// **'存档导入与细节修复'**
  String get v101BetaFixesTitle;

  /// No description provided for @v101BetaFixesNotes.
  ///
  /// In zh, this message translates to:
  /// **'修复从重命名或带时间戳备份目录导入存档时的主存档名识别，修复正式版更新日志标签显示并补充 Custom Museum Framework 兼容规则。'**
  String get v101BetaFixesNotes;

  /// No description provided for @browseModsOnline.
  ///
  /// In zh, this message translates to:
  /// **'在线获取 Mod'**
  String get browseModsOnline;

  /// No description provided for @updatingFromGitHub.
  ///
  /// In zh, this message translates to:
  /// **'正在从 GitHub 下载并安装更新…'**
  String get updatingFromGitHub;

  /// No description provided for @directUpdateInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已更新 {name}'**
  String directUpdateInstalled(String name);

  /// No description provided for @v101Beta2LoadingTitle.
  ///
  /// In zh, this message translates to:
  /// **'全新深色加载仪表盘与实时进度'**
  String get v101Beta2LoadingTitle;

  /// No description provided for @v101Beta2LoadingNotes.
  ///
  /// In zh, this message translates to:
  /// **'重制游戏启动加载界面为深色双栏布局，展示启动阶段、分段进度条、已用时长、警告/错误计数与 100 行彩色实时 SMAPI 日志；搭配 SMAPI 4.5.2.5-beta2 结构化进度上报，退场自动释放全部视图缓存。'**
  String get v101Beta2LoadingNotes;

  /// No description provided for @v101Beta2BrowserTitle.
  ///
  /// In zh, this message translates to:
  /// **'内置 Mod 浏览器与 GitHub 一键更新'**
  String get v101Beta2BrowserTitle;

  /// No description provided for @v101Beta2BrowserNotes.
  ///
  /// In zh, this message translates to:
  /// **'Mod 管理页新增内置轻量浏览器（实时同步启动器 MD3 主题色、支持点顶栏胶囊输入 Nexus 尾号直达下载页与长按复制链接、拦截 .zip/.7z/.rar 下载并自动接管安装、内置断网/超时兜底页）；GitHub Release 模组支持一键下载并原地更新。'**
  String get v101Beta2BrowserNotes;

  /// No description provided for @v101Beta2FixesTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容基线更新与细节优化'**
  String get v101Beta2FixesTitle;

  /// No description provided for @v101Beta2FixesNotes.
  ///
  /// In zh, this message translates to:
  /// **'更新内置模组兼容基线至 2026.12.22.2，补齐外部压缩包分享 MIME 识别（application/x-zip-compressed），并清理启动器编译告警。'**
  String get v101Beta2FixesNotes;

  /// No description provided for @syncModConfigTitle.
  ///
  /// In zh, this message translates to:
  /// **'同步修改 Mod 配置（config.json）'**
  String get syncModConfigTitle;

  /// No description provided for @syncModConfigSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'修改按键后自动写入 {bindingKey}'**
  String syncModConfigSubtitle(String bindingKey);

  /// No description provided for @syncedModConfigToast.
  ///
  /// In zh, this message translates to:
  /// **'已同步写入 Mod 配置：{value}'**
  String syncedModConfigToast(String value);

  /// No description provided for @syncModConfigSkippedToast.
  ///
  /// In zh, this message translates to:
  /// **'已保存屏幕按键（未找到可同步的 Mod 配置项）'**
  String get syncModConfigSkippedToast;

  /// No description provided for @importMenuTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择导入类型'**
  String get importMenuTitle;

  /// No description provided for @importOptionModTitle.
  ///
  /// In zh, this message translates to:
  /// **'安装 Mod'**
  String get importOptionModTitle;

  /// No description provided for @importOptionModSub.
  ///
  /// In zh, this message translates to:
  /// **'标准 Mod 压缩包（含 manifest.json），支持自动识别'**
  String get importOptionModSub;

  /// No description provided for @importOptionPortraitTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入高清肖像'**
  String get importOptionPortraitTitle;

  /// No description provided for @importOptionPortraitSub.
  ///
  /// In zh, this message translates to:
  /// **'专为 Portraiture 头像包设计，自动归档套系并支持管理'**
  String get importOptionPortraitSub;

  /// No description provided for @importOptionTranslationTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入汉化包'**
  String get importOptionTranslationTitle;

  /// No description provided for @importOptionTranslationSub.
  ///
  /// In zh, this message translates to:
  /// **'文本 i18n 或图片汉化包，自动匹配对应 Mod 并防升级丢失'**
  String get importOptionTranslationSub;

  /// No description provided for @importOptionOverlayTitle.
  ///
  /// In zh, this message translates to:
  /// **'覆盖资源到指定 Mod'**
  String get importOptionOverlayTitle;

  /// No description provided for @importOptionOverlaySub.
  ///
  /// In zh, this message translates to:
  /// **'先选目标 Mod，再替换贴图、地图或音频等自定义资源'**
  String get importOptionOverlaySub;

  /// No description provided for @portraitSheetDesc.
  ///
  /// In zh, this message translates to:
  /// **'自动归档至 Portraiture/Portraits/<套系名>/，游戏内按 P 键切换画风；若所选包为标准 CP 内容包会自动按 Mod 安装。'**
  String get portraitSheetDesc;

  /// No description provided for @portraitMissingTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未安装 Portraiture 前置'**
  String get portraitMissingTitle;

  /// No description provided for @portraitMissingBody.
  ///
  /// In zh, this message translates to:
  /// **'导入非内容包的高清肖像需要先安装 Portraiture 模组（Nexus #999）。装好后回到这里即可一键导入并管理多套画风。'**
  String get portraitMissingBody;

  /// No description provided for @portraitDisabledWarning.
  ///
  /// In zh, this message translates to:
  /// **'检测到 Portraiture 当前处于禁用状态，导入后请在模组列表中启用它才能在游戏中生效。'**
  String get portraitDisabledWarning;

  /// No description provided for @portraitDownloadAction.
  ///
  /// In zh, this message translates to:
  /// **'前往下载 Portraiture'**
  String get portraitDownloadAction;

  /// No description provided for @portraitPackNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'肖像套系名称（选填）'**
  String get portraitPackNameLabel;

  /// No description provided for @portraitPackNameHint.
  ///
  /// In zh, this message translates to:
  /// **'留空将自动按压缩包或目录名归档'**
  String get portraitPackNameHint;

  /// No description provided for @portraitPickFilesAction.
  ///
  /// In zh, this message translates to:
  /// **'选择头像压缩包或 PNG 图片'**
  String get portraitPickFilesAction;

  /// No description provided for @portraitInstalledPacks.
  ///
  /// In zh, this message translates to:
  /// **'已安装肖像套系（{count}）'**
  String portraitInstalledPacks(int count);

  /// No description provided for @portraitImageCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 张肖像图片'**
  String portraitImageCount(int count);

  /// No description provided for @portraitDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除肖像套系？'**
  String get portraitDeleteTitle;

  /// No description provided for @portraitDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'将删除「{name}」及其全部肖像图片，此操作不可撤销。'**
  String portraitDeleteConfirm(String name);

  /// No description provided for @portraitDeletedToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除肖像套系「{name}」'**
  String portraitDeletedToast(String name);

  /// No description provided for @pickOverlayTargetTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择要覆盖资源的 Mod'**
  String get pickOverlayTargetTitle;

  /// No description provided for @v101Beta3ImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 分类导入与高清肖像管理'**
  String get v101Beta3ImportTitle;

  /// No description provided for @v101Beta3ImportNotes.
  ///
  /// In zh, this message translates to:
  /// **'Mod 页「+」升级为 4 项分类导入菜单（安装 Mod / 导入高清肖像 / 导入汉化包 / 覆盖资源到指定 Mod）；新增 Portraiture 高清肖像专属面板，支持前置检测、自动归档套系、管理删除与升级防丢失，并独立区分肖像、覆盖资源与汉化导入提示。'**
  String get v101Beta3ImportNotes;

  /// No description provided for @v101Beta3KeysTitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕快捷键推荐与配置联动'**
  String get v101Beta3KeysTitle;

  /// No description provided for @v101Beta3KeysNotes.
  ///
  /// In zh, this message translates to:
  /// **'屏幕快捷键推荐与白名单新增 VolumeUp、VolumeDown 等常用按键；横屏编辑关联 Mod 的快捷键时默认支持同步写回对应 Mod 的 config.json（自动保留手柄副绑定）。'**
  String get v101Beta3KeysNotes;

  /// No description provided for @v101Beta3FixesTitle.
  ///
  /// In zh, this message translates to:
  /// **'方案打包与 SMAPI 4.5.2.5-beta3 修复'**
  String get v101Beta3FixesTitle;

  /// No description provided for @v101Beta3FixesNotes.
  ///
  /// In zh, this message translates to:
  /// **'修复 Mod 方案打包脱敏误过滤正常模组资源文件的问题；同步 SMAPI 4.5.2.5-beta3 修复部分汉化/自定义农场界面按钮文本缺少下划线导致的点击闪退。'**
  String get v101Beta3FixesNotes;

  /// No description provided for @v101Beta4BundleTitle.
  ///
  /// In zh, this message translates to:
  /// **'多组件合集汉化与主页提示修复'**
  String get v101Beta4BundleTitle;

  /// No description provided for @v101Beta4BundleNotes.
  ///
  /// In zh, this message translates to:
  /// **'支持自动识别并拆分 SVE 等多组件合集汉化包，逐一匹配写入对应 Mod 的 i18n 目录；修复主页异常提醒将不兼容或缺失补丁的 Mod 误报为重复安装的问题；Mod 页展开新详情面板时自动收回前一个面板。'**
  String get v101Beta4BundleNotes;

  /// No description provided for @v101Beta4PluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'更多戒指与自定义背包框架适配'**
  String get v101Beta4PluginsTitle;

  /// No description provided for @v101Beta4PluginsNotes.
  ///
  /// In zh, this message translates to:
  /// **'兼容列表新增 WearMoreRingsFix（直接兼容原版 PC 更多戒指）与 Beta 测试补丁 CustomBackpackFix（支持自定义背包框架与 Pack Collection 等扩展背包包）。'**
  String get v101Beta4PluginsNotes;

  /// No description provided for @v101BrowserTitle.
  ///
  /// In zh, this message translates to:
  /// **'内置在线 Mod 浏览器与一键安装'**
  String get v101BrowserTitle;

  /// No description provided for @v101BrowserNotes.
  ///
  /// In zh, this message translates to:
  /// **'新增内置 Nexus Mods 浏览器，支持输入 Nexus 尾号直达 Mod 页、自动拦截下载压缩包并保留原有配置一键安装，同时优化网络异常提示。'**
  String get v101BrowserNotes;

  /// No description provided for @v101ImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'分类导入、高清肖像专管与合集汉化拆分'**
  String get v101ImportTitle;

  /// No description provided for @v101ImportNotes.
  ///
  /// In zh, this message translates to:
  /// **'安装入口重构为 Mod / 汉化 / 高清肖像 / 资源覆盖四分类；内置 Portraiture 高清肖像包专管与禁用提醒；自动拆分 SVE 等多组件合集汉化包并精准写入各 Mod 的 i18n 目录。'**
  String get v101ImportNotes;

  /// No description provided for @v101PluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 4.5.2.6 与 22 项兼容性补丁'**
  String get v101PluginsTitle;

  /// No description provided for @v101PluginsNotes.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 升级至 4.5.2.6（菜单垫片、音乐流式解码、45 秒有界贴图缓存、结构化进度上报与精简核心包）；正式上线 WearMoreRingsFix（兼容原版 PC 更多戒指）、CustomBackpackFix（扩展背包分页）与 CustomMuseumFrameworkFix，并修复 CJB 垃圾桶冲突与多人联机本地 Mod 识别异常。'**
  String get v101PluginsNotes;

  /// No description provided for @v101PolishTitle.
  ///
  /// In zh, this message translates to:
  /// **'大字体调节、新版启动看板与全面打磨'**
  String get v101PolishTitle;

  /// No description provided for @v101PolishNotes.
  ///
  /// In zh, this message translates to:
  /// **'新增 0.8x–2.0x 全局字体缩放、全局文字自动跑马灯与大字体布局适配；重制跟随主题色的原生启动加载看板；横屏按键改键支持保注释同步 Mod config.json；Mod 页支持下拉联动刷新兼容库与单卡片展开收起。'**
  String get v101PolishNotes;

  /// No description provided for @patchFilterAll.
  ///
  /// In zh, this message translates to:
  /// **'全部 ({count})'**
  String patchFilterAll(int count);

  /// No description provided for @patchFilterModFixes.
  ///
  /// In zh, this message translates to:
  /// **'Mod 修复 ({count})'**
  String patchFilterModFixes(int count);

  /// No description provided for @patchFilterEnhancements.
  ///
  /// In zh, this message translates to:
  /// **'功能增强 ({count})'**
  String patchFilterEnhancements(int count);

  /// No description provided for @showAllPatches.
  ///
  /// In zh, this message translates to:
  /// **'查看全部'**
  String get showAllPatches;

  /// No description provided for @translateConfigKeys.
  ///
  /// In zh, this message translates to:
  /// **'翻译选项名'**
  String get translateConfigKeys;

  /// No description provided for @showOriginalConfigKeys.
  ///
  /// In zh, this message translates to:
  /// **'仅显示原文'**
  String get showOriginalConfigKeys;

  /// No description provided for @starterGuideTitle.
  ///
  /// In zh, this message translates to:
  /// **'新手引导'**
  String get starterGuideTitle;

  /// No description provided for @starterGuideSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'分步高亮认识启动器的核心功能入口'**
  String get starterGuideSubtitle;

  /// No description provided for @guideSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过'**
  String get guideSkip;

  /// No description provided for @guidePrevious.
  ///
  /// In zh, this message translates to:
  /// **'上一步'**
  String get guidePrevious;

  /// No description provided for @guideNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get guideNext;

  /// No description provided for @guideFinish.
  ///
  /// In zh, this message translates to:
  /// **'开始体验'**
  String get guideFinish;

  /// No description provided for @guideStepProgress.
  ///
  /// In zh, this message translates to:
  /// **'{current} / {total}'**
  String guideStepProgress(int current, int total);

  /// No description provided for @guideStepStartTitle.
  ///
  /// In zh, this message translates to:
  /// **'一键启动与方案切换'**
  String get guideStepStartTitle;

  /// No description provided for @guideStepStartDesc.
  ///
  /// In zh, this message translates to:
  /// **'先确认游戏与 SMAPI 已就绪，点这里就能直接启动游戏；点上方的方案栏还能随时切换不同模组组合或纯净原版。'**
  String get guideStepStartDesc;

  /// No description provided for @guideStepSmapiCoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'安装与更新 SMAPI'**
  String get guideStepSmapiCoreTitle;

  /// No description provided for @guideStepSmapiCoreDesc.
  ///
  /// In zh, this message translates to:
  /// **'在这里可以一键在线下载或更新 SMAPI 内核，也支持从本地导入 SMAPI 压缩包，遇到异常时可在此修复游戏文件。'**
  String get guideStepSmapiCoreDesc;

  /// No description provided for @guideStepSmapiToolsTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容性补丁与日志排查'**
  String get guideStepSmapiToolsTitle;

  /// No description provided for @guideStepSmapiToolsDesc.
  ///
  /// In zh, this message translates to:
  /// **'安卓游玩 PC 模组所需的兼容性补丁都在这里安装和更新；如果游戏闪退或模组报错，可以来「日志与排查」查看原因或用 AI 诊断。'**
  String get guideStepSmapiToolsDesc;

  /// No description provided for @guideStepModsTitle.
  ///
  /// In zh, this message translates to:
  /// **'获取与导入 Mod'**
  String get guideStepModsTitle;

  /// No description provided for @guideStepModsDesc.
  ///
  /// In zh, this message translates to:
  /// **'这三个按钮分别对应：内置浏览器逛 Nexus Mods（支持双语翻译与后台下载）、查看下载管理、以及导入本地模组/汉化/肖像压缩包。'**
  String get guideStepModsDesc;

  /// No description provided for @guideStepSavesTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入与管理存档'**
  String get guideStepSavesTitle;

  /// No description provided for @guideStepSavesDesc.
  ///
  /// In zh, this message translates to:
  /// **'点这里可导入外部存档压缩包；展开任意存档卡片即可随时备份、导出分享，或绑定指定模组方案启动。'**
  String get guideStepSavesDesc;

  /// No description provided for @guideStepSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'更多设置与重看引导'**
  String get guideStepSettingsTitle;

  /// No description provided for @guideStepSettingsDesc.
  ///
  /// In zh, this message translates to:
  /// **'外观字体、下载镜像源、AI 诊断配置、远程联机都在设置页调整；以后忘记功能位置时，可在「关于」页面随时重看新手引导。'**
  String get guideStepSettingsDesc;

  /// No description provided for @onboardingPluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'推荐兼容性补丁'**
  String get onboardingPluginsTitle;

  /// No description provided for @onboardingPluginsAdvice.
  ///
  /// In zh, this message translates to:
  /// **'以下补丁独立于游戏本体，勾选后将在进入主界面时从镜像源自动安装，后续可在「SMAPI → 兼容性补丁」随时开关或卸载。特定模组修复补丁会在导入对应 Mod 时自动提示安装。'**
  String get onboardingPluginsAdvice;

  /// No description provided for @onboardingPluginsRecommendedSection.
  ///
  /// In zh, this message translates to:
  /// **'推荐安装（默认勾选）'**
  String get onboardingPluginsRecommendedSection;

  /// No description provided for @onboardingPluginsOptionalSection.
  ///
  /// In zh, this message translates to:
  /// **'按需选装'**
  String get onboardingPluginsOptionalSection;

  /// No description provided for @onboardingPluginInstalledTag.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get onboardingPluginInstalledTag;

  /// No description provided for @onboardingPluginScreenKeyTitle.
  ///
  /// In zh, this message translates to:
  /// **'屏幕快捷键'**
  String get onboardingPluginScreenKeyTitle;

  /// No description provided for @onboardingPluginScreenKeyDesc.
  ///
  /// In zh, this message translates to:
  /// **'在游戏画面添加自定义虚拟按键，适配需要快捷键的 PC 模组。'**
  String get onboardingPluginScreenKeyDesc;

  /// No description provided for @onboardingPluginMenuAutoFitTitle.
  ///
  /// In zh, this message translates to:
  /// **'模组界面自动缩放'**
  String get onboardingPluginMenuAutoFitTitle;

  /// No description provided for @onboardingPluginMenuAutoFitDesc.
  ///
  /// In zh, this message translates to:
  /// **'自动将超出手机屏幕的电脑版模组弹窗等比缩进屏幕居中。'**
  String get onboardingPluginMenuAutoFitDesc;

  /// No description provided for @onboardingPluginMobileUiTitle.
  ///
  /// In zh, this message translates to:
  /// **'Mod 界面触控与键盘适配'**
  String get onboardingPluginMobileUiTitle;

  /// No description provided for @onboardingPluginMobileUiDesc.
  ///
  /// In zh, this message translates to:
  /// **'为第三方模组补全软键盘输入、触控滑动、剪贴板与缺失返回键。'**
  String get onboardingPluginMobileUiDesc;

  /// No description provided for @onboardingPluginTitleExitTitle.
  ///
  /// In zh, this message translates to:
  /// **'主界面退出按钮'**
  String get onboardingPluginTitleExitTitle;

  /// No description provided for @onboardingPluginTitleExitDesc.
  ///
  /// In zh, this message translates to:
  /// **'在游戏标题页右下角增加退出按钮，一键安全返回启动器。'**
  String get onboardingPluginTitleExitDesc;

  /// No description provided for @onboardingPluginSmartSaveTitle.
  ///
  /// In zh, this message translates to:
  /// **'智能存档'**
  String get onboardingPluginSmartSaveTitle;

  /// No description provided for @onboardingPluginSmartSaveDesc.
  ///
  /// In zh, this message translates to:
  /// **'白天探索、下矿随时保存独立快存，不覆盖早 6 点主档。'**
  String get onboardingPluginSmartSaveDesc;

  /// No description provided for @onboardingPluginHeavyPerfTitle.
  ///
  /// In zh, this message translates to:
  /// **'重型模组优化'**
  String get onboardingPluginHeavyPerfTitle;

  /// No description provided for @onboardingPluginHeavyPerfDesc.
  ///
  /// In zh, this message translates to:
  /// **'优化大型模组高频计算并自动回收闲置贴图内存，减少闪退。'**
  String get onboardingPluginHeavyPerfDesc;

  /// No description provided for @onboardingPluginCoopTitle.
  ///
  /// In zh, this message translates to:
  /// **'多人联机增强'**
  String get onboardingPluginCoopTitle;

  /// No description provided for @onboardingPluginCoopDesc.
  ///
  /// In zh, this message translates to:
  /// **'需要局域网或异地多人联机时选装，解锁主界面「合作」入口。'**
  String get onboardingPluginCoopDesc;

  /// No description provided for @onboardingPluginJoypadTitle.
  ///
  /// In zh, this message translates to:
  /// **'虚拟轮盘增强'**
  String get onboardingPluginJoypadTitle;

  /// No description provided for @onboardingPluginJoypadDesc.
  ///
  /// In zh, this message translates to:
  /// **'习惯使用虚拟摇杆与增强轮盘操作（含 360° 弹弓瞄准）时选装。'**
  String get onboardingPluginJoypadDesc;

  /// No description provided for @onboardingInstallAndStart.
  ///
  /// In zh, this message translates to:
  /// **'安装并开始 ({count})'**
  String onboardingInstallAndStart(int count);

  /// No description provided for @onboardingPluginsInstallingToast.
  ///
  /// In zh, this message translates to:
  /// **'正在后台安装 {count} 个推荐兼容性补丁…'**
  String onboardingPluginsInstallingToast(int count);

  /// No description provided for @onboardingPluginsInstalledToast.
  ///
  /// In zh, this message translates to:
  /// **'已自动安装 {count} 个兼容性补丁'**
  String onboardingPluginsInstalledToast(int count);

  /// No description provided for @onboardingPluginsPartialToast.
  ///
  /// In zh, this message translates to:
  /// **'已安装 {installed} 个补丁，{failed} 个未能下载（可稍后在兼容性补丁页重试）'**
  String onboardingPluginsPartialToast(int installed, int failed);

  /// No description provided for @backingUpFile.
  ///
  /// In zh, this message translates to:
  /// **'正在备份{batchPrefix}：{fileName}'**
  String backingUpFile(Object batchPrefix, Object fileName);

  /// No description provided for @backingUpArchive.
  ///
  /// In zh, this message translates to:
  /// **'正在备份{batchPrefix}…'**
  String backingUpArchive(Object batchPrefix);

  /// No description provided for @exportingFile.
  ///
  /// In zh, this message translates to:
  /// **'正在导出{batchPrefix}：{fileName}'**
  String exportingFile(Object batchPrefix, Object fileName);

  /// No description provided for @exportingArchive.
  ///
  /// In zh, this message translates to:
  /// **'正在打包整合包{batchPrefix}…'**
  String exportingArchive(Object batchPrefix);

  /// No description provided for @restoringFile.
  ///
  /// In zh, this message translates to:
  /// **'正在恢复：{fileName}'**
  String restoringFile(Object fileName);

  /// No description provided for @restoringArchive.
  ///
  /// In zh, this message translates to:
  /// **'正在恢复备份…'**
  String get restoringArchive;

  /// No description provided for @processingTask.
  ///
  /// In zh, this message translates to:
  /// **'正在处理文件，请稍候…'**
  String get processingTask;

  /// No description provided for @largePackHint.
  ///
  /// In zh, this message translates to:
  /// **'大型文件压缩打包耗时较长，请耐心等待，期间请勿关闭启动器'**
  String get largePackHint;

  /// No description provided for @v102DownloadsTitle.
  ///
  /// In zh, this message translates to:
  /// **'后台 Mod 下载管理、3 层原生栈与沉浸式双语翻译'**
  String get v102DownloadsTitle;

  /// No description provided for @v102DownloadsNotes.
  ///
  /// In zh, this message translates to:
  /// **'内置浏览器下载升级为后台队列（支持去重、取消、重试、自定义目录与已安装自动比对），Android 16+ 支持实时进度胶囊通知；下载管理重构为独立 3 层原生返回栈；简体中文界面新增 Nexus 网页沉浸式双语翻译。'**
  String get v102DownloadsNotes;

  /// No description provided for @v102GuideProgressTitle.
  ///
  /// In zh, this message translates to:
  /// **'全新新手引导、大包实时进度条与配置编辑器升级'**
  String get v102GuideProgressTitle;

  /// No description provided for @v102GuideProgressNotes.
  ///
  /// In zh, this message translates to:
  /// **'首次向导新增推荐兼容性补丁勾选页与 6 步跨页面聚光灯高亮引导（可在关于页重看）；批量备份、整合包导出与恢复备份均支持全局顶层实时进度条；配置编辑器支持字符串布尔开关与双语选项名，Mod 升级自动兜底保留手动中文汉化。'**
  String get v102GuideProgressNotes;

  /// No description provided for @v102SmapiTitle.
  ///
  /// In zh, this message translates to:
  /// **'SMAPI 4.5.2.7 通用 PC→Android 重写管线与宿主加固'**
  String get v102SmapiTitle;

  /// No description provided for @v102SmapiNotes.
  ///
  /// In zh, this message translates to:
  /// **'升级 SMAPI 内核至 4.5.2.7，新增通用 PC→Android IL 重写规则与全套桌面垫片并公开垫片类可见性，大幅提升原版 PC Mod 直装兼容率；同步优化补丁重写时机与存档归档竞态。'**
  String get v102SmapiNotes;

  /// No description provided for @v102PluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'光影移动优化、虚拟轮盘光标与全量兼容性补丁升级'**
  String get v102PluginsTitle;

  /// No description provided for @v102PluginsNotes.
  ///
  /// In zh, this message translates to:
  /// **'正式上线光影模组移动优化（SDV-Radiance）与虚拟轮盘增强（含摇杆共存虚拟鼠标光标）；MobileModUiFix 新增表情轮盘长按自定义与 AT 工具全触控适配；公共库 Shared 与 9 项核心补丁同步加固。'**
  String get v102PluginsNotes;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hant':
            return AppLocalizationsZhHant();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
