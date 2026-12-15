# 技术方案（草稿）

更新：2026-12-08。M0 开始前会再细化，并随实现更新。

## 用什么实现

| 功能 | 用什么 | 说明 |
|---|---|---|
| 截图 | ScreenCaptureKit | 旧的截图接口在新版系统开发工具里已经不能用 |
| 识别窗口 | ScreenCaptureKit | 不需要「辅助功能」权限 |
| 录屏和音频 | ScreenCaptureKit 录制，AVFoundation 写文件 | 录系统声音需要 macOS 13+；麦克风和画面一起录需要 macOS 15+ |
| 提取文字 | Vision | 本机识别，支持中日韩 |
| 钉图上选字 | VisionKit 实况文本 | 系统原生的选字、链接、二维码 |
| 马赛克、模糊 | Core Image | |
| 全局快捷键 | [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)（MIT） | 不需要「辅助功能」权限 |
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

## 几个实现要点

- **定格画面**：按下快捷键后先截下所有显示器，在静止画面上显示遮罩和放大镜。
- **颜色**：截图保留显示器的颜色信息，导出时不丢失，避免在别处打开发灰或偏色。
- **录屏先存原始文件**：画面、系统声音、麦克风分开存进一个原始文件，导出时再混音和转码。以后调音量、做压缩都从这个文件出发。
- **马赛克不安全**：对文字打马赛克有可能被部分还原，敏感信息提供色块遮挡。

## 开发环境

- 作者的 Mac 装了 Xcode 27.2，但 `xcode-select` 指向 Command Line Tools。命令行构建时用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`，不改全局设置。
- 屏幕录制权限跟代码签名绑定。开发时在「钥匙串访问」里生成一个固定的自签名证书，所有开发构建都用它签名，重新编译后不用重新授权。参考 [Snapzy 的做法](https://github.com/duongductrong/Snapzy/blob/master/docs/SELF_SIGNED_CERT.md)。
- 不购买苹果开发者会员，见 [D-006](../decisions.md#d-006-暂不购买苹果开发者会员)。

## 第三方代码

- MIT、BSD 许可的代码可以借用，保留原版权声明，登记到 `THIRD_PARTY_NOTICES.md`。
- GPL、AGPL 许可的项目只参考思路，不复制代码。
