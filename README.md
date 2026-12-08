# PersonalOS

<img src="Shared/Assets.xcassets/AppIcon.appiconset/mac-128@2x.png" width="128" alt="PersonalOS app icon">

**把想法留下，把计划与实际看清。**

一个轻量的 Mac / iPhone 个人工作台，使用 SwiftUI、SwiftData 和 Apple 原生框架。保留输入原文，将计划与实际记录分开，支持本地分类、目标、任务和计时。没有自建服务器或第三方运行时依赖。

当前为 **0.1.0 源码预览**，不是完整 V1，也未提供签名、公证后的分发安装包。默认 Debug / Release 使用本地数据库，不会自动上传记录。产品目标见 [PRODUCT_SPEC.md](PRODUCT_SPEC.md)，实际验收状态见 [DEVELOPMENT.md](DEVELOPMENT.md)。

## 功能一览

| 功能 | 可以做什么 | 验证状态 |
|---|---|---|
| 原文收集 | 保存多行想法，分类时保留原文，重启后继续查看 | Mac / iPhone 模拟器流程通过 |
| 分类与关联 | 父子分类、颜色继承、项目覆盖、手动关联、JSON 分类和撤销 | 核心规则及两端主要流程通过 |
| 目标与任务 | 创建目标、关联项目、提取任务、记录完成时间 | 部分流程通过，完整界面验收仍在推进 |
| 计划与实际 | 独立时间块、计划历史、日 / 3 日 / 周视图及对比 | 历史与独立编辑通过；完整时间轴交互待验收 |
| 计时 | 开始、暂停、继续、延长预算、结束记录 | 两端主要流程通过，系统提醒实际送达未验证 |
| 复盘 | 每日 / 每周分类时长、计划与实际比较、保存快照 | 已实现，完整复盘验收未完成 |
| 苹果日历与提醒事项 | 主动授权后读取、选择目标并确认写入 | 已实现，真实读写未验证 |
| iCloud 同步 | CloudKit 配置入口 | 暂缓，不能视作可用同步功能 |

## Usage：从一条想法到一次复盘

首次打开是空白工作台，不会自动生成任务或日程。建议先用少量示例内容体验。

### 1. 建立自己的分类

点击右上角齿轮 → **自定义分类与 HEX 颜色**，填写分类名称、父分类和颜色，再点 **保存分类**。也可在设置中选择 **添加示例分类（仅分类，不添加虚假任务）**。

子分类可以跟随父分类颜色，项目可以覆盖分类颜色。分类支持重命名和归档；归档后历史记录仍保留关联。

### 2. 随手保存原文

在底部 **AI Inbox · 原文保留** 输入，例如“明天想花半小时读论文，顺便整理几个问题”，点击 **保存原文**。

展开 **原始记录**，可查看内容、点击 **分类 / 关联** 调整分类和目标。只有你决定执行时才点 **提取任务**；保存一条想法不会自动创建任务。通过 **全部记录与历史** 可再次打开记录。

### 3. 创建目标和安排计划

在 **长期目标** 或任务区域使用加号创建条目。点击任务标题可编辑内容、预计时长、截止时间及关联目标/项目。

点击任务旁的日历加号（**创建计划时间块**），设置开始和结束时间并保存。在时间轴选择 **日 / 3日 / 周** 和 **计划 / 实际 / 对比**，点击色块编辑；更改计划会保留旧版本，实际记录保持独立。历史计划版本只读。

### 4. 记录真正投入的时间

点击任务旁的播放按钮（**开始或继续计时**）。在“当前任务”区域操作：

| 操作 | 结果 |
|---|---|
| 暂停 | 结束当前实际时段，暂停空档不累计 |
| 继续 | 同一会话创建新实际时段 |
| 延长15分钟 | 增加本次计时预算，不修改计划或任务预计时长 |
| 结束记录 | 结束这次计时；任务不会因此自动完成 |
| 任务旁的完成圆圈 | 单独切换任务完成状态 |

**离开前需要停止累计时，请先暂停。** 计时按时间戳计算，应用退出或电脑睡眠不会自动暂停；重新打开后，未暂停的时间也会累计。修正正在计时的实际记录前，需要先暂停或结束。

### 5. 回看计划和实际

点击 **每日 / 每周复盘**，选择日期和周期，查看计划与实际时长及分类统计，填写自己的复盘原文并 **保存复盘快照**。没有实际记录只表示缺少数据，不代表没有工作。

### 可选：借助 ChatGPT 分类

在已保存的原始记录旁点 **ChatGPT** → **复制分类请求与已有分类上下文**，由你粘贴到 ChatGPT，再把返回的 JSON 粘回应用，点 **验证并应用分类**。如需回退，点 **撤销上次分类**。

