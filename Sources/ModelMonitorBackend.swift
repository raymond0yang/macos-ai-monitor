import SwiftUI
import Combine
import UserNotifications
import AppKit

// MARK: - 数据模型

struct ClaudeSession {
    let id: String
    let name: String
    let lastModified: Date
}

struct HermesSession {
    let id: String
    let title: String
    let lastActive: String
}

enum ServiceStatus {
    case online, offline, checking
}

// MARK: - ModelMonitor 后端逻辑

class ModelMonitor: ObservableObject {
    @Published var sttRunning = false
    @Published var ttsRunning = false
    @Published var ocrRunning = false
    @Published var serverRunning = false
    @Published var processMemory = "..."
    @Published var systemMemory = "..."
    @Published var currentTime = ""

    @Published var localOpenClawStatus: ServiceStatus = .checking
    @Published var localOpenClawTime = ""
    @Published var towerStatus: ServiceStatus = .checking
    @Published var towerTime = ""
    @Published var raymondPCStatus: ServiceStatus = .checking
    @Published var raymondPCTime = ""
    @Published var fnOSStatus: ServiceStatus = .checking
    @Published var fnOSTime = ""
    @Published var haStatus: ServiceStatus = .checking
    @Published var haTime = ""
    @Published var xrayStatus: ServiceStatus = .checking
    @Published var xrayTime = ""
    @Published var hermesStatus: ServiceStatus = .checking
    @Published var hermesTime = ""
    @Published var codingPlanUsage = "加载中..."
    @Published var minimaxUsage = 0
    @Published var minimaxTotal = 0
    @Published var openAi5hUsage = "加载中..."
    @Published var openAiWeeklyUsage = "加载中..."
    @Published var openAi5hResetAt = ""
    @Published var openAiWeeklyResetAt = ""
    @Published var openAi5hUsagePercent = 0
    @Published var openAiWeeklyUsagePercent = 0
    @Published var claudeSessions: [ClaudeSession] = []
    @Published var hermesSessions: [HermesSession] = []

    private var cachedOpenAiWeeklyUsagePercent = 0
    private var cachedOpenAiWeeklyResetAt = ""

    // 记录上一次状态，用于检测变化
    private var prevLocalOpenClawOnline = true
    private var prevTowerOnline = true
    private var prevRaymondPCOnline = true
    private var prevFnOSOnline = true
    private var prevHAOnline = true
    private var prevXrayOnline = true
    private var prevHermesOnline = true

    private var timer: Timer?

    let workDir = "/Users/REDACTED/.openclaw"
    let localOpenClawURL = "http://localhost:18789"
    let raymondPCURL = "https://YOUR-SERVER.example.com"
    let towerHost = "YOUR-NAS-1.local"
    let fnOSHost = "YOUR-NAS-2.local"
    let haURL = "http://YOUR-HOME-ASSISTANT.local:8123"

    init() {
        requestNotificationPermission()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 300.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        timer?.invalidate()
    }

