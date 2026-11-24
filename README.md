# ReSDW Launcher

面向 Android 11–17 的新一代《星露谷物语（Stardew Valley）》模组启动器，基于 **.NET 9 for Android + Flutter Impeller（Material 3 / Liquid Glass）+ SMAPI-Android + SDWModFixes** 构建。

## 核心特性

- **零额外权限 / 独立应用空间**：免 Root、免 Shizuku、无需「所有文件访问权限」，安装即用。
- **独立 `:game` 进程隔离与 16 KB 页对齐**：全量 17/17 原生 `.so` 通过 Android 16/17 16 KB ELF 页对齐校验；支持稳态 60 FPS 与后台轻量监控。
- **插件化兼容生态（前后端与插件彻底解耦）**：支持基于 `info.json` Schema 自动渲染插件配置表单、全屏横屏 1:1 屏幕快捷键编辑器、日间独立即时存档与清晨防损备份。
- **官方三线路在线分发仓库**：[`qbhx224/resdw-registry`](https://github.com/qbhx224/resdw-registry)（Cloudflare R2 + 腾讯 CNB + GitHub Raw 三线容灾，全量 SHA-256 校验）。

---

## 开源协议与非商业分发声明（License & Notice）

- **开源协议**：本项目源代码遵循 **GNU General Public License v3.0（GPLv3）** 开源，详见根目录 [LICENSE](./LICENSE)。
  - 任何修改、衍生或二次分发本项目代码的行为，**必须同样采用 GNU GPLv3 协议完整开源，并清晰保留原作者（qbhx224 / ReSDW）版权声明与原始仓库出处**。
- **非商业分发声明**：
  - 本启动器及其配套构建产物**仅供《星露谷物语》正版玩家免费、个人、非商业用途使用**。
  - **严禁任何形式的倒卖、去署名改名套壳、付费搬运、付费整合包捆绑售卖或任何商业化再分发行为**。
  - 本项目不包含任何《星露谷物语》游戏本体文件，请支持并安装官方正版游戏（需要 `1.6.15.3` 及以上版本）。

Copyright © 2026 qbhx224 (ReSDW Project). Licensed under GNU GPLv3.