这一步会由你主动把原文和所复制的分类上下文提供给 ChatGPT。应用不会自动发送记录、调用模型或读取 ChatGPT 记忆；不用 AI 也能保存、手动分类和计时。

## 下载与安装状态

目前提供源码，**尚无面向普通用户的 Mac 安装包**。GitHub 的 Code → Download ZIP 下载的是工程源码，不能直接当 App 打开。

将现有应用打包为 DMG 或 ZIP 并不困难，但当前只有本机 ad-hoc 签名。要提供较顺畅的外部分发体验，还需 Developer ID 签名、Apple 公证，以及其他 Mac 上的下载/首次启动验证。暂不发布未经这些验证的安装包。参见 [Apple 公证说明](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)。

月视图、拖拽/拉伸、完整备份恢复、Widget、全局快捷键、开机自启及自动 AI 接入等仍待完善。连续多日运行和睡眠唤醒通知未验证。

## 从源码运行（开发者）

需要 Mac、完整 Xcode 和 XcodeGen。工程最低部署目标为 macOS 14 / iOS 17；实际验证使用 Apple Silicon、macOS 26.5.2、Xcode 26.6 和 iOS 26.5 模拟器，尚未在旧系统、Intel Mac 或其他机器上验收。

先克隆仓库，再生成 Xcode 工程：

```sh
git clone https://github.com/djinnnn/PersonalOS.git
cd PersonalOS
# 如果已有 Homebrew，可先执行 brew install xcodegen。
xcodegen generate
open PersonalOS.xcodeproj
```

没有 XcodeGen 时，也可使用固定版本、校验 SHA-256 的官方发布：

```sh
bash scripts/bootstrap-xcodegen.sh
.build/tools/xcodegen/bin/xcodegen generate
open PersonalOS.xcodeproj
```

选择 `PersonalOSMac` → My Mac 运行。命令行本机构建：

```sh
xcodebuild -project PersonalOS.xcodeproj -scheme PersonalOSMac \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$HOME/Library/Developer/Xcode/DerivedData/PersonalOS-Local" \
  CODE_SIGN_IDENTITY=- build
```

Mac 本地 ad-hoc 签名不需要付费开发者团队，没有开发描述文件续期要求。该方式用于本机编译运行，不表示下载的应用已经通过 Gatekeeper 分发验证。构建产物建议放在上述 DerivedData 目录，避免 iCloud Drive / File Provider 文件属性影响代码签名。

iPhone 选择 `PersonalOSPhone` 和已安装的模拟器运行。真机需配置自己的 Bundle ID、签名团队及设备开发者模式；免费 Personal Team 的描述文件有期限，见 [Apple 账户说明](https://developer.apple.com/help/account/basics/about-your-developer-account/)。模拟器结果不代表真机安装或同步已经验证。

## 验证

```sh
# Core 测试、两端原生构建、SwiftData 测试
bash scripts/verify.sh

# 仅 Core；不能代替原生验证
bash scripts/verify.sh --core-only
```

`verify.sh` 不包含 UI 测试。UI 测试使用独立 UUID 数据库；需手动依次运行，Mac 测试期间不要操作键盘鼠标：

```sh
xcodebuild -project PersonalOS.xcodeproj -scheme PersonalOSMac \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$HOME/Library/Developer/Xcode/DerivedData/PersonalOS-Local" \
  CODE_SIGN_IDENTITY=- test

# 将设备名替换为 xcrun simctl list devices available 中的本机设备。
xcodebuild -project PersonalOS.xcodeproj -scheme PersonalOSPhone \
  -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath "$HOME/Library/Developer/Xcode/DerivedData/PersonalOS-Local" \
  CODE_SIGNING_ALLOWED=NO test
```

## CloudKit

当前暂缓。`PersonalOSMacCloud` / `PersonalOSPhoneCloud` 和 `CloudDebug` 只是配置入口，Bundle ID 和容器仍是占位值。需要自己的具备能力的开发团队、匹配签名和共享私有容器；跨设备、离线合并和冲突恢复未验证。本地与云端存储分开，**没有自动迁移**，请勿把切换 scheme 当作现有数据同步功能。

## 工程维护

`project.yml` 是配置源，修改后重新运行 XcodeGen；生成的 `.xcodeproj` 不入库。`Shared/` 为共享原生应用代码，`Core/` 为可独立测试的逻辑，`Tests/` 包含原生模型、迁移和 UI 测试，`Config/` 包含权限及云端模板。

图标原图与生成提示词保存在 `Design/`。运行 `swift scripts/make-app-icons.swift` 可使用 AppKit/CoreGraphics 重新生成两端图标，不需要 AI 服务或额外依赖。

## 许可证

采用 [MIT License](LICENSE)。欢迎使用、修改和贡献，请保留版权与许可声明。
