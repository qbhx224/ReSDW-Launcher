import 'dart:async';
import 'package:flutter/material.dart';
import '../api/launcher_api.dart';
import '../models/models.dart';
import '../utils/formatters.dart';

const String kAuthorName = '千杯寒雪';
const String kQqGroupInviteUrl = 'https://qm.qq.com/q/gxDHxZ8mE8';
const String kAuthorGithubUrl = 'https://github.com/qbhx224';

const String kCurrentReleaseVersion = '0.9.0-beta.8';
const String kCurrentReleaseDate = '2026-12-12';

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

const List<ReleaseChangelogEntry> kReleaseChangelogs = [
  ReleaseChangelogEntry(
    version: '0.9.0-beta.8',
    date: '2026-12-12',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: '自定义 AI 日志排错与体验重排',
        detail: '设置页新增「AI 日志排错」，支持配置 DeepSeek、Kimi、硅基流动、智谱 GLM 或自定义 OpenAI 兼容接口并自动拉取模型列表；按日志指纹持久化缓存诊断结果省 token，日志页支持优先唤起豆包 / DeepSeek 客户端。',
      ),
      ReleaseChangelogItem(
        title: '存档安全、备份原子化与启动防误触',
        detail: '隐藏农场恢复清晨备份改为原地恢复并保留 Mod 附加文件；首次导入自动校验主存档文件并点名提示残缺项；手动存档/模组备份改为临时文件写入校验后原子落盘；启动准备期间拦截手动启停或删除模组。',
      ),
      ReleaseChangelogItem(
        title: '平铺压缩包安装与低内存流式解压',
        detail: '修复根目录直接放 manifest.json 的平铺模组压缩包无法安装的问题；Rust 扫描器改为全字段大小写无关解析，首次准备游戏资源改为 64 KiB 流式分块解压，显著降低低内存设备闪退风险。',
      ),
      ReleaseChangelogItem(
        title: '界面精简与配套核心/补丁升级建议',
        detail: '优化设置页全部二级标题单行展示，备份管理页仅保留「存档」与「模组」筛选；升级后建议同步更新 SMAPI 核心至 4.5.2.10，并在「兼容性补丁」更新「重型模组优化」2.2.1、「多人联机增强」2.0.2、「屏幕快捷键」2.2.1、「智能存档」2.0.2 与新增的「Sunberry Village 修复」1.0.0。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.7',
    date: '2026-12-09',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: '界面主题统一与搜索交互修复',
        detail: '统一全站 Material 3 语义色与 14dp 输入框风格，优化深色模式下日志 AI 图标对比度；修复模组页搜索框双边框残留，并在点击空白区域或收起软键盘时自动退出输入焦点。',
      ),
      ReleaseChangelogItem(
        title: '存档与核心可靠性加固',
        detail: '存档恢复与晨档还原改用分段原子覆盖与失败回滚机制，并协同游戏进程互斥锁，避免异常中断造成存档损坏或配置写入冲突。',
      ),
      ReleaseChangelogItem(
        title: '内置离线兼容库更新（2026.12.09.1）',
        detail: '补充 11 款实测确认不兼容手机版的模组提示，并新增 Mobile Phone 模组与「手机模组适配（MobilePhoneFix）」的自动推荐关联。',
      ),
      ReleaseChangelogItem(
        title: '配套核心与兼容性补丁升级建议',
        detail: '升级后建议前往「SMAPI」页更新至 4.5.2.9 核心，并在「兼容性补丁」更新「智能存档」2.0.1、「CJB 物品生成手机适配」2.0.1、「模组界面自动缩放」2.0.4 与新增的「手机模组适配」1.0.0。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.6',
    date: '2026-12-08',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: '智能 Mod 汉化导入与保留',
        detail: '支持直接导入纯 i18n 汉化压缩包或单个 .json 汉化文件，自动识别并匹配已装 Mod（多候选可手动选择）；Mod 原地升级时自动保留汉化，删除时同步清理。',
      ),
      ReleaseChangelogItem(
        title: '旧版 XNB Mod 拦截提醒',
        detail: '导入早期 .xnb 替换文件或纯 XNB 压缩包时自动拒绝并弹窗提示改用 Content Patcher（CP）内容包，不影响正常带 manifest.json 的 CP 模组。',
      ),
      ReleaseChangelogItem(
        title: '更新提醒与主页精简',
        detail: '移除主页「运行环境」常驻的 Mod 更新行，保留顶部新版本横幅；Mod 管理页更新横幅支持一键「忽略这次更新」或「永不提醒这些模组」（删除重装或新装 Mod 仍会正常提醒）。',
      ),
      ReleaseChangelogItem(
        title: '屏幕快捷键全面优化',
        detail: '移除冗余预设并忽略「原版无模组」方案；默认方案及新建方案自动预置「表情（Y）」与「SMAPI 命令」按钮，配合新版「屏幕快捷键」2.2.0 实现中文自适应宽度、自动避让工具栏与打开菜单自动收起。',
      ),
      ReleaseChangelogItem(
        title: '配套核心与补丁升级建议',
        detail: '升级后建议前往「SMAPI」页更新至 4.5.2.8 核心，并在「兼容性补丁」刷新更新「屏幕快捷键」2.2.0 与新增的「额外机器与动物配置修复」1.0.0。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.5',
    date: '2026-12-07',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: '支持 RAR 压缩包直接导入',
        detail: '支持在启动器内选文件或通过外部分享直接导入 .rar（RAR4/RAR5）格式的 Mod、存档与方案压缩包，采用原生 Rust 引擎高速解压。',
      ),
      ReleaseChangelogItem(
        title: '大文件导入进度条与等待提示',
        detail: '导入大型压缩包或批量导入时，界面底部实时显示读取与解压进度条及百分比，不再以为卡死。',
      ),
      ReleaseChangelogItem(
        title: 'Mod 自定义别名与 Nexus 尾号',
        detail: '可为任意 Mod 设置自定义中文别名（支持按别名搜索与排序），展开 Mod 卡片可直接查看并一键复制 Nexus 尾号。',
      ),
      ReleaseChangelogItem(
        title: '优化更新弹窗与启动稳定性',
        detail: '优化发现新版本弹窗的按钮布局，修复部分华为鸿蒙 NEXT 容器环境下的启动兼容问题，增强后台防卡死与异常诊断日志收集。',
      ),
      ReleaseChangelogItem(
        title: '配套核心与补丁升级建议',
        detail: '升级后建议前往「SMAPI」页更新至 4.5.2.7 核心（修复 StardewUI / BirbCore / 秘密纸条框架与多农场排版），并在「兼容性补丁」中更新「模组界面自动缩放」2.0.3 与「Mod 界面触控与键盘适配」1.2.0。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.4',
    date: '2026-12-05',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: '自动检测 Mod 更新',
        detail: '打开启动器会自动检查已装 Mod 是否有新版，首页直接展示提醒，不用一个个手动去查；展开可更新的 Mod 可一键前往下载页，也能选择「这次不更新」或「忽略更新」（随时可恢复提醒）。',
      ),
      ReleaseChangelogItem(
        title: 'Mod 新版适配提醒',
        detail: '为已验证适配的常用 Mod 记录已测版本；如果 Mod 推出尚未在手机上测试的新版，更新前和安装后都会给出温和提示，避免贸然升级遇到闪退或界面异常。',
      ),
      ReleaseChangelogItem(
        title: 'Mod 管理页排版更顺手',
        detail: '统一「Mod 管理」标题大小与右上角加号按钮样式，展开卡片后的操作栏更精简紧凑。',
      ),
      ReleaseChangelogItem(
        title: '配套核心与补丁升级建议',
        detail: '升级后建议前往「SMAPI」页更新至 4.5.2.6 核心（明显减轻发热与卡顿），并在「兼容性补丁」刷新更新「重型模组优化」2.1.0（降低长时间游玩闪退风险）。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.3',
    date: '2026-12-04',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: '在线 Mod 兼容性检查',
        detail: '内置离线基线并支持云端热更：模组页自动标出不兼容或缺少配套补丁的模组，展开可一键禁用模组、一键安装或开启对应兼容性补丁；启动前对高危强退模组弹出确认提醒并支持一键禁用并启动。',
      ),
      ReleaseChangelogItem(
        title: '屏幕快捷键与模组方案联动',
        detail: '模组方案与按键方案自动一对一关联，卸载或关闭模组自动清理对应按键；扫描出的快捷键支持点选切换增删；横屏与游戏内编辑模式均支持拖动总开关整组平移；新增按下后自动收起并默认进游戏收起。',
      ),
      ReleaseChangelogItem(
        title: '模组列表与性能悬浮条优化',
        detail: '新增内容包框架徽章（AT / CP / FS 等）；将游戏内性能悬浮条移至屏幕顶部居中，避开右上角剧情跳过按钮与所有关闭/返回按钮。',
      ),
      ReleaseChangelogItem(
        title: 'SMAPI 4.5.2.5 与新补丁配套',
        detail: '配合 SMAPI 4.5.2.5 支持官方 Nexus 版 SpaceCore 1.28.4、Furniture Framework、Tractor Mod、LookupAnything，并上线「Mod 界面触控与键盘适配」「CJB 物品生成手机适配」「LookupAnything 手机适配」。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.2',
    date: '2026-12-02',
    sectionTitle: '本版本更新内容',
    items: [
      ReleaseChangelogItem(
        title: 'SMAPI 核心更新保护',
        detail: '修复更新或重装 SMAPI 核心时误删 SkiaSharp.dll 导致 StardewUI 等模组无法加载的问题，已受影响的设备将自动补全。',
      ),
      ReleaseChangelogItem(
        title: '后台切回与方案冲突修复',
        detail: '修复游戏仍在后台运行时点击「开始游戏」误报冲突的问题：未切换方案时直接切回前台游戏，切换方案时给出明确提示。',
      ),
      ReleaseChangelogItem(
        title: '编码兼容与报错优化',
        detail: '修复非 UTF-8（GBK / GB18030）编码的汉化模组 manifest.json 被误判为损坏及中文乱码的问题；同步精简错误提示弹窗，去掉冗余技术前缀。',
      ),
      ReleaseChangelogItem(
        title: 'Mod 列表与提示交互优化',
        detail: '优化带 [AT] / [CP] / 【汉化】 前缀的模组头像首字显示与内容包框架徽章；优化弹窗与代码编辑视图下的顶层提示浮窗显示。',
      ),
    ],
  ),
  ReleaseChangelogEntry(
    version: '0.9.0-beta.1',
    date: '2026-12-01',
    sectionTitle: '首次测试版主要功能',
    items: [
      ReleaseChangelogItem(
        title: '双进程架构与自适应界面',
        detail: '启动器与游戏分进程运行，不额外占用游戏内存；支持跟随系统深浅色与壁纸动态取色，手机和平板均可正常排版。',
      ),
      ReleaseChangelogItem(
        title: '一键部署游戏与 SMAPI',
        detail: '自动识别已安装的《星露谷物语》1.6.15.3+ 本体并提取运行资源；内置 CNB / R2 / GitHub 三线路，可一键在线安装和更新 SMAPI 核心。',
      ),
      ReleaseChangelogItem(
        title: '模组与方案管理',
        detail: '支持直接从 QQ、微信或文件管理器把 .zip / .7z 模组包分享到启动器导入；支持多套模组方案切换、批量启停、直接编辑模组配置与缺失依赖提醒。',
      ),
      ReleaseChangelogItem(
        title: '存档管理与备份中心',
        detail: '支持导入、导出、分享、隐藏存档，以及给指定存档绑定模组方案启动；模组和存档均可一键备份并在「设置 → 备份管理」随时恢复。',
      ),
      ReleaseChangelogItem(
        title: '兼容性补丁与虚拟按键',
        detail: '内置兼容性补丁商店（SVE 地图修正、FTM 性能优化、屏幕虚拟按键等），支持可视化配置插件参数与调整按键布局。',
      ),
      ReleaseChangelogItem(
        title: '日志排障与测试诊断包',
        detail: '内置 SMAPI 日志常见报错中文解读和 AI 诊断提示词；遇到问题可在「关于软件」一键导出脱敏诊断包发到测试群反馈。',
      ),
      ReleaseChangelogItem(
        title: '应用内检查更新',
        detail: '支持三线路检测新版本、查看更新日志并在应用内校验下载覆盖安装。',
      ),
    ],
  ),
];

