# HMTrans · HM互传

HMTrans 是 macOS 和 HarmonyOS 之间的局域网文件互传与投屏工具。两端在同一局域网内直接连接，不需要账号或云端中转。

- **Mac**：macOS 26 或更高版本，[下载最新 DMG](https://github.com/LanceC417/HMTrans/releases/latest/download/HMTrans.dmg)。
- **HarmonyOS**：在华为应用市场搜索「HM互传」。仓库代码最低支持 HarmonyOS 6.1（API 23）；商店可用版本和机型以商店显示为准。
- **官网**：[hmt.yopu.dev](https://hmt.yopu.dev/) · [连接排查](https://hmt.yopu.dev/connection-help.html) · [隐私政策](https://hmt.yopu.dev/privacy.html)。

[Mac v0.4.1 发布说明](https://github.com/LanceC417/hmtrans/releases/tag/v0.4.1) · DMG 未经 Apple 公证。升级到安全协议 v2 时，请同时更新两端并重新配对。

## 开始使用

1. 让两端接入同一局域网并打开 HMTrans；Mac 需允许「本地网络」访问。
2. 首次连接在 Mac 输入鸿蒙端显示的六位配对码。以后无需因普通断网或切换 Wi‑Fi 重新配对。安全协议 v2 升级时需双端更新、重新配对一次（不清空历史）。HarmonyOS Build 28 起可在设置里修改设备名称，默认使用设备型号，不再读取系统自定义显示名称。
3. 在连接页选择文件或文件夹发送；Mac 也支持拖放。用「历史」查看进度、暂停、继续及处理记录。
4. 要投屏，在鸿蒙端向已连接的 Mac 发起并同意系统采集提示。Mac 可使用系统全屏、置顶或停止。

## 文档

- [项目与功能边界](docs/项目说明.md)
- [版本历史](docs/版本历史.md) · [v0.3.8 更新说明](docs/release-notes/v0.3.8.md) · [v0.4.0 更新说明](docs/release-notes/v0.4.0.md) · [v0.4.1 更新说明](docs/release-notes/v0.4.1.md)
- [Mac 开发与打包](apps/macos/README.md) · [HarmonyOS 开发与签名](apps/harmonyos/README.md)
- [文档索引与维护规则](docs/README.md)

[MIT 许可证](LICENSE)
