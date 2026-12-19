<div align="center">

# ReSDW Launcher

**面向 Android 的《星露谷物语（Stardew Valley）》模组启动器**

基于 **.NET 9 for Android + Flutter Impeller（Material 3）+ Rust + SMAPI-Android + SDWModFixes** 构建

[![Version](https://img.shields.io/badge/version-v1.0.0-2f6f4e?style=flat-square)](https://github.com/qbhx224/ReSDW-Launcher/tags)
[![Android](https://img.shields.io/badge/Android-9.0%2B%20(API%2028%2B)%20%7C%20arm64--v8a-3ddc84?style=flat-square)](#运行环境要求)
[![Game](https://img.shields.io/badge/Stardew%20Valley-1.6.15.3%2B-f4a261?style=flat-square)](#运行环境要求)
[![License](https://img.shields.io/badge/License-GPLv3-blue?style=flat-square)](./LICENSE)

简体中文 · 繁體中文 · English

</div>

---

## 项目简介

**ReSDW Launcher** 是一款专为 Android 平台打造的《星露谷物语》模组启动器。它采用 **UI 主进程与独立 `:game` 游戏进程彻底隔离** 的双进程架构，将所有模组、存档、备份与配置统一托管在应用私有空间内，无需额外存储权限即可完成模组安装、配置编辑、存档保护、日志排错与联机体验。

> 本项目不包含任何《星露谷物语》原版游戏本体文件。启动前请先在设备中安装受支持版本的《星露谷物语》原版游戏（`1.6.15.3` 及以上版本）。

---

## 核心功能

### 1. 模组与方案管理
- **多格式一键导入**：内置 Rust 原生解压核，支持 `.zip` / `.7z` / `.rar` 压缩包导入，自动识别嵌套目录与平铺结构，支持 GBK / GB18030 等非 UTF-8 编码汉化模组 `manifest.json` 解析，自动拦截不兼容的 XNB 替换包并给出明确提示。
- **可视化配置编辑**：内置 `config.json` 图形化配置编辑器与源码编辑模式，无需手动翻找目录修改 JSON。
- **模组方案（Profiles）**：支持多套独立模组组合一键切换，并与屏幕快捷键布局 1:1 联动。
- **方案打包与分享**：支持将当前模组方案导出为 `.zip` 分享包，可选附带关联存档（默认不勾选）、屏幕按键方案与白名单兼容性补丁配置；导入前提供体积估算，导入时隔离 `Mods/` 与 `Extras/`、自动跳过同名冲突存档且支持异常回滚。
- **在线更新与兼容性检测**：支持检查模组更新（含批量忽略）与离线/在线模组兼容性基线检测，提前标出冲突模组或缺失的兼容性补丁。

### 2. SMAPI 核心与 19 项安卓兼容性补丁
- **官方三线路在线分发**：通过 [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) 提供 Cloudflare R2 + 腾讯 CNB + GitHub Raw 三线路测速与容灾下载，全量包均做 SHA-256 完整性校验。
- **兼容性补丁插件化管理**：内置配套 19 项面向移动端优化的兼容性补丁（详见 [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes)），基于 `info.json` Schema 自动渲染配置表单，覆盖：
  - `LookupAnything` 移动端适配、`GenericModConfigMenu` / `CjbItemSpawner` / `FashionSense` / `SpaceCore` / `FarmTypeManager` / `SVE` / `Sunberry Village` / `MobilePhone` 等热门大型模组修复；
  - **智能存档**：日间独立即时存档与每日清晨原子防损备份；
  - **屏幕快捷键**：横屏 1:1 可视化按键编辑器，支持扫描模组热键点选增删；
  - **重型模组优化**：针对移动端大模组包的内存与帧率优化；
  - **多人联机增强**：局域网发现、Mod 一致性校验与异地联机房间接入。

### 3. 存档与备份中心
- **独立备份与安全恢复**：支持对存档与模组随时创建、恢复、导出分享或删除备份，采用原子落盘与校验机制降低损坏风险。
- **原版游戏隔离**：仅只读提取游戏运行所需程序集与资源至启动器私有目录，不篡改设备中已安装的原版游戏。

### 4. 日志解析与 AI 排错（BYOK）
- **本地常见报错解读**：自动分析 `SMAPI-latest.txt`，按级别筛选并标注缺失前置、版本冲突与崩溃堆栈。
- **自带 API 诊断（BYOK）**：支持在设置中配置 DeepSeek、Kimi 或任意 OpenAI 兼容接口与上游模型列表拉取，诊断结果按日志指纹本地缓存复用；同时支持一键复制提示词并优先唤起手机端豆包 / DeepSeek App。
- **一键导出脱敏诊断包**：打包启动器日志、崩溃记录、SMAPI 日志与设备摘要，自动隐藏敏感路径与密钥，方便反馈排障。

### 5. 异地联机（Beta，默认关闭）
- 在 **「设置 → 异地联机 (Beta)」** 手动开启后，启动页将显示联机入口。
- 集成 **EasyTier v2.6.4**，采用双端 `no_tun` 架构，**不占用 Android `VpnService` 槽位**，避免与其他代理/加速器冲突。
- 支持生成房间邀请串直连/中继互通，内置国内公共中继节点，支持 **智能选择 / 优先自定义 / 仅自定义** 三种选点策略及 Docker 自建节点指南。
- 内置前置环境检查（SMAPI、多人联机增强插件版本与开关状态）与一键脱敏 **「联机诊断」**（含游戏农场 UDP 实时探测）。

### 6. 全栈三语与自适应界面
- 启动器界面、引导页、系统提示、AI 排错提示词、屏幕按键默认方案、游戏加载遮罩及全部 19 项兼容性补丁均支持 **简体中文 / 繁體中文 / English**，默认跟随系统语言并支持随时切换。
- 基于 Material 3 与自适应布局，适配手机竖屏/横屏及平板双栏显示，支持跟随系统深浅色与多套主题配色。

---

## 运行环境要求

| 项目 | 要求 |
|---|---|
| 操作系统 | Android 9.0 及以上（`minSdkVersion = 28`，`targetSdkVersion = 35`） |
| CPU 架构 | `arm64-v8a`（64 位 ARM 设备） |
| 游戏本体 | 设备已安装《星露谷物语》原版游戏 `1.6.15.3` 及以上版本 |
| 权限需求 | 无需「所有文件访问权限」；安装应用内更新需按系统提示授予「安装未知应用」权限 |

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

- **本地优先**：模组、存档、备份、偏好设置以及你自行填写的 AI API 密钥均保存在应用私有空间内，不会自动上传至任何服务器；不收集个人身份信息、设备唯一标识、定位或统计广告数据。
- **透明联网边界**：日常游玩与本地管理均可离线使用；启动时会静默检查版本更新，其余网络请求仅发生在下载/更新 SMAPI 与补丁、线路测速、检查 Mod 更新，或你主动触发 AI 日志排错（直接发往你配置的第三方接口）与主动开启异地联机时。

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

# .NET 核心逻辑、联机、方案打包与三语键回归测试
dotnet test tests\ReSDW.Launcher.ManifestTests\ReSDW.Launcher.ManifestTests.csproj -c Release
```

---

## 配套开源仓库与下载

| 仓库 | 说明 |
|---|---|
| [`qbhx224/ReSDW-Launcher`](https://github.com/qbhx224/ReSDW-Launcher) | 启动器主仓库（本项目，默认分支 `release`） |
| [`qbhx224/SMAPI-Android`](https://github.com/qbhx224/SMAPI-Android) | 面向 ReSDW 的 SMAPI Android 核心分支 |
| [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes) | 19 项安卓兼容性补丁与公共库源码 |
| [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) | 官方三线路在线分发仓库（APK / SMAPI / 补丁 / 兼容基线） |

- **交流与反馈**：欢迎在 [GitHub Issues](https://github.com/qbhx224/ReSDW-Launcher/issues) 提交 Bug 报告（建议附带启动器「关于软件 → 一键导出诊断包」生成的脱敏报告），或加入 [QQ 交流群](https://qm.qq.com/q/gxDHxZ8mE8)。

---

## 致谢与第三方开源组件

- [Pathoschild / SMAPI](https://github.com/Pathoschild/SMAPI) 与《星露谷物语》安卓移植社区
- [EasyTier](https://github.com/EasyTier/EasyTier)（GNU LGPLv3，许可全文见 [EasyTier-LICENSE.txt](./src/ReSDW.Launcher/ThirdParty/native/EasyTier-LICENSE.txt)）
- [MonoGame](https://github.com/MonoGame/MonoGame)、[Harmony](https://github.com/pardeike/Harmony)、[MonoMod](https://github.com/MonoMod/MonoMod)、[Mono.Cecil](https://github.com/jbevain/cecil)、[SkiaSharp](https://github.com/mono/SkiaSharp)
- Flutter、.NET for Android 与 Rust 开源生态（`zip`、`sevenz-rust`、`unrar-rs`、`lz4_flex`、`rayon`、`encoding_rs`）

---

## 开源协议与非商业分发声明

- **开源协议**：本项目源代码遵循 **GNU General Public License v3.0（GPLv3）** 开源，详见 [LICENSE](./LICENSE)。任何修改、衍生或二次分发本项目代码的行为，**必须同样采用 GNU GPLv3 协议完整开源，并清晰保留原作者（qbhx224 / ReSDW）版权声明与原始仓库出处**。
- **非商业分发声明**：
  - 本启动器及其构建产物**永久免费，仅供《星露谷物语》玩家个人、非商业用途使用**。
  - **严禁任何形式的倒卖、去署名改名套壳、付费搬运、付费整合包捆绑售卖或商业化再分发行为**。
  - 本项目不包含任何游戏本体文件，请先在设备中安装受支持版本的《星露谷物语》原版游戏。

Copyright © 2026 qbhx224 (ReSDW Project). Licensed under GNU GPLv3.
