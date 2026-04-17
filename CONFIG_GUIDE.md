# ModelMonitor 配置指南

本项目已移除所有敏感信息。使用前请配置以下参数：

## 🔑 必需配置项

### 1. OpenAI API 配置
**文件**: `Sources/ModelMonitorBackend.swift`

```swift
// 第 146-147 行
let baseURL = "http://YOUR-PROXY-SERVER.example.com"  // 替换为你的代理服务器地址
let apiKey = "pk-YOUR-API-KEY-HERE"                   // 替换为你的 API Key
```

### 2. 京东云 Cookie 配置
**文件**: `Sources/ModelMonitorBackend.swift`

```swift
// 第 316 行
request.setValue("qid_uid=YOUR-UID; pin=YOUR-PIN; thor=YOUR-THOR-TOKEN; jdcloud_sitelang=cn", forHTTPHeaderField: "Cookie")
```

获取方式：
1. 登录京东云控制台
2. 打开浏览器开发者工具 → Network
3. 刷新页面，找到请求头中的 Cookie

### 3. MiniMax API 配置
**文件**: `Sources/ModelMonitorBackend.swift`

```swift
// 第 357 行
guard let url = URL(string: "https://www.minimaxi.com/v1/api/openplatform/coding_plan/remains?GroupId=YOUR_GROUP_ID") else { return }

// 第 360 行
request.setValue("Bearer YOUR-API-KEY", forHTTPHeaderField: "Authorization")
```

### 4. OpenClaw Token 配置
**文件**: `Sources/ModelMonitorUI.swift`

```swift
// 第 389 行
url: "http://127.0.0.1:18789/#token=YOUR_TOKEN_HERE"
```

### 5. 服务器地址配置
**文件**: `Sources/ModelMonitorBackend.swift`

```swift
// 第 75-80 行
let workDir = "/Users/REDACTED/.openclaw"                        // 改为你的用户名
let raymondPCURL = "https://YOUR-SERVER.example.com"             // 你的服务器地址
let towerHost = "YOUR-NAS-1.local"                               // NAS 地址
let fnOSHost = "YOUR-NAS-2.local"                                // 另一个 NAS 地址
let haURL = "http://YOUR-HOME-ASSISTANT.local:8123"             // Home Assistant 地址
```

**文件**: `Sources/ModelMonitorUI.swift`

```swift
// 第 361 行 - Tower NAS
url: "http://YOUR-NAS-1.local"

// 第 369 行 - 飞牛 NAS  
url: "http://YOUR-NAS-2.local:5666"

// 第 397 行 - Ubuntu OpenClaw
url: "https://YOUR-SERVER.example.com"

// 第 405 行 - Home Assistant
url: "http://YOUR-HOME-ASSISTANT.local:8123"
```

### 6. 用户路径配置
**文件**: `Sources/ModelMonitorBackend.swift` 和 `Sources/ModelMonitorUI.swift`

搜索 `REDACTED` 并替换为你的实际用户名：
- `/Users/REDACTED/.openclaw`
- `/Users/REDACTED/.local/bin/hermes`
- `.claude/projects/-Users-REDACTED`

## 📝 快速替换命令

使用 sed 批量替换（在项目根目录执行）：

```bash
# 替换用户名
find . -type f -name "*.swift" -exec sed -i '' 's/REDACTED/你的用户名/g' {} +

# 替换服务器地址
find . -type f -name "*.swift" -exec sed -i '' 's/YOUR-SERVER\.example\.com/你的服务器地址/g' {} +

# 替换 NAS 地址
find . -type f -name "*.swift" -exec sed -i '' 's/YOUR-NAS-1\.local/你的NAS地址/g' {} +
```

## ⚠️ 安全提醒

1. **不要提交**包含真实密钥的代码到公开仓库
2. 定期**更换 API Key**，特别是如果曾经泄露过
3. 使用**环境变量**或配置文件存储敏感信息更安全
4. 编译后的 app 不包含源码中的注释，但仍需谨慎分享

## 🔒 推荐做法

创建 `Config.swift` 文件存储配置（并加入 .gitignore）：

```swift
struct Config {
    static let openaiBaseURL = "http://your-server.com"
    static let openaiKey = "pk-your-key"
    static let jdcloudCookie = "qid_uid=xxx; pin=xxx; thor=xxx"
    static let minimaxGroupId = "123456789"
    static let minimaxKey = "sk-xxx"
    // ...
}
```

然后在代码中引用 `Config.openaiBaseURL` 等。
