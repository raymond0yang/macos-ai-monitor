# macOS AI Monitor

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26.0+-blue.svg" alt="macOS">
  <img src="https://img.shields.io/badge/Swift-6.0-orange.svg" alt="Swift">
  <img src="https://img.shields.io/badge/License-MIT-green.svg" alt="License">
</p>

一个简洁优雅的 macOS 菜单栏应用，用于实时监控本地 AI 模型、远程服务器状态和云端大模型 API 使用情况。

## ✨ 功能特性

### 🤖 云端大模型监控
- **京东云 Coding Plan** - 实时显示 API 使用量
- **MiniMax** - 显示 API 额度使用情况
- **OpenAI** - 5小时/周限额监控与重置时间提醒

### 💬 会话管理
- **Claude Sessions** - 显示最近 Claude Code 会话，支持一键删除
- **Hermes Agent Sessions** - 管理 Hermes Agent 会话

### 🖥️ 本地模型监控
- STT 语音识别服务状态
- TTS 语音合成服务状态
- OCR 文字识别服务状态
- 实时内存占用显示

### 🌐 远程服务监控
- OpenClaw（本机 & 远程）
- NAS 服务器（unRAID & 飞牛）
- Home Assistant
- Xray 代理
- Hermes Agent

### 🔔 智能通知
- 服务离线自动推送通知
- 点击卡片快速跳转对应服务

## 📸 截图

```
┌─────────────────────────────────────────┐
│  🧠 AI控制中心                    内存: 45% │
├─────────────────────────────────────────┤
│  云端大模型                              │
│  ├─ 京东云      12/50      ●            │
│  ├─ MiniMax    850/1000    ●            │
│  ├─ OpenAI Hour  45%       ●            │
│  └─ OpenAI Week  32%       ●            │
│                                          │
│  Claude Sessions                         │
│  ├─ 📝 项目重构 - 2小时前                │
│  ├─ 📝 Bug修复 - 5小时前                 │
│  └─ 📝 代码审查 - 1天前                  │
├─────────────────────────────────────────┤
│  本地模型                                │
│  ├─ STT 语音识别  ● 在线                 │
│  ├─ TTS 语音合成  ● 在线                 │
│  └─ OCR 文字识别  ● 在线                 │
│                                          │
│  服务器状态                              │
│  ├─ Tower (unRAID)   ● 在线   15ms      │
│  ├─ 飞牛 NAS          ● 在线   23ms      │
│  └─ Home Assistant   ● 在线   8ms       │
└─────────────────────────────────────────┘
```

## 🛠️ 系统要求

- macOS 26.0 或更高版本
- Swift 6.0

## 📦 安装

### 方式一：下载预编译版本
前往 [Releases](https://github.com/raymond0yang/macos-ai-monitor/releases) 下载最新的 `.dmg` 文件。

### 方式二：从源码编译

```bash
# 克隆仓库
git clone https://github.com/raymond0yang/macos-ai-monitor.git
cd macos-ai-monitor

# 编译
swiftc -parse-as-library -target arm64-apple-macosx26.0 \
  -framework SwiftUI -framework AppKit \
  Sources/ModelMonitorBackend.swift Sources/ModelMonitorUI.swift \
  -o ModelMonitor

# 创建 App Bundle
mkdir -p ModelMonitor.app/Contents/MacOS
cp ModelMonitor ModelMonitor.app/Contents/MacOS/
cp Sources/Info.plist ModelMonitor.app/Contents/
```

## ⚙️ 配置

首次使用前，需要配置你的 API 密钥和服务地址。请参考 [CONFIG_GUIDE.md](CONFIG_GUIDE.md) 获取详细配置说明。

### 快速配置

编辑 `Sources/ModelMonitorBackend.swift`：

```swift
// 1. OpenAI API
let baseURL = "http://YOUR-PROXY-SERVER.example.com"
let apiKey = "pk-YOUR-API-KEY-HERE"

// 2. 京东云 Cookie
request.setValue("qid_uid=YOUR-UID; pin=YOUR-PIN; thor=YOUR-TOKEN", ...)

// 3. MiniMax API
let url = URL(string: "https://www.minimaxi.com/...?GroupId=YOUR_GROUP_ID")
request.setValue("Bearer YOUR-API-KEY", ...)

// 4. 服务器地址
let raymondPCURL = "https://YOUR-SERVER.example.com"
let towerHost = "YOUR-NAS.local"
```

### 用户路径配置

搜索并替换 `REDACTED` 为你的实际用户名：
```swift
/Users/REDACTED/.openclaw
/Users/REDACTED/.local/bin/hermes
.claude/projects/-Users-REDACTED
```

## 🎨 自定义

### 修改刷新间隔
```swift
// 默认 5 分钟刷新一次
timer = Timer.scheduledTimer(withTimeInterval: 300.0, repeats: true)
```

### 修改主题颜色
应用会自动适配系统的深色/浅色模式。

## 🔒 隐私与安全

- 所有敏感信息已移除，请勿将包含真实密钥的代码提交到公开仓库
- 建议使用环境变量或配置文件存储敏感信息
- 定期更换 API Key 以确保安全

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！

1. Fork 本仓库
2. 创建特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 创建 Pull Request

## 📄 许可证

本项目采用 MIT 许可证 - 详见 [LICENSE](LICENSE) 文件。

## 🙏 致谢

- 感谢所有云服务提供商的 API 支持
- 灵感来源于对 AI 开发效率工具的需求

## 📮 联系方式

如有问题或建议，欢迎：
- 提交 [Issue](https://github.com/raymond0yang/macos-ai-monitor/issues)
- 发起 [Discussion](https://github.com/raymond0yang/macos-ai-monitor/discussions)

---

<p align="center">
  Made with ❤️ for AI Developers
</p>
