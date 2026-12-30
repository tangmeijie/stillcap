# 技术方案（草稿）

更新：2026-12-31。随 M0 实现持续更新。

## 用什么实现

| 功能 | 用什么 | 说明 |
|---|---|---|
| 截图 | ScreenCaptureKit | 旧的截图接口在新版系统开发工具里已经不能用 |
| 识别窗口 | ScreenCaptureKit | 不需要「辅助功能」权限 |
| 录屏和音频 | ScreenCaptureKit 录制，AVFoundation 写文件 | 录系统声音需要 macOS 13+；麦克风和画面一起录需要 macOS 15+ |
| 提取文字 | Vision | 本机识别，支持中日韩 |
| 钉图上选字 | VisionKit 实况文本 | 系统原生的选字、链接、二维码 |
| 马赛克、模糊 | Core Image | |
| 全局快捷键 | 系统原生 Carbon 热键接口（`RegisterEventHotKey` / `CopySymbolicHotKeys`） | 不需要「辅助功能」权限，零第三方依赖，可直接查询系统当前启用的快捷键做冲突提醒 |
| GIF | 系统 ImageIO | 不加依赖 |
| WebP 动图 | [libwebp](https://github.com/webmproject/libwebp)（BSD） | 2026-12-07 在作者的 Mac 上验证：系统能写 GIF、PNG、HEIC，不能写 WebP |
| 预览和剪辑 | AVKit | 自带剪头尾的裁剪条 |
| 开机启动 | ServiceManagement | |
| 玻璃材质 | AppKit `NSGlassEffectView`，SwiftUI `glassEffect` | macOS 26 起提供；最低系统定为 26，所以不用准备旧版样式（[D-007](../decisions.md#d-007-最低系统定为-macos-26)） |

## 结构

- **界面**：截图遮罩、钉图窗口、标注画布用 AppKit，因为要精确控制窗口层级、鼠标穿透和像素。设置页和小面板用 SwiftUI。
- **代码组织**：App 外壳加若干本地 Swift 包，分别负责截图、选区遮罩、标注、钉图、提取文字、录屏、导出和设置。可参考 [Capso](https://github.com/lzhgus/Capso) 的拆分方式。
- **一套绘制逻辑**：屏幕显示和导出图片用同一套绘制代码，避免「看到的和导出的不一样」。
- **权限只要两个**：屏幕录制（必需），麦克风（用到时才请求）。
- **不开沙盒**：沙盒（App Sandbox）是苹果限制 App 能访问哪些文件和系统功能的机制，上架 App Store 必须开。Stillcap 不上架，保存到任意文件夹、开机启动、全局快捷键等功能不开沙盒更简单。打开了加固运行时（Hardened Runtime），防止运行时被注入代码。

## 工程结构

```
Stillcap.xcodeproj   Xcode 工程；共享的编译方案 Stillcap，含 App 和测试
Stillcap/            App 代码。文件夹和工程同步，新文件放进来就会自动编译
StillcapTests/       单元测试，用苹果的 Swift Testing
Config/              编译设置（xcconfig 文本文件），改设置优先改这里而不是在 Xcode 里点
  Project.xcconfig   全部目标共用：最低系统 26.0、Swift 6、版本号
  App.xcconfig       App 本体：标识 io.github.tangmeijie.stillcap、加固运行时、默认主线程
  Tests.xcconfig     测试：在 App 进程里运行
  Signing.xcconfig   签名：默认临时签名；有 Signing.local.xcconfig 时用本机证书
```

- 开发语言（Xcode 里的 Development Region）设为简体中文；界面文字用字符串目录（String Catalog）管理，以后加英文只需补翻译。
- 功能多起来以后，再按「代码组织」拆出本地 Swift 包。

## 几个实现要点

- **定格画面**：按下快捷键后先截下所有显示器，在静止画面上显示遮罩和放大镜。
- **颜色**：截图保留显示器的颜色信息，导出时不丢失，避免在别处打开发灰或偏色。
- **录屏先存原始文件**：画面、系统声音、麦克风分开存进一个原始文件，导出时再混音和转码。以后调音量、做压缩都从这个文件出发。
- **马赛克不安全**：对文字打马赛克有可能被部分还原，敏感信息提供色块遮挡。

## 开发环境

- 作者的 Mac 装了 Xcode 27.2，但 `xcode-select` 指向 Command Line Tools。命令行构建时用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`，不改全局设置。
- 如果命令行编译提示没有同意 Xcode 许可协议，在「终端」里运行一次 `sudo xcodebuild -license accept`（需要开机密码）。
- 屏幕录制权限跟代码签名绑定。临时签名每次编译都不一样，系统会当成新 App，要重新授权；所以本机开发用固定的证书签名：
  - 用免费 Apple 账号在 Xcode → 设置 → Apple 账户 → 管理证书里生成「Apple Development」证书（[D-006](../decisions.md#d-006-暂不购买苹果开发者会员)）。
  - 把证书编号和团队编号写进 `Config/Signing.local.xcconfig`（不进仓库），写法见 `Config/Signing.example.xcconfig`。
  - 钥匙串里可能有好几张同名证书（旧的被吊销后不会自动删除），所以按 40 位证书编号指定，不按名字。钥匙串显示「有效」不一定准，可以用 `security verify-cert -c 证书.pem -p codeSign -R ocsp` 向苹果在线确认。
  - 2026-12-15 验证：改代码重新编译后，新版本仍满足旧版本签名里的「指定要求」（designated requirement，系统用来认定是不是同一个 App 的规则），授权不会丢。实际授权流程在 #6 做权限引导时再验证一遍。
- 不购买苹果开发者会员，见 [D-006](../decisions.md#d-006-暂不购买苹果开发者会员)。

## 第三方代码

- MIT、BSD 许可的代码可以借用，保留原版权声明，登记到 `THIRD_PARTY_NOTICES.md`。
- GPL、AGPL 许可的项目只参考思路，不复制代码。
