# 外婆查字（手写查汉字读音）

为不识拼音、不熟悉智能手机的长辈做的 iOS app：**用手指手写一个汉字 → 听到读音**。
不依赖拼音，而是：① 大大的「听」按钮朗读；② 给出几个**简单的同音字**（她可能认得的字），每个都能点读；③ 给出一个**常用组词**做语境，并解决多音字读错的问题。

- 读音：普通话（zh-CN） · 字形：简体 · 设备：iPhone（竖屏）
- **完全离线、零流量**：手写识别用系统 **Vision**（模型随 iOS 内置），字典本地打包；**无任何第三方依赖、无需 CocoaPods**

---

## 目录

```
tools/build_dictionary.py     # 构建期：生成离线发音字典 dictionary.sqlite
Tts/                          # SwiftUI app 源码（App / Models / Services / ViewModels / Views）
Tts/Resources/dictionary.sqlite   # 打包字典（已生成，~1.5MB）
TtsTests/                     # 单元测试（字典层断言）
project.yml                   # XcodeGen 工程定义
Podfile                       # 默认不用；仅在改用在线 ML Kit 时启用
```

架构见 `Tts/`：MVVM + 依赖容器 `AppContainer`。
- `Services/VisionHandwritingRecognizer.swift`：**默认**识别（系统 Vision，离线零流量）
- `Services/HandwritingRecognizer.swift`：识别协议 + Stub
- `Services/MLKitRecognition.swift`：可选的**在线** ML Kit 备选（默认不启用，`#if canImport` 守卫）
- `Services/DictionaryService.swift` + `SQLiteDB.swift`：离线字典（系统 SQLite3，无第三方依赖）
- `Services/TTSService.swift`：朗读（多音字用组词消歧；优先增强语音；静音键下也出声）
- `Views/Write`、`Views/Result`、`Views/Setup`：写字页 / 结果页 / 首次下载页（Vision 下不出现）

---

## 一次性准备

```bash
# 1) 安装 Xcode（App Store），然后：
sudo xcodebuild -license accept
xcodebuild -runFirstLaunch          # 安装 iOS 平台/模拟器

# 2) 只需工程生成器（不需要 CocoaPods）
brew install xcodegen
```

> 当前开发机只装了 Command Line Tools，**必须先装完整 Xcode 才能构建/运行**。

## 生成并运行

```bash
cd /Users/jose/Dev/tts
xcodegen generate                   # 产出 Tts.xcodeproj
open Tts.xcodeproj                  # 选 iPhone 模拟器或真机，Run
```

就这两步——**不需要 `pod install`**。识别用系统 Vision，完全离线。

真机运行：在 Xcode 里选中 Tts target → Signing & Capabilities → 勾选「Automatically manage signing」→
Team 选你的个人 Apple ID（免费即可）。或在 `project.yml` 填 `DEVELOPMENT_TEAM` 后重跑 `xcodegen generate`。

## 重建发音字典（改数据时）

```bash
python3 -m venv tools/.venv
tools/.venv/bin/pip install -r tools/requirements.txt
tools/.venv/bin/python tools/build_dictionary.py     # 写入 Tts/Resources/dictionary.sqlite
```

数据源与许可见 `tools/README_data.md`（CC-CEDICT 需署名，已在应用内「关于」页列出）。

---

## 装到外婆手机上（免费签名，完全离线）

用免费 Apple ID 直签：把外婆的 iPhone 连到你的 Mac → Xcode 选中该设备 → Run，即装好。
app **不用任何流量**：识别用系统 Vision、字典本地打包，断网也照常用。

⚠️ **免费签名的限制**：证书 **7 天后过期**，过期后 app 打不开。续期办法 = 再把 iPhone 连回你的 Mac、
Xcode 重新 Run 一次（约 1 分钟）。可设个每周提醒。另：免费账号同时最多 3 个自签 app。

> 想免去每周重签：日后开通付费 Apple Developer（$99/年），证书 1 年有效，或用 TestFlight 空中更新。
> 但按你的选择，**当前走免费签名**。

### 识别升级路径（仅当 Vision 对外婆手写识别率不够时）

Vision 是 Apple 系统自带、离线零流量的通用文字识别，对工整的单字通常够用，但对潦草手写可能偏弱。
若实测不理想，可换**离线 Core ML 模型**（CASIA 手写库训练的 CNN，约几十 MB，**打包进 app、仍零流量**）：
只需新增一个 `CoreMLHandwritingRecognizer` 实现 `HandwritingRecognizer` 协议、在 `AppContainer` 里替换一行，
其余（画布、候选、结果页、TTS）都不动。需要时告诉我，我来做模型转换与接入。

---

## 测试

Xcode 里 `Cmd+U` 运行 `TtsTests`（字典层断言：多音字读音/组词、同音字排除自身、组词自然度等）。
数据管线本身的校验在 `build_dictionary.py` 末尾（每次构建自动跑 + 抽查打印）。

---

## 里程碑状态

- ✅ **M0** 数据管线 + 离线字典（已生成并验证）
- ✅ 工程脚手架 / 源码骨架（M1–M3 代码就绪；需 Xcode 编译运行）
- ✅ **离线 Vision 识别**接入（代码就绪；需 Xcode + 真机实测手写率）
- ⏳ **M5** 适老化打磨 / 可选「收藏历史」
