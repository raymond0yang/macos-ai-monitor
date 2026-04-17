import SwiftUI
import AppKit
import UserNotifications

// MARK: - AppDelegate

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    var panel: NSPanel?
    var monitor: ModelMonitor?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 创建状态栏图标
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "server.rack", accessibilityDescription: "ModelMonitor")
            button.action = #selector(togglePanel)
            button.target = self
        }

        // 创建 monitor
        monitor = ModelMonitor()

        // 创建透明面板
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 100),
            styleMask: [.borderless, .nonactivatingPanel, .hudWindow],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true

        // 设置内容视图 - 使用动态高度
        let hostingView = NSHostingView(rootView: ContentView(monitor: monitor!))
        hostingView.sizingOptions = [.preferredContentSize]
        hostingView.frame = NSRect(x: 0, y: 0, width: 460, height: 100)
        panel.contentView = hostingView

        self.panel = panel

        // 请求通知权限
        requestNotificationPermission()
    }

    @objc func togglePanel() {
        if let panel = panel, let button = statusItem?.button {
            if panel.isVisible {
                panel.close()
            } else {
                // 关闭其他应用的面板（如 Spotlight）
                NSApplication.shared.hide(nil)

                if NSScreen.main != nil {
                    let buttonFrame = button.window?.frame ?? .zero
                    let x = buttonFrame.origin.x
                    // 使用面板实际高度
                    let panelHeight = panel.contentView?.frame.height ?? 700
                    let y = buttonFrame.origin.y - panelHeight - 8
                    panel.setFrameOrigin(NSPoint(x: x, y: y))
                }
                panel.makeKeyAndOrderFront(nil)
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
        }
    }

    private func requestNotificationPermission() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                print("Notification permission granted")
            }
        }
    }
}

// MARK: - App Entry Point

@main
struct ModelMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

// MARK: - Main ContentView

struct ContentView: View {
    @ObservedObject var monitor: ModelMonitor
    @Environment(\.colorScheme) var colorScheme

    // 自适应文字颜色
    var textColor: Color {
        colorScheme == .dark ? .white : .black
    }

    // 自适应图标颜色
    var iconColor: Color {
        colorScheme == .dark ? .white : .black
    }

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Image(systemName: "cpu.fill")
                    .font(.title2)
                    .foregroundColor(iconColor)
                Text("AI控制中心")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(textColor)
                Spacer()

