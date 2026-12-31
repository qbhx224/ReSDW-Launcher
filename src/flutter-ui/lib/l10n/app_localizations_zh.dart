// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get invalidModUpdates => '模组更新检查回包无效';

  @override
  String get invalidLaunchCheck => '启动兼容性检查回包无效';

  @override
  String get patchNotConfirmed => '兼容性补丁操作未确认成功';

  @override
  String get toggleMods => '批量开关模组';

  @override
  String get deleteMods => '批量删除模组';

  @override
  String get translationNotConfirmed => '应用汉化失败：服务未确认操作成功';

  @override
  String get backupMods => '批量备份模组';

  @override
  String get missingBackupPath => '批量备份模组回包缺少有效的 backupPath';

  @override
  String get invalidModFolder => '模组目录检查回包无效';

  @override
  String get invalidConfig => '配置解析回包无效';

  @override
  String get missingConfigFields => '配置解析回包缺少字段或规范化文本';

  @override
  String get aliasNotSaved => '保存模组别名失败';

  @override
  String get restoreBackup => '恢复备份';

  @override
  String get invalidAiDiagnosis => 'AI 诊断返回了无效结果';

  @override
  String get invalidUpdateResponse => '启动器更新响应格式异常';

  @override
  String get invalidInstallerResponse => '安装包调起响应格式异常';

  @override
  String rpcNotConfirmed(Object action) {
    return '$action回包无效：服务未确认操作成功';
  }

  @override
  String rpcInvalidCount(Object action, Object field) {
    return '$action回包无效：$field 必须是非负整数';
  }

  @override
  String get missingLauncherStatus => '未收到启动器状态';

  @override
  String refreshFailed(Object error) {
    return '刷新状态失败：$error';
  }

  @override
  String launcherSkipped(Object version) {
    return '已忽略 v$version，可在「关于软件」随时更新';
  }

  @override
  String launchFailed(Object error) {
    return '启动失败：$error';
  }

  @override
  String get legacyXnbModsUnsupported => '不支持旧版 XNB Mod';

  @override
  String get legacyXnbDetail =>
      '检测到旧版 XNB 替换文件，已拒绝安装。\n\n自《星露谷物语》1.4 起，通过直接替换游戏 .xnb 文件修改内容的方式已被 Content Patcher（CP）内容包替代。旧版 XNB 文件既无法在 SMAPI 模组目录生效，也容易引发版本冲突或闪退。\n\n建议改用带有 manifest.json 的 CP（Content Patcher）版 Mod。';

  @override
  String blockedFiles(Object count) {
    return '已拦截的文件（$count）：';
  }

  @override
  String totalFiles(Object count) {
    return '…等共 $count 个文件';
  }

  @override
  String get gotIt => '我知道了';

  @override
  String get translationPack => '汉化包';

  @override
  String appliedTranslationTo(Object targetName) {
    return '已为「$targetName」应用汉化';
  }

  @override
  String couldNotApplyTranslation(Object error) {
    return '应用汉化失败：$error';
  }

  @override
  String get importedProfile => '导入的方案';

  @override
  String missingProfileMods(Object profileName, int count) {
    return '方案「$profileName」缺少 $count 个模组';
  }

  @override
  String installMissingMods(Object matchedCount) {
    return '本机已有 $matchedCount 个，请补装下面这些模组（或让好友用「打包模组一起分享」）';
  }

  @override
  String missingModList(Object profileName, Object lines) {
    return '方案「$profileName」缺少的模组清单：\n$lines';
  }

  @override
  String get missingModsCopied => '已复制缺失模组清单';

  @override
  String get copyList => '复制清单';

  @override
  String get ok => '知道了';

  @override
  String saveSettingsFailed(Object error) {
    return '保存设置失败：$error';
  }

  @override
  String get preparingToLaunch => '正在准备启动游戏...';

  @override
  String get modsMayCrashTheGame => '检测到高危不兼容模组';

  @override
  String get cancel => '取消';

  @override
  String get launchAnyway => '仍要启动';

  @override
  String get disableAndPlay => '禁用并启动';

  @override
  String get modFolderNoLongerExists => '该模组目录已不存在';

  @override
  String couldNotOpenMod(Object error) {
    return '查看模组失败：$error';
  }

  @override
  String get pressBackAgainToExit => '再按一次返回退出';

  @override
  String get couldNotLoadGameStatus => '未能读取启动环境状态';

  @override
  String get retryStatusHint => '请检查存储权限或点击重试重新加载';

  @override
  String get retry => '重试';

  @override
  String get chooseAModToTranslate => '选择要汉化的模组';

  @override
  String chooseTranslationTarget(Object sourceName, int fileCount) {
    return '「$sourceName」（$fileCount 个文件），请点选目标模组';
  }

  @override
  String get installedModSearchHint => '搜索已安装的模组名称或 ID…';

  @override
  String get noMatchingInstalledMods => '未找到匹配的已安装模组';

  @override
  String importingFile(Object batchPrefix, Object fileName) {
    return '正在导入$batchPrefix：$fileName';
  }

  @override
  String importingArchive(Object batchPrefix) {
    return '正在导入压缩包$batchPrefix';
  }

  @override
  String get processingArchive => '正在处理压缩包内容…';

  @override
  String get largeArchiveHint => '大型压缩包解压耗时较长，请耐心等待，期间请勿关闭启动器';

  @override
  String get navMods => 'Mod';

  @override
  String get saves => '存档';

  @override
  String get play => '启动';

  @override
  String get settings => '设置';

  @override
  String get game32BitTitle => '游戏安装包为 32 位版本';

  @override
  String get missing64BitGamePackage => '游戏安装包缺少 64 位分包';

  @override
  String get missingGameAssets => '游戏安装包缺少资源分包';

  @override
  String get deviceLacks64BitSupport => '当前设备不支持 64 位运行';

  @override
  String get cannotReadGamePackage => '无法读取游戏安装包';

  @override
  String get unsupportedGameVersion => '当前游戏版本不支持启动';

  @override
  String game32BitDetail(Object verText) {
    return '检测到版本$verText 为 32 位（armeabi-v7a）包，请重新安装 64 位（arm64-v8a）完整安装包';
  }

  @override
  String gameMissingArmDetail(Object verText) {
    return '检测到版本$verText，但缺少 64 位（arm64-v8a）分包，请使用分包安装器完整安装 APKS / XAPK';
  }

  @override
  String gameMissingContentDetail(Object verText) {
    return '检测到版本$verText，但缺少游戏资源分包（Content），请重新完整安装游戏本体';
  }

  @override
  String get device32BitDetail => '需要 64 位（arm64-v8a）安卓设备才能启动 SMAPI';

  @override
  String gameUnreadableDetail(Object verText) {
    return '检测到版本$verText，但未能读取游戏分包内容，请重新安装游戏本体后刷新';
  }

  @override
  String gameVersionDetail(Object gameVersion, Object minVer) {
    return '检测到版本 $gameVersion，请更新至 $minVer 及以上';
  }

  @override
  String game32BitBadge(Object gameVersion) {
    return 'v$gameVersion · 仅 32 位';
  }

  @override
  String gameMissingArmBadge(Object gameVersion) {
    return 'v$gameVersion · 缺 64 位分包';
  }

  @override
  String gameMissingContentBadge(Object gameVersion) {
    return 'v$gameVersion · 缺资源分包';
  }

  @override
  String get game32BitDevice => '设备非 64 位';

  @override
  String gameUnreadableBadge(Object gameVersion) {
    return 'v$gameVersion · 无法读取';
  }

  @override
  String gameUpdateBadge(Object gameVersion) {
    return 'v$gameVersion · 需更新';
  }

  @override
  String get morning => '上午';

  @override
  String get afternoon => '下午';

  @override
  String get evening => '晚上';

  @override
  String get lateNight => '凌晨';

  @override
  String invalidFieldNumber(Object key) {
    return '「$key」请输入有效数字';
  }

  @override
  String get noEditableFields => '这份配置没有可编辑的顶层字段，请使用代码视图';

  @override
  String get configurationCannotBeEmpty => '配置内容不能为空';

  @override
  String saveFailed(Object message) {
    return '保存失败：$message';
  }

  @override
  String get modSettingsSafeSave => '模组配置（保存时自动防损坏）';

  @override
  String get codeView => '代码视图';

  @override
  String get formView => '常规视图';

  @override
  String get enterAValidNumber => '请输入有效数字';

  @override
  String get working => '处理中...';

  @override
  String get saveConfig => '保存配置';

  @override
  String get manageMods => 'Mod 管理';

  @override
  String get switchModProfile => '切换模组方案';

  @override
  String get importModArchives => '导入 Mod 压缩包';

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(Object inMinutes) {
    return '$inMinutes 分钟前';
  }

  @override
  String hoursAgo(Object inHours) {
    return '$inHours 小时前';
  }

  @override
  String monthDay(Object month, Object day) {
    return '$month月$day日';
  }

  @override
  String modUpdateCount(int count) {
    return '发现 $count 个模组有新版本';
  }

  @override
  String lastChecked(Object lastChecked) {
    return '上次检查 $lastChecked';
  }

  @override
  String get ignore => '忽略';

  @override
  String get website => '官网';

  @override
  String newModVersion(Object latestVersion, Object source) {
    return '发现新版 v$latestVersion · $source';
  }

  @override
  String modVersionAvailable(Object latestVersion, Object source) {
    return '新版 v$latestVersion 可用 · $source';
  }

  @override
  String get download => '前往下载';

  @override
  String untestedUpdateWarning(Object maxVersion) {
    return '新版尚未实测适配（已测至 v$maxVersion），更新前建议先备份';
  }

  @override
  String get editModAlias => '修改 Mod 别名';

  @override
  String originalName(Object originalName) {
    return '原名称：$originalName';
  }

  @override
  String get customAlias => '自定义别名';

  @override
  String get leaveBlankToReset => '如：自动化、美化家具（留空恢复默认）';

  @override
  String get restoreDefault => '恢复默认';

  @override
  String get save => '保存';

  @override
  String get contentPack => '内容包';

  @override
  String frameworkPack(Object tag) {
    return '$tag 内容包';
  }

  @override
  String get modUpdateAlerts => '忽略模组更新提醒';

  @override
  String get skipTheseUpdates => '忽略这次更新';

  @override
  String skipVersionCount(int count) {
    return '跳过当前 $count 个模组的最新版本，有更高版本再提醒';
  }

  @override
  String get muteTheseMods => '永不提醒这些模组';

  @override
  String muteModsDetail(int count) {
    return '仅针对当前这 $count 个已装模组，删除重装或新装模组仍会提醒';
  }

  @override
  String get muteModUpdates => '忽略此模组更新';

  @override
  String get skipThisVersion => '这次不更新';

  @override
  String skipVersionDetail(Object latestVersion) {
    return '跳过 v$latestVersion，有更高版本再提醒';
  }

  @override
  String get muteUpdates => '忽略更新';

  @override
  String get stopUpdateAlertsForThisMod => '以后不再提醒此模组更新';

  @override
  String couldNotSaveAlerts(Object error) {
    return '保存更新提醒失败：$error';
  }

  @override
  String couldNotOpenDownloadPage(Object error) {
    return '打开下载页失败：$error';
  }

  @override
  String get modNoLongerListed => '该模组已不在当前列表中';

  @override
  String get cannotLocateModTryAgain => '暂时无法定位该模组，请重试';

  @override
  String get selectionAlreadyEnabled => '所选模组均已启用';

  @override
  String get selectionAlreadyDisabled => '所选模组均已禁用';

  @override
  String modsEnabled(int changed) {
    return '已批量启用 $changed 个模组';
  }

  @override
  String modsDisabled(int changed) {
    return '已批量禁用 $changed 个模组';
  }

  @override
  String batchActionFailed(Object error) {
    return '批量操作失败：$error';
  }

  @override
  String modsBackedUp(int count) {
    return '已备份 $count 个模组，可在「设置 → 备份管理」恢复或分享';
  }

  @override
  String batchBackupFailed(Object error) {
    return '批量备份失败：$error';
  }

  @override
  String get confirmDeleteMods => '确认删除模组';

  @override
  String deleteModsDetail(int count) {
    return '将永久删除已选中的 $count 个模组，删除后无法恢复。';
  }

  @override
  String deleteCount(Object count) {
    return '删除 ($count)';
  }

  @override
  String modsDeleted(int deleted) {
    return '已删除 $deleted 个模组';
  }

  @override
  String batchDeletionFailed(Object error) {
    return '批量删除失败：$error';
  }

  @override
  String actionFailed(Object error) {
    return '操作失败：$error';
  }

  @override
  String dependencyEnabled(Object uniqueId) {
    return '已开启所需前置：$uniqueId';
  }

  @override
  String dependencyMissing(Object uniqueId) {
    return '未找到所需前置：$uniqueId';
  }

  @override
  String couldNotEnable(Object error) {
    return '开启失败：$error';
  }

  @override
  String get defaultNameRestored => '已恢复默认名称';

  @override
  String aliasSetTo(Object saved) {
    return '已将别名设为「$saved」';
  }

  @override
  String couldNotSaveAlias(Object error) {
    return '保存别名失败：$error';
  }

  @override
  String get backupComplete => '备份完成，可在「设置 → 备份管理」查看';

  @override
  String backupFailed(Object error) {
    return '备份失败：$error';
  }

  @override
  String deleteModDetail(Object displayName) {
    return '将永久删除「$displayName」，删除后无法恢复。';
  }

  @override
  String get delete => '删除';

  @override
  String modDeleted(Object displayName) {
    return '已删除 $displayName';
  }

  @override
  String couldNotDelete(Object error) {
    return '删除失败：$error';
  }

  @override
  String savedSettingsFor(Object name) {
    return '已保存 $name 配置';
  }

  @override
  String couldNotLoadSettings(Object error) {
    return '读取配置失败：$error';
  }

  @override
  String get recent => '最近';

  @override
  String get name => '名称';

  @override
  String get issues => '异常';

  @override
  String get update => '更新';

  @override
  String get sort => '排序';

  @override
  String get defaultOrder => '默认顺序';

  @override
  String get sortDefaultHint => '损坏置顶，已开启的模组排在前面';

  @override
  String get updatesFirst => '有更新优先';

  @override
  String get sortUpdatesHint => '有新版本的模组排在前面';

  @override
  String get recentlyInstalled => '最近安装';

  @override
  String get sortRecentHint => '最新导入或刚更新的模组排在最前';

  @override
  String get sortByName => '按名称排序';

  @override
  String get sortNameHint => '按模组名称 A–Z 字母顺序排列';

  @override
  String get issuesFirst => '异常优先';

  @override
  String get sortIssuesHint => '优先显示兼容问题、损坏、缺前置或重复的模组';

  @override
  String get sortMods => '模组排序方式';

  @override
  String get noModsInstalled => '还没有安装模组';

  @override
  String get noMatchingMods => '没有找到匹配的模组';

  @override
  String get modImportHint =>
      '点击右上角 + 号可单选或多选批量导入压缩包（支持 .zip / .7z / .rar），系统会自动识别类型并检查前置。';

  @override
  String get noModsHint => '请尝试清空搜索内容或切换筛选条件。';

  @override
  String get exitSelection => '退出多选';

  @override
  String selectedCount(Object count) {
    return '已选 $count 项';
  }

  @override
  String get clearAll => '全不选';

  @override
  String get selectAll => '全选';

  @override
  String get temporaryChanges => '临时调整';

  @override
  String get defaultProfile => '默认方案';

  @override
  String couldNotOpenPicker(Object error) {
    return '打开选择器失败：$error';
  }

  @override
  String get modSearchHint => '搜索模组、别名、作者';

  @override
  String get filters => '筛选条件';

  @override
  String allCount(Object all) {
    return '全部 $all';
  }

  @override
  String updateCount(Object updatable) {
    return '可更新 $updatable';
  }

  @override
  String enabledCount(Object enabled) {
    return '已开 $enabled';
  }

  @override
  String disabledCount(Object disabled) {
    return '已关 $disabled';
  }

  @override
  String issuesCount(Object issues) {
    return '异常 $issues';
  }

  @override
  String configurableCount(Object configurableCount) {
    return '可调配置 $configurableCount';
  }

  @override
  String packCount(Object contentPackCount) {
    return '内容包 $contentPackCount';
  }

  @override
  String get reset => '重置';

  @override
  String incompatibleCount(Object count) {
    return '$count 个不兼容模组';
  }

  @override
  String requiringCompatibilityPatches(Object count) {
    return '$count 个模组需配兼容性补丁';
  }

  @override
  String requiringNewerSmapi(Object count) {
    return '$count 个模组需升级 SMAPI';
  }

  @override
  String needingReview(Object count) {
    return '$count 个模组需留意';
  }

  @override
  String compatSummary(Object summary) {
    return '发现 $summary';
  }

  @override
  String get showAll => '显示全部';

  @override
  String get compatibilityOnly => '只看兼容问题';

  @override
  String get crashRisk => '高危不兼容';

  @override
  String get incompatible => '不兼容';

  @override
  String get untested => '新版未实测';

  @override
  String get caution => '注意';

  @override
  String get updateSmapi => '需升级 SMAPI';

  @override
  String get patchOff => '补丁未开';

  @override
  String get missingPatch => '缺补丁';

  @override
  String get testedAndCompatible => '已实测兼容';

  @override
  String get newVersionNotYetTested => '新版本尚未实测适配';

  @override
  String get mobileCompatibility => '手机端兼容状态';

  @override
  String requiredSmapiVersion(Object minSmapiVersion) {
    return '需要 SMAPI 核心 ≥ $minSmapiVersion，请前往 SMAPI 页一键更新。';
  }

  @override
  String rollbackHint(Object maxVersion) {
    return '当前版本高于已实测版本（v$maxVersion），升级后如遇异常建议先回退。';
  }

  @override
  String disabled(Object name) {
    return '已禁用「$name」';
  }

  @override
  String get disableMod => '禁用此模组';

  @override
  String patchApplied(Object action, Object name) {
    return '已$action兼容性补丁「$name」';
  }

  @override
  String patchAction(Object action, Object name) {
    return '一键$action：$name';
  }

  @override
  String get applyingCompatibilityChanges => '正在应用兼容性操作';

  @override
  String get enable => '启用';

  @override
  String get disable => '禁用';

  @override
  String get backUp => '备份';

  @override
  String get broken => '损坏';

  @override
  String get duplicate => '重复';

  @override
  String get dependencyRequired => '缺前置';

  @override
  String skippedV(Object version) {
    return '已跳过 v$version 更新';
  }

  @override
  String get updateAlertsMuted => '已忽略此模组更新';

  @override
  String get resumeAlerts => '恢复提醒';

  @override
  String get originalNameLabel => '原名称';

  @override
  String get modId => '模组编号';

  @override
  String copiedNexusId(Object nexusId) {
    return '已复制 Nexus 尾号：$nexusId';
  }

  @override
  String get nexusId => 'Nexus 尾号';

  @override
  String cause(Object brokenReason) {
    return '问题原因：$brokenReason';
  }

  @override
  String missingDependencies(Object dependencies) {
    return '缺少前置：$dependencies';
  }

  @override
  String enableDependency(Object dep) {
    return '一键启用 $dep';
  }

  @override
  String get alias => '别名';

  @override
  String get configure => '编辑配置';

  @override
  String importOverlayTitle(String name) {
    return '导入资源到「$name」';
  }

  @override
  String get importOverlayHint =>
      '支持图片汉化包、高清头像或覆盖文件（.zip / .7z / .rar / .png / .json），同名文件将自动覆盖并在升级此模组时保留。';

  @override
  String get importOverlayTargetDir => '解压目标目录';

  @override
  String get importOverlayModRoot => '模组根目录（自动按包内路径覆盖）';

  @override
  String get importOverlayPickFiles => '选择文件并覆盖导入';

  @override
  String get launcherTagline => '星露谷物语安卓模组启动器';

  @override
  String get modsAndProfiles => '模组与方案管理';

  @override
  String get onboardingModsDetail => '支持压缩包一键导入、可视化编辑配置，并按方案快速切换模组组合';

  @override
  String get smapiAndCompatibilityPatches => 'SMAPI 与兼容性补丁';

  @override
  String get onboardingSmapiDetail => '内置多线路下载与版本管理，提供安卓兼容性补丁与错误日志诊断';

  @override
  String get savesAndBackups => '存档与备份管理';

  @override
  String get onboardingSavesDetail => '随时备份或恢复模组与存档，支持导出分享与快速迁移';

  @override
  String get privacyAndUsage => '隐私与使用说明';

  @override
  String get privacyIntro => '开始使用前，先了解一下你的数据如何保存';

  @override
  String get filesTheLauncherReads => '应用会读取哪些本地文件';

  @override
  String get privacyMods => '你安装的模组信息、配置文件与开关状态';

  @override
  String get privacySaves => '本地存档信息（农场名、季节日期与金币）及备份文件';

  @override
  String get privacyLogs => '游戏运行日志与上次闪退原因，方便排查模组报错';

  @override
  String get privacyPreferences => '主题、深浅色与流畅度开关等个人偏好设置';

  @override
  String get whatWeNeverCollect => '我们绝不收集的内容';

  @override
  String get privacyIdentity => '任何个人身份信息、账号密码或联系方式';

  @override
  String get privacyDevice => '手机唯一标识、定位信息、使用行为统计或广告数据';

  @override
  String get storageAndNetworkAccess => '安全与联网说明';

  @override
  String get privacyStorage =>
      '模组、存档、偏好与你填写的 AI 密钥均保存在本机私有空间，不会自动上传至服务器；仅在你主动使用 AI 排错或异地联机时才发送必要数据';

  @override
  String get networkUsage =>
      '日常游玩与本地管理均可离线使用；启动时会静默检查版本更新，其余仅在下载 SMAPI 与补丁、线路测速、检查 Mod 更新，或你主动使用 AI 排错与异地联机时访问网络';

  @override
  String get gameRequirements => '游戏本体说明';

  @override
  String get gameFilesNotice => '本启动器仅用于加载和管理模组，不包含任何游戏本体文件';

  @override
  String get installGameNotice => '开始游玩前，请确保手机已安装受支持版本的《星露谷物语》';

  @override
  String get acceptTerms => '我已阅读并同意以上隐私与使用说明';

  @override
  String get close => '关闭';

  @override
  String get declineAndExit => '不同意并退出';

  @override
  String get agreeAndContinue => '同意并继续';

  @override
  String get setupAndAppearance => '环境检查与外观';

  @override
  String get checkAgain => '重新检查';

  @override
  String get deviceCheckResults => '以下是当前设备的运行环境检查结果：';

  @override
  String get stardewValley => '《星露谷物语》本体';

  @override
  String get checkingForTheGame => '正在检测游戏本体...';

  @override
  String readyV(Object gameVersion) {
    return '已就绪 · v$gameVersion';
  }

  @override
  String get latest => '最新';

  @override
  String get onboardingGameMissing => '暂未检测到游戏本体，可先跳过稍后再装';

  @override
  String get checkingSetup => '正在检测运行环境...';

  @override
  String get onboardingSmapiMissing => '未安装 SMAPI（进入后可一键在线下载或本地导入 ZIP）';

  @override
  String smapiCheck(Object version, Object patches) {
    return '$version · $patches';
  }

  @override
  String get localDataFolder => '本地数据目录';

  @override
  String get dataFolderReady => '已就绪 · 模组与存档独立存放，互不干扰';

  @override
  String get displayModeHint => '深浅色模式（后续可在设置随时修改）';

  @override
  String get systemDefault => '跟随系统';

  @override
  String get light => '浅色';

  @override
  String get dark => '深色';

  @override
  String get back => '上一步';

  @override
  String get getStarted => '开始使用';

  @override
  String get next => '下一步';

  @override
  String get summer => '夏季';

  @override
  String get fall => '秋季';

  @override
  String get winter => '冬季';

  @override
  String get spring => '春季';

  @override
  String get saveBackedUp => '存档已备份，可在「设置 → 备份管理」查看';

  @override
  String couldNotShare(Object error) {
    return '导出分享失败：$error';
  }

  @override
  String chooseSaveProfile(Object farm) {
    return '给「$farm」选模组方案';
  }

  @override
  String get saveProfileHint => '进游戏时会自动藏起其他方案的存档，不用担心手滑进错档。';

  @override
  String get playVanilla => '关掉全部模组，玩原版游戏';

  @override
  String enableAllMods(Object count) {
    return '开启全部 $count 个模组';
  }

  @override
  String enableMods(int count) {
    return '开启 $count 个模组';
  }

  @override
  String profileSelected(Object name) {
    return '已设为「$name」';
  }

  @override
  String couldNotApplySetting(Object error) {
    return '设置失败：$error';
  }

  @override
  String get clearQuickSave => '清除当日即时存档';

  @override
  String clearQuickSaveDetail(Object farm) {
    return '仅清除「$farm」的日间即时存档，不会影响当天早晨的主存档进度。';
  }

  @override
  String get clearNow => '确认清除';

  @override
  String get quickSaveCleared => '已清除该存档的即时存档';

  @override
  String couldNotClear(Object error) {
    return '清除失败：$error';
  }

  @override
  String get restoreMorningBackup => '恢复清晨防损备份';

  @override
  String restoreMorningDetail(Object farm) {
    return '将把「$farm」恢复到当天早晨 6:00 的自动安全备份，可用于挽救异常损坏的进度。是否继续？';
  }

  @override
  String get restoreNow => '立即恢复';

  @override
  String get morningBackupRestored => '已恢复清晨防损备份';

  @override
  String restoreFailed(Object error) {
    return '恢复失败：$error';
  }

  @override
  String get deleteSave => '确认删除存档';

  @override
  String deleteSaveDetail(Object farm) {
    return '将永久删除 $farm，建议先备份。';
  }

  @override
  String get deleteForever => '永久删除';

  @override
  String get saveDeleted => '已删除存档';

  @override
  String get noSavesYet => '还没有游戏存档';

  @override
  String get saveImportHint => '启动游戏创建新农场，或点击右上角 + 号导入存档压缩包（不会覆盖现有进度）。';

  @override
  String get manageSaves => '存档管理';

  @override
  String localSaveCount(int count) {
    return '共 $count 个本地存档';
  }

  @override
  String get importSaveArchive => '导入存档压缩包';

  @override
  String importFailed(Object error) {
    return '导入失败：$error';
  }

  @override
  String farmName(Object farmName) {
    return '$farmName农场';
  }

  @override
  String farmDate(Object year, Object label, Object day) {
    return '第$year年 $label$day日';
  }

  @override
  String get quickSave => '即时存档';

  @override
  String get folder => '文件夹名';

  @override
  String get size => '占用空间';

  @override
  String get lastUpdated => '最近更新';

  @override
  String get modProfile => '使用的模组方案';

  @override
  String get defaultAllMods => '默认方案（全部模组）';

  @override
  String get changeProfile => '换方案';

  @override
  String quickSaveTime(Object formattedTime) {
    return '日间即时存档 · $formattedTime';
  }

  @override
  String quickSaveStats(Object location, Object energy, Object health) {
    return '$location · 体力 $energy · 生命 $health';
  }

  @override
  String get clear => '清除';

  @override
  String get morningBackup => '清晨自动备份';

  @override
  String morningProgress(Object morningBackupTime) {
    return '$morningBackupTime · 早晨 6:00 进度';
  }

  @override
  String get automaticBackupFrom6Am => '当天早晨 6:00 自动保留的安全进度';

  @override
  String get restore => '恢复';

  @override
  String get exportAndShare => '导出分享';

  @override
  String get backUpLocally => '本地备份';

  @override
  String get placeKeysInTheEmptyArea => '空白处为可自由摆放按键的游戏画面';

  @override
  String get onScreenKeysOff => '屏幕按键已关闭';

  @override
  String get inventory => '物品栏';

  @override
  String get timeDateGold => '时间 · 日期 · 金币';

  @override
  String get hudTimeExample => '星期二 2日   上午 6:40';

  @override
  String get timeDate => '时间 · 日期';

  @override
  String get quests => '任务';

  @override
  String get menu => '菜单';

  @override
  String get energy => '体力条';

  @override
  String get key => '按键';

  @override
  String get addCustomKey => '添加自定义按键';

  @override
  String editKey(Object label) {
    return '编辑按键「$label」';
  }

  @override
  String get label => '显示文字';

  @override
  String get keyLabelHint => '如：作弊、查物、背包';

  @override
  String get keyBinding => '对应按键';

  @override
  String get bindingHint => '如：P 或 LeftShift+R';

  @override
  String get shortcutHint => '组合键用 + 连接，也可直接点下方常用键';

  @override
  String get yEmote => 'Y (表情)';

  @override
  String get emote => '表情';

  @override
  String get smapiCommand => 'SMAPI 命令';

  @override
  String get command => '命令';

  @override
  String get behavior => '触发方式';

  @override
  String get tap => '点一下';

  @override
  String get hold => '按住不放';

  @override
  String get toggle => '点按锁定';

  @override
  String get keySize => '按键大小';

  @override
  String get keyColor => '按键颜色';

  @override
  String get showKey => '显示此按键';

  @override
  String get hideWhenLinkedModIsMissing => '没装对应模组时自动隐藏';

  @override
  String linkedMod(Object modId) {
    return '关联模组：$modId';
  }

  @override
  String couldNotSavePositions(Object error) {
    return '保存按键位置失败：$error';
  }

  @override
  String couldNotSaveKeys(Object error) {
    return '保存按键设置失败：$error';
  }

  @override
  String get noEditableProfile => '当前没有可编辑的方案';

  @override
  String get keyAddedDragToMoveIt => '已添加按键，拖动即可调整位置';

  @override
  String get activeProfile => '当前方案';

  @override
  String get dragToMoveTapToEdit => '拖动调整位置 · 点一下编辑按键';

  @override
  String get addKey => '添加按键';

  @override
  String get done => '完成';

  @override
  String couldNotLoadKeys(Object error) {
    return '读取按键设置失败：$error';
  }

  @override
  String couldNotSavePreset(Object error) {
    return '保存预设失败：$error';
  }

  @override
  String get layoutCodeCopied => '已复制按键分享码，发给好友即可导入';

  @override
  String couldNotCreateCode(Object error) {
    return '生成分享码失败：$error';
  }

  @override
  String get importKeyLayout => '导入按键分享码';

  @override
  String get shareCode => '分享码';

  @override
  String layoutCodeHint(Object shareCodePrefix) {
    return '粘贴好友分享的按键代码（以 $shareCodePrefix 开头）';
  }

  @override
  String get importCodeAction => '导入';

  @override
  String layoutImported(Object name) {
    return '已导入并切换至「$name」';
  }

  @override
  String get invalidLayoutCode => '分享码无效，请检查是否复制完整';

  @override
  String get newKeyLayout => '新建按键方案';

  @override
  String get profileName => '方案名称';

  @override
  String get layoutNameHint => '例如：我的日常键位';

  @override
  String get create => '创建';

  @override
  String created(Object name) {
    return '已创建方案「$name」';
  }

  @override
  String couldNotCreateProfile(Object error) {
    return '创建失败：$error';
  }

  @override
  String get protectedProfile => '当前默认方案受保护，不能删除';

  @override
  String get deleteActiveProfile => '删除当前方案';

  @override
  String confirmDeleteProfile(Object name) {
    return '确定删除方案「$name」吗？';
  }

  @override
  String get profileDeleted => '已删除方案';

  @override
  String get keyFallback => '键';

  @override
  String removedFromThisProfile(Object name) {
    return '已从当前方案移除「$name」';
  }

  @override
  String shortcutAdded(Object name) {
    return '已添加「$name」，可进入横屏微调位置';
  }

  @override
  String removedAllDetectedKeysFor(Object modName) {
    return '已从当前方案移除「$modName」的全部扫描快捷键';
  }

  @override
  String addedKeyFor(Object modName, int count) {
    return '已为「$modName」添加 $count 个快捷键';
  }

  @override
  String get onScreenKeys => '屏幕按键';

  @override
  String get importCode => '导入分享码';

  @override
  String get copyCode => '复制分享码';

  @override
  String get keyPositions => '按键位置';

  @override
  String get landscape => '横屏调整';

  @override
  String get landscapeEditorHint => '点击进入横屏，精确调整位置';

  @override
  String get keyAutoSaveHint => '修改会自动保存，回到游戏立即生效，不用重启';

  @override
  String get keyLayouts => '按键方案';

  @override
  String get createNew => '新建';

  @override
  String get modShortcuts => '模组快捷键扫描';

  @override
  String get rescannedModShortcuts => '已重新扫描模组快捷键';

  @override
  String get scanAgain => '重新扫描';

  @override
  String get noShortcutsHint =>
      '未扫到模组快捷键：请先启动一次游戏让模组生成配置（装了 GMCM 会自动同步中文名称与改键）';

  @override
  String shortcutCount(int count) {
    return '已从 GMCM 与模组配置扫描出 $count 个快捷键，点选可加入或移除';
  }

  @override
  String get config => '配置';

  @override
  String get removeAll => '全部移除';

  @override
  String get addAll => '全部添加';

  @override
  String get removeFromThisLayout => '点击从当前方案移除';

  @override
  String get addToThisLayout => '点击加入当前方案';

  @override
  String get enableOnScreenKeys => '开启屏幕按键';

  @override
  String get onScreenKeysHint => '在游戏画面上显示快捷按键，方便打开模组菜单';

  @override
  String get keyOpacity => '按键透明度';

  @override
  String get overallKeySize => '整体按键大小';

  @override
  String get keyShape => '按键形状';

  @override
  String get rounded => '圆角方块';

  @override
  String get circle => '圆形';

  @override
  String get allowDraggingInGame => '允许在游戏里长按拖动调位';

  @override
  String get dragKeysHint => '游玩时长按按键即可直接调整位置并自动保存';

  @override
  String get collapseAtLaunch => '进游戏默认隐藏';

  @override
  String get collapseOnLaunchHint => '只显示小键盘图标，点击后再展开所有按键';

  @override
  String get collapseAfterUse => '按下快捷键后自动收起';

  @override
  String get collapseAfterUseHint => '单击快捷键松手后，只显示小键盘图标';

  @override
  String get hideInInventoryAndOptions => '打开背包和选项时自动隐藏';

  @override
  String get hideInMenusHint => '避免按键挡住游戏原本的菜单按钮';

  @override
  String get hideDuringCutscenes => '播放剧情时自动隐藏';

  @override
  String get hideOnTitleScreen => '标题界面自动隐藏';

  @override
  String get appearance => '外观与主题';

  @override
  String get displayMode => '深浅色模式';

  @override
  String get colorTheme => '主题配色';

  @override
  String get azureBay => '蔚蓝海湾';

  @override
  String get bayThemeHint => '默认推荐 · 清透舒爽的海蓝色主题';

  @override
  String get lavaSunset => '熔岩晚霞';

  @override
  String get lavaThemeHint => '温暖明快的落日橙红主题';

  @override
  String get wallpaperColors => '跟随壁纸配色';

  @override
  String get forestMist => '林间晨雾';

  @override
  String get wallpaperThemeHint => '自动提取手机壁纸颜色，与系统融为一体';

  @override
  String get forestThemeHint => '柔和清新的林间暖灰绿';

  @override
  String restoreBackupDetail(Object name, Object type) {
    return '将把「$name」（$type）恢复到当前列表中，是否继续？';
  }

  @override
  String restoredItem(int n) {
    return '已恢复 $n 项内容';
  }

  @override
  String couldNotShareBackup(Object error) {
    return '分享失败：$error';
  }

  @override
  String get deleteBackup => '删除备份';

  @override
  String deleteBackupDetail(Object name, Object size) {
    return '将永久删除备份「$name」($size)，删除后无法恢复。';
  }

  @override
  String deletedBackup(Object name) {
    return '已删除备份 $name';
  }

  @override
  String get backups => '备份管理';

  @override
  String get reloadBackups => '重新读取备份';

  @override
  String saveBackups(Object saveCount) {
    return '存档 ($saveCount)';
  }

  @override
  String modBackups(Object modCount) {
    return '模组 ($modCount)';
  }

  @override
  String get noBackupsYet => '还没有备份记录';

  @override
  String get noBackupsHint => '在「Mod 管理」或「存档管理」里点击备份后，文件都会保存在这里，随时可以恢复。';

  @override
  String get mods => '模组';

  @override
  String get share => '分享';

  @override
  String get automaticRecommended => '自动选择（推荐）';

  @override
  String get mirrorAutoHint => '优先国内 CNB，失败自动切至 R2 或 GitHub';

  @override
  String get chinaCnb => '国内直连 (CNB)';

  @override
  String get mirrorCnbHint => '中国大陆服务器，延迟最低、下载极快';

  @override
  String get fastMirrorR2 => '官方加速 (R2)';

  @override
  String get mirrorR2Hint => '自有域名 Cloudflare R2，海内外均稳定';

  @override
  String get github => 'GitHub 官方';

  @override
  String get mirrorGithubHint => '官方原始仓库，适合海外或代理环境';

  @override
  String speedTestFailed(Object error) {
    return '测速失败：$error';
  }

  @override
  String get downloadSources => '下载线路与测速';

  @override
  String get testing => '测速中';

  @override
  String get testSpeed => '一键测速';

  @override
  String get timedOut => '超时';

  @override
  String get cacheCleared => '已清理临时缓存与旧重编译缓存，下次进游戏会自动重建';

  @override
  String cleanupFailed(Object error) {
    return '清理失败：$error';
  }

  @override
  String get repairGameFiles => '修复游戏文件';

  @override
  String get repairGameDetail => '将重新准备游戏核心运行文件与画面音效，不会删除你的模组和存档。';

  @override
  String get rebuild => '重新准备';

  @override
  String get gameFilesReset => '已重置完成，下次启动游戏会自动重新准备文件';

  @override
  String get storageAndCleanup => '存储与清理';

  @override
  String get appStorage => '应用空间占用';

  @override
  String get gameFiles => '游戏运行文件';

  @override
  String get graphicsAndAudio => '游戏画面与音效';

  @override
  String get installedMods => '已装模组';

  @override
  String get compatibilityPatches => '兼容性补丁';

  @override
  String get gameSaves => '游戏存档';

  @override
  String get backupFiles => '备份文件';

  @override
  String get temporaryCache => '临时缓存';

  @override
  String get location => '存放位置';

  @override
  String get clearCache => '清理缓存';

  @override
  String get upToDate => '当前已是最新版本';

  @override
  String upToDateVersion(Object ver) {
    return '当前已是最新版本 (v$ver)';
  }

  @override
  String updateCheckFailed(Object error) {
    return '检查更新失败：$error';
  }

  @override
  String namedReportReady(Object fileName) {
    return '已生成诊断包 $fileName，请选择分享目标';
  }

  @override
  String get reportReady => '已生成诊断包，请选择分享目标';

  @override
  String couldNotExportReport(Object error) {
    return '导出诊断包失败：$error';
  }

  @override
  String couldNotOpen(Object label, Object error) {
    return '打开$label失败：$error';
  }

  @override
  String copied(Object label) {
    return '已复制$label';
  }

  @override
  String copyFailed(Object error) {
    return '复制失败：$error';
  }

  @override
  String get about => '关于软件';

  @override
  String launcherVersion(Object launcherVer) {
    return '星露谷物语安卓模组启动器 · v$launcherVer';
  }

  @override
  String get appVersion => '软件版本';

  @override
  String get smapiVersion => 'SMAPI 版本';

  @override
  String get installed => '已安装';

  @override
  String get notInstalled => '未安装';

  @override
  String get supportedGame => '支持游戏';

  @override
  String supportedVersion(Object minSupportedGameVersion) {
    return '《星露谷物语》$minSupportedGameVersion+';
  }

  @override
  String get gameTitle => '《星露谷物语》';

  @override
  String updateToV(Object version) {
    return '更新 v$version';
  }

  @override
  String get checking => '检查中...';

  @override
  String get checkForUpdates => '检查更新';

  @override
  String get releaseNotes => '更新日志';

  @override
  String get developerAndCommunity => '作者与交流';

  @override
  String author(Object authorName) {
    return '作者：$authorName';
  }

  @override
  String get authorRole => 'ReSDW Launcher 设计与开发维护';

  @override
  String get qqBetaGroup => 'QQ 交流群';

  @override
  String get betaGroupHint => '点击直达加群 · 交流玩法与问题反馈';

  @override
  String get qqGroupLink => 'QQ 群链接';

  @override
  String get copyInviteLink => '复制加群链接';

  @override
  String get githubHint => '开源项目仓库 · GPLv3 协议';

  @override
  String get githubProfile => 'GitHub 仓库';

  @override
  String get feedbackAndDiagnostics => '问题反馈与诊断';

  @override
  String get diagnosticsHint =>
      '遇到闪退、模组异常或启动失败时，可一键打包脱敏后的启动器日志、崩溃记录、SMAPI 日志与环境摘要，方便在交流群或 GitHub Issues 反馈。';

  @override
  String get preparingReport => '正在打包诊断信息...';

  @override
  String get exportDiagnosticReport => '一键导出诊断包';

  @override
  String get credits => '鸣谢';

  @override
  String get creditsDetail =>
      '• Pathoschild SMAPI 与安卓移植社区\n• SMAPI-Android 与兼容性补丁\n• Flutter、.NET 与 Rust 开源生态';

  @override
  String get manageSaveAndModBackups => '管理存档与模组备份';

  @override
  String get backupsEmptySubtitle => '暂无备份 · 管理存档与模组备份';

  @override
  String backupCount(int backupCount) {
    return '共 $backupCount 份备份 · 恢复或删除';
  }

  @override
  String mirrorSubtitle(Object mirrorName) {
    return '$mirrorName · 线路测速与切换';
  }

  @override
  String get aiLogAnalysis => 'AI 日志排错';

  @override
  String get setUpYourApiAndModel => '配置 API 接口与模型参数';

  @override
  String get storageSubtitle => '空间占用、缓存清理与文件修复';

  @override
  String launcherUpdateHint(Object version) {
    return '新版本 v$version · 点击更新';
  }

  @override
  String aboutSubtitle(Object version) {
    return '$version检查更新与更新日志';
  }

  @override
  String get settingsSubtitle => '界面外观、备份管理、下载线路与空间清理';

  @override
  String get readingSmapiLog => '正在读取 SMAPI 日志...';

  @override
  String couldNotReadLog(Object error) {
    return '读取日志失败：$error';
  }

  @override
  String modDisabledRestart(Object modName) {
    return '已禁用「$modName」，重启游戏生效';
  }

  @override
  String couldNotDisable(Object error) {
    return '禁用失败：$error';
  }

  @override
  String errorCopiedAndOpened(Object label) {
    return '已复制报错内容并打开 $label，直接粘贴发送即可';
  }

  @override
  String errorCopied(Object label) {
    return '已复制报错内容，打开 $label 后直接粘贴发送即可';
  }

  @override
  String failedToOpen(Object label, Object error) {
    return '打开 $label 失败：$error';
  }

  @override
  String get aiKeyRequired => '请先前往「设置 → AI 日志排错」配置 API Key';

  @override
  String get analysisSaved => '本次日志已诊断并保存，下次日志更新后可再次诊断';

  @override
  String get loadedSavedAiAnalysis => '已加载本次日志的 AI 诊断记录';

  @override
  String aiAnalysisTime(Object seconds) {
    return 'AI 诊断完成（$seconds 秒）';
  }

  @override
  String aiAnalysisFailed(Object error) {
    return 'AI 诊断失败：$error';
  }

  @override
  String get logCopied => '已复制运行记录';

  @override
  String get lineCopied => '已复制这一行';

  @override
  String get readingLastSession => '正在读取最近一次运行记录...';

  @override
  String logCounts(Object errorCount, Object warnCount) {
    return '检测到 $errorCount 条错误，$warnCount 条提醒';
  }

  @override
  String get noModErrorsLastSession => '上次玩游戏没有发现模组报错';

  @override
  String get noRecentLog => '暂无最近一次运行日志';

  @override
  String logLineCount(int totalLines) {
    return '共 $totalLines 行日志 · 支持一键 AI 排错或复制全文';
  }

  @override
  String get copyRedactedLog => '复制脱敏日志';

  @override
  String get analyzingRedactedLog => '正在分析脱敏日志...';

  @override
  String get aiSetupRequired => '未配置 API（前往 设置 → AI 日志排错）';

  @override
  String get noLogToAnalyze => '暂无可分析日志';

  @override
  String get logAlreadyAnalyzed => '本次日志已诊断 · 下次日志更新后可再次分析';

  @override
  String get analyzeWithAi => '一键 AI 诊断';

  @override
  String get aiTroubleshooting => 'AI 智能排错';

  @override
  String get cached => '已缓存';

  @override
  String get doubao => '豆包';

  @override
  String get aiFindings => 'AI 诊断结论';

  @override
  String suspectedMods(Object count) {
    return '可疑模组（$count）';
  }

  @override
  String suggestion(Object action) {
    return '建议：$action';
  }

  @override
  String get findMod => '定位模组';

  @override
  String get recommendedSteps => '建议操作步骤';

  @override
  String get logsAndTroubleshooting => '运行日志与排错';

  @override
  String localChecks(Object count) {
    return '本地快速诊断（发现 $count 项）';
  }

  @override
  String howToFix(Object suggestion) {
    return '怎么解决：$suggestion';
  }

  @override
  String get viewMod => '查看模组';

  @override
  String get disableFaultyMod => '关掉它';

  @override
  String get logDetails => '日志明细';

  @override
  String errorCount(Object errorCount) {
    return '错误 $errorCount';
  }

  @override
  String warningCount(Object warnCount) {
    return '提醒 $warnCount';
  }

  @override
  String get all => '全部';

  @override
  String get errors => '仅看错误';

  @override
  String get warnings => '仅看提醒';

  @override
  String get holdALineToCopy => '长按任意一行可复制';

  @override
  String get noMatchingLogEntries => '没有匹配的日志内容';

  @override
  String patchUpToDate(Object name, Object version) {
    return '「$name」已是最新版 (v$version)';
  }

  @override
  String updated(Object name) {
    return '已更新「$name」';
  }

  @override
  String patchInstalledMessage(Object name) {
    return '已安装「$name」';
  }

  @override
  String couldNotDownload(Object name, Object error) {
    return '下载「$name」失败：$error';
  }

  @override
  String allInstalledPatchesUpToDate(Object count) {
    return '已安装的 $count 个补丁均已是最新版本';
  }

  @override
  String patchUpdateCount(int count) {
    return '发现 $count 个补丁可更新';
  }

  @override
  String get skipUpdate => '暂不更新';

  @override
  String updateNowCount(Object count) {
    return '立即更新 ($count)';
  }

  @override
  String patchOperationFailed(Object name, Object action, Object error) {
    return '「$name」$action失败：$error';
  }

  @override
  String patchBatchResult(Object completed, Object total, Object action) {
    return '已完成 $completed / $total 个兼容性补丁$action';
  }

  @override
  String couldNotTogglePlugin(Object error) {
    return '切换插件失败：$error';
  }

  @override
  String get noSettingsForThisPlugin => '此插件暂无可调整的配置项';

  @override
  String pluginSettingsSaved(Object name) {
    return '已保存「$name」设置';
  }

  @override
  String couldNotReadPatchSettings(Object error) {
    return '读取补丁设置失败：$error';
  }

  @override
  String get uninstallPatch => '卸载兼容性补丁';

  @override
  String uninstallPatchDetail(Object displayName) {
    return '确定卸载「$displayName」吗？该插件的配置及关联数据（如快存备份或快捷键预设）也会一并清理，不会影响你的模组与主存档。';
  }

  @override
  String get uninstall => '卸载';

  @override
  String uninstalled(Object displayName) {
    return '已卸载「$displayName」';
  }

  @override
  String couldNotUninstall(Object error) {
    return '卸载失败：$error';
  }

  @override
  String cannotOpenFilePicker(Object error) {
    return '无法打开文件选择器：$error';
  }

  @override
  String get checkForPatchUpdates => '检查已安装补丁更新';

  @override
  String get reloadCatalog => '刷新在线列表';

  @override
  String installedCount(Object count) {
    return '已安装 ($count)';
  }

  @override
  String get catalog => '在线下载中心';

  @override
  String get noPatchesInstalled => '暂未安装兼容性补丁';

  @override
  String get noPatchesHint => '前往「在线下载中心」自由挑选需要的补丁，或点击右上角 + 号导入本地压缩包。';

  @override
  String get browseCatalog => '前往在线下载中心';

  @override
  String patchVersion(Object version, Object suffix) {
    return 'v$version$suffix';
  }

  @override
  String get configurable => '可设置';

  @override
  String get patchSettings => '补丁设置';

  @override
  String get loadingPatchCatalog => '正在获取在线补丁清单...';

  @override
  String get cannotConnectToPatchRepository => '无法连接补丁仓库';

  @override
  String get reconnect => '重试连接';

  @override
  String get noPatchesAvailable => '在线清单暂无可用补丁';

  @override
  String get pullDownToRefreshLater => '请稍后下拉刷新重试。';

  @override
  String patchSource(Object mirror, Object count) {
    return '线路：$mirror · $count 个';
  }

  @override
  String get updating => '更新中...';

  @override
  String updatePatchCount(Object count) {
    return '一键更新 ($count)';
  }

  @override
  String get installing => '安装中...';

  @override
  String installAllCount(Object count) {
    return '全部安装 ($count)';
  }

  @override
  String get downloadPatch => '下载';

  @override
  String get patchHotReloadHint => '保存后切回游戏即生效';

  @override
  String get appliesAtNextLaunch => '保存后下次启动游戏生效';

  @override
  String get saving => '保存中...';

  @override
  String get saveSettings => '保存设置';

  @override
  String get performanceAndCompatibility => '流畅度与兼容设置';

  @override
  String get performanceAndStartup => '性能与启动检查';

  @override
  String get smoothLoading => '加载防卡顿优化';

  @override
  String get smoothLoadingHint => '分散大型模组加载压力，减少切图和游玩时的掉帧';

  @override
  String get reduceLogging => '减少后台日志开销';

  @override
  String get reduceLoggingHint => '过滤多余调试记录，降低手机发热与卡顿';

  @override
  String get launchPreflight => '启动前体检';

  @override
  String get preflightHint => '进游戏前自动排查缺少前置或重复安装的模组';

  @override
  String get display => '画面与显示';

  @override
  String get preventRotationFreezes => '横屏显示防卡死';

  @override
  String get rotationHint => '避免部分新系统手机在旋转屏幕时画面卡住';

  @override
  String get showFpsAndMemory => '游戏内显示帧率与内存';

  @override
  String get performanceOverlayHint => '在游戏画面顶部显示实时帧率（FPS）与内存占用';

  @override
  String get checkingOnlineVersion => '正在检查云端版本...';

  @override
  String get couldNotFetchSmapiVersion => '未能获取云端 SMAPI 版本信息';

  @override
  String get downloadSmapi => '下载 SMAPI 核心';

  @override
  String downloadSmapiDetail(Object version, Object size, Object notes) {
    return '即将从云端下载最新 SMAPI v$version$size 并自动安装。$notes';
  }

  @override
  String get downloadNow => '立即下载';

  @override
  String get latestVersionInstalled => '已是最新版本';

  @override
  String smapiUpToDateDetail(Object installed, Object latest) {
    return '当前 SMAPI 核心 v$installed 已是云端最新版本（v$latest），无需更新。';
  }

  @override
  String get downloadAgain => '重新下载';

  @override
  String get smapiUpdateAvailable => '发现新版 SMAPI';

  @override
  String smapiUpdateDetail(
    Object installed,
    Object latest,
    Object size,
    Object notes,
  ) {
    return '当前版本：v$installed\n云端最新：v$latest$size$notes';
  }

  @override
  String get updateNow => '立即更新';

  @override
  String get connecting => '正在连接下载线路...';

  @override
  String installedSmapiV(Object ver) {
    return '已安装最新 SMAPI v$ver';
  }

  @override
  String get smapiInstalled => 'SMAPI 下载安装完成';

  @override
  String downloadFailed(Object error) {
    return '下载失败：$error';
  }

  @override
  String get ready => '已就绪';

  @override
  String get smapiModLoader => 'SMAPI 模组核心';

  @override
  String get smapiInstalledHint => '支持在线升级或导入本地压缩包';

  @override
  String get smapiMissingHint => '请先在线下载最新版或导入 ZIP';

  @override
  String get downloadingSmapi => '正在下载最新 SMAPI...';

  @override
  String get gameVersion => '游戏版本';

  @override
  String get notFound => '未检测到';

  @override
  String patchesEnabled(Object enabledFixes, Object totalFixes) {
    return '$enabledFixes / $totalFixes 已开启';
  }

  @override
  String get androidApi => '系统版本接口';

  @override
  String get getSmapi => '下载核心';

  @override
  String get updateAvailable => '有新版本';

  @override
  String get importZip => '导入 ZIP';

  @override
  String get repair => '修复文件';

  @override
  String get rebuildGameFiles => '重新准备游戏文件';

  @override
  String get rebuildGameDetail =>
      '将重新提取游戏本体文件并重建运行缓存，适合解决更新游戏后进不去或文件异常的情况。你的模组和存档完全不会丢失。';

  @override
  String get repairNow => '确认修复';

  @override
  String get rebuildGameScheduled => '已重置完成，下次启动游戏时会自动重新准备';

  @override
  String get screenKeysSubtitle => '自定义游戏内悬浮按键与预设方案';

  @override
  String get downloadOrImportCompatibilityPatches => '前往下载中心挑选或导入兼容性补丁';

  @override
  String patchesSubtitle(Object enabledFixes, Object count) {
    return '已开启 $enabledFixes / $count 个 · 支持在线下载';
  }

  @override
  String get performanceSubtitle => '防卡顿优化、启动检查与机型适配';

  @override
  String diagnosticCounts(Object errCount, Object warnCount) {
    return '发现 $errCount 条错误 · $warnCount 条提醒';
  }

  @override
  String get logSubtitle => '查看运行记录，闪退时可一键求助';

  @override
  String get smapiSubtitle => '兼容性补丁、运行选项与问题排查';

  @override
  String get checkingGame => '正在检查游戏状态...';

  @override
  String gameAndSmapiVersion(Object version, Object smapi) {
    return '星露谷 $version$smapi';
  }

  @override
  String get stardewValleyNotFound => '未检测到《星露谷物语》';

  @override
  String get playStardewValley => '启动星露谷物语';

  @override
  String get firstSmapiDownload => '首次启动将自动在线下载最新 SMAPI 核心';

  @override
  String get readyToPlay => '游戏环境已就绪，点击下方按钮即可游玩';

  @override
  String get firstLaunchWait => '首次启动会自动准备游戏文件，请稍候片刻';

  @override
  String get activeModProfile => '当前模组方案';

  @override
  String get customUnsaved => '临时调整（未存方案）';

  @override
  String get switchProfile => '切换';

  @override
  String get preparingGame => '正在准备游戏...';

  @override
  String get startGame => '开始游戏';

  @override
  String get enabled => '已启用 Mod';

  @override
  String get totalMods => '模组总数';

  @override
  String get saveCount => '存档数量';

  @override
  String get issueAlerts => '异常提醒';

  @override
  String get detecting => '检测中';

  @override
  String get gameSetup => '运行环境';

  @override
  String get setupNeeded => '待配置';

  @override
  String get smapiCore => 'SMAPI 核心';

  @override
  String modsToReview(int issueCount) {
    return '$issueCount 个模组需要处理';
  }

  @override
  String brokenModDetail(Object name) {
    return '$name：文件损坏，无法读取';
  }

  @override
  String missingModDependencies(Object name, Object dependencies) {
    return '$name 缺少前置：$dependencies';
  }

  @override
  String duplicateModDetail(Object name) {
    return '$name 存在重复安装的同名模组';
  }

  @override
  String get view => '查看';

  @override
  String installGameHint(Object minGameVer) {
    return '请先安装 $minGameVer 及以上版本《星露谷物语》，再点击右侧刷新';
  }

  @override
  String get refresh => '刷新';

  @override
  String get deepSeekHint => '如 deepseek-chat / deepseek-reasoner';

  @override
  String get kimiHint => '如 kimi-k2.5 / moonshot-v1-8k';

  @override
  String get siliconflow => '硅基流动';

  @override
  String get siliconFlowHint => '如 Qwen/Qwen2.5-7B-Instruct（免费）';

  @override
  String get zhipuGlm => '智谱 GLM';

  @override
  String get zhipuHint => '如 glm-4-flash（免费）';

  @override
  String get customProvider => '自定义';

  @override
  String get fetchModelsOrEnterAModel => '点击右侧「获取模型」或手动填写模型名';

  @override
  String get enterAnEndpointStartingWithHttps => '请先填写以 https:// 开头的接口地址';

  @override
  String get apiKeyRequiredForModels => '请先填写 API Key 再获取模型列表';

  @override
  String selectedModel(Object first) {
    return '已获取并选中模型：$first';
  }

  @override
  String get endpointMustStartWithHttps => '接口地址必须以 https:// 开头';

  @override
  String get aiSettingsSaved => '已保存 AI 排错接口配置';

  @override
  String get aiAnalysisSettings => 'AI 日志排错配置';

  @override
  String get aiSettingsDetail =>
      '配置自己的 API Key 后，可在「SMAPI → 运行日志与排错」中直接出排错报告。Key 仅存在本机私有目录，不会上传或打入诊断包。';

  @override
  String get baseUrl => '接口地址（Base URL）';

  @override
  String get baseUrlPreset => '接口地址（官方预设已锁定）';

  @override
  String savedLeaveBlankToKeep(Object maskedApiKey) {
    return '已保存（$maskedApiKey），留空则保持不变';
  }

  @override
  String get enterSkOrProviderKey => '请输入 sk-... 或厂商 API Key';

  @override
  String get clearSavedKey => '清除已保存的 Key';

  @override
  String get modelName => '模型名称（Model）';

  @override
  String get loading => '获取中';

  @override
  String get getModels => '获取模型';

  @override
  String chooseFromModel(int count) {
    return '从已获取的 $count 个模型中选择';
  }

  @override
  String get savingAi => '正在保存...';

  @override
  String chooseModel(Object count) {
    return '选择模型（$count）';
  }

  @override
  String get searchModels => '搜索模型名…';

  @override
  String get noMatchingModels => '没有匹配的模型';

  @override
  String get authorName => '千杯寒雪';

  @override
  String get releaseHighlights => '本版本更新内容';

  @override
  String get remoteCoopReleaseTitle => '异地联机（Beta，默认关闭）';

  @override
  String get remoteCoopReleaseNotes =>
      '在「设置 → 异地联机 (Beta)」开启后，可在启动页免 VPN 建立或加入远程房间（EasyTier 双端 no_tun 组网，不冲突系统代理/加速器）；内置 3 个国内公共节点、支持智能选点 / 优先自定义 / 仅自定义策略与自建节点 Docker 指南，配套前置环境检查与一键脱敏「联机诊断」（含农场 UDP 探测）。';

  @override
  String get trilingualReleaseTitle => '简体 / 繁体 / 英文三语本地化';

  @override
  String get trilingualReleaseNotes =>
      '启动器界面、引导页、系统弹窗、文本长按菜单、AI 日志诊断提示词与缓存、屏幕按键默认方案、游戏加载遮罩及全部 19 个兼容性补丁全面支持简体中文、繁體中文与 English，默认跟随系统语言，可在「外观与主题」及引导页随时切换。';

  @override
  String get bundleExtrasReleaseTitle => 'Mod 方案打包分享增强';

  @override
  String get bundleExtrasReleaseNotes =>
      'Mod 方案导出 .zip 新增可选附带关联存档（默认不勾选）、屏幕按键方案与白名单兼容性补丁配置，支持导出前体积估算；导入时隔离 Mods/ 与 Extras/、同名存档默认跳过不覆盖、保留已有 Mod 配置并支持失败回滚，完全兼容旧版导入。';

  @override
  String get uiPolishReleaseTitle => '全局 UI 一致性与交互精修';

  @override
  String get uiPolishReleaseNotes =>
      '统一二级页面、搜索框、选择框与横屏 5 Tab 侧栏适配，长标题自动单行滚动展示，日志页去除多余顶部刷新按钮保留下拉刷新，修复无障碍按钮语义与长文本截断。';

  @override
  String get beta9UpdatesReleaseTitle => '配套更新建议';

  @override
  String get beta9UpdatesReleaseNotes =>
      '升级后建议在「SMAPI」页将核心更新至 4.5.2.11，并在「兼容性补丁」中将「多人联机增强」更新至 2.1.0（异地联机必需）及同步更新其他补丁以获得完整多语言支持。';

  @override
  String get aiAnalysisTitle => '自定义 AI 日志排错与体验重排';

  @override
  String get aiAnalysisNotes =>
      '设置页新增「AI 日志排错」，支持配置 DeepSeek、Kimi、硅基流动、智谱 GLM 或自定义 OpenAI 兼容接口并自动拉取模型列表；按日志指纹持久化缓存诊断结果省 token，日志页支持优先唤起豆包 / DeepSeek 客户端。';

  @override
  String get safeSavesTitle => '存档安全、备份原子化与启动防误触';

  @override
  String get safeSavesNotes =>
      '隐藏农场恢复清晨备份改为原地恢复并保留 Mod 附加文件；首次导入自动校验主存档文件并点名提示残缺项；手动存档/模组备份改为临时文件写入校验后原子落盘；启动准备期间拦截手动启停或删除模组。';

  @override
  String get flatArchivesTitle => '平铺压缩包安装与低内存流式解压';

  @override
  String get flatArchivesNotes =>
      '修复根目录直接放 manifest.json 的平铺模组压缩包无法安装的问题；Rust 扫描器改为全字段大小写无关解析，首次准备游戏资源改为 64 KiB 流式分块解压，显著降低低内存设备闪退风险。';

  @override
  String get settingsUpdatesTitle => '界面精简与配套核心/补丁升级建议';

  @override
  String get settingsUpdatesNotes =>
      '优化设置页全部二级标题单行展示，备份管理页仅保留「存档」与「模组」筛选；升级后建议同步更新 SMAPI 核心至 4.5.2.10，并在「兼容性补丁」更新「重型模组优化」2.2.1、「多人联机增强」2.0.2、「屏幕按键」2.2.1、「智能存档」2.0.2 与新增的「Sunberry Village 修复」1.0.0。';

  @override
  String get consistentThemeTitle => '界面主题统一与搜索交互修复';

  @override
  String get consistentThemeNotes =>
      '统一全站 Material 3 语义色与 14dp 输入框风格，优化深色模式下日志 AI 图标对比度；修复模组页搜索框双边框残留，并在点击空白区域或收起软键盘时自动退出输入焦点。';

  @override
  String get saveIntegrityTitle => '存档与核心可靠性加固';

  @override
  String get saveIntegrityNotes =>
      '存档恢复与晨档还原改用分段原子覆盖与失败回滚机制，并协同游戏进程互斥锁，避免异常中断造成存档损坏或配置写入冲突。';

  @override
  String get offlineListTitle => '内置离线兼容库更新（2026.12.09.1）';

  @override
  String get offlineListNotes =>
      '补充 11 款实测确认不兼容手机版的模组提示，并新增 Mobile Phone 模组与「手机模组适配（MobilePhoneFix）」的自动推荐关联。';

  @override
  String get recommendedUpdatesTitle => '配套核心与兼容性补丁升级建议';

  @override
  String get recommendedUpdatesNotes =>
      '升级后建议前往「SMAPI」页更新至 4.5.2.9 核心，并在「兼容性补丁」更新「智能存档」2.0.1、「CJB 物品生成手机适配」2.0.1、「模组界面自动缩放」2.0.4 与新增的「手机模组适配」1.0.0。';

  @override
  String get translationsTitle => '智能 Mod 汉化导入与保留';

  @override
  String get translationsNotes =>
      '支持直接导入纯 i18n 汉化压缩包或单个 .json 汉化文件，自动识别并匹配已装 Mod（多候选可手动选择）；Mod 原地升级时自动保留汉化，删除时同步清理。';

  @override
  String get xnbWarningTitle => '旧版 XNB Mod 拦截提醒';

  @override
  String get xnbWarningNotes =>
      '导入早期 .xnb 替换文件或纯 XNB 压缩包时自动拒绝并弹窗提示改用 Content Patcher（CP）内容包，不影响正常带 manifest.json 的 CP 模组。';

  @override
  String get updateAlertsTitle => '更新提醒与主页精简';

  @override
  String get updateAlertsNotes =>
      '移除主页「运行环境」常驻的 Mod 更新行，保留顶部新版本横幅；Mod 管理页更新横幅支持一键「忽略这次更新」或「永不提醒这些模组」（删除重装或新装 Mod 仍会正常提醒）。';

  @override
  String get screenKeysTitle => '屏幕按键全面优化';

  @override
  String get screenKeysNotes =>
      '移除冗余预设并忽略「原版游戏」方案；默认方案及新建方案自动预置「表情（Y）」与「SMAPI 命令」按钮，配合新版「屏幕按键」2.2.0 实现中文自适应宽度、自动避让工具栏与打开菜单自动收起。';

  @override
  String get coreUpdatesTitle => '配套核心与补丁升级建议';

  @override
  String get coreUpdatesNotes =>
      '升级后建议前往「SMAPI」页更新至 4.5.2.8 核心，并在「兼容性补丁」刷新更新「屏幕按键」2.2.0 与新增的「额外机器与动物配置修复」1.0.0。';

  @override
  String get rarImportTitle => '支持 RAR 压缩包直接导入';

  @override
  String get rarImportNotes =>
      '支持在启动器内选文件或通过外部分享直接导入 .rar（RAR4/RAR5）格式的 Mod、存档与方案压缩包，采用原生 Rust 引擎高速解压。';

  @override
  String get importProgressTitle => '大文件导入进度条与等待提示';

  @override
  String get importProgressNotes =>
      '导入大型压缩包或批量导入时，界面底部实时显示读取与解压进度条及百分比，不再以为卡死。';

  @override
  String get aliasesTitle => 'Mod 自定义别名与 Nexus 尾号';

  @override
  String get aliasesNotes =>
      '可为任意 Mod 设置自定义中文别名（支持按别名搜索与排序），展开 Mod 卡片可直接查看并一键复制 Nexus 尾号。';

  @override
  String get launcherStabilityTitle => '优化更新弹窗与启动稳定性';

  @override
  String get launcherStabilityNotes =>
      '优化发现新版本弹窗的按钮布局，修复部分华为鸿蒙 NEXT 容器环境下的启动兼容问题，增强后台防卡死与异常诊断日志收集。';

  @override
  String get betaFiveUpdates =>
      '升级后建议前往「SMAPI」页更新至 4.5.2.7 核心（修复 StardewUI / BirbCore / 秘密纸条框架与多农场排版），并在「兼容性补丁」中更新「模组界面自动缩放」2.0.3 与「Mod 界面触控与键盘适配」1.2.0。';

  @override
  String get autoCheckTitle => '自动检测 Mod 更新';

  @override
  String get autoCheckNotes =>
      '打开启动器会自动检查已装 Mod 是否有新版，首页直接展示提醒，不用一个个手动去查；展开可更新的 Mod 可一键前往下载页，也能选择「这次不更新」或「忽略更新」（随时可恢复提醒）。';

  @override
  String get versionAlertsTitle => 'Mod 新版适配提醒';

  @override
  String get versionAlertsNotes =>
      '为已验证适配的常用 Mod 记录已测版本；如果 Mod 推出尚未在手机上测试的新版，更新前和安装后都会给出温和提示，避免贸然升级遇到闪退或界面异常。';

  @override
  String get modLayoutTitle => 'Mod 管理页排版更顺手';

  @override
  String get modLayoutNotes => '统一「Mod 管理」标题大小与右上角加号按钮样式，展开卡片后的操作栏更精简紧凑。';

  @override
  String get betaFourUpdates =>
      '升级后建议前往「SMAPI」页更新至 4.5.2.6 核心（明显减轻发热与卡顿），并在「兼容性补丁」刷新更新「重型模组优化」2.1.0（降低长时间游玩闪退风险）。';

  @override
  String get onlineChecksTitle => '在线 Mod 兼容性检查';

  @override
  String get onlineChecksNotes =>
      '内置离线基线并支持云端热更：模组页自动标出不兼容或缺少配套补丁的模组，展开可一键禁用模组、一键安装或开启对应兼容性补丁；启动前对高危强退模组弹出确认提醒并支持一键禁用并启动。';

  @override
  String get linkedKeysTitle => '屏幕按键与模组方案联动';

  @override
  String get linkedKeysNotes =>
      '模组方案与按键方案自动一对一关联，卸载或关闭模组自动清理对应按键；扫描出的快捷键支持点选切换增删；横屏与游戏内编辑模式均支持拖动总开关整组平移；新增按下后自动收起并默认进游戏收起。';

  @override
  String get overlayTitle => '模组列表与性能悬浮条优化';

  @override
  String get overlayNotes =>
      '新增内容包框架徽章（AT / CP / FS 等）；将游戏内性能悬浮条移至屏幕顶部居中，避开右上角剧情跳过按钮与所有关闭/返回按钮。';

  @override
  String get mobilePatchesTitle => 'SMAPI 4.5.2.5 与新补丁配套';

  @override
  String get mobilePatchesNotes =>
      '配合 SMAPI 4.5.2.5 支持官方 Nexus 版 SpaceCore 1.28.4、Furniture Framework、Tractor Mod、LookupAnything，并上线「Mod 界面触控与键盘适配」「CJB 物品生成手机适配」「LookupAnything 手机适配」。';

  @override
  String get smapiProtectionTitle => 'SMAPI 核心更新保护';

  @override
  String get smapiProtectionNotes =>
      '修复更新或重装 SMAPI 核心时误删 SkiaSharp.dll 导致 StardewUI 等模组无法加载的问题，已受影响的设备将自动补全。';

  @override
  String get profileConflictsTitle => '后台切回与方案冲突修复';

  @override
  String get profileConflictsNotes =>
      '修复游戏仍在后台运行时点击「开始游戏」误报冲突的问题：未切换方案时直接切回前台游戏，切换方案时给出明确提示。';

  @override
  String get encodingTitle => '编码兼容与报错优化';

  @override
  String get encodingNotes =>
      '修复非 UTF-8（GBK / GB18030）编码的汉化模组 manifest.json 被误判为损坏及中文乱码的问题；同步精简错误提示弹窗，去掉冗余技术前缀。';

  @override
  String get modNoticesTitle => 'Mod 列表与提示交互优化';

  @override
  String get modNoticesNotes =>
      '优化带 [AT] / [CP] / 【汉化】 前缀的模组头像首字显示与内容包框架徽章；优化弹窗与代码编辑视图下的顶层提示浮窗显示。';

  @override
  String get firstBetaTitle => '首次测试版主要功能';

  @override
  String get adaptiveLayoutTitle => '双进程架构与自适应界面';

  @override
  String get adaptiveLayoutNotes =>
      '启动器与游戏分进程运行，不额外占用游戏内存；支持跟随系统深浅色与壁纸动态取色，手机和平板均可正常排版。';

  @override
  String get gameSetupTitle => '一键部署游戏与 SMAPI';

  @override
  String get gameSetupNotes =>
      '自动识别已安装的《星露谷物语》1.6.15.3+ 本体并提取运行资源；内置 CNB / R2 / GitHub 三线路，可一键在线安装和更新 SMAPI 核心。';

  @override
  String get modProfilesNotes =>
      '支持直接从 QQ、微信或文件管理器把 .zip / .7z 模组包分享到启动器导入；支持多套模组方案切换、批量启停、直接编辑模组配置与缺失依赖提醒。';

  @override
  String get saveCenterTitle => '存档管理与备份中心';

  @override
  String get saveCenterNotes =>
      '支持导入、导出、分享、隐藏存档，以及给指定存档绑定模组方案启动；模组和存档均可一键备份并在「设置 → 备份管理」随时恢复。';

  @override
  String get virtualKeysTitle => '兼容性补丁与虚拟按键';

  @override
  String get virtualKeysNotes =>
      '内置兼容性补丁商店（SVE 地图修正、FTM 性能优化、屏幕虚拟按键等），支持可视化配置插件参数与调整按键布局。';

  @override
  String get diagnosticReportTitle => '日志排障与测试诊断包';

  @override
  String get diagnosticReportNotes =>
      '内置 SMAPI 日志常见报错中文解读和 AI 诊断提示词；遇到问题可在「关于软件」一键导出脱敏诊断包发到测试群反馈。';

  @override
  String get inAppUpdatesTitle => '应用内检查更新';

  @override
  String get inAppUpdatesNotes => '支持三线路检测新版本、查看更新日志并在应用内校验下载覆盖安装。';

  @override
  String get betaRequirements =>
      '仅支持 64 位（ARM64）Android 9 及以上设备，需先在手机上安装《星露谷物语》1.6.15.3 及以上版本。';

  @override
  String get noLocalNotes => '当前版本暂无本地更新日志，可点击「检查更新」联网获取最新说明。';

  @override
  String betaDate(Object date) {
    return '测试版 · $date';
  }

  @override
  String get limitedBeta => '测试版';

  @override
  String stableDate(Object date) {
    return '正式版 · $date';
  }

  @override
  String get stableRelease => '正式版';

  @override
  String get currentReleaseNotes => '当前版本更新日志';

  @override
  String get beforeTesting => '测试须知';

  @override
  String get downloadVerifiedWithSha256 => '安装包已下载并通过 SHA-256 校验';

  @override
  String get systemInstallerOpened => '已调起系统安装器';

  @override
  String cannotOpenInstallPermissions(Object error) {
    return '无法打开安装权限设置：$error';
  }

  @override
  String get installPermissionHint => '请先在系统设置中开启「允许来自此来源的应用」';

  @override
  String get noBrowserDownloadAvailable => '当前暂无可用的浏览器下载链接';

  @override
  String cannotOpenBrowser(Object error) {
    return '打开浏览器失败：$error';
  }

  @override
  String get launcherUpdateAvailable => '发现启动器新版本';

  @override
  String get defaultReleaseNotes => '包含性能优化与问题修复。';

  @override
  String get downloadingUpdate => '正在下载更新...';

  @override
  String get installInstructions =>
      '安装包已下载并通过 SHA-256 校验。\n请先点击「去开启权限」允许安装未知应用，返回后再点击「继续安装」。';

  @override
  String downloadProgress(Object percent) {
    return '下载中 $percent%';
  }

  @override
  String get downloading => '下载中...';

  @override
  String get allowInstalls => '去开启权限';

  @override
  String get continueInstall => '继续安装';

  @override
  String get later => '稍后';

  @override
  String get browser => '浏览器下载';

  @override
  String get skipVersion => '忽略此版本';

  @override
  String get clearSearch => '清除搜索';

  @override
  String switchedProfile(Object name, int enabledCount) {
    return '已切换到「$name」（开启 $enabledCount 个模组）';
  }

  @override
  String couldNotSwitch(Object error) {
    return '切换失败：$error';
  }

  @override
  String get newModProfile => '新建模组方案';

  @override
  String get profileNameHint => '例如：只开 CJB / 大型扩展';

  @override
  String get createProfileHint => '会记住现在开启的模组，以后一键切换';

  @override
  String savedProfile(Object name) {
    return '已保存方案「$name」';
  }

  @override
  String shareProfileTitle(Object name) {
    return '分享「$name」';
  }

  @override
  String get bundleRequired => 'Mod 方案与已启用的 Mod';

  @override
  String get bundlePrivacy => 'Mod 文件可能含个人配置，请仅与信任的人分享。';

  @override
  String get bundleSaves => '关联存档';

  @override
  String get bundleKeys => '屏幕按键方案';

  @override
  String bundlePlugins(Object count) {
    return '兼容性补丁配置（$count）';
  }

  @override
  String get bundleExport => '导出整合包';

  @override
  String bundleSummary(Object added, Object merged, Object skipped) {
    return '已导入存档 $added 个，跳过同名存档 $skipped 个。已合并兼容性补丁配置 $merged 项。';
  }

  @override
  String get bundleKeysAdded => '已关联新的屏幕按键方案。';

  @override
  String get bundleKeysSkipped => '未导入屏幕按键方案，请检查兼容性补丁。';

  @override
  String get shareProfileHint => '可以直接把模组打成整合包发给好友，或者只发轻量的方案清单。';

  @override
  String get includeModsRecommended => '打包模组一起分享（推荐）';

  @override
  String profileBundleSize(int packModCount, Object packSize) {
    return '包含 $packModCount 个模组 · 约 $packSize，好友导入一键装齐';
  }

  @override
  String get profileListOnly => '仅分享方案清单';

  @override
  String get profileListHint => '轻量文件，只记录模组列表与版本，好友缺模组时自动提醒';

  @override
  String profileMissingCount(Object name, int count) {
    return '「$name」缺少 $count 个模组';
  }

  @override
  String get missingProfileModsHint => '以下模组尚未安装到手机，补装后切换此方案会自动启用。';

  @override
  String updatedWithEnabledMods(Object name) {
    return '已用当前开启的模组更新「$name」';
  }

  @override
  String updateFailed(Object error) {
    return '更新失败：$error';
  }

  @override
  String deletedProfile(Object name) {
    return '已删除方案「$name」';
  }

  @override
  String modProfiles(Object count) {
    return '模组方案 ($count)';
  }

  @override
  String get profileScrollHint => '上下滑动查看全部方案，可分享或导入';

  @override
  String get profilesHint => '不同存档可搭配不同模组，不额外占空间';

  @override
  String get temporaryProfileHint => '当前为临时调整，点「新建」存成新方案，或点方案右侧菜单更新';

  @override
  String profileVanilla(Object suffix) {
    return '关掉全部模组，玩原版游戏$suffix';
  }

  @override
  String profileAllMods(Object count, Object suffix) {
    return '开启全部 $count 个模组$suffix';
  }

  @override
  String profileMissingMods(Object enabled, Object missing, Object suffix) {
    return '开启 $enabled 个 · 缺 $missing 个未装$suffix';
  }

  @override
  String profileEnabledMods(Object count, Object suffix) {
    return '开启 $count 个模组$suffix';
  }

  @override
  String get shareProfile => '分享方案';

  @override
  String get moreActions => '更多操作';

  @override
  String viewMissingMods(Object count) {
    return '查看缺失模组 ($count)';
  }

  @override
  String get editProfile => '修改方案';

  @override
  String get useEnabledMods => '用当前模组更新';

  @override
  String get deleteProfile => '删除方案';

  @override
  String get enterAProfileName => '方案名称不能为空';

  @override
  String savedProfileCount(Object name, int count) {
    return '已保存「$name」（共 $count 个模组）';
  }

  @override
  String get editModProfile => '修改模组方案';

  @override
  String selectedMods(Object selected, Object total) {
    return '已选 $selected / $total 个模组';
  }

  @override
  String get useActive => '用当前开启的';

  @override
  String get saveChanges => '保存修改';

  @override
  String get language => '语言';

  @override
  String get smartSave => '智能存档';

  @override
  String get lookupAnything => 'LookupAnything';

  @override
  String get listSeparator => '、';

  @override
  String get enablePatch => '开启';

  @override
  String get patchEnabled => '开启';

  @override
  String get patchInstalled => '安装并开启';

  @override
  String get install => '安装';

  @override
  String get smapiReady => 'SMAPI 核心已就绪';

  @override
  String patchCount(int count) {
    return '已安装 $count 个兼容性补丁';
  }

  @override
  String get getPatches => '可在「SMAPI → 兼容性补丁」按需下载';

  @override
  String get modType => '模组';

  @override
  String get saveType => '存档';

  @override
  String get currentProfileSuffix => ' · 当前使用';

  @override
  String get disabledSuffix => ' · 已关闭';

  @override
  String get automatic => '自动';

  @override
  String releaseChanges(String notes) {
    return '\n\n更新说明：\n$notes';
  }

  @override
  String get vanillaGame => '原版游戏';

  @override
  String get apiKey => 'API Key';

  @override
  String batchSuffix(int index, int total) {
    return '（$index/$total）';
  }

  @override
  String downloadSize(String size) {
    return '（$size）';
  }

  @override
  String fieldError(String field, String error) {
    return '「$field」$error';
  }

  @override
  String releaseItemHeading(String title) {
    return '$title：';
  }

  @override
  String get systemMode => '跟随系统';

  @override
  String get patchesPageTitle => '兼容性补丁';

  @override
  String get patchCategoryAll => '全部';

  @override
  String get patchCategoryControlsUi => '操作与界面';

  @override
  String get patchCategoryUtilityCoop => '实用与联机';

  @override
  String get patchCategoryFramework => '框架与扩展';

  @override
  String get patchCategoryModFix => '玩法 Mod 适配';

  @override
  String get noPatchesInCategory => '当前分类下暂无补丁';

  @override
  String get noPatchesInCategoryHint => '切换其他分类查看，或前往在线下载中心按需安装。';

  @override
  String get modDownloadsTitle => '下载管理';

  @override
  String get downloadSaveLocation => '保存位置';

  @override
  String get changeDirectory => '更改目录';

  @override
  String get resetDefaultDir => '恢复默认';

  @override
  String get downloadDirReset => '已恢复默认保存位置（Download/ReSDW Downloads）';

  @override
  String get noModDownloadsYet => '暂无下载任务';

  @override
  String get noModDownloadsHint =>
      '在内置 Nexus 浏览器中下载 Mod、汉化或高清肖像包时，会自动加入后台下载列表并保留压缩包副本。';

  @override
  String get downloadStatusQueued => '排队等待下载…';

  @override
  String get downloadStatusFailed => '下载失败';

  @override
  String get downloadStatusCancelled => '已取消';

  @override
  String get installAsPortraitPack => '作为高清肖像安装';

  @override
  String get installAsTranslation => '作为汉化包安装';

  @override
  String get installAsStandardMod => '作为普通 Mod 安装';

  @override
  String get removeDownloadRecord => '删除下载记录';

  @override
  String get alsoDeleteDownloadedFile => '同时删除本地压缩包文件';

  @override
  String get clearCompletedDownloads => '清理已完成记录';

  @override
  String get alsoDeleteDownloadedFiles => '同时删除对应的本地压缩包文件';

  @override
  String downloadInstalledDetail(String detail) {
    return '安装完成：$detail';
  }

  @override
  String downloadInstalledCount(String name, int count) {
    return '已安装 $name（共 $count 项）';
  }

  @override
  String downloadInstallFailed(String error) {
    return '安装失败：$error';
  }

  @override
  String get selectTargetModForTranslation => '选择要应用到的目标 Mod';

  @override
  String get needsPrep => '待准备';

  @override
  String get preparing => '准备中';

  @override
  String get coopTitle => '异地联机';

  @override
  String get coopCreate => '创建房间';

  @override
  String get coopJoin => '加入房间';

  @override
  String get coopPort => '游戏端口';

  @override
  String get coopPortError => '请输入 1024 至 65535 之间的端口';

  @override
  String get coopInvite => '邀请串';

  @override
  String get coopPaste => '粘贴邀请串';

  @override
  String get coopInvalid => '邀请串无效，请重新复制';

  @override
  String get coopCopy => '复制邀请串';

  @override
  String get coopCopied => '已复制邀请串';

  @override
  String get coopPortBusy => 'UDP 端口已占用，请更换端口或使用默认端口 24642。';

  @override
  String get coopNoCustom => '没有可用的自定义节点，请检查地址或切换策略。';

  @override
  String get coopWaitFriends => '等待好友加入';

  @override
  String get coopFriends => '好友已连接';

  @override
  String get coopPreflight => '联机环境检查';

  @override
  String get coopSmapiOk => '已安装 SMAPI';

  @override
  String get coopInstalled => '已安装 MobileCoopEnhancer';

  @override
  String get coopEnabled => '已启用兼容性补丁';

  @override
  String get coopRemoteOn => '已开启异地联机';

  @override
  String get coopFix => '请检查 SMAPI 安装状态，在 SMAPI → 兼容性补丁中更新并启用多人联机增强，同时开启异地联机。';

  @override
  String get coopRecheck => '重新检查';

  @override
  String get coopStrategy => '节点选择策略';

  @override
  String get coopSmart => '智能选择';

  @override
  String get coopPrefer => '优先自定义节点';

  @override
  String get coopOnly => '仅自定义节点';

  @override
  String get coopHandshake => '测速仅反映接入节点的握手耗时，不代表玩家间的实际联机延迟。';

  @override
  String get coopDiagnose => '联机诊断';

  @override
  String get coopRetest => '重新检测';

  @override
  String get coopReport => '复制诊断报告';

  @override
  String get coopReportDone => '已复制脱敏诊断报告';

  @override
  String get coopVirtual => '虚拟 IP';

  @override
  String get coopFound => '已检测到房主农场';

  @override
  String get coopMissing => '网络已通，但未检测到房主农场——请确认房主已启动游戏并在合作模式开启农场。';

  @override
  String get coopSkip => '连接房主后可检测农场';

  @override
  String get coopIdleHint => '请先创建或加入房间';

  @override
  String get coopVersion => '版本';

  @override
  String get coopPrivate => '生成房间邀请串，分享给好友即可建立联机网络。房间关闭前邀请串持续有效，请勿公开分享。';

  @override
  String get coopRelays => '中继节点';

  @override
  String get coopProbe => '重新测速';

  @override
  String get coopCustom => '自定义节点 URI（每行一个）';

  @override
  String get coopSaved => '自定义节点已保存';

  @override
  String get coopRelayError => '最多可保存 16 个有效的 TCP 或 WSS 地址';

  @override
  String get coopOffline => '未测得延迟';

  @override
  String get coopSelecting => '正在选择节点';

  @override
  String get coopConnecting => '正在建立网络';

  @override
  String get coopNetwork => '网络已建立';

  @override
  String get coopWaiting => '等待房主';

  @override
  String get coopConnected => '已连接房主';

  @override
  String get coopFarm => '等待房主开启农场，在游戏的「加入」页查看是否可加入。';

  @override
  String get coopHostHint => '启动游戏，在合作模式中开启农场。';

  @override
  String get coopRetrying => '正在重新连接';

  @override
  String get coopFailed => '联机失败，请检查网络和节点后重试';

  @override
  String get coopStopping => '正在断开';

  @override
  String get coopDisconnect => '断开房间';

  @override
  String get coopP2p => 'P2P 直连';

  @override
  String get coopRelay => '中继连接';

  @override
  String get coopPeers => '已连成员';

  @override
  String get coopRoom => '房间';

  @override
  String get coopHost => '房主';

  @override
  String get coopGuest => '客机';

  @override
  String get coopClipboard => '无法访问剪贴板';

  @override
  String get coopOnline => '在线';

  @override
  String get coopBuiltIn => '内置';

  @override
  String get coopCache => '缓存';

  @override
  String get coopUserNode => '自定义';

  @override
  String get coopFeatureTitle => '异地联机 (Beta)';

  @override
  String get coopFeatureSubtitle => '开启后在启动页显示联机入口';

  @override
  String get coopEntryIdleSubtitle => '创建或加入远程房间';

  @override
  String get coopCreateDesc => '生成房间邀请串，分享给好友即可建立联机网络。房间关闭前邀请串持续有效，请勿公开分享。';

  @override
  String get coopJoinDesc => '粘贴房主分享的邀请串即可自动使用房主节点加入网络，无需手动配置中继节点。';

  @override
  String get coopPreflightWarnTitle => '联机环境尚未就绪';

  @override
  String get coopPreflightWarnBody =>
      '检测到 SMAPI 或多人联机增强插件未就绪，继续操作可能无法在游戏内看到或加入异地农场。';

  @override
  String get coopOpenSmapi => '前往 SMAPI 与补丁';

  @override
  String get coopContinueAnyway => '仍然继续';

  @override
  String get coopAdvanced => '高级选项';

  @override
  String get coopShowInvite => '显示邀请串';

  @override
  String get coopHideInvite => '隐藏邀请串';

  @override
  String get coopSelfHostGuide => '如何自建节点？';

  @override
  String get coopSelfHostTitle => '自建 EasyTier 节点指南';

  @override
  String get coopSelfHostBody =>
      '准备一台带公网 IP 的云服务器（1核1G即可），安全组放行 TCP/UDP 11010 端口后运行下方 Docker 命令：\n\n启动后在自定义节点中填入：\ntcp://你的服务器IP或域名:11010\n\n若需穿透严格校园网/公司网，可用 Nginx/Caddy 反代为 wss://你的域名:443。';

  @override
  String get coopCopyCommand => '复制 Docker 命令';

  @override
  String get coopCommandCopied => '已复制 Docker 命令';

  @override
  String get supportDevelopment => '支持开发';

  @override
  String get supportDevelopmentHint => '自愿赞赏 · 支付宝直达或微信赞赏码';

  @override
  String get donateSubtitle => 'ReSDW 永久免费开源，欢迎自愿请作者喝杯咖啡';

  @override
  String get donateAlipay => '支付宝';

  @override
  String get donateWeChat => '微信赞赏';

  @override
  String get donateAlipayHint => '点击下方按钮直接调起支付宝付款，或保存二维码扫码';

  @override
  String get donateWeChatHint => '点击下方按钮自动保存赞赏码到相册并打开微信扫一扫，选择相册第 1 张即可';

  @override
  String get donateOpenAlipay => '打开支付宝打赏';

  @override
  String get donateSaveAndOpenWeChat => '保存并打开微信扫一扫';

  @override
  String get donateSaveQr => '保存二维码';

  @override
  String get donateAlipayOpened => '正在打开支付宝...';

  @override
  String get donateAlipayFallback => '未检测到支付宝，已改用浏览器打开';

  @override
  String get donateWeChatOpened => '赞赏码已保存到相册，请在扫一扫中选择相册第 1 张';

  @override
  String get donateWeChatSavedOnly => '赞赏码已保存到相册，未检测到微信请手动打开扫一扫';

  @override
  String get donateQrSaved => '二维码已保存到系统相册（Pictures/ReSDW）';

  @override
  String donateActionFailed(Object error) {
    return '操作失败：$error';
  }

  @override
  String get donateDisclaimer => '本软件永久免费开源，无任何付费功能限制；请认准官方渠道，谨防二次打包替换收款码。';

  @override
  String get v100MilestoneTitle => 'v1.0.0 正式版发布与开源';

  @override
  String get v100MilestoneNotes =>
      '启动器正式进入 1.0.0 稳定阶段并以 GPLv3 开源发布至 GitHub（qbhx224/ReSDW-Launcher），同步上线 SMAPI 4.5.2.5 与全套三语兼容性补丁基线。';

  @override
  String get v100OnboardingPrivacyTitle => '引导页与隐私说明完善';

  @override
  String get v100OnboardingPrivacyNotes =>
      '引导页第 1 页语言切换移至右上角按钮并移除第 3 页重复语言设置；隐私告示同步补全更新检查、AI 排错与异地联机的真实联网说明。';

  @override
  String get v100CommunitySupportTitle => '关于页与自愿赞赏';

  @override
  String get v100CommunitySupportNotes =>
      '关于软件页面更新为正式开源仓库与交流群文案，并新增自愿支持开发弹窗（支持支付宝一键直达与微信赞赏码自动存图跳扫一扫）。';

  @override
  String betaTapRemaining(int count) {
    return '再点击 $count 次打开内测通道';
  }

  @override
  String get betaChannelTitle => '解锁 Beta 测试通道';

  @override
  String get betaChannelDesc =>
      '仅限内测人员使用，可提前获取测试版启动器、SMAPI 核心与兼容性补丁。开启前建议先备份存档。';

  @override
  String get betaPasscodeLabel => '内测口令';

  @override
  String get betaPasscodeHint => '请输入测试群公布的内测口令';

  @override
  String get betaPasscodeEmpty => '请输入内测口令';

  @override
  String get betaUnlockAction => '验证并开启';

  @override
  String get betaChannelUnlocked => '已开启 Beta 测试通道';

  @override
  String get betaChannelActiveTitle => 'Beta 测试通道已开启';

  @override
  String get betaChannelBanner => '当前处于 Beta 测试通道';

  @override
  String get betaChannelExitConfirm =>
      '退出后将切回稳定版更新源。若已安装测试版 SMAPI，可前往 SMAPI 页面一键恢复稳定版核心。';

  @override
  String get betaExitAction => '退出测试';

  @override
  String get betaChannelExited => '已退出 Beta 测试通道，切回稳定版';

  @override
  String get fontSize => '界面字体大小';

  @override
  String get fontSizeReset => '恢复默认';

  @override
  String get fontSizePreviewTitle => '字体大小预览';

  @override
  String get fontSizePreviewBody => '调整仅作用于启动器界面文字，不影响《星露谷物语》游戏内字体。';

  @override
  String get v101BetaChannelTitle => 'Beta 测试通道与 SMAPI 4.5.2.5-beta1';

  @override
  String get v101BetaChannelNotes =>
      '关于软件页连续点击 5 次应用图标可凭内测口令开启/退出 Beta 通道；同步适配 SMAPI 4.5.2.5-beta1（PC 1.6 菜单垫片、音乐 OGG 流式解码、45 秒解码纹理缓存、精简核心包及回前台主线程安全调度）与 Custom Museum Framework 兼容性补丁。';

  @override
  String get v101BetaUiTitle => '字体大小滑块与全局自动滚动';

  @override
  String get v101BetaUiNotes =>
      '外观设置新增 0.80x–2.00x 启动器字体大小滑块与实时预览；重构并全量接入 AutoMarqueeText，单行文字超出可用宽度时自动往返滚动。';

  @override
  String get v101BetaFixesTitle => '存档导入与细节修复';

  @override
  String get v101BetaFixesNotes =>
      '修复从重命名或带时间戳备份目录导入存档时的主存档名识别，修复正式版更新日志标签显示并补充 Custom Museum Framework 兼容规则。';

  @override
  String get browseModsOnline => '在线获取 Mod';

  @override
  String get updatingFromGitHub => '正在从 GitHub 下载并安装更新…';

  @override
  String directUpdateInstalled(String name) {
    return '已更新 $name';
  }

  @override
  String get v101Beta2LoadingTitle => '全新深色加载仪表盘与实时进度';

  @override
  String get v101Beta2LoadingNotes =>
      '重制游戏启动加载界面为深色双栏布局，展示启动阶段、分段进度条、已用时长、警告/错误计数与 100 行彩色实时 SMAPI 日志；搭配 SMAPI 4.5.2.5-beta2 结构化进度上报，退场自动释放全部视图缓存。';

  @override
  String get v101Beta2BrowserTitle => '内置 Mod 浏览器与 GitHub 一键更新';

  @override
  String get v101Beta2BrowserNotes =>
      'Mod 管理页新增内置轻量浏览器（实时同步启动器 MD3 主题色、支持点顶栏胶囊输入 Nexus 尾号直达下载页与长按复制链接、拦截 .zip/.7z/.rar 下载并自动接管安装、内置断网/超时兜底页）；GitHub Release 模组支持一键下载并原地更新。';

  @override
  String get v101Beta2FixesTitle => '兼容基线更新与细节优化';

  @override
  String get v101Beta2FixesNotes =>
      '更新内置模组兼容基线至 2026.12.22.2，补齐外部压缩包分享 MIME 识别（application/x-zip-compressed），并清理启动器编译告警。';

  @override
  String get syncModConfigTitle => '同步修改 Mod 配置（config.json）';

  @override
  String syncModConfigSubtitle(String bindingKey) {
    return '修改按键后自动写入 $bindingKey';
  }

  @override
  String syncedModConfigToast(String value) {
    return '已同步写入 Mod 配置：$value';
  }

  @override
  String get syncModConfigSkippedToast => '已保存屏幕按键（未找到可同步的 Mod 配置项）';

  @override
  String get importMenuTitle => '选择导入类型';

  @override
  String get importOptionModTitle => '安装 Mod';

  @override
  String get importOptionModSub => '标准 Mod 压缩包（含 manifest.json），支持自动识别';

  @override
  String get importOptionPortraitTitle => '导入高清肖像';

  @override
  String get importOptionPortraitSub => '专为 Portraiture 头像包设计，自动归档套系并支持管理';

  @override
  String get importOptionTranslationTitle => '导入汉化包';

  @override
  String get importOptionTranslationSub => '文本 i18n 或图片汉化包，自动匹配对应 Mod 并防升级丢失';

  @override
  String get importOptionOverlayTitle => '覆盖资源到指定 Mod';

  @override
  String get importOptionOverlaySub => '先选目标 Mod，再替换贴图、地图或音频等自定义资源';

  @override
  String get portraitSheetDesc =>
      '自动归档至 Portraiture/Portraits/<套系名>/，游戏内按 P 键切换画风；若所选包为标准 CP 内容包会自动按 Mod 安装。';

  @override
  String get portraitMissingTitle => '尚未安装 Portraiture 前置';

  @override
  String get portraitMissingBody =>
      '导入非内容包的高清肖像需要先安装 Portraiture 模组（Nexus #999）。装好后回到这里即可一键导入并管理多套画风。';

  @override
  String get portraitDisabledWarning =>
      '检测到 Portraiture 当前处于禁用状态，导入后请在模组列表中启用它才能在游戏中生效。';

  @override
  String get portraitDownloadAction => '前往下载 Portraiture';

  @override
  String get portraitPackNameLabel => '肖像套系名称（选填）';

  @override
  String get portraitPackNameHint => '留空将自动按压缩包或目录名归档';

  @override
  String get portraitPickFilesAction => '选择头像压缩包或 PNG 图片';

  @override
  String portraitInstalledPacks(int count) {
    return '已安装肖像套系（$count）';
  }

  @override
  String portraitImageCount(int count) {
    return '$count 张肖像图片';
  }

  @override
  String get portraitDeleteTitle => '删除肖像套系？';

  @override
  String portraitDeleteConfirm(String name) {
    return '将删除「$name」及其全部肖像图片，此操作不可撤销。';
  }

  @override
  String portraitDeletedToast(String name) {
    return '已删除肖像套系「$name」';
  }

  @override
  String get pickOverlayTargetTitle => '选择要覆盖资源的 Mod';

  @override
  String get v101Beta3ImportTitle => 'Mod 分类导入与高清肖像管理';

  @override
  String get v101Beta3ImportNotes =>
      'Mod 页「+」升级为 4 项分类导入菜单（安装 Mod / 导入高清肖像 / 导入汉化包 / 覆盖资源到指定 Mod）；新增 Portraiture 高清肖像专属面板，支持前置检测、自动归档套系、管理删除与升级防丢失，并独立区分肖像、覆盖资源与汉化导入提示。';

  @override
  String get v101Beta3KeysTitle => '屏幕快捷键推荐与配置联动';

  @override
  String get v101Beta3KeysNotes =>
      '屏幕快捷键推荐与白名单新增 VolumeUp、VolumeDown 等常用按键；横屏编辑关联 Mod 的快捷键时默认支持同步写回对应 Mod 的 config.json（自动保留手柄副绑定）。';

  @override
  String get v101Beta3FixesTitle => '方案打包与 SMAPI 4.5.2.5-beta3 修复';

  @override
  String get v101Beta3FixesNotes =>
      '修复 Mod 方案打包脱敏误过滤正常模组资源文件的问题；同步 SMAPI 4.5.2.5-beta3 修复部分汉化/自定义农场界面按钮文本缺少下划线导致的点击闪退。';

  @override
  String get v101Beta4BundleTitle => '多组件合集汉化与主页提示修复';

  @override
  String get v101Beta4BundleNotes =>
      '支持自动识别并拆分 SVE 等多组件合集汉化包，逐一匹配写入对应 Mod 的 i18n 目录；修复主页异常提醒将不兼容或缺失补丁的 Mod 误报为重复安装的问题；Mod 页展开新详情面板时自动收回前一个面板。';

  @override
  String get v101Beta4PluginsTitle => '更多戒指与自定义背包框架适配';

  @override
  String get v101Beta4PluginsNotes =>
      '兼容列表新增 WearMoreRingsFix（直接兼容原版 PC 更多戒指）与 Beta 测试补丁 CustomBackpackFix（支持自定义背包框架与 Pack Collection 等扩展背包包）。';

  @override
  String get v101BrowserTitle => '内置在线 Mod 浏览器与一键安装';

  @override
  String get v101BrowserNotes =>
      '新增内置 Nexus Mods 浏览器，支持输入 Nexus 尾号直达 Mod 页、自动拦截下载压缩包并保留原有配置一键安装，同时优化网络异常提示。';

  @override
  String get v101ImportTitle => '分类导入、高清肖像专管与合集汉化拆分';

  @override
  String get v101ImportNotes =>
      '安装入口重构为 Mod / 汉化 / 高清肖像 / 资源覆盖四分类；内置 Portraiture 高清肖像包专管与禁用提醒；自动拆分 SVE 等多组件合集汉化包并精准写入各 Mod 的 i18n 目录。';

  @override
  String get v101PluginsTitle => 'SMAPI 4.5.2.6 与 22 项兼容性补丁';

  @override
  String get v101PluginsNotes =>
      'SMAPI 升级至 4.5.2.6（菜单垫片、音乐流式解码、45 秒有界贴图缓存、结构化进度上报与精简核心包）；正式上线 WearMoreRingsFix（兼容原版 PC 更多戒指）、CustomBackpackFix（扩展背包分页）与 CustomMuseumFrameworkFix，并修复 CJB 垃圾桶冲突与多人联机本地 Mod 识别异常。';

  @override
  String get v101PolishTitle => '大字体调节、新版启动看板与全面打磨';

  @override
  String get v101PolishNotes =>
      '新增 0.8x–2.0x 全局字体缩放、全局文字自动跑马灯与大字体布局适配；重制跟随主题色的原生启动加载看板；横屏按键改键支持保注释同步 Mod config.json；Mod 页支持下拉联动刷新兼容库与单卡片展开收起。';

  @override
  String patchFilterAll(int count) {
    return '全部 ($count)';
  }

  @override
  String patchFilterModFixes(int count) {
    return 'Mod 修复 ($count)';
  }

  @override
  String patchFilterEnhancements(int count) {
    return '功能增强 ($count)';
  }

  @override
  String get showAllPatches => '查看全部';

  @override
  String get translateConfigKeys => '翻译选项名';

  @override
  String get showOriginalConfigKeys => '仅显示原文';

  @override
  String get starterGuideTitle => '新手引导';

  @override
  String get starterGuideSubtitle => '分步高亮认识启动器的核心功能入口';

  @override
  String get guideSkip => '跳过';

  @override
  String get guidePrevious => '上一步';

  @override
  String get guideNext => '下一步';

  @override
  String get guideFinish => '开始体验';

  @override
  String guideStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get guideStepStartTitle => '一键启动与方案切换';

  @override
  String get guideStepStartDesc =>
      '先确认游戏与 SMAPI 已就绪，点这里就能直接启动游戏；点上方的方案栏还能随时切换不同模组组合或纯净原版。';

  @override
  String get guideStepSmapiCoreTitle => '安装与更新 SMAPI';

  @override
  String get guideStepSmapiCoreDesc =>
      '在这里可以一键在线下载或更新 SMAPI 内核，也支持从本地导入 SMAPI 压缩包，遇到异常时可在此修复游戏文件。';

  @override
  String get guideStepSmapiToolsTitle => '兼容性补丁与日志排查';

  @override
  String get guideStepSmapiToolsDesc =>
      '安卓游玩 PC 模组所需的兼容性补丁都在这里安装和更新；如果游戏闪退或模组报错，可以来「日志与排查」查看原因或用 AI 诊断。';

  @override
  String get guideStepModsTitle => '获取与导入 Mod';

  @override
  String get guideStepModsDesc =>
      '这三个按钮分别对应：内置浏览器逛 Nexus Mods（支持双语翻译与后台下载）、查看下载管理、以及导入本地模组/汉化/肖像压缩包。';

  @override
  String get guideStepSavesTitle => '导入与管理存档';

  @override
  String get guideStepSavesDesc =>
      '点这里可导入外部存档压缩包；展开任意存档卡片即可随时备份、导出分享，或绑定指定模组方案启动。';

  @override
  String get guideStepSettingsTitle => '更多设置与重看引导';

  @override
  String get guideStepSettingsDesc =>
      '外观字体、下载镜像源、AI 诊断配置、远程联机都在设置页调整；以后忘记功能位置时，可在「关于」页面随时重看新手引导。';

  @override
  String get onboardingPluginsTitle => '推荐兼容性补丁';

  @override
  String get onboardingPluginsAdvice =>
      '以下补丁独立于游戏本体，勾选后将在进入主界面时从镜像源自动安装，后续可在「SMAPI → 兼容性补丁」随时开关或卸载。特定模组修复补丁会在导入对应 Mod 时自动提示安装。';

  @override
  String get onboardingPluginsRecommendedSection => '推荐安装（默认勾选）';

  @override
  String get onboardingPluginsOptionalSection => '按需选装';

  @override
  String get onboardingPluginInstalledTag => '已安装';

  @override
  String get onboardingPluginScreenKeyTitle => '屏幕快捷键';

  @override
  String get onboardingPluginScreenKeyDesc => '在游戏画面添加自定义虚拟按键，适配需要快捷键的 PC 模组。';

  @override
  String get onboardingPluginMenuAutoFitTitle => '模组界面自动缩放';

  @override
  String get onboardingPluginMenuAutoFitDesc => '自动将超出手机屏幕的电脑版模组弹窗等比缩进屏幕居中。';

  @override
  String get onboardingPluginMobileUiTitle => 'Mod 界面触控与键盘适配';

  @override
  String get onboardingPluginMobileUiDesc => '为第三方模组补全软键盘输入、触控滑动、剪贴板与缺失返回键。';

  @override
  String get onboardingPluginTitleExitTitle => '主界面退出按钮';

  @override
  String get onboardingPluginTitleExitDesc => '在游戏标题页右下角增加退出按钮，一键安全返回启动器。';

  @override
  String get onboardingPluginSmartSaveTitle => '智能存档';

  @override
  String get onboardingPluginSmartSaveDesc => '白天探索、下矿随时保存独立快存，不覆盖早 6 点主档。';

  @override
  String get onboardingPluginHeavyPerfTitle => '重型模组优化';

  @override
  String get onboardingPluginHeavyPerfDesc => '优化大型模组高频计算并自动回收闲置贴图内存，减少闪退。';

  @override
  String get onboardingPluginCoopTitle => '多人联机增强';

  @override
  String get onboardingPluginCoopDesc => '需要局域网或异地多人联机时选装，解锁主界面「合作」入口。';

  @override
  String get onboardingPluginJoypadTitle => '虚拟轮盘增强';

  @override
  String get onboardingPluginJoypadDesc => '习惯使用虚拟摇杆与增强轮盘操作（含 360° 弹弓瞄准）时选装。';

  @override
  String onboardingInstallAndStart(int count) {
    return '安装并开始 ($count)';
  }

  @override
  String onboardingPluginsInstallingToast(int count) {
    return '正在后台安装 $count 个推荐兼容性补丁…';
  }

  @override
  String onboardingPluginsInstalledToast(int count) {
    return '已自动安装 $count 个兼容性补丁';
  }

  @override
  String onboardingPluginsPartialToast(int installed, int failed) {
    return '已安装 $installed 个补丁，$failed 个未能下载（可稍后在兼容性补丁页重试）';
  }

  @override
  String backingUpFile(Object batchPrefix, Object fileName) {
    return '正在备份$batchPrefix：$fileName';
  }

  @override
  String backingUpArchive(Object batchPrefix) {
    return '正在备份$batchPrefix…';
  }

  @override
  String exportingFile(Object batchPrefix, Object fileName) {
    return '正在导出$batchPrefix：$fileName';
  }

  @override
  String exportingArchive(Object batchPrefix) {
    return '正在打包整合包$batchPrefix…';
  }

  @override
  String restoringFile(Object fileName) {
    return '正在恢复：$fileName';
  }

  @override
  String get restoringArchive => '正在恢复备份…';

  @override
  String get processingTask => '正在处理文件，请稍候…';

  @override
  String get largePackHint => '大型文件压缩打包耗时较长，请耐心等待，期间请勿关闭启动器';

  @override
  String get v102DownloadsTitle => '后台 Mod 下载管理、3 层原生栈与沉浸式双语翻译';

  @override
  String get v102DownloadsNotes =>
      '内置浏览器下载升级为后台队列（支持去重、取消、重试、自定义目录与已安装自动比对），Android 16+ 支持实时进度胶囊通知；下载管理重构为独立 3 层原生返回栈；简体中文界面新增 Nexus 网页沉浸式双语翻译。';

  @override
  String get v102GuideProgressTitle => '全新新手引导、大包实时进度条与配置编辑器升级';

  @override
  String get v102GuideProgressNotes =>
      '首次向导新增推荐兼容性补丁勾选页与 6 步跨页面聚光灯高亮引导（可在关于页重看）；批量备份、整合包导出与恢复备份均支持全局顶层实时进度条；配置编辑器支持字符串布尔开关与双语选项名，Mod 升级自动兜底保留手动中文汉化。';

  @override
  String get v102SmapiTitle => 'SMAPI 4.5.2.7 通用 PC→Android 重写管线与宿主加固';

  @override
  String get v102SmapiNotes =>
      '升级 SMAPI 内核至 4.5.2.7，新增通用 PC→Android IL 重写规则与全套桌面垫片并公开垫片类可见性，大幅提升原版 PC Mod 直装兼容率；同步优化补丁重写时机与存档归档竞态。';

  @override
  String get v102PluginsTitle => '光影移动优化、虚拟轮盘光标与全量兼容性补丁升级';

  @override
  String get v102PluginsNotes =>
      '正式上线光影模组移动优化（SDV-Radiance）与虚拟轮盘增强（含摇杆共存虚拟鼠标光标）；MobileModUiFix 新增表情轮盘长按自定义与 AT 工具全触控适配；公共库 Shared 与 9 项核心补丁同步加固。';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get invalidModUpdates => '模組更新檢查回應無效';

  @override
  String get invalidLaunchCheck => '啟動相容性檢查回應無效';

  @override
  String get patchNotConfirmed => '未收到相容性補丁的操作確認';

  @override
  String get toggleMods => '批次切換模組';

  @override
  String get deleteMods => '批次刪除模組';

  @override
  String get translationNotConfirmed => '套用中文化失敗，服務未確認操作是否成功';

  @override
  String get backupMods => '批次備份模組';

  @override
  String get missingBackupPath => '批次備份模組回應缺少有效的 backupPath';

  @override
  String get invalidModFolder => '模組目錄檢查回應無效';

  @override
  String get invalidConfig => '設定解析回應無效';

  @override
  String get missingConfigFields => '解析結果缺少欄位或正規化文字';

  @override
  String get aliasNotSaved => '儲存模組別名失敗';

  @override
  String get restoreBackup => '還原備份';

  @override
  String get invalidAiDiagnosis => 'AI 診斷傳回無效的結果';

  @override
  String get invalidUpdateResponse => '啟動器更新回應格式異常';

  @override
  String get invalidInstallerResponse => '系統安裝程式的回應格式有誤';

  @override
  String rpcNotConfirmed(Object action) {
    return '$action回應無效：服務未確認操作是否成功';
  }

  @override
  String rpcInvalidCount(Object action, Object field) {
    return '$action回應無效：$field 必須是非負整數';
  }

  @override
  String get missingLauncherStatus => '未收到啟動器狀態';

  @override
  String refreshFailed(Object error) {
    return '重新整理狀態失敗：$error';
  }

  @override
  String launcherSkipped(Object version) {
    return '已略過 v$version，隨時可到「關於」更新';
  }

  @override
  String launchFailed(Object error) {
    return '啟動失敗：$error';
  }

  @override
  String get legacyXnbModsUnsupported => '不支援舊版 XNB 模組';

  @override
  String get legacyXnbDetail =>
      '偵測到舊版 XNB 替換檔，已停止安裝。\n\n自《星露谷物語》1.4 起，Content Patcher（CP）內容包已取代直接修改遊戲 .xnb 檔案的做法。舊版 XNB 檔案無法在 SMAPI 模組資料夾中生效，也可能引發版本衝突或閃退。\n\n請改用包含 manifest.json 的 CP 模組。';

  @override
  String blockedFiles(Object count) {
    return '已攔截的檔案（$count）：';
  }

  @override
  String totalFiles(Object count) {
    return '…等共 $count 個檔案';
  }

  @override
  String get gotIt => '我知道了';

  @override
  String get translationPack => '中文化包';

  @override
  String appliedTranslationTo(Object targetName) {
    return '已為「$targetName」套用中文化';
  }

  @override
  String couldNotApplyTranslation(Object error) {
    return '套用中文化失敗：$error';
  }

  @override
  String get importedProfile => '匯入的方案';

  @override
  String missingProfileMods(Object profileName, int count) {
    return '方案「$profileName」缺少 $count 個模組';
  }

  @override
  String installMissingMods(Object matchedCount) {
    return '本機已安裝 $matchedCount 個，請安裝下列模組，或請好友選擇「連同模組一起分享」';
  }

  @override
  String missingModList(Object profileName, Object lines) {
    return '方案「$profileName」缺少的模組清單：\n$lines';
  }

  @override
  String get missingModsCopied => '已複製缺少的模組清單';

  @override
  String get copyList => '複製清單';

  @override
  String get ok => '知道了';

  @override
  String saveSettingsFailed(Object error) {
    return '儲存設定失敗：$error';
  }

  @override
  String get preparingToLaunch => '正在準備啟動遊戲...';

  @override
  String get modsMayCrashTheGame => '偵測到可能導致閃退的模組';

  @override
  String get cancel => '取消';

  @override
  String get launchAnyway => '仍要啟動';

  @override
  String get disableAndPlay => '停用並啟動';

  @override
  String get modFolderNoLongerExists => '該模組目錄已不存在';

  @override
  String couldNotOpenMod(Object error) {
    return '查看模組失敗：$error';
  }

  @override
  String get pressBackAgainToExit => '再按一次返回鍵即可離開';

  @override
  String get couldNotLoadGameStatus => '未能讀取啟動環境狀態';

  @override
  String get retryStatusHint => '請檢查儲存權限，或再試一次';

  @override
  String get retry => '再試一次';

  @override
  String get chooseAModToTranslate => '選擇要中文化的模組';

  @override
  String chooseTranslationTarget(Object sourceName, int fileCount) {
    return '「$sourceName」（$fileCount 個檔案），請點選目標模組';
  }

  @override
  String get installedModSearchHint => '搜尋已安裝的模組名稱或 ID…';

  @override
  String get noMatchingInstalledMods => '找不到符合條件的已安裝模組';

  @override
  String importingFile(Object batchPrefix, Object fileName) {
    return '正在匯入$batchPrefix：$fileName';
  }

  @override
  String importingArchive(Object batchPrefix) {
    return '正在匯入壓縮檔$batchPrefix';
  }

  @override
  String get processingArchive => '正在處理壓縮檔內容…';

  @override
  String get largeArchiveHint => '大型壓縮檔解壓耗時較長，請耐心等待，期間請勿關閉啟動器';

  @override
  String get navMods => '模組';

  @override
  String get saves => '存檔';

  @override
  String get play => '啟動';

  @override
  String get settings => '設定';

  @override
  String get game32BitTitle => '遊戲為 32 位元版本';

  @override
  String get missing64BitGamePackage => '缺少遊戲的 64 位元分割套件';

  @override
  String get missingGameAssets => '缺少遊戲的資源分割套件';

  @override
  String get deviceLacks64BitSupport => '此裝置不支援 64 位元';

  @override
  String get cannotReadGamePackage => '無法讀取遊戲安裝套件';

  @override
  String get unsupportedGameVersion => '目前遊戲版本不支援啟動';

  @override
  String game32BitDetail(Object verText) {
    return '版本$verText 為 32 位元（armeabi-v7a），請重新安裝完整的 64 位元（arm64-v8a）套件';
  }

  @override
  String gameMissingArmDetail(Object verText) {
    return '版本$verText 缺少 64 位元（arm64-v8a）分割套件，請使用分割套件安裝程式完整安裝 APKS 或 XAPK';
  }

  @override
  String gameMissingContentDetail(Object verText) {
    return '版本$verText 缺少遊戲資源套件（Content），請重新安裝完整的遊戲';
  }

  @override
  String get device32BitDetail => '啟動 SMAPI 需要 64 位元（arm64-v8a）Android 裝置';

  @override
  String gameUnreadableDetail(Object verText) {
    return '無法讀取版本$verText 的分割套件，請重新安裝遊戲再重新整理';
  }

  @override
  String gameVersionDetail(Object gameVersion, Object minVer) {
    return '偵測到版本 $gameVersion，請更新至 $minVer 及以上';
  }

  @override
  String game32BitBadge(Object gameVersion) {
    return 'v$gameVersion · 僅支援 32 位元';
  }

  @override
  String gameMissingArmBadge(Object gameVersion) {
    return 'v$gameVersion · 缺少 64 位元套件';
  }

  @override
  String gameMissingContentBadge(Object gameVersion) {
    return 'v$gameVersion · 缺資源分包';
  }

  @override
  String get game32BitDevice => '裝置不支援 64 位元';

  @override
  String gameUnreadableBadge(Object gameVersion) {
    return 'v$gameVersion · 無法讀取';
  }

  @override
  String gameUpdateBadge(Object gameVersion) {
    return 'v$gameVersion · 需更新';
  }

  @override
  String get morning => '上午';

  @override
  String get afternoon => '下午';

  @override
  String get evening => '晚上';

  @override
  String get lateNight => '凌晨';

  @override
  String invalidFieldNumber(Object key) {
    return '「$key」請輸入有效數字';
  }

  @override
  String get noEditableFields => '這份設定沒有可編輯的頂層欄位，請使用程式碼檢視';

  @override
  String get configurationCannotBeEmpty => '請輸入設定內容';

  @override
  String saveFailed(Object message) {
    return '儲存失敗：$message';
  }

  @override
  String get modSettingsSafeSave => '模組設定（儲存時自動防損壞）';

  @override
  String get codeView => '程式碼檢視';

  @override
  String get formView => '一般檢視';

  @override
  String get enterAValidNumber => '請輸入有效數字';

  @override
  String get working => '處理中...';

  @override
  String get saveConfig => '儲存設定';

  @override
  String get manageMods => '模組管理';

  @override
  String get switchModProfile => '切換模組方案';

  @override
  String get importModArchives => '匯入模組壓縮檔';

  @override
  String get justNow => '剛剛';

  @override
  String minutesAgo(Object inMinutes) {
    return '$inMinutes 分鐘前';
  }

  @override
  String hoursAgo(Object inHours) {
    return '$inHours 小時前';
  }

  @override
  String monthDay(Object month, Object day) {
    return '$month月$day日';
  }

  @override
  String modUpdateCount(int count) {
    return '發現 $count 個模組有新版本';
  }

  @override
  String lastChecked(Object lastChecked) {
    return '上次檢查 $lastChecked';
  }

  @override
  String get ignore => '忽略';

  @override
  String get website => '官網';

  @override
  String newModVersion(Object latestVersion, Object source) {
    return '發現新版 v$latestVersion · $source';
  }

  @override
  String modVersionAvailable(Object latestVersion, Object source) {
    return '新版 v$latestVersion 可用 · $source';
  }

  @override
  String get download => '前往下載';

  @override
  String untestedUpdateWarning(Object maxVersion) {
    return '新版本尚未測試，建議先備份再更新（已測試至 v$maxVersion）';
  }

  @override
  String get editModAlias => '修改模組別名';

  @override
  String originalName(Object originalName) {
    return '原名稱：$originalName';
  }

  @override
  String get customAlias => '自訂別名';

  @override
  String get leaveBlankToReset => '如：自動化、美化家具（留空還原預設）';

  @override
  String get restoreDefault => '還原預設';

  @override
  String get save => '儲存';

  @override
  String get contentPack => '內容包';

  @override
  String frameworkPack(Object tag) {
    return '$tag 內容包';
  }

  @override
  String get modUpdateAlerts => '忽略模組更新提醒';

  @override
  String get skipTheseUpdates => '忽略這次更新';

  @override
  String skipVersionCount(int count) {
    return '跳過目前 $count 個模組的最新版本，有新版再提醒';
  }

  @override
  String get muteTheseMods => '永不提醒這些模組';

  @override
  String muteModsDetail(int count) {
    return '僅套用至這 $count 個模組，新安裝或重新安裝的模組仍會收到提醒';
  }

  @override
  String get muteModUpdates => '忽略此模組更新';

  @override
  String get skipThisVersion => '這次不更新';

  @override
  String skipVersionDetail(Object latestVersion) {
    return '跳過 v$latestVersion，有新版再提醒';
  }

  @override
  String get muteUpdates => '忽略更新';

  @override
  String get stopUpdateAlertsForThisMod => '以後不再提醒此模組更新';

  @override
  String couldNotSaveAlerts(Object error) {
    return '儲存更新提醒失敗：$error';
  }

  @override
  String couldNotOpenDownloadPage(Object error) {
    return '開啟下載頁失敗：$error';
  }

  @override
  String get modNoLongerListed => '該模組已不在目前清單中';

  @override
  String get cannotLocateModTryAgain => '暫時無法定位該模組，請再試一次';

  @override
  String get selectionAlreadyEnabled => '所選模組均已啟用';

  @override
  String get selectionAlreadyDisabled => '所選模組均已停用';

  @override
  String modsEnabled(int changed) {
    return '已批次啟用 $changed 個模組';
  }

  @override
  String modsDisabled(int changed) {
    return '已批次停用 $changed 個模組';
  }

  @override
  String batchActionFailed(Object error) {
    return '批次操作失敗：$error';
  }

  @override
  String modsBackedUp(int count) {
    return '已備份 $count 個模組，可在「設定 → 備份管理」還原或分享';
  }

  @override
  String batchBackupFailed(Object error) {
    return '批次備份失敗：$error';
  }

  @override
  String get confirmDeleteMods => '確認刪除模組';

  @override
  String deleteModsDetail(int count) {
    return '將永久刪除已選中的 $count 個模組，刪除後無法還原。';
  }

  @override
  String deleteCount(Object count) {
    return '刪除 ($count)';
  }

  @override
  String modsDeleted(int deleted) {
    return '已刪除 $deleted 個模組';
  }

  @override
  String batchDeletionFailed(Object error) {
    return '批次刪除失敗：$error';
  }

  @override
  String actionFailed(Object error) {
    return '操作失敗：$error';
  }

  @override
  String dependencyEnabled(Object uniqueId) {
    return '已開啟所需相依模組：$uniqueId';
  }

  @override
  String dependencyMissing(Object uniqueId) {
    return '未找到所需相依模組：$uniqueId';
  }

  @override
  String couldNotEnable(Object error) {
    return '開啟失敗：$error';
  }

  @override
  String get defaultNameRestored => '已還原預設名稱';

  @override
  String aliasSetTo(Object saved) {
    return '已將別名設為「$saved」';
  }

  @override
  String couldNotSaveAlias(Object error) {
    return '儲存別名失敗：$error';
  }

  @override
  String get backupComplete => '備份完成，可在「設定 → 備份管理」查看';

  @override
  String backupFailed(Object error) {
    return '備份失敗：$error';
  }

  @override
  String deleteModDetail(Object displayName) {
    return '將永久刪除「$displayName」，刪除後無法還原。';
  }

  @override
  String get delete => '刪除';

  @override
  String modDeleted(Object displayName) {
    return '已刪除 $displayName';
  }

  @override
  String couldNotDelete(Object error) {
    return '刪除失敗：$error';
  }

  @override
  String savedSettingsFor(Object name) {
    return '已儲存 $name 設定';
  }

  @override
  String couldNotLoadSettings(Object error) {
    return '讀取設定失敗：$error';
  }

  @override
  String get recent => '最近';

  @override
  String get name => '名稱';

  @override
  String get issues => '異常';

  @override
  String get update => '更新';

  @override
  String get sort => '排序';

  @override
  String get defaultOrder => '預設順序';

  @override
  String get sortDefaultHint => '損壞的模組排在最前面，其次為已啟用的模組';

  @override
  String get updatesFirst => '有更新優先';

  @override
  String get sortUpdatesHint => '有新版本的模組排在前面';

  @override
  String get recentlyInstalled => '最近安裝';

  @override
  String get sortRecentHint => '最新匯入或剛更新的模組排在最前';

  @override
  String get sortByName => '按名稱排序';

  @override
  String get sortNameHint => '按模組名稱 A–Z 字母順序排列';

  @override
  String get issuesFirst => '異常優先';

  @override
  String get sortIssuesHint => '優先顯示不相容、損壞、缺少相依模組或重複安裝的模組';

  @override
  String get sortMods => '模組排序方式';

  @override
  String get noModsInstalled => '還沒有安裝模組';

  @override
  String get noMatchingMods => '找不到符合條件的模組';

  @override
  String get modImportHint =>
      '點選右上角 + 號可單選或多選批次匯入壓縮檔（支援 .zip / .7z / .rar），系統會自動辨識類型並檢查相依模組。';

  @override
  String get noModsHint => '請嘗試清空搜尋內容或切換篩選條件。';

  @override
  String get exitSelection => '結束多選';

  @override
  String selectedCount(Object count) {
    return '已選 $count 項';
  }

  @override
  String get clearAll => '取消全選';

  @override
  String get selectAll => '全選';

  @override
  String get temporaryChanges => '臨時調整';

  @override
  String get defaultProfile => '預設方案';

  @override
  String couldNotOpenPicker(Object error) {
    return '開啟選擇工具失敗：$error';
  }

  @override
  String get modSearchHint => '搜尋模組、別名、作者';

  @override
  String get filters => '篩選條件';

  @override
  String allCount(Object all) {
    return '全部 $all';
  }

  @override
  String updateCount(Object updatable) {
    return '可更新 $updatable';
  }

  @override
  String enabledCount(Object enabled) {
    return '已開 $enabled';
  }

  @override
  String disabledCount(Object disabled) {
    return '已關 $disabled';
  }

  @override
  String issuesCount(Object issues) {
    return '異常 $issues';
  }

  @override
  String configurableCount(Object configurableCount) {
    return '可調整設定 $configurableCount';
  }

  @override
  String packCount(Object contentPackCount) {
    return '內容包 $contentPackCount';
  }

  @override
  String get reset => '重設';

  @override
  String incompatibleCount(Object count) {
    return '$count 個不相容模組';
  }

  @override
  String requiringCompatibilityPatches(Object count) {
    return '$count 個模組需要相容性補丁';
  }

  @override
  String requiringNewerSmapi(Object count) {
    return '$count 個模組需更新 SMAPI';
  }

  @override
  String needingReview(Object count) {
    return '$count 個模組需留意';
  }

  @override
  String compatSummary(Object summary) {
    return '發現 $summary';
  }

  @override
  String get showAll => '顯示全部';

  @override
  String get compatibilityOnly => '只看相容問題';

  @override
  String get crashRisk => '高風險';

  @override
  String get incompatible => '不相容';

  @override
  String get untested => '新版未實測';

  @override
  String get caution => '注意';

  @override
  String get updateSmapi => '需更新 SMAPI';

  @override
  String get patchOff => '補丁未啟用';

  @override
  String get missingPatch => '缺補丁';

  @override
  String get testedAndCompatible => '已實測相容';

  @override
  String get newVersionNotYetTested => '新版本尚未測試';

  @override
  String get mobileCompatibility => '行動版相容性';

  @override
  String requiredSmapiVersion(Object minSmapiVersion) {
    return '需要 SMAPI 核心 ≥ $minSmapiVersion，請前往 SMAPI 頁一鍵更新。';
  }

  @override
  String rollbackHint(Object maxVersion) {
    return '目前的版本比已測試的版本（v$maxVersion）新，若更新後發生問題，建議先改回舊版。';
  }

  @override
  String disabled(Object name) {
    return '已停用「$name」';
  }

  @override
  String get disableMod => '停用此模組';

  @override
  String patchApplied(Object action, Object name) {
    return '已$action相容性補丁「$name」';
  }

  @override
  String patchAction(Object action, Object name) {
    return '一鍵$action：$name';
  }

  @override
  String get applyingCompatibilityChanges => '正在套用相容性設定';

  @override
  String get enable => '啟用';

  @override
  String get disable => '停用';

  @override
  String get backUp => '備份';

  @override
  String get broken => '損壞';

  @override
  String get duplicate => '重複';

  @override
  String get dependencyRequired => '缺相依模組';

  @override
  String skippedV(Object version) {
    return '已跳過 v$version 更新';
  }

  @override
  String get updateAlertsMuted => '已忽略此模組更新';

  @override
  String get resumeAlerts => '還原提醒';

  @override
  String get originalNameLabel => '原名稱';

  @override
  String get modId => '模組編號';

  @override
  String copiedNexusId(Object nexusId) {
    return '已複製 Nexus 編號：$nexusId';
  }

  @override
  String get nexusId => 'Nexus 編號';

  @override
  String cause(Object brokenReason) {
    return '問題原因：$brokenReason';
  }

  @override
  String missingDependencies(Object dependencies) {
    return '缺少相依模組：$dependencies';
  }

  @override
  String enableDependency(Object dep) {
    return '一鍵啟用 $dep';
  }

  @override
  String get alias => '別名';

  @override
  String get configure => '編輯設定';

  @override
  String importOverlayTitle(String name) {
    return '匯入資源到「$name」';
  }

  @override
  String get importOverlayHint =>
      '支援圖片漢化包、高畫質頭像或覆蓋檔案（.zip / .7z / .rar / .png / .json），同名檔案將自動覆蓋並在升級此模組時保留。';

  @override
  String get importOverlayTargetDir => '解壓目標目錄';

  @override
  String get importOverlayModRoot => '模組根目錄（自動依封包內路徑覆蓋）';

  @override
  String get importOverlayPickFiles => '選擇檔案並覆蓋匯入';

  @override
  String get launcherTagline => '星露谷物語 Android 模組啟動器';

  @override
  String get modsAndProfiles => '模組與方案管理';

  @override
  String get onboardingModsDetail => '直接匯入壓縮檔，透過圖形介面編輯設定，並使用方案快速切換模組組合';

  @override
  String get smapiAndCompatibilityPatches => 'SMAPI 與相容性補丁';

  @override
  String get onboardingSmapiDetail => '管理版本與下載來源、安裝 Android 相容性補丁，並分析錯誤記錄';

  @override
  String get savesAndBackups => '存檔與備份管理';

  @override
  String get onboardingSavesDetail => '隨時備份或還原模組與存檔，也能匯出分享或移轉到其他裝置';

  @override
  String get privacyAndUsage => '隱私權與使用說明';

  @override
  String get privacyIntro => '開始使用前，先了解一下你的資料如何儲存';

  @override
  String get filesTheLauncherReads => '應用程式會讀取哪些本機檔案';

  @override
  String get privacyMods => '已安裝的模組資訊、設定檔與啟用狀態';

  @override
  String get privacySaves => '本機存檔資訊（農場名、季節日期與金幣）及備份檔案';

  @override
  String get privacyLogs => '遊戲執行記錄與上次閃退的原因，方便排查模組錯誤';

  @override
  String get privacyPreferences => '佈景主題、顯示模式與效能等偏好設定';

  @override
  String get whatWeNeverCollect => '我們絕不收集的內容';

  @override
  String get privacyIdentity => '個人身分資訊、帳號密碼或聯絡方式';

  @override
  String get privacyDevice => '裝置識別碼、位置資訊、使用統計或廣告資料';

  @override
  String get storageAndNetworkAccess => '安全與連線說明';

  @override
  String get privacyStorage =>
      '模組、存檔、偏好設定與你填寫的 AI 金鑰皆儲存在本機私有空間，不會自動上傳至伺服器；僅在你主動使用 AI 排錯或遠端連線時才傳送必要資料';

  @override
  String get networkUsage =>
      '日常遊玩與本機管理皆可離線進行；啟動時會靜默檢查版本更新，其餘僅在下載 SMAPI 與補丁、線路測速、檢查模組更新，或你主動使用 AI 排錯與遠端連線時連線';

  @override
  String get gameRequirements => '遊戲本體說明';

  @override
  String get gameFilesNotice => '本啟動器僅用於載入和管理模組，不包含任何遊戲本體檔案';

  @override
  String get installGameNotice => '開始遊玩前，請確保手機已安裝受支援版本的《星露谷物語》';

  @override
  String get acceptTerms => '我已閱讀並同意以上隱私權與使用說明';

  @override
  String get close => '關閉';

  @override
  String get declineAndExit => '不同意並離開';

  @override
  String get agreeAndContinue => '同意並繼續';

  @override
  String get setupAndAppearance => '環境檢查與外觀';

  @override
  String get checkAgain => '重新檢查';

  @override
  String get deviceCheckResults => '以下是這部裝置的執行環境檢查結果：';

  @override
  String get stardewValley => '《星露谷物語》本體';

  @override
  String get checkingForTheGame => '正在偵測遊戲本體...';

  @override
  String readyV(Object gameVersion) {
    return '已就緒 · v$gameVersion';
  }

  @override
  String get latest => '最新';

  @override
  String get onboardingGameMissing => '暫未偵測到遊戲本體，可先跳過稍後再裝';

  @override
  String get checkingSetup => '正在偵測執行環境...';

  @override
  String get onboardingSmapiMissing => '尚未安裝 SMAPI，稍後可線上下載或匯入 ZIP 檔';

  @override
  String smapiCheck(Object version, Object patches) {
    return '$version · $patches';
  }

  @override
  String get localDataFolder => '本機資料目錄';

  @override
  String get dataFolderReady => '已就緒 · 模組與存檔獨立存放，互不干擾';

  @override
  String get displayModeHint => '顯示模式（可隨時到設定變更）';

  @override
  String get systemDefault => '跟隨系統';

  @override
  String get light => '淺色';

  @override
  String get dark => '深色';

  @override
  String get back => '上一步';

  @override
  String get getStarted => '開始使用';

  @override
  String get next => '下一步';

  @override
  String get summer => '夏季';

  @override
  String get fall => '秋季';

  @override
  String get winter => '冬季';

  @override
  String get spring => '春季';

  @override
  String get saveBackedUp => '存檔已備份，可在「設定 → 備份管理」查看';

  @override
  String couldNotShare(Object error) {
    return '匯出分享失敗：$error';
  }

  @override
  String chooseSaveProfile(Object farm) {
    return '為「$farm」選擇模組方案';
  }

  @override
  String get saveProfileHint => '進入遊戲時會自動隱藏其他方案的存檔，避免誤選。';

  @override
  String get playVanilla => '關閉全部模組，玩原版遊戲';

  @override
  String enableAllMods(Object count) {
    return '啟用全部 $count 個模組';
  }

  @override
  String enableMods(int count) {
    return '啟用 $count 個模組';
  }

  @override
  String profileSelected(Object name) {
    return '已設為「$name」';
  }

  @override
  String couldNotApplySetting(Object error) {
    return '設定失敗：$error';
  }

  @override
  String get clearQuickSave => '清除當日即時存檔';

  @override
  String clearQuickSaveDetail(Object farm) {
    return '僅清除「$farm」的日間即時存檔，不會影響當天早晨的主存檔進度。';
  }

  @override
  String get clearNow => '確認清除';

  @override
  String get quickSaveCleared => '已清除該存檔的即時存檔';

  @override
  String couldNotClear(Object error) {
    return '清除失敗：$error';
  }

  @override
  String get restoreMorningBackup => '還原清晨備份';

  @override
  String restoreMorningDetail(Object farm) {
    return '要將「$farm」還原至當天早上 6:00 的自動備份嗎？這可用來救回損壞的進度。';
  }

  @override
  String get restoreNow => '立即還原';

  @override
  String get morningBackupRestored => '已還原清晨備份';

  @override
  String restoreFailed(Object error) {
    return '還原失敗：$error';
  }

  @override
  String get deleteSave => '確認刪除存檔';

  @override
  String deleteSaveDetail(Object farm) {
    return '將永久刪除 $farm，建議先備份。';
  }

  @override
  String get deleteForever => '永久刪除';

  @override
  String get saveDeleted => '已刪除存檔';

  @override
  String get noSavesYet => '還沒有遊戲存檔';

  @override
  String get saveImportHint => '啟動遊戲建立新農場，或點選右上角 + 號匯入存檔壓縮檔（不會覆蓋現有進度）。';

  @override
  String get manageSaves => '存檔管理';

  @override
  String localSaveCount(int count) {
    return '共 $count 個本機存檔';
  }

  @override
  String get importSaveArchive => '匯入存檔壓縮檔';

  @override
  String importFailed(Object error) {
    return '匯入失敗：$error';
  }

  @override
  String farmName(Object farmName) {
    return '$farmName農場';
  }

  @override
  String farmDate(Object year, Object label, Object day) {
    return '第$year年 $label$day日';
  }

  @override
  String get quickSave => '即時存檔';

  @override
  String get folder => '資料夾名';

  @override
  String get size => '佔用空間';

  @override
  String get lastUpdated => '最近更新';

  @override
  String get modProfile => '使用的模組方案';

  @override
  String get defaultAllMods => '預設方案（全部模組）';

  @override
  String get changeProfile => '換方案';

  @override
  String quickSaveTime(Object formattedTime) {
    return '日間即時存檔 · $formattedTime';
  }

  @override
  String quickSaveStats(Object location, Object energy, Object health) {
    return '$location · 體力 $energy · 生命 $health';
  }

  @override
  String get clear => '清除';

  @override
  String get morningBackup => '清晨自動備份';

  @override
  String morningProgress(Object morningBackupTime) {
    return '$morningBackupTime · 早晨 6:00 進度';
  }

  @override
  String get automaticBackupFrom6Am => '當天早晨 6:00 自動保留的安全進度';

  @override
  String get restore => '還原';

  @override
  String get exportAndShare => '匯出分享';

  @override
  String get backUpLocally => '本機備份';

  @override
  String get placeKeysInTheEmptyArea => '空白處為可自由擺放按鍵的遊戲畫面';

  @override
  String get onScreenKeysOff => '螢幕按鍵已關閉';

  @override
  String get inventory => '物品欄';

  @override
  String get timeDateGold => '時間 · 日期 · 金幣';

  @override
  String get hudTimeExample => '星期二 2日   上午 6:40';

  @override
  String get timeDate => '時間 · 日期';

  @override
  String get quests => '任務';

  @override
  String get menu => '選單';

  @override
  String get energy => '體力條';

  @override
  String get key => '按鍵';

  @override
  String get addCustomKey => '新增自訂按鍵';

  @override
  String editKey(Object label) {
    return '編輯按鍵「$label」';
  }

  @override
  String get label => '顯示文字';

  @override
  String get keyLabelHint => '如：作弊、查物、背包';

  @override
  String get keyBinding => '對應按鍵';

  @override
  String get bindingHint => '如：P 或 LeftShift+R';

  @override
  String get shortcutHint => '用 + 連接組合鍵，或點選下方的常用鍵';

  @override
  String get yEmote => 'Y (表情)';

  @override
  String get emote => '表情';

  @override
  String get smapiCommand => 'SMAPI 命令';

  @override
  String get command => '命令';

  @override
  String get behavior => '觸發方式';

  @override
  String get tap => '輕觸';

  @override
  String get hold => '按住不放';

  @override
  String get toggle => '點選鎖定';

  @override
  String get keySize => '按鍵大小';

  @override
  String get keyColor => '按鍵顏色';

  @override
  String get showKey => '顯示此按鍵';

  @override
  String get hideWhenLinkedModIsMissing => '沒裝對應模組時自動隱藏';

  @override
  String linkedMod(Object modId) {
    return '關聯模組：$modId';
  }

  @override
  String couldNotSavePositions(Object error) {
    return '儲存按鍵位置失敗：$error';
  }

  @override
  String couldNotSaveKeys(Object error) {
    return '儲存按鍵設定失敗：$error';
  }

  @override
  String get noEditableProfile => '目前沒有可編輯的方案';

  @override
  String get keyAddedDragToMoveIt => '已新增按鍵，拖曳即可調整位置';

  @override
  String get activeProfile => '目前方案';

  @override
  String get dragToMoveTapToEdit => '拖曳調整位置 · 輕觸編輯按鍵';

  @override
  String get addKey => '新增按鍵';

  @override
  String get done => '完成';

  @override
  String couldNotLoadKeys(Object error) {
    return '讀取按鍵設定失敗：$error';
  }

  @override
  String couldNotSavePreset(Object error) {
    return '儲存預設失敗：$error';
  }

  @override
  String get layoutCodeCopied => '已複製按鍵分享碼，發給好友即可匯入';

  @override
  String couldNotCreateCode(Object error) {
    return '產生分享碼失敗：$error';
  }

  @override
  String get importKeyLayout => '匯入按鍵分享碼';

  @override
  String get shareCode => '分享碼';

  @override
  String layoutCodeHint(Object shareCodePrefix) {
    return '貼上好友分享的按鍵代碼（以 $shareCodePrefix 開頭）';
  }

  @override
  String get importCodeAction => '匯入';

  @override
  String layoutImported(Object name) {
    return '已匯入並切換至「$name」';
  }

  @override
  String get invalidLayoutCode => '分享碼無效，請檢查是否複製完整';

  @override
  String get newKeyLayout => '新增按鍵方案';

  @override
  String get profileName => '方案名稱';

  @override
  String get layoutNameHint => '例如：我的日常鍵位';

  @override
  String get create => '建立';

  @override
  String created(Object name) {
    return '已建立方案「$name」';
  }

  @override
  String couldNotCreateProfile(Object error) {
    return '建立失敗：$error';
  }

  @override
  String get protectedProfile => '目前預設方案受保護，不能刪除';

  @override
  String get deleteActiveProfile => '刪除目前方案';

  @override
  String confirmDeleteProfile(Object name) {
    return '確定刪除方案「$name」嗎？';
  }

  @override
  String get profileDeleted => '已刪除方案';

  @override
  String get keyFallback => '鍵';

  @override
  String removedFromThisProfile(Object name) {
    return '已從目前方案移除「$name」';
  }

  @override
  String shortcutAdded(Object name) {
    return '已新增「$name」，可進入橫向模式微調位置';
  }

  @override
  String removedAllDetectedKeysFor(Object modName) {
    return '已從目前方案移除「$modName」的全部掃描快捷鍵';
  }

  @override
  String addedKeyFor(Object modName, int count) {
    return '已為「$modName」新增 $count 個快捷鍵';
  }

  @override
  String get onScreenKeys => '螢幕按鍵';

  @override
  String get importCode => '匯入分享碼';

  @override
  String get copyCode => '複製分享碼';

  @override
  String get keyPositions => '按鍵位置';

  @override
  String get landscape => '橫向模式調整';

  @override
  String get landscapeEditorHint => '點選進入橫向模式，精確調整位置';

  @override
  String get keyAutoSaveHint => '修改會自動儲存，回到遊戲立即生效，不用重新啟動';

  @override
  String get keyLayouts => '按鍵方案';

  @override
  String get createNew => '新增';

  @override
  String get modShortcuts => '模組快捷鍵掃描';

  @override
  String get rescannedModShortcuts => '已重新掃描模組快捷鍵';

  @override
  String get scanAgain => '重新掃描';

  @override
  String get noShortcutsHint =>
      '找不到模組快捷鍵。請先啟動一次遊戲，讓模組建立設定檔。若已安裝 GMCM，系統也會同步中文名稱與按鍵設定。';

  @override
  String shortcutCount(int count) {
    return '已從 GMCM 與模組設定掃描出 $count 個快捷鍵，點選可加入或移除';
  }

  @override
  String get config => '設定';

  @override
  String get removeAll => '全部移除';

  @override
  String get addAll => '全部新增';

  @override
  String get removeFromThisLayout => '點選從目前方案移除';

  @override
  String get addToThisLayout => '點選加入目前方案';

  @override
  String get enableOnScreenKeys => '開啟螢幕按鍵';

  @override
  String get onScreenKeysHint => '在遊戲畫面上顯示快捷按鍵，方便開啟模組選單';

  @override
  String get keyOpacity => '按鍵透明度';

  @override
  String get overallKeySize => '整體按鍵大小';

  @override
  String get keyShape => '按鍵形狀';

  @override
  String get rounded => '圓角方塊';

  @override
  String get circle => '圓形';

  @override
  String get allowDraggingInGame => '允許在遊戲中長按並拖曳按鍵';

  @override
  String get dragKeysHint => '遊玩時長按按鍵即可直接調整位置並自動儲存';

  @override
  String get collapseAtLaunch => '進遊戲預設隱藏';

  @override
  String get collapseOnLaunchHint => '只顯示小鍵盤圖示，點選後再展開所有按鍵';

  @override
  String get collapseAfterUse => '按下快捷鍵後自動收起';

  @override
  String get collapseAfterUseHint => '放開快捷鍵後，只顯示小鍵盤圖示';

  @override
  String get hideInInventoryAndOptions => '開啟背包和選項時自動隱藏';

  @override
  String get hideInMenusHint => '避免按鍵擋住遊戲原本的選單按鈕';

  @override
  String get hideDuringCutscenes => '播放劇情時自動隱藏';

  @override
  String get hideOnTitleScreen => '標題介面自動隱藏';

  @override
  String get appearance => '外觀與佈景主題';

  @override
  String get displayMode => '顯示模式';

  @override
  String get colorTheme => '佈景配色';

  @override
  String get azureBay => '蔚藍海灣';

  @override
  String get bayThemeHint => '預設推薦 · 清透舒爽的海藍色佈景主題';

  @override
  String get lavaSunset => '熔巖晚霞';

  @override
  String get lavaThemeHint => '溫暖明快的落日橙紅佈景主題';

  @override
  String get wallpaperColors => '跟隨桌布配色';

  @override
  String get forestMist => '林間晨霧';

  @override
  String get wallpaperThemeHint => '自動提取手機桌布顏色，與系統融為一體';

  @override
  String get forestThemeHint => '柔和清新的林間暖灰綠';

  @override
  String restoreBackupDetail(Object name, Object type) {
    return '將把「$name」（$type）還原到目前清單中，是否繼續？';
  }

  @override
  String restoredItem(int n) {
    return '已還原 $n 項內容';
  }

  @override
  String couldNotShareBackup(Object error) {
    return '分享失敗：$error';
  }

  @override
  String get deleteBackup => '刪除備份';

  @override
  String deleteBackupDetail(Object name, Object size) {
    return '將永久刪除備份「$name」($size)，刪除後無法還原。';
  }

  @override
  String deletedBackup(Object name) {
    return '已刪除備份 $name';
  }

  @override
  String get backups => '備份管理';

  @override
  String get reloadBackups => '重新讀取備份';

  @override
  String saveBackups(Object saveCount) {
    return '存檔 ($saveCount)';
  }

  @override
  String modBackups(Object modCount) {
    return '模組 ($modCount)';
  }

  @override
  String get noBackupsYet => '還沒有備份記錄';

  @override
  String get noBackupsHint => '在「模組管理」或「存檔管理」備份後，就能在這裡還原檔案。';

  @override
  String get mods => '模組';

  @override
  String get share => '分享';

  @override
  String get automaticRecommended => '自動選擇（建議）';

  @override
  String get mirrorAutoHint => '優先使用 CNB，失敗時自動改用 R2 或 GitHub';

  @override
  String get chinaCnb => '中國大陸直連（CNB）';

  @override
  String get mirrorCnbHint => '中國大陸伺服器，延遲最低、下載極快';

  @override
  String get fastMirrorR2 => '官方加速 (R2)';

  @override
  String get mirrorR2Hint => '使用自有網域的 Cloudflare R2，連線穩定';

  @override
  String get github => 'GitHub 官方';

  @override
  String get mirrorGithubHint => '官方原始儲存庫，適合海外或代理環境';

  @override
  String speedTestFailed(Object error) {
    return '測速失敗：$error';
  }

  @override
  String get downloadSources => '下載來源與測速';

  @override
  String get testing => '測速中';

  @override
  String get testSpeed => '一鍵測速';

  @override
  String get timedOut => '超時';

  @override
  String get cacheCleared => '已清除暫存檔與舊版編譯快取，下次啟動遊戲時會自動重建';

  @override
  String cleanupFailed(Object error) {
    return '清理失敗：$error';
  }

  @override
  String get repairGameFiles => '修復遊戲檔案';

  @override
  String get repairGameDetail => '將重新準備遊戲核心執行檔案與畫面音效，不會刪除你的模組和存檔。';

  @override
  String get rebuild => '重新準備';

  @override
  String get gameFilesReset => '已重設完成，下次啟動遊戲會自動重新準備檔案';

  @override
  String get storageAndCleanup => '儲存與清理';

  @override
  String get appStorage => '應用程式空間佔用';

  @override
  String get gameFiles => '遊戲執行檔案';

  @override
  String get graphicsAndAudio => '遊戲畫面與音效';

  @override
  String get installedMods => '已裝模組';

  @override
  String get compatibilityPatches => '相容性補丁';

  @override
  String get gameSaves => '遊戲存檔';

  @override
  String get backupFiles => '備份檔案';

  @override
  String get temporaryCache => '臨時快取';

  @override
  String get location => '存放位置';

  @override
  String get clearCache => '清理快取';

  @override
  String get upToDate => '目前已是最新版本';

  @override
  String upToDateVersion(Object ver) {
    return '目前已是最新版本 (v$ver)';
  }

  @override
  String updateCheckFailed(Object error) {
    return '檢查更新失敗：$error';
  }

  @override
  String namedReportReady(Object fileName) {
    return '已產生診斷報告 $fileName，請選擇分享目標';
  }

  @override
  String get reportReady => '已產生診斷報告，請選擇分享目標';

  @override
  String couldNotExportReport(Object error) {
    return '匯出診斷報告失敗：$error';
  }

  @override
  String couldNotOpen(Object label, Object error) {
    return '開啟$label失敗：$error';
  }

  @override
  String copied(Object label) {
    return '已複製$label';
  }

  @override
  String copyFailed(Object error) {
    return '複製失敗：$error';
  }

  @override
  String get about => '關於';

  @override
  String launcherVersion(Object launcherVer) {
    return '星露谷物語 Android 模組啟動器 · v$launcherVer';
  }

  @override
  String get appVersion => '應用程式版本';

  @override
  String get smapiVersion => 'SMAPI 版本';

  @override
  String get installed => '已安裝';

  @override
  String get notInstalled => '未安裝';

  @override
  String get supportedGame => '支援遊戲';

  @override
  String supportedVersion(Object minSupportedGameVersion) {
    return '《星露谷物語》$minSupportedGameVersion+';
  }

  @override
  String get gameTitle => '《星露谷物語》';

  @override
  String updateToV(Object version) {
    return '更新 v$version';
  }

  @override
  String get checking => '檢查中...';

  @override
  String get checkForUpdates => '檢查更新';

  @override
  String get releaseNotes => '版本記錄';

  @override
  String get developerAndCommunity => '作者與交流';

  @override
  String author(Object authorName) {
    return '作者：$authorName';
  }

  @override
  String get authorRole => 'ReSDW Launcher 設計與開發維護';

  @override
  String get qqBetaGroup => 'QQ 交流群';

  @override
  String get betaGroupHint => '點擊加入群組 · 交流玩法與問題回報';

  @override
  String get qqGroupLink => 'QQ 群連結';

  @override
  String get copyInviteLink => '複製加入群組連結';

  @override
  String get githubHint => '開源專案儲存庫 · GPLv3 授權';

  @override
  String get githubProfile => 'GitHub 儲存庫';

  @override
  String get feedbackAndDiagnostics => '問題回報與診斷';

  @override
  String get diagnosticsHint =>
      '遇到閃退、模組異常或無法啟動時，可一鍵打包移除敏感資訊的啟動器記錄、當機報告、SMAPI 記錄與環境摘要，方便在交流群或 GitHub Issues 回報。';

  @override
  String get preparingReport => '正在打包診斷資訊...';

  @override
  String get exportDiagnosticReport => '一鍵匯出診斷報告';

  @override
  String get credits => '鳴謝';

  @override
  String get creditsDetail =>
      '• Pathoschild、SMAPI 與 Android 移植社群\n• SMAPI-Android 與相容性補丁\n• Flutter、.NET 與 Rust 開源社群';

  @override
  String get manageSaveAndModBackups => '管理存檔與模組備份';

  @override
  String get backupsEmptySubtitle => '尚無備份 · 管理存檔與模組備份';

  @override
  String backupCount(int backupCount) {
    return '共 $backupCount 份備份 · 還原或刪除';
  }

  @override
  String mirrorSubtitle(Object mirrorName) {
    return '$mirrorName · 來源測速與切換';
  }

  @override
  String get aiLogAnalysis => 'AI 記錄分析';

  @override
  String get setUpYourApiAndModel => '設定 API 介面與模型參數';

  @override
  String get storageSubtitle => '空間佔用、快取清理與檔案修復';

  @override
  String launcherUpdateHint(Object version) {
    return '新版本 v$version · 點選更新';
  }

  @override
  String aboutSubtitle(Object version) {
    return '$version檢查更新與版本記錄';
  }

  @override
  String get settingsSubtitle => '介面外觀、備份管理、下載來源與空間清理';

  @override
  String get readingSmapiLog => '正在讀取 SMAPI 記錄...';

  @override
  String couldNotReadLog(Object error) {
    return '讀取記錄失敗：$error';
  }

  @override
  String modDisabledRestart(Object modName) {
    return '已停用「$modName」，重新啟動遊戲生效';
  }

  @override
  String couldNotDisable(Object error) {
    return '停用失敗：$error';
  }

  @override
  String errorCopiedAndOpened(Object label) {
    return '已複製錯誤內容並開啟 $label，直接貼上傳送即可';
  }

  @override
  String errorCopied(Object label) {
    return '已複製錯誤內容，開啟 $label 後直接貼上傳送即可';
  }

  @override
  String failedToOpen(Object label, Object error) {
    return '開啟 $label 失敗：$error';
  }

  @override
  String get aiKeyRequired => '請先到「設定 → AI 記錄分析」設定 API 金鑰';

  @override
  String get analysisSaved => '已儲存分析結果，記錄更新後即可再次分析';

  @override
  String get loadedSavedAiAnalysis => '已載入先前的 AI 分析結果';

  @override
  String aiAnalysisTime(Object seconds) {
    return 'AI 診斷完成（$seconds 秒）';
  }

  @override
  String aiAnalysisFailed(Object error) {
    return 'AI 診斷失敗：$error';
  }

  @override
  String get logCopied => '已複製執行記錄';

  @override
  String get lineCopied => '已複製這一行';

  @override
  String get readingLastSession => '正在讀取最近一次執行記錄...';

  @override
  String logCounts(Object errorCount, Object warnCount) {
    return '發現 $errorCount 個錯誤、$warnCount 個警告';
  }

  @override
  String get noModErrorsLastSession => '上次玩遊戲沒有發現模組錯誤';

  @override
  String get noRecentLog => '尚無最近的執行記錄';

  @override
  String logLineCount(int totalLines) {
    return '共 $totalLines 行記錄 · 可用 AI 分析或複製全文';
  }

  @override
  String get copyRedactedLog => '複製已移除敏感資訊的記錄';

  @override
  String get analyzingRedactedLog => '正在分析已移除敏感資訊的記錄…';

  @override
  String get aiSetupRequired => '請至「設定 → AI 記錄分析」設定 API';

  @override
  String get noLogToAnalyze => '尚無可分析記錄';

  @override
  String get logAlreadyAnalyzed => '已分析這份記錄，內容更新後即可再次分析';

  @override
  String get analyzeWithAi => '一鍵 AI 診斷';

  @override
  String get aiTroubleshooting => 'AI 智慧疑難排解';

  @override
  String get cached => '已快取';

  @override
  String get doubao => '豆包';

  @override
  String get aiFindings => 'AI 診斷結論';

  @override
  String suspectedMods(Object count) {
    return '可疑模組（$count）';
  }

  @override
  String suggestion(Object action) {
    return '建議：$action';
  }

  @override
  String get findMod => '定位模組';

  @override
  String get recommendedSteps => '建議操作步驟';

  @override
  String get logsAndTroubleshooting => '執行記錄與疑難排解';

  @override
  String localChecks(Object count) {
    return '本機快速診斷（發現 $count 項）';
  }

  @override
  String howToFix(Object suggestion) {
    return '解決方式：$suggestion';
  }

  @override
  String get viewMod => '查看模組';

  @override
  String get disableFaultyMod => '停用';

  @override
  String get logDetails => '記錄明細';

  @override
  String errorCount(Object errorCount) {
    return '錯誤 $errorCount';
  }

  @override
  String warningCount(Object warnCount) {
    return '提醒 $warnCount';
  }

  @override
  String get all => '全部';

  @override
  String get errors => '僅看錯誤';

  @override
  String get warnings => '僅看提醒';

  @override
  String get holdALineToCopy => '長按任意一行可複製';

  @override
  String get noMatchingLogEntries => '找不到符合條件的記錄';

  @override
  String patchUpToDate(Object name, Object version) {
    return '「$name」已是最新版 (v$version)';
  }

  @override
  String updated(Object name) {
    return '已更新「$name」';
  }

  @override
  String patchInstalledMessage(Object name) {
    return '已安裝「$name」';
  }

  @override
  String couldNotDownload(Object name, Object error) {
    return '下載「$name」失敗：$error';
  }

  @override
  String allInstalledPatchesUpToDate(Object count) {
    return '已安裝的 $count 個補丁均已是最新版本';
  }

  @override
  String patchUpdateCount(int count) {
    return '發現 $count 個補丁可更新';
  }

  @override
  String get skipUpdate => '暫不更新';

  @override
  String updateNowCount(Object count) {
    return '立即更新 ($count)';
  }

  @override
  String patchOperationFailed(Object name, Object action, Object error) {
    return '「$name」$action失敗：$error';
  }

  @override
  String patchBatchResult(Object completed, Object total, Object action) {
    return '已完成 $completed / $total 個相容性補丁$action';
  }

  @override
  String couldNotTogglePlugin(Object error) {
    return '切換外掛程式失敗：$error';
  }

  @override
  String get noSettingsForThisPlugin => '此外掛程式沒有可調整的設定';

  @override
  String pluginSettingsSaved(Object name) {
    return '已儲存「$name」設定';
  }

  @override
  String couldNotReadPatchSettings(Object error) {
    return '讀取補丁設定失敗：$error';
  }

  @override
  String get uninstallPatch => '解除安裝相容性補丁';

  @override
  String uninstallPatchDetail(Object displayName) {
    return '確定解除安裝「$displayName」嗎？該外掛程式的設定及關聯資料（如快存備份或快捷鍵預設）也會一併清除，不會影響你的模組與主存檔。';
  }

  @override
  String get uninstall => '解除安裝';

  @override
  String uninstalled(Object displayName) {
    return '已解除安裝「$displayName」';
  }

  @override
  String couldNotUninstall(Object error) {
    return '解除安裝失敗：$error';
  }

  @override
  String cannotOpenFilePicker(Object error) {
    return '無法開啟檔案選擇工具：$error';
  }

  @override
  String get checkForPatchUpdates => '檢查已安裝補丁更新';

  @override
  String get reloadCatalog => '重新整理線上清單';

  @override
  String installedCount(Object count) {
    return '已安裝 ($count)';
  }

  @override
  String get catalog => '線上下載中心';

  @override
  String get noPatchesInstalled => '暫未安裝相容性補丁';

  @override
  String get noPatchesHint => '前往「線上下載中心」自由挑選需要的補丁，或點選右上角 + 號匯入本機壓縮檔。';

  @override
  String get browseCatalog => '前往線上下載中心';

  @override
  String patchVersion(Object version, Object suffix) {
    return 'v$version$suffix';
  }

  @override
  String get configurable => '可設定';

  @override
  String get patchSettings => '補丁設定';

  @override
  String get loadingPatchCatalog => '正在取得線上補丁清單...';

  @override
  String get cannotConnectToPatchRepository => '無法連線補丁儲存庫';

  @override
  String get reconnect => '再試一次連線';

  @override
  String get noPatchesAvailable => '線上清單尚無可用補丁';

  @override
  String get pullDownToRefreshLater => '請稍後下拉重新整理。';

  @override
  String patchSource(Object mirror, Object count) {
    return '來源：$mirror · $count 個';
  }

  @override
  String get updating => '更新中...';

  @override
  String updatePatchCount(Object count) {
    return '一鍵更新 ($count)';
  }

  @override
  String get installing => '安裝中...';

  @override
  String installAllCount(Object count) {
    return '全部安裝 ($count)';
  }

  @override
  String get downloadPatch => '下載';

  @override
  String get patchHotReloadHint => '儲存後切回遊戲即生效';

  @override
  String get appliesAtNextLaunch => '儲存後下次啟動遊戲生效';

  @override
  String get saving => '儲存中...';

  @override
  String get saveSettings => '儲存設定';

  @override
  String get performanceAndCompatibility => '流暢度與相容設定';

  @override
  String get performanceAndStartup => '效能與啟動檢查';

  @override
  String get smoothLoading => '減少載入時的延遲';

  @override
  String get smoothLoadingHint => '分散大型模組載入壓力，減少切換地圖和遊玩時的掉格';

  @override
  String get reduceLogging => '減少背景記錄開銷';

  @override
  String get reduceLoggingHint => '過濾多餘的偵錯訊息，減少手機發熱與延遲';

  @override
  String get launchPreflight => '啟動前檢查';

  @override
  String get preflightHint => '進遊戲前自動排查缺少相依模組或重複安裝的模組';

  @override
  String get display => '畫面與顯示';

  @override
  String get preventRotationFreezes => '避免橫向顯示時當機';

  @override
  String get rotationHint => '避免部分新系統手機在旋轉螢幕時畫面卡住';

  @override
  String get showFpsAndMemory => '遊戲內顯示影格率與記憶體';

  @override
  String get performanceOverlayHint => '在遊戲畫面頂部顯示即時影格率（FPS）與記憶體用量';

  @override
  String get checkingOnlineVersion => '正在檢查雲端版本...';

  @override
  String get couldNotFetchSmapiVersion => '未能取得雲端 SMAPI 版本資訊';

  @override
  String get downloadSmapi => '下載 SMAPI 核心';

  @override
  String downloadSmapiDetail(Object version, Object size, Object notes) {
    return '即將從雲端下載最新 SMAPI v$version$size 並自動安裝。$notes';
  }

  @override
  String get downloadNow => '立即下載';

  @override
  String get latestVersionInstalled => '已是最新版本';

  @override
  String smapiUpToDateDetail(Object installed, Object latest) {
    return '目前 SMAPI 核心 v$installed 已是雲端最新版本（v$latest），無需更新。';
  }

  @override
  String get downloadAgain => '重新下載';

  @override
  String get smapiUpdateAvailable => '發現新版 SMAPI';

  @override
  String smapiUpdateDetail(
    Object installed,
    Object latest,
    Object size,
    Object notes,
  ) {
    return '目前版本：v$installed\n雲端最新：v$latest$size$notes';
  }

  @override
  String get updateNow => '立即更新';

  @override
  String get connecting => '正在連接下載來源...';

  @override
  String installedSmapiV(Object ver) {
    return '已安裝最新 SMAPI v$ver';
  }

  @override
  String get smapiInstalled => 'SMAPI 下載安裝完成';

  @override
  String downloadFailed(Object error) {
    return '下載失敗：$error';
  }

  @override
  String get ready => '已就緒';

  @override
  String get smapiModLoader => 'SMAPI 模組核心';

  @override
  String get smapiInstalledHint => '支援線上更新或匯入本機壓縮檔';

  @override
  String get smapiMissingHint => '請先線上下載最新版或匯入 ZIP';

  @override
  String get downloadingSmapi => '正在下載最新 SMAPI...';

  @override
  String get gameVersion => '遊戲版本';

  @override
  String get notFound => '未偵測到';

  @override
  String patchesEnabled(Object enabledFixes, Object totalFixes) {
    return '$enabledFixes / $totalFixes 已開啟';
  }

  @override
  String get androidApi => 'Android API';

  @override
  String get getSmapi => '下載核心';

  @override
  String get updateAvailable => '有新版本';

  @override
  String get importZip => '匯入 ZIP';

  @override
  String get repair => '修復檔案';

  @override
  String get rebuildGameFiles => '重新準備遊戲檔案';

  @override
  String get rebuildGameDetail => '重新擷取遊戲檔案並重建快取，可解決更新後無法啟動或檔案異常的問題。模組與存檔不受影響。';

  @override
  String get repairNow => '確認修復';

  @override
  String get rebuildGameScheduled => '已重設完成，下次啟動遊戲時會自動重新準備';

  @override
  String get screenKeysSubtitle => '自訂遊戲內懸浮按鍵與預設方案';

  @override
  String get downloadOrImportCompatibilityPatches => '前往下載中心挑選或匯入相容性補丁';

  @override
  String patchesSubtitle(Object enabledFixes, Object count) {
    return '已啟用 $enabledFixes / $count 個 · 支援線上下載';
  }

  @override
  String get performanceSubtitle => '效能調整、啟動檢查與裝置相容性';

  @override
  String diagnosticCounts(Object errCount, Object warnCount) {
    return '發現 $errCount 個錯誤 · $warnCount 個警告';
  }

  @override
  String get logSubtitle => '查看執行記錄，閃退時可一鍵求助';

  @override
  String get smapiSubtitle => '相容性補丁、執行選項與疑難排解';

  @override
  String get checkingGame => '正在檢查遊戲狀態...';

  @override
  String gameAndSmapiVersion(Object version, Object smapi) {
    return '星露谷 $version$smapi';
  }

  @override
  String get stardewValleyNotFound => '未偵測到《星露谷物語》';

  @override
  String get playStardewValley => '啟動星露谷物語';

  @override
  String get firstSmapiDownload => '首次啟動將自動線上下載最新 SMAPI 核心';

  @override
  String get readyToPlay => '遊戲環境已就緒，點選下方按鈕即可遊玩';

  @override
  String get firstLaunchWait => '首次啟動會自動準備遊戲檔案，請稍候片刻';

  @override
  String get activeModProfile => '目前模組方案';

  @override
  String get customUnsaved => '臨時調整（未存方案）';

  @override
  String get switchProfile => '切換';

  @override
  String get preparingGame => '正在準備遊戲...';

  @override
  String get startGame => '開始遊戲';

  @override
  String get enabled => '已啟用模組';

  @override
  String get totalMods => '模組總數';

  @override
  String get saveCount => '存檔數量';

  @override
  String get issueAlerts => '異常提醒';

  @override
  String get detecting => '偵測中';

  @override
  String get gameSetup => '執行環境';

  @override
  String get setupNeeded => '待設定';

  @override
  String get smapiCore => 'SMAPI 核心';

  @override
  String modsToReview(int issueCount) {
    return '$issueCount 個模組需要處理';
  }

  @override
  String brokenModDetail(Object name) {
    return '$name：檔案損壞，無法讀取';
  }

  @override
  String missingModDependencies(Object name, Object dependencies) {
    return '$name 缺少相依模組：$dependencies';
  }

  @override
  String duplicateModDetail(Object name) {
    return '$name 存在重複安裝的同名模組';
  }

  @override
  String get view => '查看';

  @override
  String installGameHint(Object minGameVer) {
    return '請先安裝 $minGameVer 及以上版本《星露谷物語》，再點選右側重新整理';
  }

  @override
  String get refresh => '重新整理';

  @override
  String get deepSeekHint => '如 deepseek-chat / deepseek-reasoner';

  @override
  String get kimiHint => '如 kimi-k2.5 / moonshot-v1-8k';

  @override
  String get siliconflow => '矽基流動';

  @override
  String get siliconFlowHint => '如 Qwen/Qwen2.5-7B-Instruct（免費）';

  @override
  String get zhipuGlm => '智譜 GLM';

  @override
  String get zhipuHint => '如 glm-4-flash（免費）';

  @override
  String get customProvider => '自訂';

  @override
  String get fetchModelsOrEnterAModel => '點選右側「取得模型」或手動填寫模型名';

  @override
  String get enterAnEndpointStartingWithHttps => '請先填寫以 https:// 開頭的介面網址';

  @override
  String get apiKeyRequiredForModels => '請先填寫 API 金鑰 再取得模型清單';

  @override
  String selectedModel(Object first) {
    return '已取得並選中模型：$first';
  }

  @override
  String get endpointMustStartWithHttps => '介面網址必須以 https:// 開頭';

  @override
  String get aiSettingsSaved => '已儲存 AI 疑難排解介面設定';

  @override
  String get aiAnalysisSettings => 'AI 記錄分析設定';

  @override
  String get aiSettingsDetail =>
      '設定 API 金鑰後，即可在「SMAPI → 執行記錄與疑難排解」產生分析報告。金鑰只會儲存在本機的私人資料夾，不會上傳或包含在診斷報告中。';

  @override
  String get baseUrl => '介面網址（Base URL）';

  @override
  String get baseUrlPreset => '介面網址（官方預設已鎖定）';

  @override
  String savedLeaveBlankToKeep(Object maskedApiKey) {
    return '已儲存（$maskedApiKey），留空則保持不變';
  }

  @override
  String get enterSkOrProviderKey => '請輸入 sk-... 或廠商 API 金鑰';

  @override
  String get clearSavedKey => '清除已儲存的金鑰';

  @override
  String get modelName => '模型名稱（Model）';

  @override
  String get loading => '取得中';

  @override
  String get getModels => '取得模型';

  @override
  String chooseFromModel(int count) {
    return '從已取得的 $count 個模型中選擇';
  }

  @override
  String get savingAi => '正在儲存...';

  @override
  String chooseModel(Object count) {
    return '選擇模型（$count）';
  }

  @override
  String get searchModels => '搜尋模型名…';

  @override
  String get noMatchingModels => '沒有符合條件的模型';

  @override
  String get authorName => '千杯寒雪';

  @override
  String get releaseHighlights => '本版本更新內容';

  @override
  String get remoteCoopReleaseTitle => '遠端連線（Beta，預設關閉）';

  @override
  String get remoteCoopReleaseNotes =>
      '於「設定 → 遠端連線 (Beta)」開啟後，可在啟動頁免 VPN 建立或加入遠端房間（EasyTier 雙端 no_tun 組網，不衝突系統代理）；內建 3 個公共節點、支援智慧選點／優先自訂／僅自訂策略與自建節點 Docker 指南，提供前置環境檢查與一鍵脫敏「連線診斷」（含農場 UDP 探測）。';

  @override
  String get trilingualReleaseTitle => '簡體／繁體／英文三語在地化';

  @override
  String get trilingualReleaseNotes =>
      '啟動器介面、引導頁、系統彈窗、文字長按選單、AI 日誌診斷提示與快取、螢幕按鍵預設方案、遊戲載入畫面及全部 19 個相容性補丁全面支援簡體中文、繁體中文與 English，預設跟隨系統語言並可隨時切換。';

  @override
  String get bundleExtrasReleaseTitle => '模組方案打包分享強化';

  @override
  String get bundleExtrasReleaseNotes =>
      '模組方案匯出 .zip 新增可選附帶關聯存檔（預設不勾選）、螢幕按鍵方案與白名單相容性補丁設定，並支援匯出前容量估算；匯入時隔離 Mods/ 與 Extras/、同名存檔預設略過不覆蓋、保留既有模組設定且支援失敗回滾，向下相容舊版匯入。';

  @override
  String get uiPolishReleaseTitle => '全域 UI 一致性與互動精修';

  @override
  String get uiPolishReleaseNotes =>
      '統一二級頁面、搜尋框、選單與橫螢幕 5 Tab 側欄適配，過長標題自動單行捲動顯示，日誌頁移除多餘頂部重新整理按鈕並修正無障礙按鈕語意。';

  @override
  String get beta9UpdatesReleaseTitle => '配套更新建議';

  @override
  String get beta9UpdatesReleaseNotes =>
      '升級後建議將 SMAPI 核心更新至 4.5.2.11，並在「相容性補丁」更新「多人連線增強」至 2.1.0（遠端連線必需）及同步更新其餘補丁以獲得多語支援。';

  @override
  String get aiAnalysisTitle => '自訂 AI 記錄分析與介面調整';

  @override
  String get aiAnalysisNotes =>
      '「設定」新增「AI 記錄分析」，可選用 DeepSeek、Kimi、矽基流動、智譜 GLM 或自訂 OpenAI 相容介面，並自動取得模型清單。相同記錄會沿用已儲存的分析結果，節省 token。也能從記錄頁直接開啟豆包或 DeepSeek。';

  @override
  String get safeSavesTitle => '存檔安全、備份原子化與啟動防誤觸';

  @override
  String get safeSavesNotes =>
      '隱藏農場還原清晨備份時會保留模組附加檔案。首次匯入會檢查主存檔並列出缺漏項目。手動備份會先驗證暫存檔，再一次寫入。準備啟動時無法切換或刪除模組。';

  @override
  String get flatArchivesTitle => '平鋪壓縮檔安裝與低記憶體流式解壓';

  @override
  String get flatArchivesNotes =>
      '已修正 manifest.json 位於壓縮檔根目錄時無法安裝的問題。Rust 掃描器解析欄位時不再區分大小寫，首次解壓縮遊戲資源時會以 64 KiB 為單位分段處理，降低記憶體不足導致的閃退風險。';

  @override
  String get settingsUpdatesTitle => '介面精簡與配套核心/補丁更新建議';

  @override
  String get settingsUpdatesNotes =>
      '最佳化設定頁全部二級標題單行展示，備份管理頁僅保留「存檔」與「模組」篩選；更新後建議同步更新 SMAPI 核心至 4.5.2.10，並在「相容性補丁」更新「重型模組最佳化」2.2.1、「多人聯機增強」2.0.2、「螢幕按鍵」2.2.1、「智慧存檔」2.0.2 與新增的「Sunberry Village 修復」1.0.0。';

  @override
  String get consistentThemeTitle => '介面佈景主題統一與搜尋交互修復';

  @override
  String get consistentThemeNotes =>
      '統一 Material 3 配色與 14dp 輸入框樣式，提升深色模式下 AI 圖示的對比。修正搜尋框出現雙重外框的問題，點選空白處或收起鍵盤即可結束輸入。';

  @override
  String get saveIntegrityTitle => '存檔與核心可靠性加固';

  @override
  String get saveIntegrityNotes =>
      '還原存檔與清晨備份時會分段取代檔案，失敗時自動復原。遊戲執行時也會鎖定寫入操作，避免中斷造成存檔損壞或設定衝突。';

  @override
  String get offlineListTitle => '內建離線相容庫更新（2026.12.09.1）';

  @override
  String get offlineListNotes =>
      '新增 11 款經測試與手機版不相容的模組警告，並為使用 Mobile Phone 的玩家自動推薦 MobilePhoneFix。';

  @override
  String get recommendedUpdatesTitle => '配套核心與相容性補丁更新建議';

  @override
  String get recommendedUpdatesNotes =>
      '更新後建議前往「SMAPI」頁更新至 4.5.2.9 核心，並在「相容性補丁」更新「智慧存檔」2.0.1、「CJB 物品產生手機支援」2.0.1、「模組介面自動縮放」2.0.4 與新增的「手機模組支援」1.0.0。';

  @override
  String get translationsTitle => '自動匯入與保留模組中文化';

  @override
  String get translationsNotes =>
      '可直接匯入 i18n 中文化壓縮檔或單一 .json 檔案，系統會自動比對已安裝的模組。若有多個符合項目，可以手動選擇。更新模組時會保留中文化，移除時則一併清除。';

  @override
  String get xnbWarningTitle => '舊版 XNB 模組攔截提醒';

  @override
  String get xnbWarningNotes =>
      '匯入舊版 .xnb 替換檔或純 XNB 壓縮檔時，會停止安裝並建議改用 Content Patcher（CP）內容包。含 manifest.json 的 CP 模組不受影響。';

  @override
  String get updateAlertsTitle => '更新提醒與主頁精簡';

  @override
  String get updateAlertsNotes =>
      '移除主頁「執行環境」常駐的模組更新行，保留頂部新版本橫幅；模組管理頁更新橫幅支援一鍵「忽略這次更新」或「永不提醒這些模組」（刪除重裝或新裝模組仍會正常提醒）。';

  @override
  String get screenKeysTitle => '螢幕按鍵全面最佳化';

  @override
  String get screenKeysNotes =>
      '移除多餘的預設按鍵，略過「原版遊戲」方案。預設與新增方案都包含「表情（Y）」與「SMAPI 命令」。搭配「螢幕按鍵」2.2.0，可依中文標籤調整寬度、避開工具列，並在開啟選單時自動收起。';

  @override
  String get coreUpdatesTitle => '配套核心與補丁更新建議';

  @override
  String get coreUpdatesNotes =>
      '更新後建議前往「SMAPI」頁更新至 4.5.2.8 核心，並在「相容性補丁」更新「螢幕按鍵」2.2.0 與新增的「額外機器與動物設定修復」1.0.0。';

  @override
  String get rarImportTitle => '支援 RAR 壓縮檔直接匯入';

  @override
  String get rarImportNotes =>
      '支援在啟動器內選檔案或透過外部分享直接匯入 .rar（RAR4/RAR5）格式的模組、存檔與方案壓縮檔，採用原生 Rust 引擎高速解壓。';

  @override
  String get importProgressTitle => '大檔案匯入進度條與等待提示';

  @override
  String get importProgressNotes =>
      '匯入大型壓縮檔或批次匯入時，介面底部即時顯示讀取與解壓進度條及百分比，不再以為當機。';

  @override
  String get aliasesTitle => '模組自訂別名與 Nexus 編號';

  @override
  String get aliasesNotes =>
      '可為任意模組設定自訂中文別名（支援按別名搜尋與排序），展開模組卡片可直接查看並一鍵複製 Nexus 編號。';

  @override
  String get launcherStabilityTitle => '最佳化更新對話框與啟動穩定性';

  @override
  String get launcherStabilityNotes =>
      '調整更新對話框的按鈕配置，修正部分華為鴻蒙 NEXT 容器的啟動問題，並改善背景執行穩定性與異常記錄。';

  @override
  String get betaFiveUpdates =>
      '更新後建議前往「SMAPI」頁更新至 4.5.2.7 核心（修復 StardewUI / BirbCore / 秘密紙條框架與多農場排版），並在「相容性補丁」中更新「模組介面自動縮放」2.0.3 與「模組介面觸控與鍵盤支援」1.2.0。';

  @override
  String get autoCheckTitle => '自動偵測模組更新';

  @override
  String get autoCheckNotes =>
      '開啟啟動器後會自動檢查模組更新，並在首頁顯示提醒。展開模組卡片後，可前往下載頁、略過此版本或關閉提醒，日後也能重新開啟。';

  @override
  String get versionAlertsTitle => '模組新版支援提醒';

  @override
  String get versionAlertsNotes =>
      '為已驗證支援的常用模組記錄已測版本；如果模組推出尚未在手機上測試的新版，更新前和安裝後都會給出溫和提示，避免貿然更新遇到閃退或介面異常。';

  @override
  String get modLayoutTitle => '模組管理頁排版更順手';

  @override
  String get modLayoutNotes => '統一「模組管理」標題大小與右上角加號按鈕樣式，展開卡片後的操作欄更精簡緊湊。';

  @override
  String get betaFourUpdates =>
      '更新後建議前往「SMAPI」頁更新至 4.5.2.6 核心（明顯減輕發熱與延遲），並在「相容性補丁」更新「重型模組最佳化」2.1.0（降低長時間遊玩閃退風險）。';

  @override
  String get onlineChecksTitle => '線上模組相容性檢查';

  @override
  String get onlineChecksNotes =>
      '內建可線上更新的離線相容性清單。模組頁會標示不相容或缺少補丁的模組，展開後可直接停用模組、安裝或啟用補丁。啟動前若偵測到可能導致閃退的模組，可先停用再啟動。';

  @override
  String get linkedKeysTitle => '螢幕按鍵與模組方案聯動';

  @override
  String get linkedKeysNotes =>
      '模組方案會自動連結按鍵方案，移除或停用模組也會清除對應按鍵。點選掃描到的快捷鍵即可新增或移除。在橫向或遊戲內編輯時，可拖曳主開關移動整組按鍵。進入遊戲和使用按鍵後都能自動收起。';

  @override
  String get overlayTitle => '模組清單與效能懸浮條最佳化';

  @override
  String get overlayNotes =>
      '新增內容包框架徽章（AT、CP、FS 等）。將遊戲內的效能資訊列移至螢幕上方中央，避免遮住跳過劇情、關閉與返回按鈕。';

  @override
  String get mobilePatchesTitle => 'SMAPI 4.5.2.5 與新補丁配套';

  @override
  String get mobilePatchesNotes =>
      '配合 SMAPI 4.5.2.5 支援官方 Nexus 版 SpaceCore 1.28.4、Furniture Framework、Tractor 模組、LookupAnything，並上線「模組介面觸控與鍵盤支援」「CJB 物品產生手機支援」「LookupAnything 手機支援」。';

  @override
  String get smapiProtectionTitle => 'SMAPI 核心更新保護';

  @override
  String get smapiProtectionNotes =>
      '修復更新或重裝 SMAPI 核心時誤刪 SkiaSharp.dll 導致 StardewUI 等模組無法載入的問題，已受影響的裝置將自動補全。';

  @override
  String get profileConflictsTitle => '背景切回與方案衝突修復';

  @override
  String get profileConflictsNotes =>
      '修正遊戲仍在背景執行時點選「開始遊戲」誤報衝突的問題。若方案相同，會直接回到遊戲，若已切換方案，則會顯示提示。';

  @override
  String get encodingTitle => '編碼相容與錯誤最佳化';

  @override
  String get encodingNotes =>
      '修復非 UTF-8（GBK / GB18030）編碼的中文化模組 manifest.json 被誤判為損壞及中文亂碼的問題；同步精簡錯誤提示對話框，去掉多餘技術前綴。';

  @override
  String get modNoticesTitle => '模組清單與提示交互最佳化';

  @override
  String get modNoticesNotes =>
      '最佳化帶 [AT] / [CP] / 【中文化】 前綴的模組頭像首字顯示與內容包框架徽章；最佳化對話框與程式碼編輯視圖下的頂層提示浮窗顯示。';

  @override
  String get firstBetaTitle => '首次測試版主要功能';

  @override
  String get adaptiveLayoutTitle => '雙程序架構與自適應介面';

  @override
  String get adaptiveLayoutNotes =>
      '啟動器與遊戲分開執行，不會額外佔用遊戲記憶體。介面可依手機或平板調整，並支援系統深淺色與桌布配色。';

  @override
  String get gameSetupTitle => '一鍵部署遊戲與 SMAPI';

  @override
  String get gameSetupNotes =>
      '自動辨識已安裝的《星露谷物語》1.6.15.3+ 本體並提取執行資源；內建 CNB / R2 / GitHub 三來源，可一鍵線上安裝和更新 SMAPI 核心。';

  @override
  String get modProfilesNotes =>
      '支援直接從 QQ、微信或檔案管理員把 .zip / .7z 模組包分享到啟動器匯入；支援多套模組方案切換、批次啟用或停用、直接編輯模組設定與缺少相依模組時的提醒。';

  @override
  String get saveCenterTitle => '存檔管理與備份中心';

  @override
  String get saveCenterNotes =>
      '支援匯入、匯出、分享、隱藏存檔，以及給指定存檔綁定模組方案啟動；模組和存檔均可一鍵備份並在「設定 → 備份管理」隨時還原。';

  @override
  String get virtualKeysTitle => '相容性補丁與虛擬按鍵';

  @override
  String get virtualKeysNotes =>
      '內建相容性補丁商店（SVE 地圖修正、FTM 效能最佳化、螢幕按鍵等），支援圖形化設定外掛程式參數與調整按鍵配置。';

  @override
  String get diagnosticReportTitle => '記錄排障與測試診斷報告';

  @override
  String get diagnosticReportNotes =>
      '提供常見 SMAPI 錯誤的中文說明及 AI 診斷提示詞。遇到問題時，可在「關於」匯出已移除敏感資訊的診斷報告，分享至測試群組。';

  @override
  String get inAppUpdatesTitle => '應用程式內檢查更新';

  @override
  String get inAppUpdatesNotes => '可從三個來源檢查更新、查看版本記錄，並在應用程式內下載、驗證及安裝更新。';

  @override
  String get betaRequirements =>
      '僅支援 64 位元（ARM64）Android 9 及以上裝置，需先在手機上安裝《星露谷物語》1.6.15.3 及以上版本。';

  @override
  String get noLocalNotes => '目前版本尚無本機版本記錄，可點選「檢查更新」連線取得最新說明。';

  @override
  String betaDate(Object date) {
    return '測試版 · $date';
  }

  @override
  String get limitedBeta => '測試版';

  @override
  String stableDate(Object date) {
    return '正式版 · $date';
  }

  @override
  String get stableRelease => '正式版';

  @override
  String get currentReleaseNotes => '目前版本版本記錄';

  @override
  String get beforeTesting => '測試須知';

  @override
  String get downloadVerifiedWithSha256 => '已下載安裝套件並通過 SHA-256 驗證';

  @override
  String get systemInstallerOpened => '已開啟系統安裝程式';

  @override
  String cannotOpenInstallPermissions(Object error) {
    return '無法開啟安裝權限設定：$error';
  }

  @override
  String get installPermissionHint => '請先在系統設定中啟用「允許來自此來源的應用程式」';

  @override
  String get noBrowserDownloadAvailable => '目前尚無可用的瀏覽器下載連結';

  @override
  String cannotOpenBrowser(Object error) {
    return '開啟瀏覽器失敗：$error';
  }

  @override
  String get launcherUpdateAvailable => '發現啟動器新版本';

  @override
  String get defaultReleaseNotes => '包含效能最佳化與問題修復。';

  @override
  String get downloadingUpdate => '正在下載更新...';

  @override
  String get installInstructions =>
      '已下載安裝套件並通過 SHA-256 驗證。\n請點選「設定權限」允許安裝未知的應用程式，返回後再點選「繼續安裝」。';

  @override
  String downloadProgress(Object percent) {
    return '下載中 $percent%';
  }

  @override
  String get downloading => '下載中...';

  @override
  String get allowInstalls => '設定權限';

  @override
  String get continueInstall => '繼續安裝';

  @override
  String get later => '稍後';

  @override
  String get browser => '瀏覽器下載';

  @override
  String get skipVersion => '忽略此版本';

  @override
  String get clearSearch => '清除搜尋';

  @override
  String switchedProfile(Object name, int enabledCount) {
    return '已切換到「$name」（開啟 $enabledCount 個模組）';
  }

  @override
  String couldNotSwitch(Object error) {
    return '切換失敗：$error';
  }

  @override
  String get newModProfile => '新增模組方案';

  @override
  String get profileNameHint => '例如：只開 CJB / 大型擴展';

  @override
  String get createProfileHint => '會記住現在開啟的模組，以後一鍵切換';

  @override
  String savedProfile(Object name) {
    return '已儲存方案「$name」';
  }

  @override
  String shareProfileTitle(Object name) {
    return '分享「$name」';
  }

  @override
  String get bundleRequired => 'Mod 方案與已啟用的 Mod';

  @override
  String get bundlePrivacy => 'Mod 檔案可能含個人設定，請僅與信任的人分享。';

  @override
  String get bundleSaves => '關聯存檔';

  @override
  String get bundleKeys => '螢幕按鍵方案';

  @override
  String bundlePlugins(Object count) {
    return '相容性補丁設定（$count）';
  }

  @override
  String get bundleExport => '匯出整合包';

  @override
  String bundleSummary(Object added, Object merged, Object skipped) {
    return '已匯入存檔 $added 個，略過同名存檔 $skipped 個。已合併相容性補丁設定 $merged 項。';
  }

  @override
  String get bundleKeysAdded => '已關聯新的螢幕按鍵方案。';

  @override
  String get bundleKeysSkipped => '未匯入螢幕按鍵方案，請檢查相容性補丁。';

  @override
  String get shareProfileHint => '可以連同模組一起分享給好友，也能只傳送方案清單。';

  @override
  String get includeModsRecommended => '連同模組一起分享（建議）';

  @override
  String profileBundleSize(int packModCount, Object packSize) {
    return '包含 $packModCount 個模組 · 約 $packSize，好友匯入後即可安裝全部模組';
  }

  @override
  String get profileListOnly => '僅分享方案清單';

  @override
  String get profileListHint => '僅記錄模組清單與版本，匯入時會提醒好友缺少哪些模組';

  @override
  String profileMissingCount(Object name, int count) {
    return '「$name」缺少 $count 個模組';
  }

  @override
  String get missingProfileModsHint => '以下模組尚未安裝到手機，補裝後切換此方案會自動啟用。';

  @override
  String updatedWithEnabledMods(Object name) {
    return '已用目前開啟的模組更新「$name」';
  }

  @override
  String updateFailed(Object error) {
    return '更新失敗：$error';
  }

  @override
  String deletedProfile(Object name) {
    return '已刪除方案「$name」';
  }

  @override
  String modProfiles(Object count) {
    return '模組方案 ($count)';
  }

  @override
  String get profileScrollHint => '上下滑動查看全部方案，可分享或匯入';

  @override
  String get profilesHint => '不同存檔可搭配不同模組，不額外占空間';

  @override
  String get temporaryProfileHint => '目前為臨時調整，點「新增」存成新方案，或點方案右側選單更新';

  @override
  String profileVanilla(Object suffix) {
    return '關閉全部模組，玩原版遊戲$suffix';
  }

  @override
  String profileAllMods(Object count, Object suffix) {
    return '啟用全部 $count 個模組$suffix';
  }

  @override
  String profileMissingMods(Object enabled, Object missing, Object suffix) {
    return '開啟 $enabled 個 · 缺 $missing 個未裝$suffix';
  }

  @override
  String profileEnabledMods(Object count, Object suffix) {
    return '啟用 $count 個模組$suffix';
  }

  @override
  String get shareProfile => '分享方案';

  @override
  String get moreActions => '更多操作';

  @override
  String viewMissingMods(Object count) {
    return '查看缺少模組 ($count)';
  }

  @override
  String get editProfile => '修改方案';

  @override
  String get useEnabledMods => '用目前模組更新';

  @override
  String get deleteProfile => '刪除方案';

  @override
  String get enterAProfileName => '請輸入方案名稱';

  @override
  String savedProfileCount(Object name, int count) {
    return '已儲存「$name」（共 $count 個模組）';
  }

  @override
  String get editModProfile => '修改模組方案';

  @override
  String selectedMods(Object selected, Object total) {
    return '已選 $selected / $total 個模組';
  }

  @override
  String get useActive => '使用已啟用的模組';

  @override
  String get saveChanges => '儲存修改';

  @override
  String get language => '語言';

  @override
  String get smartSave => '智慧存檔';

  @override
  String get lookupAnything => 'LookupAnything';

  @override
  String get listSeparator => '、';

  @override
  String get enablePatch => '啟用';

  @override
  String get patchEnabled => '啟用';

  @override
  String get patchInstalled => '安裝並啟用';

  @override
  String get install => '安裝';

  @override
  String get smapiReady => 'SMAPI 核心已就緒';

  @override
  String patchCount(int count) {
    return '已安裝 $count 個相容性補丁';
  }

  @override
  String get getPatches => '可至「SMAPI → 相容性補丁」下載';

  @override
  String get modType => '模組';

  @override
  String get saveType => '存檔';

  @override
  String get currentProfileSuffix => ' · 使用中';

  @override
  String get disabledSuffix => ' · 已停用';

  @override
  String get automatic => '自動';

  @override
  String releaseChanges(String notes) {
    return '\n\n更新說明：\n$notes';
  }

  @override
  String get vanillaGame => '原版遊戲';

  @override
  String get apiKey => 'API 金鑰';

  @override
  String batchSuffix(int index, int total) {
    return '（$index/$total）';
  }

  @override
  String downloadSize(String size) {
    return '（$size）';
  }

  @override
  String fieldError(String field, String error) {
    return '「$field」$error';
  }

  @override
  String releaseItemHeading(String title) {
    return '$title：';
  }

  @override
  String get systemMode => '跟隨系統';

  @override
  String get patchesPageTitle => '相容性補丁';

  @override
  String get patchCategoryAll => '全部';

  @override
  String get patchCategoryControlsUi => '操作與介面';

  @override
  String get patchCategoryUtilityCoop => '實用與連線';

  @override
  String get patchCategoryFramework => '框架與擴充';

  @override
  String get patchCategoryModFix => '玩法模組適配';

  @override
  String get noPatchesInCategory => '目前分類下暫無補丁';

  @override
  String get noPatchesInCategoryHint => '切換其他分類檢視，或前往線上資源下載中心按需安裝。';

  @override
  String get modDownloadsTitle => '下載管理';

  @override
  String get downloadSaveLocation => '儲存位置';

  @override
  String get changeDirectory => '變更目錄';

  @override
  String get resetDefaultDir => '恢復預設';

  @override
  String get downloadDirReset => '已恢復預設儲存位置（Download/ReSDW Downloads）';

  @override
  String get noModDownloadsYet => '暫無下載任務';

  @override
  String get noModDownloadsHint =>
      '在內建 Nexus 瀏覽器中下載模組、中文化或高畫質肖像包時，會自動加入背景下載清單並保留壓縮包副本。';

  @override
  String get downloadStatusQueued => '排隊等待下載…';

  @override
  String get downloadStatusFailed => '下載失敗';

  @override
  String get downloadStatusCancelled => '已取消';

  @override
  String get installAsPortraitPack => '作為高畫質肖像安裝';

  @override
  String get installAsTranslation => '作為中文化套件安裝';

  @override
  String get installAsStandardMod => '作為一般模組安裝';

  @override
  String get removeDownloadRecord => '刪除下載紀錄';

  @override
  String get alsoDeleteDownloadedFile => '同時刪除本機壓縮包檔案';

  @override
  String get clearCompletedDownloads => '清理已完成紀錄';

  @override
  String get alsoDeleteDownloadedFiles => '同時刪除對應的本機壓縮包檔案';

  @override
  String downloadInstalledDetail(String detail) {
    return '安裝完成：$detail';
  }

  @override
  String downloadInstalledCount(String name, int count) {
    return '已安裝 $name（共 $count 項）';
  }

  @override
  String downloadInstallFailed(String error) {
    return '安裝失敗：$error';
  }

  @override
  String get selectTargetModForTranslation => '選擇要套用至的目標模組';

  @override
  String get needsPrep => '待準備';

  @override
  String get preparing => '準備中';

  @override
  String get coopTitle => '遠端連線';

  @override
  String get coopCreate => '建立房間';

  @override
  String get coopJoin => '加入房間';

  @override
  String get coopPort => '遊戲連接埠';

  @override
  String get coopPortError => '請輸入 1024 至 65535 之間的連接埠';

  @override
  String get coopInvite => '邀請碼';

  @override
  String get coopPaste => '貼上邀請碼';

  @override
  String get coopInvalid => '邀請碼無效，請重新複製';

  @override
  String get coopCopy => '複製邀請碼';

  @override
  String get coopCopied => '已複製邀請碼';

  @override
  String get coopPortBusy => 'UDP 連接埠已占用，請更換連接埠或使用預設連接埠 24642。';

  @override
  String get coopNoCustom => '沒有可用的自訂節點，請檢查位址或切換策略。';

  @override
  String get coopWaitFriends => '等待好友加入';

  @override
  String get coopFriends => '好友已連線';

  @override
  String get coopPreflight => '連線環境檢查';

  @override
  String get coopSmapiOk => '已安裝 SMAPI';

  @override
  String get coopInstalled => '已安裝 MobileCoopEnhancer';

  @override
  String get coopEnabled => '已啟用相容性補丁';

  @override
  String get coopRemoteOn => '已開啟異地連線';

  @override
  String get coopFix => '請檢查 SMAPI 安裝狀態，在 SMAPI → 相容性補丁中更新並啟用多人連線增強，同時開啟異地連線。';

  @override
  String get coopRecheck => '重新檢查';

  @override
  String get coopStrategy => '節點選擇策略';

  @override
  String get coopSmart => '智慧選擇';

  @override
  String get coopPrefer => '優先自訂節點';

  @override
  String get coopOnly => '僅自訂節點';

  @override
  String get coopHandshake => '測速僅反映接入節點的交握時間，不代表玩家間的實際連線延遲。';

  @override
  String get coopDiagnose => '連線診斷';

  @override
  String get coopRetest => '重新檢測';

  @override
  String get coopReport => '複製診斷報告';

  @override
  String get coopReportDone => '已複製去識別化診斷報告';

  @override
  String get coopVirtual => '虛擬 IP';

  @override
  String get coopFound => '已偵測到房主農場';

  @override
  String get coopMissing => '網路已連線，但未偵測到房主農場。請確認房主已啟動遊戲並在合作模式開啟農場。';

  @override
  String get coopSkip => '連上房主後可偵測農場';

  @override
  String get coopIdleHint => '請先建立或加入房間';

  @override
  String get coopVersion => '版本';

  @override
  String get coopPrivate => '產生房間邀請碼，分享給好友即可建立連線網路。房間關閉前邀請碼持續有效，請勿公開分享。';

  @override
  String get coopRelays => '中繼節點';

  @override
  String get coopProbe => '重新測速';

  @override
  String get coopCustom => '自訂節點 URI（每行一個）';

  @override
  String get coopSaved => '已儲存自訂節點';

  @override
  String get coopRelayError => '最多可儲存 16 個有效的 TCP 或 WSS 位址';

  @override
  String get coopOffline => '未測得延遲';

  @override
  String get coopSelecting => '正在選擇節點';

  @override
  String get coopConnecting => '正在建立網路';

  @override
  String get coopNetwork => '網路已建立';

  @override
  String get coopWaiting => '等待房主';

  @override
  String get coopConnected => '已連線至房主';

  @override
  String get coopFarm => '等待房主開啟農場，在遊戲的「加入」頁查看是否可加入。';

  @override
  String get coopHostHint => '啟動遊戲，在合作模式中開啟農場。';

  @override
  String get coopRetrying => '正在重新連線';

  @override
  String get coopFailed => '連線失敗，請檢查網路與節點後重試';

  @override
  String get coopStopping => '正在中斷連線';

  @override
  String get coopDisconnect => '中斷連線';

  @override
  String get coopP2p => 'P2P 直連';

  @override
  String get coopRelay => '中繼連線';

  @override
  String get coopPeers => '已連線成員';

  @override
  String get coopRoom => '房間';

  @override
  String get coopHost => '房主';

  @override
  String get coopGuest => '客機';

  @override
  String get coopClipboard => '無法存取剪貼簿';

  @override
  String get coopOnline => '線上';

  @override
  String get coopBuiltIn => '內建';

  @override
  String get coopCache => '快取';

  @override
  String get coopUserNode => '自訂';

  @override
  String get coopFeatureTitle => '遠端連線 (Beta)';

  @override
  String get coopFeatureSubtitle => '開啟後在啟動頁顯示連線入口';

  @override
  String get coopEntryIdleSubtitle => '建立或加入遠端房間';

  @override
  String get coopCreateDesc => '產生房間邀請碼，分享給好友即可建立連線網路。房間關閉前邀請碼持續有效，請勿公開分享。';

  @override
  String get coopJoinDesc => '貼上房主分享的邀請碼即可自動沿用房主節點加入網路，無需手動設定中繼節點。';

  @override
  String get coopPreflightWarnTitle => '連線環境尚未就緒';

  @override
  String get coopPreflightWarnBody =>
      '偵測到 SMAPI 或多人連線增強補丁尚未就緒，繼續操作可能無法在遊戲內看到或加入遠端農場。';

  @override
  String get coopOpenSmapi => '前往 SMAPI 與補丁';

  @override
  String get coopContinueAnyway => '仍然繼續';

  @override
  String get coopAdvanced => '進階選項';

  @override
  String get coopShowInvite => '顯示邀請碼';

  @override
  String get coopHideInvite => '隱藏邀請碼';

  @override
  String get coopSelfHostGuide => '如何自建節點？';

  @override
  String get coopSelfHostTitle => '自建 EasyTier 節點指南';

  @override
  String get coopSelfHostBody =>
      '準備一台具公網 IP 的雲端伺服器（1核1G即可），防火牆放行 TCP/UDP 11010 連接埠後執行下方 Docker 指令：\n\n啟動後在自訂節點中填入：\ntcp://你的伺服器IP或網域:11010\n\n若需穿透嚴格網路，可用 Nginx/Caddy 反向代理為 wss://你的網域:443。';

  @override
  String get coopCopyCommand => '複製 Docker 指令';

  @override
  String get coopCommandCopied => '已複製 Docker 指令';

  @override
  String get supportDevelopment => '支持開發';

  @override
  String get supportDevelopmentHint => '自願贊助 · 支付寶直達或微信讚賞碼';

  @override
  String get donateSubtitle => 'ReSDW 永久免費開源，歡迎自願請作者喝杯咖啡';

  @override
  String get donateAlipay => '支付寶';

  @override
  String get donateWeChat => '微信讚賞';

  @override
  String get donateAlipayHint => '點擊下方按鈕直接開啟支付寶付款，或儲存 QR 碼掃描';

  @override
  String get donateWeChatHint => '點擊下方按鈕自動儲存讚賞碼至相簿並開啟微信掃一掃，選擇相簿第 1 張即可';

  @override
  String get donateOpenAlipay => '開啟支付寶贊助';

  @override
  String get donateSaveAndOpenWeChat => '儲存並開啟微信掃一掃';

  @override
  String get donateSaveQr => '儲存 QR 碼';

  @override
  String get donateAlipayOpened => '正在開啟支付寶...';

  @override
  String get donateAlipayFallback => '未偵測到支付寶，已改用瀏覽器開啟';

  @override
  String get donateWeChatOpened => '讚賞碼已儲存至相簿，請在掃一掃中選擇相簿第 1 張';

  @override
  String get donateWeChatSavedOnly => '讚賞碼已儲存至相簿，未偵測到微信請手動開啟掃一掃';

  @override
  String get donateQrSaved => 'QR 碼已儲存至系統相簿（Pictures/ReSDW）';

  @override
  String donateActionFailed(Object error) {
    return '操作失敗：$error';
  }

  @override
  String get donateDisclaimer => '本軟體永久免費開源，無任何付費功能限制；請認準官方管道，謹防二次打包替換收款碼。';

  @override
  String get v100MilestoneTitle => 'v1.0.0 正式版發佈與開源';

  @override
  String get v100MilestoneNotes =>
      '啟動器正式進入 1.0.0 穩定階段並以 GPLv3 開源發佈至 GitHub（qbhx224/ReSDW-Launcher），同步上線 SMAPI 4.5.2.5 與全套三語相容性補丁基線。';

  @override
  String get v100OnboardingPrivacyTitle => '引導頁與隱私說明完善';

  @override
  String get v100OnboardingPrivacyNotes =>
      '引導頁第 1 頁語言切換移至右上角按鈕並移除第 3 頁重複語言設定；隱私告知同步補全更新檢查、AI 排錯與遠端連線的實際連線說明。';

  @override
  String get v100CommunitySupportTitle => '關於頁與自願贊助';

  @override
  String get v100CommunitySupportNotes =>
      '關於軟體頁面更新為正式開源儲存庫與交流群文案，並新增自願支持開發彈窗（支援支付寶一鍵直達與微信讚賞碼自動存圖跳掃一掃）。';

  @override
  String betaTapRemaining(int count) {
    return '再點擊 $count 次開啟內測通道';
  }

  @override
  String get betaChannelTitle => '解鎖 Beta 測試通道';

  @override
  String get betaChannelDesc =>
      '僅限內測人員使用，可提前取得測試版啟動器、SMAPI 核心與相容性補丁。開啟前建議先備份存檔。';

  @override
  String get betaPasscodeLabel => '內測口令';

  @override
  String get betaPasscodeHint => '請輸入測試群公佈的內測口令';

  @override
  String get betaPasscodeEmpty => '請輸入內測口令';

  @override
  String get betaUnlockAction => '驗證並開啟';

  @override
  String get betaChannelUnlocked => '已開啟 Beta 測試通道';

  @override
  String get betaChannelActiveTitle => 'Beta 測試通道已開啟';

  @override
  String get betaChannelBanner => '目前處於 Beta 測試通道';

  @override
  String get betaChannelExitConfirm =>
      '退出後將切回穩定版更新來源。若已安裝測試版 SMAPI，可前往 SMAPI 頁面一鍵恢復穩定版核心。';

  @override
  String get betaExitAction => '退出測試';

  @override
  String get betaChannelExited => '已退出 Beta 測試通道，切回穩定版';

  @override
  String get fontSize => '介面字體大小';

  @override
  String get fontSizeReset => '恢復預設';

  @override
  String get fontSizePreviewTitle => '字體大小預覽';

  @override
  String get fontSizePreviewBody => '調整僅套用於啟動器介面文字，不影響《星露谷物語》遊戲內字體。';

  @override
  String get v101BetaChannelTitle => 'Beta 測試通道與 SMAPI 4.5.2.5-beta1';

  @override
  String get v101BetaChannelNotes =>
      '關於軟體頁連續點擊 5 次應用圖示可憑內測口令開啟/退出 Beta 通道；同步適配 SMAPI 4.5.2.5-beta1（PC 1.6 選單墊片、音樂 OGG 串流解碼、45 秒解碼紋理快取、精簡核心包及回前景主執行緒安全排程）與 Custom Museum Framework 相容性補丁。';

  @override
  String get v101BetaUiTitle => '字體大小滑桿與全域自動捲動';

  @override
  String get v101BetaUiNotes =>
      '外觀設定新增 0.80x–2.00x 啟動器字體大小滑桿與即時預覽；重構並全量接入 AutoMarqueeText，單行文字超出可用寬度時自動往返捲動。';

  @override
  String get v101BetaFixesTitle => '存檔匯入與細節修復';

  @override
  String get v101BetaFixesNotes =>
      '修復從重新命名或含時間戳備份資料夾匯入存檔時的主存檔名稱辨識，修正正式版更新日誌標籤顯示並補充 Custom Museum Framework 相容規則。';

  @override
  String get browseModsOnline => '線上取得模組';

  @override
  String get updatingFromGitHub => '正在從 GitHub 下載並安裝更新…';

  @override
  String directUpdateInstalled(String name) {
    return '已更新 $name';
  }

  @override
  String get v101Beta2LoadingTitle => '全新深色載入儀表板與即時進度';

  @override
  String get v101Beta2LoadingNotes =>
      '重製遊戲啟動載入介面為深色雙欄排版，顯示啟動階段、分段進度條、已用時長、警告/錯誤計數與 100 行彩色即時 SMAPI 日誌；搭配 SMAPI 4.5.2.5-beta2 結構化進度回報，退場自動釋放全部檢視快取。';

  @override
  String get v101Beta2BrowserTitle => '內建模組瀏覽器與 GitHub 一鍵更新';

  @override
  String get v101Beta2BrowserNotes =>
      '模組管理頁新增內建輕量瀏覽器（即時同步啟動器 MD3 主題色、點頂欄膠囊可輸入 Nexus 尾號直達下載頁與長按複製連結、攔截 .zip/.7z/.rar 下載並自動接管安裝、內建斷網/逾時提示頁）；GitHub Release 模組支援一鍵下載並原地更新。';

  @override
  String get v101Beta2FixesTitle => '相容基線更新與細節最佳化';

  @override
  String get v101Beta2FixesNotes =>
      '更新內建模組相容基線至 2026.12.22.2，補齊外部壓縮檔分享 MIME 辨識（application/x-zip-compressed），並清理啟動器編譯告警。';

  @override
  String get syncModConfigTitle => '同步修改模組設定（config.json）';

  @override
  String syncModConfigSubtitle(String bindingKey) {
    return '修改按鍵後自動寫入 $bindingKey';
  }

  @override
  String syncedModConfigToast(String value) {
    return '已同步寫入模組設定：$value';
  }

  @override
  String get syncModConfigSkippedToast => '已儲存螢幕按鍵（未找到可同步的模組設定項目）';

  @override
  String get importMenuTitle => '選擇匯入類型';

  @override
  String get importOptionModTitle => '安裝模組';

  @override
  String get importOptionModSub => '標準模組壓縮檔（含 manifest.json），支援自動辨識';

  @override
  String get importOptionPortraitTitle => '匯入高清肖像';

  @override
  String get importOptionPortraitSub => '專為 Portraiture 頭像包設計，自動歸檔套系並支援管理';

  @override
  String get importOptionTranslationTitle => '匯入漢化包';

  @override
  String get importOptionTranslationSub => '文字 i18n 或圖片漢化包，自動配對對應模組並防升級遺失';

  @override
  String get importOptionOverlayTitle => '覆蓋資源到指定模組';

  @override
  String get importOptionOverlaySub => '先選目標模組，再替換貼圖、地圖或音訊等自訂資源';

  @override
  String get portraitSheetDesc =>
      '自動歸檔至 Portraiture/Portraits/<套系名>/，遊戲內按 P 鍵切換畫風；若所選包為標準 CP 內容包會自動按模組安裝。';

  @override
  String get portraitMissingTitle => '尚未安裝 Portraiture 前置';

  @override
  String get portraitMissingBody =>
      '匯入非內容包的高清肖像需要先安裝 Portraiture 模組（Nexus #999）。裝好後回到這裡即可一鍵匯入並管理多套畫風。';

  @override
  String get portraitDisabledWarning =>
      '偵測到 Portraiture 目前處於停用狀態，匯入後請在模組清單中啟用它才能在遊戲中生效。';

  @override
  String get portraitDownloadAction => '前往下載 Portraiture';

  @override
  String get portraitPackNameLabel => '肖像套系名稱（選填）';

  @override
  String get portraitPackNameHint => '留空將自動依壓縮檔或資料夾名歸檔';

  @override
  String get portraitPickFilesAction => '選擇頭像壓縮檔或 PNG 圖片';

  @override
  String portraitInstalledPacks(int count) {
    return '已安裝肖像套系（$count）';
  }

  @override
  String portraitImageCount(int count) {
    return '$count 張肖像圖片';
  }

  @override
  String get portraitDeleteTitle => '刪除肖像套系？';

  @override
  String portraitDeleteConfirm(String name) {
    return '將刪除「$name」及其全部肖像圖片，此操作不可復原。';
  }

  @override
  String portraitDeletedToast(String name) {
    return '已刪除肖像套系「$name」';
  }

  @override
  String get pickOverlayTargetTitle => '選擇要覆蓋資源的模組';

  @override
  String get v101Beta3ImportTitle => '模組分類匯入與高清肖像管理';

  @override
  String get v101Beta3ImportNotes =>
      '模組頁「+」升級為 4 項分類匯入選單（安裝模組 / 匯入高清肖像 / 匯入漢化包 / 覆蓋資源到指定模組）；新增 Portraiture 高清肖像專屬面板，支援前置偵測、自動歸檔套系、管理刪除與升級防遺失，並獨立區分肖像、覆蓋資源與漢化匯入提示。';

  @override
  String get v101Beta3KeysTitle => '螢幕按鍵推薦與設定連動';

  @override
  String get v101Beta3KeysNotes =>
      '螢幕按鍵推薦與白名單新增 VolumeUp、VolumeDown 等常用按鍵；橫屏編輯關聯模組的快速鍵時預設支援同步寫回對應模組的 config.json（自動保留手把副綁定）。';

  @override
  String get v101Beta3FixesTitle => '方案打包與 SMAPI 4.5.2.5-beta3 修復';

  @override
  String get v101Beta3FixesNotes =>
      '修復模組方案打包去敏誤過濾正常模組資源檔案的問題；同步 SMAPI 4.5.2.5-beta3 修復部分漢化/自訂農場介面按鈕文字缺少底線導致的點擊閃退。';

  @override
  String get v101Beta4BundleTitle => '多元件合集漢化與主頁提示修復';

  @override
  String get v101Beta4BundleNotes =>
      '支援自動辨識並拆分 SVE 等多元件合集漢化包，逐一比對寫入對應模組的 i18n 目錄；修復主頁異常提醒將不相容或缺少補丁的模組誤報為重複安裝的問題；模組頁展開新詳情面板時自動收回前一個面板。';

  @override
  String get v101Beta4PluginsTitle => '更多戒指與自訂背包框架適配';

  @override
  String get v101Beta4PluginsNotes =>
      '相容列表新增 WearMoreRingsFix（直接相容原版 PC 更多戒指）與 Beta 測試補丁 CustomBackpackFix（支援自訂背包框架與 Pack Collection 等擴充背包套件）。';

  @override
  String get v101BrowserTitle => '內建線上模組瀏覽器與一鍵安裝';

  @override
  String get v101BrowserNotes =>
      '新增內建 Nexus Mods 瀏覽器，支援輸入 Nexus 編號直達模組頁、自動攔截下載壓縮包並保留原有設定一鍵安裝，同時最佳化網路異常提示。';

  @override
  String get v101ImportTitle => '分類匯入、高畫質肖像專管與合集中文化拆分';

  @override
  String get v101ImportNotes =>
      '安裝入口重構為模組／中文化／高畫質肖像／資源覆蓋四分類；內建 Portraiture 高畫質肖像包專管與停用提醒；自動拆分 SVE 等多元件合集中文化套件並精準寫入各模組的 i18n 目錄。';

  @override
  String get v101PluginsTitle => 'SMAPI 4.5.2.6 與 22 項相容性補丁';

  @override
  String get v101PluginsNotes =>
      'SMAPI 升級至 4.5.2.6（選單墊片、音樂串流解碼、45 秒有界貼圖快取、結構化進度回報與精簡核心包）；正式上線 WearMoreRingsFix（相容原版 PC 更多戒指）、CustomBackpackFix（擴充背包分頁）與 CustomMuseumFrameworkFix，並修復 CJB 垃圾桶衝突與多人連線本機模組辨識異常。';

  @override
  String get v101PolishTitle => '大字體調整、新版啟動看板與全面打磨';

  @override
  String get v101PolishNotes =>
      '新增 0.8x–2.0x 全域字體縮放、全域文字自動跑馬燈與大字體版面適配；重製跟隨主題色的原生啟動載入看板；橫螢幕按鍵改鍵支援保留註解同步模組 config.json；模組頁支援下拉聯動重新整理相容庫與單卡片展開收合。';

  @override
  String patchFilterAll(int count) {
    return '全部 ($count)';
  }

  @override
  String patchFilterModFixes(int count) {
    return '模組修復 ($count)';
  }

  @override
  String patchFilterEnhancements(int count) {
    return '功能增強 ($count)';
  }

  @override
  String get showAllPatches => '檢視全部';

  @override
  String get translateConfigKeys => '翻譯選項名';

  @override
  String get showOriginalConfigKeys => '僅顯示原文';

  @override
  String get starterGuideTitle => '新手引導';

  @override
  String get starterGuideSubtitle => '分步高光認識啟動器的核心功能入口';

  @override
  String get guideSkip => '略過';

  @override
  String get guidePrevious => '上一步';

  @override
  String get guideNext => '下一步';

  @override
  String get guideFinish => '開始體驗';

  @override
  String guideStepProgress(int current, int total) {
    return '$current / $total';
  }

  @override
  String get guideStepStartTitle => '一鍵啟動與方案切換';

  @override
  String get guideStepStartDesc =>
      '先確認遊戲與 SMAPI 已就緒，點這裡就能直接啟動遊戲；點上方的方案欄還能隨時切換不同模組組合或純淨原版。';

  @override
  String get guideStepSmapiCoreTitle => '安裝與更新 SMAPI';

  @override
  String get guideStepSmapiCoreDesc =>
      '在這裡可以一鍵線上下載或更新 SMAPI 核心，也支援從本機匯入 SMAPI 壓縮檔，遇到異常時可在此修復遊戲檔案。';

  @override
  String get guideStepSmapiToolsTitle => '相容性補丁與日誌排查';

  @override
  String get guideStepSmapiToolsDesc =>
      'Android 遊玩 PC 模組所需的相容性補丁都在這裡安裝與更新；若遊戲閃退或模組報錯，可前往「日誌與排查」檢視原因或使用 AI 診斷。';

  @override
  String get guideStepModsTitle => '取得與匯入模組';

  @override
  String get guideStepModsDesc =>
      '這三個按鈕分別對應：內建瀏覽器逛 Nexus Mods（支援背景下載）、檢視下載管理，以及匯入本機模組／中文化／高畫質肖像壓縮檔。';

  @override
  String get guideStepSavesTitle => '匯入與管理存檔';

  @override
  String get guideStepSavesDesc =>
      '點這裡可匯入外部存檔壓縮檔；展開任一存檔卡片即可隨時備份、匯出分享，或綁定指定模組方案啟動。';

  @override
  String get guideStepSettingsTitle => '更多設定與重看引導';

  @override
  String get guideStepSettingsDesc =>
      '外觀字體、下載鏡像源、AI 診斷設定與遠端連線都在設定頁調整；日後忘記功能位置時，可在「關於」頁面隨時重看新手引導。';

  @override
  String get onboardingPluginsTitle => '推薦相容性補丁';

  @override
  String get onboardingPluginsAdvice =>
      '以下補丁獨立於遊戲本體，勾選後將在進入主介面時從鏡像源自動安裝，後續可在「SMAPI → 相容性補丁」隨時開關或移除。特定模組修復補丁會在匯入對應模組時自動提示安裝。';

  @override
  String get onboardingPluginsRecommendedSection => '推薦安裝（預設勾選）';

  @override
  String get onboardingPluginsOptionalSection => '按需選裝';

  @override
  String get onboardingPluginInstalledTag => '已安裝';

  @override
  String get onboardingPluginScreenKeyTitle => '螢幕快捷鍵';

  @override
  String get onboardingPluginScreenKeyDesc => '在遊戲畫面加入自訂虛擬按鍵，適配需要快捷鍵的 PC 模組。';

  @override
  String get onboardingPluginMenuAutoFitTitle => '模組介面自動縮放';

  @override
  String get onboardingPluginMenuAutoFitDesc => '自動將超出手機螢幕的電腦版模組視窗等比縮進螢幕置中。';

  @override
  String get onboardingPluginMobileUiTitle => 'Mod 介面觸控與鍵盤適配';

  @override
  String get onboardingPluginMobileUiDesc => '為第三方模組補齊軟鍵盤輸入、觸控捲動、剪貼簿與缺少的返回鍵。';

  @override
  String get onboardingPluginTitleExitTitle => '主介面退出按鈕';

  @override
  String get onboardingPluginTitleExitDesc => '在遊戲標題頁右下角增加退出按鈕，一鍵安全返回啟動器。';

  @override
  String get onboardingPluginSmartSaveTitle => '智慧存檔';

  @override
  String get onboardingPluginSmartSaveDesc => '白天探索、下礦隨時儲存獨立快存，不覆蓋早上 6 點主檔。';

  @override
  String get onboardingPluginHeavyPerfTitle => '重型模組最佳化';

  @override
  String get onboardingPluginHeavyPerfDesc => '最佳化大型模組高頻計算並自動回收閒置貼圖記憶體，減少閃退。';

  @override
  String get onboardingPluginCoopTitle => '多人連線增強';

  @override
  String get onboardingPluginCoopDesc => '需要區域網路或異地多人連線時選裝，解鎖主介面「合作」入口。';

  @override
  String get onboardingPluginJoypadTitle => '虛擬輪盤增強';

  @override
  String get onboardingPluginJoypadDesc => '習慣使用虛擬搖桿與增強輪盤操作（含 360° 彈弓瞄準）時選裝。';

  @override
  String onboardingInstallAndStart(int count) {
    return '安裝並開始 ($count)';
  }

  @override
  String onboardingPluginsInstallingToast(int count) {
    return '正在背景安裝 $count 個推薦相容性補丁…';
  }

  @override
  String onboardingPluginsInstalledToast(int count) {
    return '已自動安裝 $count 個相容性補丁';
  }

  @override
  String onboardingPluginsPartialToast(int installed, int failed) {
    return '已安裝 $installed 個補丁，$failed 個未能下載（可稍後於相容性補丁頁重試）';
  }

  @override
  String backingUpFile(Object batchPrefix, Object fileName) {
    return '正在備份$batchPrefix：$fileName';
  }

  @override
  String backingUpArchive(Object batchPrefix) {
    return '正在備份$batchPrefix…';
  }

  @override
  String exportingFile(Object batchPrefix, Object fileName) {
    return '正在匯出$batchPrefix：$fileName';
  }

  @override
  String exportingArchive(Object batchPrefix) {
    return '正在打包整合包$batchPrefix…';
  }

  @override
  String restoringFile(Object fileName) {
    return '正在還原：$fileName';
  }

  @override
  String get restoringArchive => '正在還原備份…';

  @override
  String get processingTask => '正在處理檔案，請稍候…';

  @override
  String get largePackHint => '大型檔案壓縮打包耗時較長，請耐心等待，期間請勿關閉啟動器';

  @override
  String get v102DownloadsTitle => '背景模組下載管理、3 層原生堆疊與沉浸式雙語翻譯';

  @override
  String get v102DownloadsNotes =>
      '內建瀏覽器下載升級為背景佇列（支援去重、取消、重試、自訂目錄與已安裝自動比對），Android 16+ 支援即時進度膠囊通知；下載管理重構為獨立 3 層原生返回堆疊；簡體中文介面新增 Nexus 網頁沉浸式雙語翻譯。';

  @override
  String get v102GuideProgressTitle => '全新新手引導、大型檔案即時進度條與設定編輯器升級';

  @override
  String get v102GuideProgressNotes =>
      '首次嚮導新增推薦相容性補丁勾選頁與 6 步跨分頁聚光燈高光引導（可於關於頁重看）；批次備份、整合包匯出與還原備份均支援全域頂層即時進度條；設定編輯器支援字串布林開關與雙語選項名，模組升級自動保留手動中文語系檔。';

  @override
  String get v102SmapiTitle => 'SMAPI 4.5.2.7 通用 PC→Android 重寫管線與宿主加固';

  @override
  String get v102SmapiNotes =>
      '升級 SMAPI 核心至 4.5.2.7，新增通用 PC→Android IL 重寫規則與全套桌面端墊片並公開墊片類別可見性，大幅提升原版 PC 模組直裝相容率；同步最佳化補丁重寫時機與存檔歸檔競態。';

  @override
  String get v102PluginsTitle => '光影行動最佳化、虛擬輪盤游標與全量相容性補丁升級';

  @override
  String get v102PluginsNotes =>
      '正式上線光影模組行動最佳化（SDV-Radiance）與虛擬輪盤增強（含搖桿共存虛擬滑鼠游標）；MobileModUiFix 新增表情輪盤長按自訂與 AT 工具全觸控適配；公共庫 Shared 與 9 項核心補丁同步加固。';
}
