# 开源截图工具调研

调研日期：2026-12-07。数据来自各项目的 GitHub 仓库、README、源码和官网。

## 结论

- 作者的需求（钉图、标注、提取文字、录屏带系统声音和麦克风、导出视频和 GIF、全部本地处理）已被 capcap、Capso、Snapzy 三个开源项目基本覆盖。几个项目都没有的只有 **WebP 动图导出**。
- 交互分两派：**选区里直接标注**（capcap，类似 Snipaste）和**截完先弹卡片、再开独立编辑窗口**（Capso、Snapzy，类似 CleanShot X）。
- 自己做的价值在于：交互按自己的习惯定、只留需要的功能、练习用 AI 完成完整项目。决定见 [D-002](../decisions.md#d-002-从零写需要时借用-mitbsd-许可的代码)。

## 需求覆盖

| | capcap | Capso | Snapzy | OhMyShot | QuickRecorder |
|---|---|---|---|---|---|
| 钉图 | 有 | 有，可锁定、鼠标穿透 | 有 | 有，可恢复最近关闭的 5 张 | 无 |
| 标注（框、箭头、马赛克） | 有，画完可拖动、旋转 | 有 | 有，可自动识别敏感信息打码 | 有 | 无 |
| 提取文字 | 本机识别，可本机翻译 | 本机识别，可翻译 | 本机识别，也可接 AI 接口 | 可按文字搜历史，识别表格和公式 | 无 |
| 录屏＋系统声音＋麦克风 | 有 | 有，另有摄像头画中画 | 有 | 有，另有点击和按键显示 | 有 |
| 导出视频 | MP4 | MP4，带剪辑器 | MP4、MOV，带剪辑器 | MP4，带剪辑器 | MP4、MOV |
| 导出 GIF | 有 | 有 | 有 | 有 | 未确认 |
| 导出 WebP 动图 | 无 | 无 | 无（只能存 WebP 静图） | 无 | 无 |
| 联网情况 | 不收集使用数据；可选上传到自己的图床 | 未见使用统计；可选上传 | 声明不收集使用数据；可选上传 | **默认开启匿名使用统计**，可关 | — |
| 交互方式 | 选区里直接标注 | 两种都有 | 截后卡片 → 独立编辑窗口 | 截后卡片 → 编辑 | 录屏面板 |
| 最低系统 | macOS 14 | macOS 15 | macOS 13 | macOS 26，仅 Apple 芯片 | macOS 12.3 |
| 许可证 | MIT | MIT | BSD-3 | GPL-3.0 | AGPL-3.0 |
| Swift 代码量 | 3.1 MB | 2.7 MB | 12.2 MB | 10.9 MB | 0.3 MB |
| 活跃度 | 2026-03 开源，18 人参与，97 个版本 | 2026-04 开源，22 人参与，68 个版本 | 2026-01 开源，39 人参与，100+ 个版本 | 2026-10 开源，5 人参与，11 个版本 | 2025-06 后无新版本 |
| GitHub 星标 | 1.2k | 1.6k | 3.7k | 0.7k | 8.8k |

## 各项目要点

### capcap（[GitHub](https://github.com/realskyrin/capcap)）

- 双击 ⌘ 截图，框选后工具栏贴在选区下方，右侧竖排上传、保存、钉图、取消、确认。最接近「原地完成」。
- 不依赖第三方库，AppKit 原生界面。
- 底部一排 20 多个图标都没有文字说明，工具偏多。
- 发布包只用作者自己的证书签名，没有经过苹果公证，和 Stillcap 将来的发布方式一样。
- 截图：[选区内标注](https://github.com/realskyrin/capcap/blob/main/images/editor.png)、[窗口识别](https://github.com/realskyrin/capcap/blob/main/images/window-snap.png)、[放大镜标注](https://github.com/realskyrin/capcap/blob/main/images/magnifier.png)、[历史面板](https://github.com/realskyrin/capcap/blob/main/images/history.png)

### Capso（[GitHub](https://github.com/lzhgus/Capso)）

- 截图、标注、文字识别、录屏、导出各是一个独立的 Swift 包，结构最清楚，适合参考代码组织。
- 截后弹出卡片（复制、保存、标注、钉图），标注在独立窗口里做；也支持在选区里直接标注。
- 录屏前的浮层：尺寸、麦克风、系统声音、摄像头开关，选录 GIF 还是视频。
- 截图：[标注窗口](https://github.com/lzhgus/Capso/blob/main/.github/assets/annotation.jpeg)、[截后卡片](https://github.com/lzhgus/Capso/blob/main/.github/assets/quick-access.png)、[录屏浮层](https://github.com/lzhgus/Capso/blob/main/.github/assets/recording-pip.jpeg)、[菜单栏](https://github.com/lzhgus/Capso/blob/main/.github/assets/menubar.png)

### Snapzy（[GitHub](https://github.com/duongductrong/Snapzy) · [官网操作录屏](https://snapzy.app)）

- 功能最多：命令行、自动化、滚动截图、像素尺子、视频剪辑。菜单栏有二十多项，编辑窗口有两行工具栏。
- 用本地自签名证书保持开发期间的屏幕录制权限，见其[说明文档](https://github.com/duongductrong/Snapzy/blob/master/docs/SELF_SIGNED_CERT.md)，Stillcap 可照做。
- 录屏流程文档写得很细，见 [RECORDING.md](https://github.com/duongductrong/Snapzy/blob/master/docs/RECORDING.md)。

### OhMyShot（[GitHub](https://github.com/MMFoundation/OhMyShot) · [官网在线试玩](https://www.ohmyshot.org/#try)）

- 文字识别最强，主打空闲时几乎不耗电，每项性能指标都公开实测数据。
- 只支持 macOS 26 和 Apple 芯片；默认开启匿名使用统计。GPL 许可，只参考思路。

### QuickRecorder（[GitHub](https://github.com/lihaoyun6/QuickRecorder)）

- 只录屏。顶部模式条选录制范围，底部调清晰度、帧率、鼠标、麦克风。
- 2025-06 后没再更新。AGPL 许可，只参考思路。

## 闭源参考

只能参考交互，不能借代码。

- [CleanShot X](https://cleanshot.com)：截后卡片、录屏流程的标杆。付费。作者目前的主力截图工具，试用阶段作为基准，见[试用记录](2026-12-trial.md)。
- [Shottr](https://shottr.cc)：启动快，放大镜和取色好用。
- [Snipaste](https://www.snipaste.com)：钉图和原地标注的代表。
