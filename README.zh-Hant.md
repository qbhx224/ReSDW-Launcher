<div align="center">

# ReSDW Launcher

**面向 Android 的《星露谷物語（Stardew Valley）》模組啟動器**

基於 **.NET 9 for Android + Flutter Impeller（Material 3）+ Rust + SMAPI-Android + SDWModFixes** 建構

[![Version](https://img.shields.io/badge/version-v1.0.2-2f6f4e?style=flat-square)](https://github.com/qbhx224/ReSDW-Launcher/releases)
[![Android](https://img.shields.io/badge/Android-9.0%2B%20(API%2028%2B)%20%7C%20arm64--v8a-3ddc84?style=flat-square)](#執行環境需求與首次啟動)
[![Game](https://img.shields.io/badge/Stardew%20Valley-1.6.15.3%2B-f4a261?style=flat-square)](#執行環境需求與首次啟動)
[![License](https://img.shields.io/badge/License-GPLv3-blue?style=flat-square)](./LICENSE)

[简体中文](./README.md) · **繁體中文** · [English](./README.en.md)

</div>

---

## 專案簡介

**ReSDW Launcher** 是一款專為 Android 平台打造的《星露谷物語》模組啟動器。採用 **UI 主程序與獨立 `:game` 遊戲程序徹底隔離** 的雙程序架構，將所有模組、存檔、備份與設定統一託管於應用程式私有空間內，無需額外儲存權限即可完成模組安裝、設定編輯、存檔保護、日誌排錯與連線體驗。

> 本專案不包含任何《星露谷物語》原版遊戲本體檔案。啟動前請先在裝置中安裝受支援版本的《星露谷物語》原版遊戲（`1.6.15.3` 及以上版本）。

> [!WARNING]
> **請勿為更新啟動器直接解除安裝舊版。** 解除安裝或清除應用程式資料可能同時刪除存檔、模組與應用內備份。請先把重要資料匯出到啟動器之外，並確認匯出的檔案能找到。日常更新建議直接覆蓋安裝。

---

## 核心功能

### 1. 模組與方案管理
- **內建瀏覽器與背景下載管理**：內建 Nexus Mods 瀏覽器（支援編號直達與簡體中文沉浸式雙語網頁翻譯），攔截下載自動進入背景佇列（支援去重、自訂目錄、Android 16+ 即時進度膠囊通知、已安裝自動比對與原生 3 層返回堆疊）。
- **多格式分類匯入與語系保護**：內建 Rust 原生解壓核心，支援 `.zip` / `.7z` / `.rar` 依「模組 / 中文化 / 高畫質肖像 / 資源覆蓋」分類匯入，支援 GBK / GB18030 編碼、SVE 等多元件合集中文化自動拆分，升級模組時自動保留設定與手動中文語系檔，並自動攔截不相容 XNB 包。
- **視覺化設定編輯**：內建 `config.json` 圖形化設定編輯器與原始碼編輯模式，支援字串布林開關、本機 `i18n` 選項名讀取與一鍵雙語翻譯英文鍵名。
- **模組方案與大型檔案即時進度**：支援多套模組方案一鍵切換與螢幕按鍵 1:1 連動；批次備份、匯出整合包（可選附帶存檔、按鍵與補丁設定）與還原備份均支援全域頂層即時進度條。
- **線上更新與相容性檢查**：支援檢查模組更新（含批次忽略）與離線／線上模組相容性基線檢查，提前標出衝突模組或缺少的相容性補丁。

### 2. SMAPI 核心與 Android 相容性補丁
- **官方三線路線上分發**：透過 [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) 提供 Cloudflare R2 + 騰訊 CNB + GitHub Raw 三線路測速與容災下載，全量封包均提供 SHA-256 完整性校驗；配套 **SMAPI Android 4.5.2.7** 通用 PC→Android IL 重寫管線與桌面端墊片。
- **相容性補丁外掛化管理**：透過線上倉庫持續提供**可按需下載**的行動端相容性補丁（支援分類篩選，詳見 [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes)，首次嚮導亦可按需勾選推薦基礎補丁），基於 `info.json` Schema 自動渲染設定表單，涵蓋：
  - `SDV-Radiance` 光影行動最佳化、`LookupAnything`、`GenericModConfigMenu` / `CjbItemSpawner` / `FashionSense` / `SpaceCore` / `FarmTypeManager` / `SVE` / `Sunberry Village` / `WearMoreRings` / `CustomBackpackFramework` / `MobilePhone` 等熱門大型模組適配；
  - **虛擬輪盤增強與虛擬滑鼠游標**：重製搖桿與 A/B 鍵（含 360° 彈弓瞄準與智慧切工具），內建可一鍵切換的搖桿共存虛擬滑鼠游標；
  - **智慧存檔**：日間獨立即時存檔與每日清晨原子防損備份；
  - **螢幕快捷鍵**：橫螢幕 1:1 視覺化按鍵編輯器，支援掃描模組熱鍵點選增刪；
  - **重型模組最佳化**：針對行動端大模組包的記憶體與影格率最佳化；
  - **多人連線增強**：區域網路探索、Mod 一致性檢查與遠端連線房間接入。

### 3. 存檔與備份中心
- **獨立備份與安全還原**：支援隨時對存檔與模組建立、還原、匯出分享或刪除備份，採用原子寫入與校驗機制降低損壞風險。
- **原版遊戲隔離**：僅唯讀提取遊戲執行所需組件與資源至啟動器私有目錄，不篡改裝置中已安裝的原版遊戲。
- **外部留檔建議**：應用內備份適合還原遊戲進度。解除安裝、清除資料、換機或恢復原廠設定前，請先匯出重要存檔與模組並另行保留所需設定；換機或重置手機時，請把匯出檔案複製到電腦、其他裝置或可靠的雲端，並在目標位置確認檔案完整。

### 4. 日誌解析與 AI 排錯（BYOK）
- **本機常見報錯解讀**：自動分析 `SMAPI-latest.txt`，依層級篩選並標示缺少前置、版本衝突與當機堆疊。
- **自備 API 診斷（BYOK）**：支援在設定中填寫 DeepSeek、Kimi 或任意 OpenAI 相容介面並拉取上游模型清單，診斷結果依日誌指紋本機快取複用；同時支援一鍵複製提示詞並優先喚起手機端豆包／DeepSeek App。
- **一鍵匯出脫敏診斷報告**：打包啟動器日誌、當機紀錄、SMAPI 日誌與裝置摘要，自動隱藏敏感路徑與金鑰，方便回報排查。

### 5. 遠端連線（Beta，預設關閉）
- 於 **「設定 → 遠端連線 (Beta)」** 手動開啟後，啟動頁會顯示連線入口。
- **使用前提**：房主與隊友皆需安裝並啟用相容性補丁「多人連線增強（`MobileCoopEnhancer`）」`2.1.0` 及以上版本，並在補丁設定中開啟遠端連線開關。
- 整合 **EasyTier v2.6.4**，採用雙端 `no_tun` 架構，**不佔用 Android `VpnService` 槽位**，避免與其他代理／加速器衝突。
- 支援產生房間邀請碼直連／中繼互通（邀請碼於房間關閉前持續有效，請僅私下分享給好友），內建公共中繼節點，支援 **智慧選點 / 優先自訂 / 僅自訂** 三種策略與 Docker 自建節點指南。
- 組網成功後，房主需啟動遊戲並於「合作」模式開啟農場，隊友啟動遊戲後前往「加入」頁進入；內建前置環境檢查與一鍵脫敏 **「連線診斷」**（含遊戲農場 UDP 即時探測）。

### 6. 全棧三語與自適應介面
- 啟動器介面、引導頁、系統提示、AI 排錯提示詞、螢幕按鍵預設方案、遊戲載入畫面及全部相容性補丁全面支援 **简体中文 / 繁體中文 / English**，預設跟隨系統語言並可隨時切換。
- 基於 Material 3 與自適應排版，適配手機直向／橫向與平板雙欄顯示，支援 `0.8x–2.0x` 全域字體縮放、6 步跨分頁聚光燈新手引導、跟隨系統深淺色與多套主題配色。

---

## 執行環境需求與首次啟動

| 項目 | 需求 |
|---|---|
| 作業系統 | Android 9.0 及以上（`minSdkVersion = 28`，`targetSdkVersion = 35`） |
| CPU 架構 | `arm64-v8a`（64 位元 ARM 裝置） |
| 遊戲本體 | 裝置已安裝《星露谷物語》原版遊戲 `1.6.15.3` 及以上版本（辨識 Google Play 與 Samsung Galaxy Store 套件名稱） |
| 權限需求 | 無需「所有檔案存取權」；安裝應用內更新時依系統提示授予「安裝未知應用程式」權限即可 |

### 首次啟動步驟
1. 先確認裝置上的《星露谷物語》原版遊戲可正常開啟，再安裝 ReSDW Launcher。
2. 首次啟動遊戲時請保持連線；若尚未安裝 SMAPI 核心，啟動器會自動嘗試從線上倉庫下載。建議先不裝 Mod，確認能順利進入標題畫面。
3. 返回啟動器，依需求匯入喜歡的 Mod 與前置，再前往 **「SMAPI → 相容性補丁 → 線上資源下載中心」** 按需下載對應補丁。

---

## 技術架構與目錄結構

```text
ReSDW-Launcher/
├── src/
│   ├── ReSDW.Launcher/               # .NET 9 for Android 宿主應用與遊戲執行時期
│   │   ├── Core/                     # 遊戲資源串流提取、Mono.Cecil 重寫、SMAPI 核心管理
│   │   ├── Game/                     # 獨立 :game 程序 SMAPIActivity、載入畫面與效能監控
│   │   ├── Localization/             # C# 宿主三語字串表（host_zh_Hans / zh_Hant / en）
│   │   ├── Native/                   # Rust FFI 與 EasyTier FFI 互操作層
│   │   ├── Services/                 # 模組/存檔/備份/AI排錯/線上倉庫/遠端連線業務服務
│   │   ├── UI/                       # Flutter MethodChannel/EventChannel 橋接與分域 RPC
│   │   └── ThirdParty/               # 開源執行時期組件、原生程式庫與 EasyTier 授權
│   ├── flutter-ui/                   # Flutter Add-to-App 介面模組（Material 3 + Impeller）
│   │   ├── lib/                      # 頁面、API 用戶端、模型、主題、元件與三語 l10n
│   │   └── test/                     # Flutter Widget 與在地化回歸測試（89 項）
│   └── rust-core/                    # Rust 原生加速函式庫（libresdw_core.so）
│       └── src/                      # zip/7z/rar 解壓、XABA 解包與多編碼模組掃描
├── tests/
│   └── ReSDW.Launcher.ManifestTests/ # .NET 單元測試與三語鍵一致性回歸套件
├── scripts/
│   ├── build-release.ps1             # 一鍵建構 Flutter Release AAR + 簽章 APK 並驗證雜湊
│   └── smapi-perf-monitor.py         # 遊戲影格率與記憶體監控輔助腳本
└── LICENSE                           # GNU GPLv3 開源授權條款
```

### 雙程序執行模型
- **主程序（`FlutterLauncherActivity`）**：執行 Flutter UI 與 .NET 業務服務，透過 `MethodChannel` / `EventChannel` 進行非同步 RPC 通訊；開啟遠端連線時透過前景服務 `CoopKeepAliveService` 維持網路連線。
- **遊戲程序（`:game` / `SMAPIActivity`）**：獨立程序載入 MonoGame 與 SMAPI-Android 執行時期，與啟動器 UI 記憶體隔離，離開遊戲後可完整回收程序。

---

## 隱私與連線說明

- **本機優先**：模組、存檔、備份、偏好設定以及你自行填寫的 AI API 金鑰皆保存在本機應用程式私有空間內，不會自動上傳至任何伺服器；不收集個人身分資訊、裝置唯一識別碼、定位或統計廣告資料。
- **更新檢查與連線邊界**：日常遊玩與本機管理皆可離線使用。啟動器會在啟動時檢查版本與 Mod 更新；自動或手動查詢符合條件的 Mod 時，會向 `smapi.io` 傳送 Mod ID、已安裝版本、更新識別碼，以及平台、遊戲與 SMAPI 版本資訊。其餘網路請求僅發生在下載／更新 SMAPI 與補丁、線路測速，以及你主動使用 AI 排錯或遠端連線時。
- **AI 排錯與遠端連線**：API 金鑰僅保存於本機。取得模型清單或使用 AI 排錯時，啟動器會以金鑰向你設定的服務商驗證身分；排錯請求包含脫敏後的診斷摘要，可能附帶已啟用模組的名稱、ID 與版本，請僅設定你信任的服務位址。遠端連線預設關閉，僅在你手動開啟並建立／加入房間時建立加密組網連線。

---

## 從原始碼建構

### 環境相依
- **.NET 9 SDK**（已安裝 `android` workload：`dotnet workload install android`）
- **Flutter SDK**（Dart SDK `^3.13.7`）
- **Android SDK**（API 35）與 **JDK 17**
- *可選*：如需重新編譯 `src/rust-core`，需安裝 Rust 工具鏈、`aarch64-linux-android` target 與 Android NDK

### 1. 設定 Release 簽章（本機建構簽章包時）
```powershell
Copy-Item src\ReSDW.Launcher\signing.local.props.example src\ReSDW.Launcher\signing.local.props
# 編輯 signing.local.props，填入你的 .keystore / .jks 路徑、別名與密碼
```
> 若僅做本機無簽章測試編譯，可在 `dotnet build` 時附加 `-p:AllowUnsignedRelease=true`。

### 2. 一鍵建構 Release APK
```powershell
.\scripts\build-release.ps1
```
腳本會自動執行：
1. 產生 Flutter 多語程式碼並編譯 `flutter_release.aar` 同步至宿主專案；
2. 編譯簽章版 `org.qbhx.resdwlauncher-Signed.apk`；
3. 核對 APK 內 `lib/arm64-v8a/libapp.so` 與 Flutter AAR 的 SHA-256 一致性。

### 3. 執行自動化測試
```powershell
# Flutter 靜態分析與 Widget / 在地化測試
Push-Location src\flutter-ui
flutter gen-l10n
flutter analyze
flutter test
Pop-Location

# .NET 核心邏輯、連線、方案打包與三語鍵回歸測試（可執行測試程式，全部通過回傳結束碼 0）
dotnet run --project tests\ReSDW.Launcher.ManifestTests\ReSDW.Launcher.ManifestTests.csproj -c Release
```

---

## 配套開源倉庫與下載

| 倉庫 | 說明 |
|---|---|
| [`qbhx224/ReSDW-Launcher`](https://github.com/qbhx224/ReSDW-Launcher) | 啟動器主倉庫（本專案，預設分支 `release`） |
| [`qbhx224/SMAPI-Android`](https://github.com/qbhx224/SMAPI-Android) | 面向 ReSDW 的 SMAPI Android 核心分支 |
| [`qbhx224/SDWModFixes`](https://github.com/qbhx224/SDWModFixes) | Android 相容性補丁集與共用程式庫原始碼 |
| [`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry) | 官方三線路線上分發倉庫（APK / SMAPI / 補丁 / 相容基線） |

- **交流與回報**：歡迎在 [GitHub Issues](https://github.com/qbhx224/ReSDW-Launcher/issues) 提交錯誤回報，或加入 [QQ 交流群](https://qm.qq.com/q/gxDHxZ8mE8)。公開回報時建議優先貼出相關報錯片段；如需附帶啟動器「關於軟體 → 一鍵匯出診斷報告」產生的壓縮檔，上傳前請自行核對，避免公開邀請碼、API 金鑰或個人敏感資訊。

---

## 致謝與第三方開源元件

- [Pathoschild / SMAPI](https://github.com/Pathoschild/SMAPI) 與《星露谷物語》Android 移植社群
- [EasyTier](https://github.com/EasyTier/EasyTier)（GNU LGPLv3，完整授權見 [EasyTier-LICENSE.txt](./src/ReSDW.Launcher/ThirdParty/native/EasyTier-LICENSE.txt)）
- [MonoGame](https://github.com/MonoGame/MonoGame)、[Harmony](https://github.com/pardeike/Harmony)、[MonoMod](https://github.com/MonoMod/MonoMod)、[Mono.Cecil](https://github.com/jbevain/cecil)、[SkiaSharp](https://github.com/mono/SkiaSharp)
- Flutter、.NET for Android 與 Rust 開源生態（`zip`、`sevenz-rust`、`unrar-rs`、`lz4_flex`、`rayon`、`encoding_rs`）

---

## 官方免費聲明

ReSDW Launcher 官方版本免費提供。下載安裝與使用無需購買啟用碼、付費入群或贊助解鎖。贊助完全自願，不影響任何功能。

請認準 [ReSDW 專案主頁](https://github.com/qbhx224/ReSDW-Launcher)，警惕冒充官方收費的下載頁面與虛假授權。

本專案不含《星露谷物語》原版遊戲本體，請自行安裝受支援版本的《星露谷物語》原版遊戲。

## 開源協議

ReSDW Launcher 原始碼採用 [GNU GPLv3](./LICENSE) 發佈。SMAPI-Android、SDWModFixes 及其他第三方元件分別遵循各自的授權條款。修改與再分發時，請遵守適用的版權告知、授權與對應原始碼提供要求。

Copyright © 2026 qbhx224 (ReSDW Project). Licensed under GNU GPLv3.