const List<String> kCurrentReleaseNotes = [
  '仅支持 64 位（ARM64）Android 9 及以上设备，需先在手机上安装《星露谷物语》1.6.15.3 及以上版本。',
  '当前为小规模测试版，建议测试前先给重要存档做一次备份。',
];

final RegExp _leadingBulletRe = RegExp(r'^[\s•·\-\*]+');

ReleaseChangelogEntry resolveReleaseChangelog({
  required String activeVersion,
  int? activeVersionCode,
  OnlineLauncherInfo? onlineInfo,
}) {
  final normalizedVersion = activeVersion.trim().isNotEmpty
      ? activeVersion.trim()
      : kCurrentReleaseVersion;

  ReleaseChangelogEntry? localMatch;
  for (final entry in kReleaseChangelogs) {
    if (entry.version.toLowerCase() == normalizedVersion.toLowerCase()) {
      localMatch = entry;
      break;
    }
  }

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
        final date = onlineInfo.publishedAt.trim().isNotEmpty
            ? onlineInfo.publishedAt.trim()
            : (localMatch?.date ?? '');
        return ReleaseChangelogEntry(
          version: normalizedVersion,
          date: date,
          sectionTitle: '本版本更新内容',
          items: parsedItems,
        );
      }
    }
  }

  if (localMatch != null) return localMatch;

  return ReleaseChangelogEntry(
    version: normalizedVersion,
    date: '',
    sectionTitle: '本版本更新内容',
    items: const [
      ReleaseChangelogItem(
        detail: '当前版本暂无本地更新日志，可点击「检查更新」联网获取最新说明。',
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
  final displayVer = (activeVersion != null && activeVersion.trim().isNotEmpty)
      ? activeVersion.trim()
      : kCurrentReleaseVersion;
  final entry = resolveReleaseChangelog(
    activeVersion: displayVer,
    activeVersionCode: activeVersionCode,
    onlineInfo: onlineInfo,
  );
  final metaLabel = entry.date.isNotEmpty ? '小规模测试版 · ${entry.date}' : '小规模测试版';

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.article_outlined, color: cs.primary, size: 22),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('当前版本更新日志', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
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
                                  text: '${item.title}：',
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
              const Divider(height: 18),
              const Text(
                '测试须知',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              for (final note in kCurrentReleaseNotes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $note',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.5),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton.tonal(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('知道了'),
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

class _LauncherUpdateDialogState extends State<_LauncherUpdateDialog> {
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
      _statusText = '正在连接下载线路...';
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
          _statusText = '安装包已下载并通过 SHA-256 校验';
        });
      } else {
        setState(() => _downloading = false);
        widget.onToast('已调起系统安装器');
        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = '$e';
      });
    }
  }

  Future<void> _openPermissionSettings() async {
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openInstallPermissionSettings();
    } catch (e) {
      widget.onToast('无法打开安装权限设置：${formatRpcError(e)}');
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
        widget.onToast('请先在系统设置中开启「允许来自此来源的应用」');
      } else {
        widget.onToast('已调起系统安装器');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = '$e');
    }
  }

  Future<void> _openInBrowser() async {
    final url = _fallbackUrl.isNotEmpty ? _fallbackUrl : widget.info.downloadUrl;
    if (url.isEmpty) {
      widget.onToast('当前暂无可用的浏览器下载链接');
      return;
    }
    LauncherApi.instance.haptic();
    try {
      await LauncherApi.instance.system.openUrl(url);
    } catch (e) {
      widget.onToast('打开浏览器失败：${formatRpcError(e)}');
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
            const Expanded(
              child: Text('发现启动器新版本', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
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
                      info.changelog.trim().isNotEmpty ? info.changelog.trim() : '包含性能优化与问题修复。',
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
                  _statusText.isNotEmpty ? _statusText : '正在下载更新...',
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
                    '安装包已下载并通过 SHA-256 校验。\n请先点击「去开启权限」允许安装未知应用，返回后再点击「继续安装」。',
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
          child: Text(_percent > 0 ? '下载中 $_percent%' : '下载中...'),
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
                  child: const Text('去开启权限'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _retryInstallDownloaded,
                  child: const Text('继续安装'),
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
            child: const Text('稍后'),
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
                child: Text(widget.allowIgnore ? '稍后' : '关闭'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _startUpdate,
                child: const Text('立即更新'),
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
                  label: const Text('浏览器下载'),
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
                  child: const Text('忽略此版本'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
