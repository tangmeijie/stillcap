# Stillcap 协作说明

写给参与本项目的 AI 助手（Claude Code、Codex 等）和贡献者。

## 项目

- 原生 macOS 截图工具，用 Swift 写，以系统框架为主。产品定义见 [docs/product/PRD.md](docs/product/PRD.md)。
- 作者用这个项目练习用 AI 独立完成一个完整项目。作者负责产品方向和设计确认；AI 负责调研、文档、实现和验证。

## 先读什么

- 任务路由见 [docs/README.md](docs/README.md)。不是一两步能完成的任务，先读 PRD 的相关章节、[版本规划](docs/roadmap.md)和[决策记录](docs/decisions.md)。

## 工作方式

- 需求先讨论框架，再谈细节，最后成文。PRD 里的需求和优先级，作者确认后才改。
- 需求变化时，先改 PRD（同时更新底部修订记录），再同步 GitHub 里程碑和任务。
- 重要决定写进 `docs/decisions.md`：日期、决定、理由、状态。
- 一个任务对应一个 GitHub issue，提交信息里引用 issue 编号。
- 提交信息用约定式前缀加中文说明，例如 `feat(pin): 钉图支持鼠标穿透`、`docs(prd): 补充录屏需求`。
- 只在作者要求时提交或推送。

## 产品底线

- 不加任何网络请求、使用统计或崩溃上报 SDK。
- 不提交密钥、证书或个人数据。
- 第三方代码：MIT、BSD 许可的可以借用，保留原版权声明，并登记到 `THIRD_PARTY_NOTICES.md`；GPL、AGPL 许可的项目只参考思路，不复制代码。
- 第三方截图等素材不放进仓库，文档里只放来源链接。

## 文档与代码风格

- 文档和代码注释用中文，代码标识符用英文。
- 文档按用户能看懂的说法写，少用缩写和术语；必须用术语时第一次出现给一句解释。

## 设计

- 关键界面和流程先在 Artideck 出 2～3 个方案，作者确认后再开发；菜单、设置页等简单界面直接用系统组件开发。哪些要出稿见 [docs/design/README.md](docs/design/README.md)。
- 草稿存在 `.artideck/artifacts/`，跟仓库一起提交。新建或编辑草稿：在仓库根目录运行 `~/.local/bin/adeck start --background --no-open --artifact <类型>/<名称>`，改完运行 `adeck check`。
- 先完全按苹果系统自带的风格做：系统组件、SF Symbols、macOS 26 玻璃材质，只挑需要的用。Stillcap 自己的风格等作者给参考后再加。草稿里不放其他产品的截图。

## 构建与验证

- 本机 `xcode-select` 可能指向 Command Line Tools。命令行构建时用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` 指定 Xcode，不要改全局设置。
- 编译和测试（在仓库根目录）：

  ```sh
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  xcodebuild -project Stillcap.xcodeproj -scheme Stillcap -derivedDataPath build/DerivedData build
  xcodebuild -project Stillcap.xcodeproj -scheme Stillcap -derivedDataPath build/DerivedData test
  ```

  编译结果在 `build/DerivedData/Build/Products/Debug/Stillcap.app`。工程结构和编译设置见 [技术方案](docs/tech/architecture.md#工程结构)；改编译设置优先改 `Config/*.xcconfig`。
- 屏幕录制权限绑定签名。开发构建用作者免费 Apple 账号的开发证书签名，写在 `Config/Signing.local.xcconfig`（不进仓库），不用临时签名，否则每次编译都要重新授权。签名报证书无效时，先向苹果在线查是否被吊销，做法见[技术方案](docs/tech/architecture.md#开发环境)。
- 完成前说明哪些已验证（编译、测试、实际操作），哪些还没验证。

## 开发手记

- 作者的个人体会和踩坑记录放在 Notion（「学无止境 / 自研产品设计 / Stillcap 截图工具」页面里的「开发手记」表），不公开，不进本仓库。
- 每完成一个阶段性任务，AI 起草一条手记直接写入 Notion，状态设为「AI 草稿」；作者在 Notion 里自己修改，改完设为「已确认」。
- 起草新手记前，先回读作者改过的手记，沿用作者的写法和语气。
- 每写一条手记，顺手更新「自研产品设计」里 Stillcap 这一行的「状态」和「当前阶段」。