    private func requestNotificationPermission() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                print("Notification permission granted")
            }
        }
    }

    private func sendNotification(title: String, body: String) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = UNNotificationSound.default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        center.add(request)
    }

    func refresh() {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        currentTime = formatter.string(from: Date())

        // 所有查询并发执行
        DispatchQueue.global().async { [weak self] in
            self?.checkLocalModels()
        }
        DispatchQueue.global().async { [weak self] in
            self?.checkRemoteServices()
        }
        DispatchQueue.global().async { [weak self] in
            self?.loadCodingPlanUsage()
        }
        DispatchQueue.global().async { [weak self] in
            self?.loadMinimaxUsage()
        }
        DispatchQueue.global().async { [weak self] in
            self?.loadOpenAiUsage()
        }
        DispatchQueue.global().async { [weak self] in
            self?.loadClaudeSessions()
        }
        DispatchQueue.global().async { [weak self] in
            self?.loadHermesSessions()
        }
    }

    // MARK: - OpenAI Usage

    private func loadOpenAiUsage() {
        let baseURL = "http://YOUR-PROXY-SERVER.example.com"
        let apiKey = "pk-YOUR-API-KEY-HERE"

        guard let loginURL = URL(string: "\(baseURL)/auth/dashboard-login"),
              let accountsURL = URL(string: "\(baseURL)/auth/accounts?quota=true") else { return }

        // 配置 URLSession 允许 HTTP
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        let session = URLSession(configuration: config)

        // Step 1: Login to get cookies
        var loginRequest = URLRequest(url: loginURL)
        loginRequest.httpMethod = "POST"
        loginRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        loginRequest.httpBody = "{\"password\":\"\(apiKey)\"}".data(using: .utf8)
        loginRequest.timeoutInterval = 10

        var sessionCookie: String?
        var loginError: String?
        let semaphore1 = DispatchSemaphore(value: 0)

        session.dataTask(with: loginRequest) { _, response, error in
            if let error = error {
                loginError = "Login error: \(error.localizedDescription)"
            }
            if let httpResponse = response as? HTTPURLResponse {
                if let setCookie = httpResponse.value(forHTTPHeaderField: "Set-Cookie") {
                    if let range = setCookie.range(of: "_codex_session="),
                       let endRange = setCookie[range.upperBound...].range(of: ";") {
                        sessionCookie = "_codex_session=" + String(setCookie[range.upperBound..<endRange.lowerBound])
                    }
                }
            }
            semaphore1.signal()
        }.resume()
        semaphore1.wait()

        if let error = loginError {
            print("[OpenAI] \(error)")
            DispatchQueue.main.async {
                self.openAi5hUsage = "登录失败"
                self.openAi5hResetAt = ""
            }
            return
        }

        guard let cookie = sessionCookie else {
            print("[OpenAI] No cookie received")
            DispatchQueue.main.async {
                self.openAi5hUsage = "无Cookie"
                self.openAi5hResetAt = ""
            }
            return
        }

        // Step 2: Request accounts with cookies
        var accountsRequest = URLRequest(url: accountsURL)
        accountsRequest.timeoutInterval = 10
        accountsRequest.setValue(cookie, forHTTPHeaderField: "Cookie")

        let semaphore2 = DispatchSemaphore(value: 0)
        var responseData: Data?
        var accountsError: String?

        session.dataTask(with: accountsRequest) { data, response, error in
            if let error = error {
                accountsError = "Accounts error: \(error.localizedDescription)"
            }
            responseData = data
            semaphore2.signal()
        }.resume()
        semaphore2.wait()

        if let error = accountsError {
            print("[OpenAI] \(error)")
            DispatchQueue.main.async {
                self.openAi5hUsage = "请求失败"
                self.openAi5hResetAt = ""
            }
            return
        }

        guard let data = responseData else {
            print("[OpenAI] No response data")
            DispatchQueue.main.async {
                self.openAi5hUsage = "无数据"
                self.openAi5hResetAt = ""
            }
            return
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            print("[OpenAI] JSON parse failed, response: \(String(data: data, encoding: .utf8) ?? "nil")")
            DispatchQueue.main.async {
                self.openAi5hUsage = "解析失败"
                self.openAi5hResetAt = ""
                self.openAi5hUsagePercent = 0
                self.openAiWeeklyUsage = "\(self.cachedOpenAiWeeklyUsagePercent)%"
                self.openAiWeeklyResetAt = self.cachedOpenAiWeeklyResetAt.isEmpty ? "" : "重置时间 \(self.cachedOpenAiWeeklyResetAt)"
                self.openAiWeeklyUsagePercent = self.cachedOpenAiWeeklyUsagePercent
            }
            return
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")

        func intValue(_ value: Any?) -> Int {
            if let int = value as? Int { return int }
            if let double = value as? Double { return Int(double) }
            if let string = value as? String, let int = Int(string) { return int }
            return 0
        }

        var fiveHourUsed = 0
        var weeklyUsed = 0
        var fiveHourResetAt = ""
        var weeklyResetAt = ""
        var hasWeeklyLimit = false

        if let root = json as? [String: Any], let accounts = root["accounts"] as? [[String: Any]] {
            for account in accounts {
                if let quota = account["quota"] as? [String: Any] {
                    if let rateLimit = quota["rate_limit"] as? [String: Any] {
                        fiveHourUsed += intValue(rateLimit["used_percent"])
                        if fiveHourResetAt.isEmpty, let resetAt = rateLimit["reset_at"] as? Int {
                            fiveHourResetAt = timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(resetAt)))
                        }
                    }
                    if let secondaryRateLimit = quota["secondary_rate_limit"] as? [String: Any], !secondaryRateLimit.isEmpty {
                        hasWeeklyLimit = true
                        weeklyUsed += intValue(secondaryRateLimit["used_percent"])
                        if weeklyResetAt.isEmpty, let resetAt = secondaryRateLimit["reset_at"] as? Int {
                            weeklyResetAt = formatter.string(from: Date(timeIntervalSince1970: TimeInterval(resetAt)))
                        }
                    }
                }
            }
        }

        DispatchQueue.main.async {
            self.openAi5hUsagePercent = fiveHourUsed
            self.openAi5hResetAt = fiveHourResetAt.isEmpty ? "" : "重置时间 \(fiveHourResetAt)"
            self.openAi5hUsage = "\(fiveHourUsed)%"

            if hasWeeklyLimit {
                self.cachedOpenAiWeeklyUsagePercent = weeklyUsed
                self.cachedOpenAiWeeklyResetAt = weeklyResetAt
                self.openAiWeeklyUsagePercent = weeklyUsed
                self.openAiWeeklyResetAt = weeklyResetAt.isEmpty ? "" : "重置时间 \(weeklyResetAt)"
                self.openAiWeeklyUsage = "\(weeklyUsed)%"
            } else {
                self.openAiWeeklyUsagePercent = self.cachedOpenAiWeeklyUsagePercent
                self.openAiWeeklyResetAt = self.cachedOpenAiWeeklyResetAt.isEmpty ? "" : "重置时间 \(self.cachedOpenAiWeeklyResetAt)"
                self.openAiWeeklyUsage = "\(self.cachedOpenAiWeeklyUsagePercent)%"
            }
        }
    }

    // MARK: - Coding Plan Usage

    private func loadCodingPlanUsage() {
        guard let url = URL(string: "https://joybuilder-console.jdcloud.com/openApi/modelservice/describeUserActivePlan") else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("qid_uid=YOUR-UID; pin=YOUR-PIN; thor=YOUR-THOR-TOKEN; jdcloud_sitelang=cn", forHTTPHeaderField: "Cookie")
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let self = self, let data = data else { return }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let result = json["result"] as? [String: Any],
               let usages = result["usages"] as? [[String: Any]],
               let limits = result["limits"] as? [[String: Any]] {

                var usedCount = 0
                var limitCount = 0

                for usage in usages {
                    if usage["type"] as? String == "5hours" {
                        usedCount = usage["count"] as? Int ?? 0
                    }
                }

                for limit in limits {
                    if limit["period"] as? String == "5hours" {
                        limitCount = limit["limit_value"] as? Int ?? 0
                    }
                }

                DispatchQueue.main.async {
                    self.codingPlanUsage = "\(usedCount)/\(limitCount)"
                }
                return
            }

            DispatchQueue.main.async {
                self.codingPlanUsage = "获取失败"
            }
        }.resume()
    }

    // MARK: - Minimax Usage

    private func loadMinimaxUsage() {
        guard let url = URL(string: "https://www.minimaxi.com/v1/api/openplatform/coding_plan/remains?GroupId=YOUR_GROUP_ID") else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Bearer YOUR-API-KEY", forHTTPHeaderField: "Authorization")

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let self = self, let data = data else { return }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let modelRemains = json["model_remains"] as? [[String: Any]] {

                for model in modelRemains {
                    if model["model_name"] as? String == "MiniMax-M*" {
                        let totalCount = model["current_interval_total_count"] as? Int ?? 0
                        let usageCount = model["current_interval_usage_count"] as? Int ?? 0
                        let remaining = totalCount - usageCount

                        DispatchQueue.main.async {
                            self.minimaxUsage = remaining
                            self.minimaxTotal = totalCount
                        }
                        return
                    }
                }
            }

            DispatchQueue.main.async {
                self.minimaxUsage = 0
                self.minimaxTotal = 0
            }
        }.resume()
    }

    // MARK: - Local Models Check

    private func checkLocalModels() {
        let running = isProcessRunning("stt-server.py")
        let apiOk = running ? checkAPIResponse() : false

        DispatchQueue.main.async {
            self.serverRunning = running && apiOk
            self.sttRunning = running && apiOk
            self.ttsRunning = running && apiOk
            self.ocrRunning = running && apiOk
        }

        if running, let pid = getProcessPID("stt-server.py") {
            let mem = getProcessMemory(pid)
            DispatchQueue.main.async {
                self.processMemory = mem
            }
        }

        let sysMem = getSystemMemory()
        DispatchQueue.main.async {
            self.systemMemory = sysMem
        }
    }

    // MARK: - Remote Services Check

    private func checkRemoteServices() {
        // 所有服务检查并发执行
        let group = DispatchGroup()

        // Check Local OpenClaw
        group.enter()
        DispatchQueue.global().async {
            self.checkService(url: self.localOpenClawURL) { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevLocalOpenClawOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务离线提醒", body: "本机 OpenClaw 已离线")
                    }
                    self.prevLocalOpenClawOnline = isOnline
                    self.localOpenClawStatus = status
                    self.localOpenClawTime = time
                }
                group.leave()
            }
        }

        // Check Raymond-PC (Ubuntu)
        group.enter()
        DispatchQueue.global().async {
            self.checkService(url: self.raymondPCURL) { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevRaymondPCOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务离线提醒", body: "Ubuntu OpenClaw 已离线")
                    }
                    self.prevRaymondPCOnline = isOnline
                    self.raymondPCStatus = status
                    self.raymondPCTime = time
                }
                group.leave()
            }
        }

        // Check Tower (unRAID)
        group.enter()
        DispatchQueue.global().async {
            self.checkServer(host: self.towerHost) { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevTowerOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务器离线提醒", body: "Tower (unRAID) 已离线")
                    }
                    self.prevTowerOnline = isOnline
                    self.towerStatus = status
                    self.towerTime = time
                }
                group.leave()
            }
        }

        // Check 飞牛 NAS
        group.enter()
        DispatchQueue.global().async {
            self.checkServer(host: self.fnOSHost) { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevFnOSOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务器离线提醒", body: "飞牛 NAS 已离线")
                    }
                    self.prevFnOSOnline = isOnline
                    self.fnOSStatus = status
                    self.fnOSTime = time
                }
                group.leave()
            }
        }

        // Check Home Assistant
        group.enter()
        DispatchQueue.global().async {
            self.checkService(url: self.haURL) { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevHAOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务离线提醒", body: "Home Assistant 已离线")
                    }
                    self.prevHAOnline = isOnline
                    self.haStatus = status
                    self.haTime = time
                }
                group.leave()
            }
        }

        // Check Xray Proxy
        group.enter()
        DispatchQueue.global().async {
            self.checkXrayProxy { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevXrayOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务离线提醒", body: "Xray 代理已离线")
                    }
                    self.prevXrayOnline = isOnline
                    self.xrayStatus = status
                    self.xrayTime = time
                }
                group.leave()
            }
        }

        // Check Hermes Agent
        group.enter()
        DispatchQueue.global().async {
            self.checkProcess(name: "hermes") { status, time in
                DispatchQueue.main.async {
                    let isOnline = status == .online
                    if self.prevHermesOnline && !isOnline {
                        self.sendNotification(title: "⚠️ 服务离线提醒", body: "Hermes Agent 已离线")
                    }
                    self.prevHermesOnline = isOnline
                    self.hermesStatus = status
                    self.hermesTime = time
                }
                group.leave()
            }
        }
    }

    // MARK: - Service Check Helpers

    private func checkService(url: String, completion: @escaping (ServiceStatus, String) -> Void) {
        guard let serviceURL = URL(string: url) else {
            completion(.offline, "")
            return
        }

        var request = URLRequest(url: serviceURL)
        request.timeoutInterval = 10
        request.httpMethod = "GET"

        let startTime = Date()

        URLSession.shared.dataTask(with: request) { _, response, _ in
            let elapsed = Date().timeIntervalSince(startTime)

            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                completion(.online, String(format: "%.0fms", elapsed * 1000))
            } else {
                completion(.offline, "")
            }
        }.resume()
    }

    private func checkServer(host: String, completion: @escaping (ServiceStatus, String) -> Void) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/sbin/ping")
        task.arguments = ["-c", "1", "-W", "3000", host]

        do {
            let startTime = Date()
            try task.run()
            task.waitUntilExit()

            let elapsed = Date().timeIntervalSince(startTime)
            let timeMs = String(format: "%.0fms", elapsed * 1000)

            if task.terminationStatus == 0 {
                completion(.online, timeMs)
                return
            }
        } catch {}

        completion(.offline, "")
    }

    private func checkProcess(name: String, completion: @escaping (ServiceStatus, String) -> Void) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-f", name]

        let pipe = Pipe()
        task.standardOutput = pipe

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""

            if task.terminationStatus == 0 && !output.isEmpty {
                completion(.online, "运行中")
                return
            }
        } catch {}

        completion(.offline, "")
    }

    // MARK: - Claude Sessions

    func loadClaudeSessions() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let projectDir = home.appendingPathComponent(".claude/projects/-Users-REDACTED")

        guard let files = try? FileManager.default.contentsOfDirectory(
            at: projectDir,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return }

        let jsonlFiles = files.filter { $0.pathExtension == "jsonl" }
        let sorted = jsonlFiles.sorted {
            let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            return a > b
        }

        var sessions: [ClaudeSession] = []
        for file in sorted.prefix(3) {
            let sessionId = file.deletingPathExtension().lastPathComponent
            let modDate = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()

            // Use grep to find customTitle efficiently
            var name: String? = nil
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/grep")
            task.arguments = ["-m", "1", "custom-title", file.path]

            let pipe = Pipe()
            task.standardOutput = pipe

            if let _ = try? task.run() {
                task.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                if let line = String(data: data, encoding: .utf8),
                   let lineData = line.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                   let customTitle = json["customTitle"] as? String {
                    name = customTitle
                }
            }

            sessions.append(ClaudeSession(
                id: sessionId,
                name: name ?? String(sessionId.prefix(8)),
                lastModified: modDate
            ))
        }

        DispatchQueue.main.async {
            self.claudeSessions = sessions
        }
    }

    // MARK: - Hermes Sessions

    func loadHermesSessions() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/Users/REDACTED/.local/bin/hermes")
        task.arguments = ["sessions", "list"]

        let pipe = Pipe()
        task.standardOutput = pipe

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                var sessions: [HermesSession] = []
                let lines = output.components(separatedBy: "\n")

                for line in lines {
                    // 跳过标题行和分隔线
                    if line.contains("Title") || line.contains("───") || line.trimmingCharacters(in: .whitespaces).isEmpty {
                        continue
                    }

                    // 输出格式是固定宽度列：Title (33) | Preview (40) | Last Active (12) | ID
                    // 总长度约 100+ 字符
                    if line.count >= 80 {
                        let titleEnd = min(33, line.count)
                        let lastActiveEnd = min(85, line.count)

                        let titlePart = String(line[..<line.index(line.startIndex, offsetBy: titleEnd)]).trimmingCharacters(in: .whitespaces)
                        // Preview 列跳过
                        let lastActivePart = String(line[line.index(line.startIndex, offsetBy: 73)..<line.index(line.startIndex, offsetBy: lastActiveEnd)]).trimmingCharacters(in: .whitespaces)
                        let idPart = String(line[line.index(line.startIndex, offsetBy: 85)...]).trimmingCharacters(in: .whitespaces)

                        let title = titlePart.isEmpty ? "无标题" : titlePart

                        if !idPart.isEmpty {
                            sessions.append(HermesSession(
                                id: idPart,
                                title: String(title.prefix(20)),
                                lastActive: lastActivePart
                            ))
                        }
                    }

                    if sessions.count >= 3 {
                        break
                    }
                }

                DispatchQueue.main.async {
                    self.hermesSessions = sessions
                }
            }
        } catch {
            DispatchQueue.main.async {
                self.hermesSessions = []
            }
        }
    }

    // MARK: - Xray Proxy Check

    private func checkXrayProxy(completion: @escaping (ServiceStatus, String) -> Void) {
        guard let url = URL(string: "https://www.google.com") else {
            completion(.offline, "")
            return
        }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.connectionProxyDictionary = [
            "SOCKSEnable": true,
            "SOCKSProxy": "127.0.0.1",
            "SOCKSPort": 10808
        ]

        let session = URLSession(configuration: config)
        let startTime = Date()

        session.dataTask(with: url) { _, response, _ in
            let elapsed = Date().timeIntervalSince(startTime)

            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                completion(.online, String(format: "%.0fms", elapsed * 1000))
            } else {
                completion(.offline, "")
            }
        }.resume()
    }

    // MARK: - Process Helpers

    private func isProcessRunning(_ name: String) -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-f", name]

        do {
            try task.run()
            task.waitUntilExit()
            return task.terminationStatus == 0
        } catch {
            return false
        }
    }

    private func getProcessPID(_ name: String) -> String? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-f", name]

        let pipe = Pipe()
        task.standardOutput = pipe

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                return output.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n").first
            }
        } catch {}
        return nil
    }

    private func checkAPIResponse() -> Bool {
        guard let url = URL(string: "http://localhost:8000/") else { return false }

        var request = URLRequest(url: url)
        request.timeoutInterval = 2

        let semaphore = DispatchSemaphore(value: 0)
        var isSuccess = false

        URLSession.shared.dataTask(with: request) { _, response, _ in
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                isSuccess = true
            }
            semaphore.signal()
        }.resume()

        semaphore.wait()
        return isSuccess
    }

    private func getProcessMemory(_ pid: String) -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-p", pid, "-o", "rss="]

        let pipe = Pipe()
        task.standardOutput = pipe

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8),
               let rssKB = Double(output.trimmingCharacters(in: .whitespacesAndNewlines)) {
                let rssMB = rssKB / 1024
                if rssMB >= 1024 {
                    return String(format: "%.1f GB", rssMB / 1024)
                }
                return String(format: "%.0f MB", rssMB)
            }
        } catch {}
        return "N/A"
    }

    private func getSystemMemory() -> String {
        // 获取总物理内存
        let totalMemory = ProcessInfo.processInfo.physicalMemory
        let totalGB = Double(totalMemory) / 1_073_741_824.0

        // 获取已用内存
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/vm_stat")

        let pipe = Pipe()
        task.standardOutput = pipe

        var pageSize: UInt64 = 16384
        var active: UInt64 = 0
        var wired: UInt64 = 0

        do {
            try task.run()
            task.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                for line in output.components(separatedBy: .newlines) {
                    if line.contains("page size of") {
                        if let range = line.range(of: "\\d+", options: .regularExpression),
                           let size = UInt64(line[range]) {
                            pageSize = size
                        }
                    } else if line.contains("Pages active:") {
                        if let range = line.range(of: "\\d+", options: .regularExpression),
                           let value = UInt64(line[range]) {
                            active = value
                        }
                    } else if line.contains("Pages wired down:") {
                        if let range = line.range(of: "\\d+", options: .regularExpression),
                           let value = UInt64(line[range]) {
                            wired = value
                        }
                    }
                }

                let usedGB = Double((active + wired) * pageSize) / 1_073_741_824.0

                return String(format: "%.1f GB / %.0f GB", usedGB, totalGB)
            }
        } catch {}
        return "N/A"
    }
}