                // 内存显示移到右上角
                HStack(spacing: 6) {
                    Image(systemName: "memorychip")
                        .font(.caption)
                        .foregroundColor(iconColor)
                    Text(monitor.systemMemory)
                        .font(.caption)
                        .foregroundColor(textColor)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            // 主内容区
            HStack(alignment: .top, spacing: 12) {
                // 左侧 - Claude & Hermes Sessions
                VStack(alignment: .leading, spacing: 8) {
                    // 云端大模型
                    HoverHeader(icon: "brain.head.profile", title: "云端大模型") {
                        if let url = URL(string: "https://joybuilder-console.jdcloud.com/system/subscribe/list") {
                            NSWorkspace.shared.open(url)
                        }
                    }

                    // 京东云使用情况
                    HoverCard {
                        HStack(spacing: 10) {
                            Image(systemName: "clock")
                                .font(.body)
                                .foregroundColor(iconColor)
                                .frame(width: 20, height: 20)

                            Text("京东云")
                                .font(.body)
                                .foregroundColor(textColor)

                            Spacer(minLength: 4)

                            Text(monitor.codingPlanUsage)
                                .font(.caption)
                                .foregroundColor(textColor)

                            Circle()
                                .fill(monitor.openAi5hUsagePercent > 80 ? Color.red : Color(red: 0.30, green: 0.75, blue: 0.35))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .onTapGesture {
                        if let url = URL(string: "https://joybuilder-console.jdcloud.com/system/subscribe/list") {
                            NSWorkspace.shared.open(url)
                        }
                    }

                    // MiniMax 使用情况
                    HoverCard {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles")
                                .font(.body)
                                .foregroundColor(iconColor)
                                .frame(width: 20, height: 20)

                            Text("MiniMax")
                                .font(.body)
                                .foregroundColor(textColor)

                            Spacer(minLength: 4)

                            Text("\(monitor.minimaxUsage)/\(monitor.minimaxTotal)")
                                .font(.caption)
                                .foregroundColor(textColor)
                                .environment(\.locale, Locale(identifier: "en_US_POSIX"))

                            Circle()
                                .fill(monitor.openAi5hUsagePercent > 80 ? Color.red : Color(red: 0.30, green: 0.75, blue: 0.35))
                                .frame(width: 10, height: 10)
                        }
                    }
                    .onTapGesture {
                        if let url = URL(string: "https://www.minimaxi.com") {
                            NSWorkspace.shared.open(url)
                        }
                    }

                    // OpenAI 5小时用量
                    HoverCard {
                        HStack(spacing: 10) {
                            Image(systemName: "chart.bar")
                                .font(.body)
                                .foregroundColor(iconColor)
                                .frame(width: 20, height: 20)

                            Text("OpenAi Hour")
                                .font(.body)
                                .foregroundColor(textColor)

                            Spacer(minLength: 4)

                            Text(monitor.openAi5hUsage)
                                .font(.caption)
                                .foregroundColor(textColor)

                            Circle()
                                .fill(monitor.openAi5hUsagePercent > 80 ? Color.red : Color(red: 0.30, green: 0.75, blue: 0.35))
                                .frame(width: 10, height: 10)
                        }
                    }

                    Text(monitor.openAi5hResetAt)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.leading, 12)
                        .padding(.top, -2)


                    // OpenAI 周用量
                    HoverCard {
                        HStack(spacing: 10) {
                            Image(systemName: "chart.bar.xaxis")
                                .font(.body)
                                .foregroundColor(iconColor)
                                .frame(width: 20, height: 20)

                            Text("OpenAi Week")
                                .font(.body)
                                .foregroundColor(textColor)

                            Spacer(minLength: 4)

                            Text(monitor.openAiWeeklyUsage)
                                .font(.caption)
                                .foregroundColor(textColor)

                            Circle()
                                .fill(monitor.openAiWeeklyUsagePercent > 80 ? Color.red : Color(red: 0.30, green: 0.75, blue: 0.35))
                                .frame(width: 10, height: 10)
                        }
                    }

                    Text(monitor.openAiWeeklyResetAt)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.leading, 12)
                        .padding(.top, -2)

                    // Claude Sessions
                    HoverHeader(icon: "terminal.fill", title: "Claude Sessions") {
                        let task = Process()
                        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                        task.arguments = ["-e", "tell application \"Terminal\" to do script \"claude\""]
                        try? task.run()
                    }

                    VStack(spacing: 8) {
                        ForEach(monitor.claudeSessions, id: \.id) { session in
                            ClaudeSessionCard(session: session) {
                                monitor.loadClaudeSessions()
                            }
                        }
                        if monitor.claudeSessions.isEmpty {
                            Text("暂无会话")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    // Hermes Agent Sessions
                    HoverHeader(icon: "dog.fill", title: "Hermes Agent Sessions") {
                        let task = Process()
                        task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                        task.arguments = ["-e", "tell application \"Terminal\" to do script \"hermes\""]
                        try? task.run()
                    }

                    VStack(spacing: 8) {
                        ForEach(monitor.hermesSessions, id: \.id) { session in
                            HermesSessionCard(session: session) {
                                monitor.loadHermesSessions()
                            }
                        }
                        if monitor.hermesSessions.isEmpty {
                            Text("暂无会话")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .frame(width: 200)
                .padding(12)

                // 右侧 - 本地模型、服务器、服务
                VStack(spacing: 8) {
                    // 本地模型
                    HStack {
                        Image(systemName: "desktopcomputer")
                            .foregroundColor(iconColor)
                        Text("本地模型")
                            .font(.headline)
                            .foregroundColor(textColor)
                        Spacer()
                    }

                    // 模型卡片
                    VStack(spacing: 8) {
                        ModelCard(
                            icon: "waveform",
                            name: "STT 语音识别",
                            isRunning: monitor.sttRunning
                        )

                        ModelCard(
                            icon: "speaker.wave.3",
                            name: "TTS 语音合成",
                            isRunning: monitor.ttsRunning
                        )

                        ModelCard(
                            icon: "doc.text.viewfinder",
                            name: "OCR 文字识别",
                            isRunning: monitor.ocrRunning
                        )
                    }

                    // 服务器状态（可点击）
                    HStack {
                        Image(systemName: "server.rack")
                            .foregroundColor(iconColor)
                        Text("服务器状态")
                            .font(.headline)
                            .foregroundColor(textColor)
                        Spacer()
                    }

                    VStack(spacing: 8) {
                        ServiceCardClickable(
                            name: "Tower (unRAID)",
                            status: monitor.towerStatus,
                            time: monitor.towerTime,
                            url: "http://YOUR-NAS-1.local",
                            icon: "server.rack"
                        )

                        ServiceCardClickable(
                            name: "飞牛 NAS",
                            status: monitor.fnOSStatus,
                            time: monitor.fnOSTime,
                            url: "http://YOUR-NAS-2.local:5666",
                            icon: "externaldrive.fill"
                        )
                    }

                    // 服务状态（可点击）
                    HStack {
                        Image(systemName: "network")
                            .foregroundColor(iconColor)
                        Text("服务状态")
                            .font(.headline)
                            .foregroundColor(textColor)
                        Spacer()
                    }

                    VStack(spacing: 8) {
                        ServiceCardClickable(
                            name: "Mac OpenClaw",
                            status: monitor.localOpenClawStatus,
                            time: monitor.localOpenClawTime,
                            url: "http://127.0.0.1:18789/#token=YOUR_TOKEN_HERE",
                            icon: "tortoise"
                        )

                        ServiceCardClickable(
                            name: "Ubuntu OpenClaw",
                            status: monitor.raymondPCStatus,
                            time: monitor.raymondPCTime,
                            url: "https://YOUR-SERVER.example.com",
                            icon: "tortoise"
                        )

                        ServiceCardClickable(
                            name: "Home Assistant",
                            status: monitor.haStatus,
                            time: monitor.haTime,
                            url: "http://YOUR-HOME-ASSISTANT.local:8123",
                            icon: "house.fill"
                        )

                        ServiceCardClickable(
                            name: "Xray 代理",
                            status: monitor.xrayStatus,
                            time: monitor.xrayTime,
                            url: "https://www.google.com.hk",
                            icon: "shield.fill"
                        )

                        ServiceCardClickable(
                            name: "Hermes Agent",
                            status: monitor.hermesStatus,
                            time: monitor.hermesStatus == .online ? "15ms" : "",
                            url: "",
                            icon: "dog.fill",
                            onClick: {
                                let task = Process()
                                task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                                task.arguments = ["-e", "tell application \"Terminal\" to do script \"HERMES\""]
                                try? task.run()
                            }
                        )
                    }
                }
                .frame(width: 200)
                .padding(12)
            }
            .padding(12)

            // Footer
            HStack {
                Button(action: { NSApplication.shared.terminate(nil) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "power")
                        Text("退出")
                    }
                    .foregroundColor(textColor)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: { monitor.refresh() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                        Text("刷新")
                    }
                    .foregroundColor(textColor)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .opacity(0.3)
        }
    }
}

// MARK: - Session Cards

struct ClaudeSessionCard: View {
    let session: ClaudeSession
    let onDelete: () -> Void
    @Environment(\.colorScheme) var colorScheme
    @State private var showDeleteConfirm = false

    var textColor: Color { colorScheme == .dark ? .white : .black }
    var iconColor: Color { colorScheme == .dark ? .white : .black }

    var relativeTime: String {
        let diff = Date().timeIntervalSince(session.lastModified)
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(Int(diff / 60))分钟前" }
        if diff < 86400 { return "\(Int(diff / 3600))小时前" }
        return "\(Int(diff / 86400))天前"
    }

    // 判断是否有 rename（名字不是 session ID 前缀）
    var hasCustomName: Bool {
        !session.name.hasPrefix(session.id.prefix(8))
    }

    var body: some View {
        HoverCard {
            HStack(spacing: 10) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.body)
                    .foregroundColor(iconColor)
                    .frame(width: 20, height: 20)

                Text(session.name)
                    .font(.body)
                    .foregroundColor(textColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(relativeTime)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(action: { showDeleteConfirm = true }) {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundColor(.red.opacity(0.7))
                }
                .buttonStyle(.plain)
                .confirmationDialog("确认删除", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                    Button("删除", role: .destructive) {
                        deleteClaudeSession(session.id)
                        onDelete()
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("确定要删除会话 \"\(session.name)\" 吗？")
                }
            }
        }
        .onTapGesture {
            let resumeArg = hasCustomName ? session.name : session.id
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            task.arguments = ["-e", "tell application \"Terminal\" to do script \"claude --resume \(resumeArg)\""]
            try? task.run()
        }
    }

    private func deleteClaudeSession(_ sessionId: String) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let file = home.appendingPathComponent(".claude/projects/-Users-REDACTED/\(sessionId).jsonl")
        try? FileManager.default.removeItem(at: file)
    }
}

struct HermesSessionCard: View {
    let session: HermesSession
    let onDelete: () -> Void
    @Environment(\.colorScheme) var colorScheme
    @State private var showDeleteConfirm = false

    var textColor: Color { colorScheme == .dark ? .white : .black }
    var iconColor: Color { colorScheme == .dark ? .white : .black }

    var body: some View {
        HoverCard {
            HStack(spacing: 10) {
                Image(systemName: "dog")
                    .font(.body)
                    .foregroundColor(iconColor)
                    .frame(width: 20, height: 20)

                Text(session.title)
                    .font(.body)
                    .foregroundColor(textColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(session.lastActive)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(action: { showDeleteConfirm = true }) {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundColor(.red.opacity(0.7))
                }
                .buttonStyle(.plain)
                .confirmationDialog("确认删除", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                    Button("删除", role: .destructive) {
                        deleteHermesSession(session.id)
                        onDelete()
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("确定要删除会话 \"\(session.title)\" 吗？")
                }
            }
        }
        .onTapGesture {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            task.arguments = ["-e", "tell application \"Terminal\" to do script \"hermes --resume \(session.id)\""]
            try? task.run()
        }
    }

    private func deleteHermesSession(_ sessionId: String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/Users/REDACTED/.local/bin/hermes")
        task.arguments = ["sessions", "delete", sessionId, "-y"]
        try? task.run()
    }
}

// MARK: - UI Components

struct ModelCard: View {
    let icon: String
    let name: String
    let isRunning: Bool
    @Environment(\.colorScheme) var colorScheme

    var textColor: Color {
        colorScheme == .dark ? .white : .black
    }

    var iconColor: Color {
        colorScheme == .dark ? .white : .black
    }

    var body: some View {
        HoverCard {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundColor(iconColor)
                    .frame(width: 20, height: 20)

                Text(name)
                    .font(.body)
                    .foregroundColor(textColor)

                Spacer(minLength: 4)

                Circle()
                    .fill(isRunning ? Color(red: 0.30, green: 0.75, blue: 0.35) : Color.secondary.opacity(0.3))
                    .frame(width: 10, height: 10)
            }
        }
    }
}

struct ServiceCardClickable: View {
    let name: String
    let status: ServiceStatus
    let time: String
    let url: String
    var icon: String = "globe"
    var emoji: String? = nil
    var onClick: (() -> Void)? = nil
    @Environment(\.colorScheme) var colorScheme

    var textColor: Color {
        colorScheme == .dark ? .white : .black
    }

    var iconColor: Color {
        colorScheme == .dark ? .white : .black
    }

    var body: some View {
        Button(action: {
            if let onClick = onClick {
                onClick()
            } else if let url = URL(string: url) {
                NSWorkspace.shared.open(url)
            }
        }) {
            HoverCard {
                HStack(spacing: 10) {
                    if let emoji = emoji {
                        Text(emoji)
                            .font(.body)
                            .frame(width: 20, height: 20)
                    } else {
                        Image(systemName: icon)
                            .font(.body)
                            .foregroundColor(iconColor)
                            .frame(width: 20, height: 20)
                    }

                    Text(name)
                        .font(.body)
                        .foregroundColor(textColor)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if status == .online && !time.isEmpty {
                        Text(time)
                            .font(.caption)
                            .foregroundColor(textColor)
                    }

                    Circle()
                        .fill(statusColor)
                        .frame(width: 10, height: 10)
                }
            }
        }
        .buttonStyle(.plain)
    }

    var statusColor: Color {
        switch status {
        case .online: return Color(red: 0.30, green: 0.75, blue: 0.35)
        case .offline: return .red
        case .checking: return .orange
        }
    }
}

// 可点击的悬停标题组件
struct HoverHeader: View {
    let icon: String
    let title: String
    let action: () -> Void
    @Environment(\.colorScheme) var colorScheme
    @State private var isHovered = false

    var textColor: Color { colorScheme == .dark ? .white : .black }
    var iconColor: Color { colorScheme == .dark ? .white : .black }

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(iconColor)
            Text(title)
                .font(.headline)
                .foregroundColor(textColor)
            Spacer()
        }
        .scaleEffect(isHovered ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            action()
        }
    }
}

struct HoverCard<Content: View>: View {
    @State private var isHovered = false
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack {
            content
            if isHovered {
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(height: 36)
        .glassEffect(.clear.tint(.blue.opacity(isHovered ? 0.5 : 0.3)), in: .rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    RadialGradient(
                        colors: [.white.opacity(0.4), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 170
                    ),
                    lineWidth: 1.0
                )
        }
        .scaleEffect(isHovered ? 1.05 : 1.0)
        .offset(y: isHovered ? -2 : 0)
        .animation(.spring(response: 0.3, dampingFraction: 0.5, blendDuration: 0), value: isHovered)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
