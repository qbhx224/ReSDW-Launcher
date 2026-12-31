<div align="center">

# ReSDW Launcher

**面向 Android 的《星露谷物语（Stardew Valley）》模组启动器**

基于 **.NET 9 for Android + Flutter Impeller（Material 3）+ Rust + SMAPI-Android + SDWModFixes** 构建

[![Version](https://img.shields.io/badge/version-v1.0.2-2f6f4e?style=flat-square)](https://github.com/qbhx224/ReSDW-Launcher/releases)
[![Android](https://img.shields.io/badge/Android-9.0%2B%20(API%2028%2B)%20%7C%20arm64--v8a-3ddc84?style=flat-square)](#运行环境要求与首次启动)
[![Game](https://img.shields.io/badge/Stardew%20Valley-1.6.15.3%2B-f4a261?style=flat-square)](#运行环境要求与首次启动)
[![License](https://img.shields.io/badge/License-GPLv3-blue?style=flat-square)](./LICENSE)

**简体中文** · [繁體中文](./README.zh-Hant.md) · [English](./README.en.md)

</div>

---

## 项目简介

**ReSDW Launcher** 是一款专为 Android 平台打造的《星露谷物语》模组启动器。它采用 **UI 主进程与独立 `:game` 游戏进程彻底隔离** 的双进程架构，将所有模组、存档、备份与配置统一托管在应用私有空间内，无需额外存储权限即可完成模组安装、配置编辑、存档保护、日志排错与联机体验。

> 本项目不包含任何《星露谷物语》原版游戏本体文件。启动前请先在设备中安装受支持版本的《星露谷物语》原版游戏（`1.6.15.3` 及以上版本）。

> [!WARNING]
> **请勿为更新启动器直接卸载旧版。** 卸载或清除应用数据可能同时删除存档、模组和应用内备份。请先把重要数据导出到启动器之外，并确认导出的文件能找到。日常更新建议直接覆盖安装。

---

## 核心功能

### 1. 模组与方案管理
- **内置浏览器与后台下载管理**：内置 Nexus Mods 浏览器（支持尾号直达与简体中文沉浸式双语网页翻译），拦截下载自动进入后台队列（支持去重、自定义目录、Android 16+ 实时进度胶囊通知、已安装自动比对与原生 3 层返回栈）。
- **多格式分类导入与汉化保护**：内置 Rust 原生解压核，支持 `.zip` / `.7z` / `.rar` 按「模组 / 汉化 / 高清肖像 / 资源覆盖」分类导入，支持 GBK / GB18030 编码、SVE 等多组件合集汉化自动拆分，升级 Mod 时自动保留配置与手动中文汉化，自动拦截不兼容 XNB 包。
- **可视化配置编辑**：内置 `config.json` 图形化配置编辑器与源码编辑模式，支持字符串布尔开关、本地 `i18n` 中文选项名读取与一键双语翻译英文键名。
- **模组方案与大包实时进度**：支持多套模组方案一键切换与屏幕按键 1:1 联动；批量备份、导出整合包（可选附带存档、按键与补丁配置）与恢复备份均支持全局顶层实时进度条。
- **在线更新与兼容性检测**：支持检查模组更新（含批量忽略）与离线/在线模组兼容性基线检测，提前标出冲突模组或缺失的兼容性补丁。

### 2. SMAPI 核心与安卓兼容性补丁
- **官方三线路在线分发**：通过 [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) 提供 Cloudflare R2 + 腾讯 CNB + GitHub Raw 三线路测速与容灾下载，全量包均提供 SHA-256 完整性校验；配套 **SMAPI Android 4.5.2.7** 通用 PC→Android IL 重写管线与桌面垫片。
- **兼容性补丁插件化管理**：通过在线仓库持续提供**可按需下载**的移动端兼容性补丁（支持分类筛选，详见 [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes)，首次向导亦可按需勾选推荐基础补丁），基于 `info.json` Schema 自动渲染配置表单，覆盖：
  - `SDV-Radiance` 光影移动优化、`LookupAnything`、`GenericModConfigMenu` / `CjbItemSpawner` / `FashionSense` / `SpaceCore` / `FarmTypeManager` / `SVE` / `Sunberry Village` / `WearMoreRings` / `CustomBackpackFramework` / `MobilePhone` 等热门大型模组适配；
  - **虚拟轮盘增强与虚拟鼠标光标**：重制摇杆与 A/B 键（含 360° 弹弓瞄准与智能切工具），内置可一键切换的摇杆共存虚拟鼠标光标；
  - **智能存档**：日间独立即时存档与每日清晨原子防损备份；
  - **屏幕快捷键**：横屏 1:1 可视化按键编辑器，支持扫描模组热键点选增删；
  - **重型模组优化**：针对移动端大模组包的内存与帧率优化；
  - **多人联机增强**：局域网发现、Mod 一致性校验与异地联机房间接入。

### 3. 存档与备份中心
- **独立备份与安全恢复**：支持对存档与模组随时创建、恢复、导出分享或删除备份，采用原子落盘与校验机制降低损坏风险。
- **原版游戏隔离**：仅只读提取游戏运行所需程序集与资源至启动器私有目录，不篡改设备中已安装的原版游戏。
- **外部留档建议**：应用内备份适合恢复游戏进度。卸载、清除数据、换机或恢复出厂设置前，请先导出重要存档和模组，另行保留需要的配置。换机或重置手机时，请把导出文件复制到电脑、其他设备或可靠的云端，并在目标位置确认文件完整。

### 4. 日志解析与 AI 排错（BYOK）
- **本地常见报错解读**：自动分析 `SMAPI-latest.txt`，按级别筛选并标注缺失前置、版本冲突与崩溃堆栈。
- **自带 API 诊断（BYOK）**：支持在设置中配置 DeepSeek、Kimi 或任意 OpenAI 兼容接口与上游模型列表拉取，诊断结果按日志指纹本地缓存复用；同时支持一键复制提示词并优先唤起手机端豆包 / DeepSeek App。
- **一键导出脱敏诊断包**：打包启动器日志、崩溃记录、SMAPI 日志与设备摘要，自动隐藏敏感路径与密钥，方便反馈排障。

### 5. 异地联机（Beta，默认关闭）
- 在 **「设置 → 异地联机 (Beta)」** 手动开启后，启动页将显示联机入口。
- **使用前提**：房主与队友均需安装并启用兼容性补丁「多人联机增强（`MobileCoopEnhancer`）」`2.1.0` 及以上版本，并在插件配置中保持异地联机开关开启。
- 集成 **EasyTier v2.6.4**，采用双端 `no_tun` 架构，**不占用 Android `VpnService` 槽位**，避免与其他代理/加速器冲突。
- 支持生成房间邀请串直连/中继互通（邀请串在关闭房间前持续有效，请仅私下分享给好友），内置国内公共中继节点，支持 **智能选择 / 优先自定义 / 仅自定义** 三种选点策略及 Docker 自建节点指南。
- 组网成功后，房主需启动游戏并在「合作」模式中开启农场，队友启动游戏后前往「加入」页进入；内置前置环境检查与一键脱敏 **「联机诊断」**（含游戏农场 UDP 实时探测）。

### 6. 全栈三语与自适应界面
- 启动器界面、引导页、系统提示、AI 排错提示词、屏幕按键默认方案、游戏加载遮罩及全部兼容性补丁均支持 **简体中文 / 繁體中文 / English**，默认跟随系统语言并支持随时切换。
- 基于 Material 3 与自适应布局，适配手机竖屏/横屏及平板双栏显示，支持 `0.8x–2.0x` 全局字体缩放、6 步跨页面聚光灯新手引导、跟随系统深浅色与多套主题配色。

---

## 运行环境要求与首次启动

| 项目 | 要求 |
|---|---|
| 操作系统 | Android 9.0 及以上（`minSdkVersion = 28`，`targetSdkVersion = 35`） |
| CPU 架构 | `arm64-v8a`（64 位 ARM 设备） |
| 游戏本体 | 设备已安装《星露谷物语》原版游戏 `1.6.15.3` 及以上版本（识别 Google Play 与 Samsung Galaxy Store 包名） |
| 权限需求 | 无需「所有文件访问权限」；安装应用内更新需按系统提示授予「安装未知应用」权限 |

### 首次启动步骤
1. 先确认设备上的《星露谷物语》原版游戏可以正常打开，再安装 ReSDW Launcher。
2. 首次启动游戏时请保持联网；若尚未安装 SMAPI 核心，启动器会自动尝试从在线仓库下载。建议先不装 Mod，确认能顺利进入标题页。
3. 返回启动器，按需导入喜欢的 Mod 与前置，再前往 **「SMAPI → 兼容性补丁 → 在线下载中心」** 按需下载对应补丁。

---

## 技术架构与目录结构

```text
ReSDW-Launcher/
├── src/
│   ├── ReSDW.Launcher/               # .NET 9 for Android 宿主应用与游戏运行时
│   │   ├── Core/                     # 游戏资源流式提取、Mono.Cecil 重写、SMAPI 核心管理
│   │   ├── Game/                     # 独立 :game 进程 SMAPIActivity、加载遮罩与性能监控
│   │   ├── Localization/             # C# 宿主三语字符串表（host_zh_Hans / zh_Hant / en）
│   │   ├── Native/                   # Rust FFI 与 EasyTier FFI 互操作层
│   │   ├── Services/                 # 模组/存档/备份/AI排错/在线仓库/异地联机业务服务
│   │   ├── UI/                       # Flutter MethodChannel/EventChannel 桥接与分域 RPC
│   │   └── ThirdParty/               # 开源运行时程序集、原生库与 EasyTier 许可
│   ├── flutter-ui/                   # Flutter Add-to-App 界面模块（Material 3 + Impeller）
│   │   ├── lib/                      # 页面、API 客户端、模型、主题、组件与三语 l10n
│   │   └── test/                     # Flutter Widget 与本地化回归测试（89 项）
│   └── rust-core/                    # Rust 原生加速库（libresdw_core.so）
│       └── src/                      # zip/7z/rar 解压、XABA 解包与多编码模组扫描
├── tests/
│   └── ReSDW.Launcher.ManifestTests/ # .NET 单元测试与三语键一致性测试套件
├── scripts/
│   ├── build-release.ps1             # 一键构建 Flutter Release AAR + 签名 APK 并校验哈希
│   └── smapi-perf-monitor.py         # 游戏帧率与内存监控辅助脚本
└── LICENSE                           # GNU GPLv3 开源协议
```

### 双进程运行模型
- **主进程（`FlutterLauncherActivity`）**：运行 Flutter UI 与 .NET 业务服务，通过 `MethodChannel` / `EventChannel` 进行异步 RPC 通信；在开启异地联机时通过前台服务 `CoopKeepAliveService` 保持网络存活。
- **游戏进程（`:game` / `SMAPIActivity`）**：独立进程加载 MonoGame 与 SMAPI-Android 运行时，与启动器 UI 内存隔离，退出游戏后进程可完整回收。

---

## 隐私与联网说明

- **本地优先**：模组、存档、备份、偏好设置以及你自行填写的 AI API 密钥均保存在本机应用私有空间内，不会自动上传至任何服务器；不收集个人身份信息、设备唯一标识、定位或统计广告数据。
- **更新检查与联网边界**：日常游玩与本地管理均可离线使用。启动器会在启动时检查版本和 Mod 更新；自动或手动查询符合条件的 Mod 时，会向 `smapi.io` 发送 Mod ID、已安装版本、更新标识，以及平台、游戏和 SMAPI 版本信息。其余网络请求仅发生在下载/更新 SMAPI 与补丁、线路测速，以及你主动使用 AI 排错或异地联机时。
- **AI 排错与异地联机**：API 密钥仅保存在本机。获取模型列表或使用 AI 排错时，启动器会用密钥向你配置的服务商验证身份；排错请求包含脱敏后的诊断摘要，可能附带已启用模组的名称、ID 和版本，请只配置你信任的服务地址。异地联机默认关闭，仅在你手动开启并创建/加入房间时建立加密组网连接。

---

## 从源码构建

### 环境依赖
- **.NET 9 SDK**（已安装 `android` workload：`dotnet workload install android`）
- **Flutter SDK**（Dart SDK `^3.13.7`）
- **Android SDK**（API 35）与 **JDK 17**
- *可选*：如需重新编译 `src/rust-core`，需安装 Rust 工具链、`aarch64-linux-android` target 及 Android NDK

### 1. 配置 Release 签名（本地构建签名包时）
```powershell
Copy-Item src\ReSDW.Launcher\signing.local.props.example src\ReSDW.Launcher\signing.local.props
# 编辑 signing.local.props，填入你的 .keystore / .jks 路径、别名与密码
```
> 若仅做本地无签名测试编译，可在 `dotnet build` 时附加 `-p:AllowUnsignedRelease=true`。

### 2. 一键构建 Release APK
```powershell
.\scripts\build-release.ps1
```
脚本会自动执行：
1. 生成 Flutter 多语言代码并编译 `flutter_release.aar` 同步至宿主工程；
2. 编译签名版 `org.qbhx.resdwlauncher-Signed.apk`；
3. 核验 APK 内 `lib/arm64-v8a/libapp.so` 与 Flutter AAR 的 SHA-256 一致性。

### 3. 运行自动化测试
```powershell
# Flutter 静态分析与 Widget / 本地化测试
Push-Location src\flutter-ui
flutter gen-l10n
flutter analyze
flutter test
Pop-Location

# .NET 核心逻辑、联机、方案打包与三语键回归测试（可执行测试程序，全部通过返回退出码 0）
dotnet run --project tests\ReSDW.Launcher.ManifestTests\ReSDW.Launcher.ManifestTests.csproj -c Release
```

---

## 配套开源仓库与下载

| 仓库 | 说明 |
|---|---|
| [`qbhx224/ReSDW-Launcher`](https://github.com/qbhx224/ReSDW-Launcher) | 启动器主仓库（本项目，默认分支 `release`） |
| [`qbhx224/SMAPI-Android`](https://github.com/qbhx224/SMAPI-Android) | 面向 ReSDW 的 SMAPI Android 核心分支 |
| [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes) | 安卓兼容性补丁集与公共库源码 |
| [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) | 官方三线路在线分发仓库（APK / SMAPI / 补丁 / 兼容基线） |

- **交流与反馈**：欢迎在 [GitHub Issues](https://github.com/qbhx224/ReSDW-Launcher/issues) 提交 Bug 报告，或加入 [QQ 交流群](https://qm.qq.com/q/gxDHxZ8mE8)。公开反馈时建议优先贴出相关报错片段；如需附带启动器「关于软件 → 一键导出诊断包」生成的报告，上传前请自行核对，避免公开邀请码、API 密钥或个人敏感信息。

---

## 致谢与第三方开源组件

- [Pathoschild / SMAPI](https://github.com/Pathoschild/SMAPI) 与《星露谷物语》安卓移植社区
- [EasyTier](https://github.com/EasyTier/EasyTier)（GNU LGPLv3，许可全文见 [EasyTier-LICENSE.txt](./src/ReSDW.Launcher/ThirdParty/native/EasyTier-LICENSE.txt)）
- [MonoGame](https://github.com/MonoGame/MonoGame)、[Harmony](https://github.com/pardeike/Harmony)、[MonoMod](https://github.com/MonoMod/MonoMod)、[Mono.Cecil](https://github.com/jbevain/cecil)、[SkiaSharp](https://github.com/mono/SkiaSharp)
- Flutter、.NET for Android 与 Rust 开源生态（`zip`、`sevenz-rust`、`unrar-rs`、`lz4_flex`、`rayon`、`encoding_rs`）

---

## 官方免费声明

ReSDW Launcher 官方版本免费提供。下载安装和使用无需购买激活码、付费入群或赞赏解锁。赞赏完全自愿，不影响任何功能。

请认准 [ReSDW 项目主页](https://github.com/qbhx224/ReSDW-Launcher)，警惕冒充官方收费的下载页面和虚假授权。

本项目不含《星露谷物语》原版游戏本体，请自行安装受支持版本的《星露谷物语》原版游戏。

## 开源协议

ReSDW Launcher 源代码采用 [GNU GPLv3](./LICENSE) 发布。SMAPI-Android、SDWModFixes 及其他第三方组件分别遵循各自的许可证。修改和再分发时，请遵守适用的版权告知、许可和对应源码提供要求。

Copyright © 2026 qbhx224 (ReSDW Project). Licensed under GNU GPLv3.
