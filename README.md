# PersonalOS

<img src="Shared/Assets.xcassets/AppIcon.appiconset/mac-128@2x.png" width="128" alt="PersonalOS app icon">

**把想法留下，把计划与实际看清。**

一个轻量的 Mac / iPhone 个人工作台，使用 SwiftUI、SwiftData 和 Apple 原生框架。保留输入原文，将计划与实际记录分开，支持本地分类、目标、任务和计时。没有自建服务器或第三方运行时依赖。

当前为 **0.1.0 源码预览**，不是完整 V1，也未提供签名、公证后的分发安装包。默认 Debug / Release 使用本地数据库，不会自动上传记录。产品目标见 [PRODUCT_SPEC.md](PRODUCT_SPEC.md)，实际验收状态见 [DEVELOPMENT.md](DEVELOPMENT.md)。

## 从源码运行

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

## 当前功能和边界

- 原文保存、本地保守分类、手动分类及严格 JSON 元数据导入/撤销。ChatGPT 连接仅通过主动复制/粘贴，不自动调用模型或传输数据。
- 父子分类、颜色继承及项目覆盖、目标和任务、日 / 3 日 / 7 日时间轴。
- 计划修改保留历史版本；实际记录独立编辑；开始、暂停、继续、延长和结束计时；结束计时与完成任务分开。
- Mac 右侧窗口、菜单栏状态、iPhone 工作台和本地复盘统计。部分界面已有实现，完整交互验收尚未完成。
- 通知及 EventKit 适配已有代码，系统通知实际送达和真实日历/提醒事项读写尚未验收。日历写入需主动授权和确认，先选择专用测试日历/清单。
- 月视图、拖拽/拉伸、完整备份恢复、Widget、全局快捷键、开机自启、自动 AI 接入等仍待完善。

计时根据持久化时间戳计算；未暂停的会话在退出或睡眠期间也会累计经过时间。连续数天稳定性和睡眠唤醒提醒尚未验证。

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
