import SwiftUI
import Speech
import AVFoundation
import ThaiFlowCore

// MARK: - Snippy-Aligned Color & Surface Palette

private struct ThaiFlowPalette {
    let canvas: Color
    let sidebarTop: Color
    let sidebarBottom: Color
    let sidebarDivider: Color
    let card: Color
    let border: Color
    let innerDivider: Color
    let searchSurface: Color
    let searchBorder: Color
    let sidebarRowSelected: Color
    let sidebarRowHover: Color
    let sidebarSelectedStroke: Color
    let sidebarSelectedTopRim: Color
    let text: Color
    let textMuted: Color
    let iconMuted: Color
    let controlSurface: Color
    let kbdBg: Color
    let kbdBorder: Color
    let accent: Color
    let accentSoftFill: Color
    let accentSoftBorder: Color
    let isDark: Bool

    init(colorScheme: ColorScheme) {
        let dark = (colorScheme == .dark)
        self.isDark = dark
        if dark {
            self.accent = Color(red: 66 / 255, green: 126 / 255, blue: 248 / 255)
            self.accentSoftFill = Color(red: 66 / 255, green: 126 / 255, blue: 248 / 255).opacity(0.14)
            self.accentSoftBorder = Color(red: 66 / 255, green: 126 / 255, blue: 248 / 255).opacity(0.32)
            self.canvas = Color(red: 22 / 255, green: 23 / 255, blue: 27 / 255)
            self.sidebarTop = Color(red: 15 / 255, green: 16 / 255, blue: 19 / 255)
            self.sidebarBottom = Color(red: 13 / 255, green: 14 / 255, blue: 17 / 255)
            self.sidebarDivider = Color.white.opacity(0.09)
            self.card = Color(red: 29 / 255, green: 31 / 255, blue: 37 / 255)
            self.border = Color.white.opacity(0.09)
            self.innerDivider = Color.white.opacity(0.07)
            self.searchSurface = Color(red: 25 / 255, green: 27 / 255, blue: 32 / 255)
            self.searchBorder = Color.white.opacity(0.09)
            self.sidebarRowSelected = Color(red: 35 / 255, green: 37 / 255, blue: 44 / 255)
            self.sidebarRowHover = Color.white.opacity(0.055)
            self.sidebarSelectedStroke = Color.white.opacity(0.07)
            self.sidebarSelectedTopRim = Color.white.opacity(0.11)
            self.text = Color(red: 245 / 255, green: 245 / 255, blue: 247 / 255)
            self.textMuted = Color(red: 146 / 255, green: 149 / 255, blue: 160 / 255)
            self.iconMuted = Color(red: 138 / 255, green: 142 / 255, blue: 154 / 255)
            self.controlSurface = Color(red: 34 / 255, green: 36 / 255, blue: 42 / 255)
            self.kbdBg = Color(red: 34 / 255, green: 36 / 255, blue: 42 / 255)
            self.kbdBorder = Color(red: 58 / 255, green: 60 / 255, blue: 70 / 255)
        } else {
            self.accent = Color(red: 27 / 255, green: 78 / 255, blue: 216 / 255)
            self.accentSoftFill = Color(red: 27 / 255, green: 78 / 255, blue: 216 / 255).opacity(0.08)
            self.accentSoftBorder = Color(red: 27 / 255, green: 78 / 255, blue: 216 / 255).opacity(0.24)
            self.canvas = Color(red: 252 / 255, green: 252 / 255, blue: 253 / 255)
            self.sidebarTop = Color(red: 242 / 255, green: 244 / 255, blue: 248 / 255)
            self.sidebarBottom = Color(red: 236 / 255, green: 239 / 255, blue: 245 / 255)
            self.sidebarDivider = Color.black.opacity(0.09)
            self.card = Color.white
            self.border = Color(red: 226 / 255, green: 228 / 255, blue: 233 / 255)
            self.innerDivider = Color(red: 228 / 255, green: 228 / 255, blue: 233 / 255).opacity(0.70)
            self.searchSurface = Color.white.opacity(0.92)
            self.searchBorder = Color.black.opacity(0.08)
            self.sidebarRowSelected = Color.white
            self.sidebarRowHover = Color.black.opacity(0.045)
            self.sidebarSelectedStroke = Color.black.opacity(0.08)
            self.sidebarSelectedTopRim = Color.white
            self.text = Color(red: 24 / 255, green: 24 / 255, blue: 27 / 255)
            self.textMuted = Color(red: 102 / 255, green: 106 / 255, blue: 118 / 255)
            self.iconMuted = Color(red: 108 / 255, green: 112 / 255, blue: 124 / 255)
            self.controlSurface = Color(red: 243 / 255, green: 244 / 255, blue: 247 / 255)
            self.kbdBg = Color(red: 243 / 255, green: 244 / 255, blue: 247 / 255)
            self.kbdBorder = Color(red: 212 / 255, green: 214 / 255, blue: 220 / 255)
        }
    }
}

private struct ThaiFlowFloatingPalette {
    let isDark: Bool
    let surface: Color
    let text: Color
    let textMuted: Color
    let accent: Color
    let barIdle: Color
    let danger: Color

    init(colorScheme: ColorScheme) {
        let dark = (colorScheme == .dark)
        self.isDark = dark
        if dark {
            self.surface = Color(red: 20 / 255, green: 20 / 255, blue: 23 / 255)
            self.text = Color(red: 245 / 255, green: 245 / 255, blue: 247 / 255)
            self.textMuted = Color(red: 148 / 255, green: 152 / 255, blue: 164 / 255)
            self.accent = Color(red: 96 / 255, green: 165 / 255, blue: 250 / 255)
            self.barIdle = Color.white.opacity(0.24)
            self.danger = Color(red: 248 / 255, green: 113 / 255, blue: 113 / 255)
        } else {
            self.surface = Color(red: 252 / 255, green: 252 / 255, blue: 253 / 255)
            self.text = Color(red: 24 / 255, green: 24 / 255, blue: 27 / 255)
            self.textMuted = Color(red: 102 / 255, green: 106 / 255, blue: 118 / 255)
            self.accent = Color(red: 27 / 255, green: 78 / 255, blue: 216 / 255)
            self.barIdle = Color.black.opacity(0.18)
            self.danger = Color(red: 220 / 255, green: 38 / 255, blue: 38 / 255)
        }
    }
}

// MARK: - Navigation & Search Metadata

enum Page: String, CaseIterable, Identifiable {
    case general = "通用"
    case speech = "语音与识别"
    case ai = "AI 精修"
    case permissions = "权限与维护"
    case about = "关于"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .general: return "switch.2"
        case .speech: return "waveform"
        case .ai: return "wand.and.stars.inverse"
        case .permissions: return "checkmark.shield"
        case .about: return "info.circle"
        }
    }
}

private struct SettingsSidebarGroup: Identifiable {
    let id: String
    let heading: String
    let pages: [Page]
}

private struct SettingsSearchEntry: Identifiable {
    let id: String
    let title: String
    let page: Page
    let keywords: String
}

/// Custom minimalist toggle-row icon for "通用" matching Snippy's opposing hollow-knob sliders (`o——` / `——o`).
private struct SettingsGeneralToggleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        guard w > 0, h > 0 else { return path }

        let r = min(w, h) * 0.165
        let leftEdge = rect.minX + w * 0.10
        let rightEdge = rect.minX + w * 0.90
        let topY = rect.minY + h * 0.285
        let bottomY = rect.minY + h * 0.715
        let topCenterX = leftEdge + r
        let bottomCenterX = rightEdge - r

        path.addEllipse(in: CGRect(x: topCenterX - r, y: topY - r, width: r * 2, height: r * 2))
        path.move(to: CGPoint(x: topCenterX + r, y: topY))
        path.addLine(to: CGPoint(x: rightEdge, y: topY))

        path.move(to: CGPoint(x: leftEdge, y: bottomY))
        path.addLine(to: CGPoint(x: bottomCenterX - r, y: bottomY))
        path.addEllipse(in: CGRect(x: bottomCenterX - r, y: bottomY - r, width: r * 2, height: r * 2))
        return path
    }
}

private struct SettingsTabIcon: View {
    let page: Page
    var size: CGFloat = 13.5
    var weight: Font.Weight = .regular

    var body: some View {
        Group {
            if page == .general {
                SettingsGeneralToggleShape()
                    .stroke(style: StrokeStyle(
                        lineWidth: (weight == .medium || weight == .semibold) ? 1.55 : 1.42,
                        lineCap: .round,
                        lineJoin: .round
                    ))
                    .frame(width: size + 0.5, height: size + 0.5)
            } else {
                Image(systemName: page.systemImage)
                    .font(.system(size: size, weight: weight))
            }
        }
        .frame(width: 17, alignment: .center)
    }
}

private enum AppBrandImage {
    static var icon: NSImage {
        if let img = NSImage(named: "AppIcon") {
            return img
        }
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return NSApp?.applicationIconImage ?? NSImage()
    }
}

// MARK: - Main Settings Window

private final class SettingsUIState: ObservableObject {
    @Published var searchQuery = ""
    @Published var hoveredPage: Page?
    @Published var hoveredSearchResultID: String?
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var settings: Settings
    @ObservedObject var permissions: Permissions

    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var uiState = SettingsUIState()

    private var palette: ThaiFlowPalette {
        ThaiFlowPalette(colorScheme: colorScheme)
    }

    private var trimmedQuery: String {
        uiState.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private let sidebarGroups: [SettingsSidebarGroup] = [
        SettingsSidebarGroup(id: "ime", heading: "输入法", pages: [.general, .speech, .ai]),
        SettingsSidebarGroup(id: "system", heading: "系统", pages: [.permissions, .about])
    ]

    private let searchEntries: [SettingsSearchEntry] = [
        SettingsSearchEntry(id: "ime_status", title: "输入法激活状态", page: .general, keywords: "切换 系统输入法 ThaiFlow"),
        SettingsSearchEntry(id: "launch_login", title: "登录时启动", page: .general, keywords: "开机 自启 launch"),
        SettingsSearchEntry(id: "shortcut", title: "触发快捷键", page: .general, keywords: "Option Control F6 F8 Space 热键"),
        SettingsSearchEntry(id: "global_hotkey", title: "全局快捷键", page: .general, keywords: "跨输入法 中文 英文 辅助功能"),
        SettingsSearchEntry(id: "appearance", title: "外观模式", page: .general, keywords: "浅色 深色 跟随系统 主题"),
        SettingsSearchEntry(id: "sound", title: "开始录音提示音", page: .general, keywords: "声音 音效"),
        SettingsSearchEntry(id: "menubar", title: "菜单栏图标", page: .general, keywords: "状态栏 右上角"),
        SettingsSearchEntry(id: "spacing", title: "无标点空格分句", page: .speech, keywords: "分句 停顿 标点 空格 断句"),
        SettingsSearchEntry(id: "fillers", title: "过滤口语连缀词", page: .speech, keywords: "口吃 重复 เอ่อ แบบว่า 清理"),
        SettingsSearchEntry(id: "separate", title: "连续听写分隔空格", page: .speech, keywords: "续说 空格 光标"),
        SettingsSearchEntry(id: "mic", title: "输入麦克风", page: .speech, keywords: "音频 设备 声波"),
        SettingsSearchEntry(id: "offline", title: "仅本机离线识别", page: .speech, keywords: "Apple 云端 联网 准确度"),
        SettingsSearchEntry(id: "terms", title: "专属热词表", page: .speech, keywords: "词库 人名 专有名词"),
        SettingsSearchEntry(id: "sandbox", title: "实时试说台", page: .speech, keywords: "测试 试说 预览 转写"),
        SettingsSearchEntry(id: "ai_enable", title: "启用 AI 精修", page: .ai, keywords: "大模型 纠错 润色 豆包"),
        SettingsSearchEntry(id: "whisper", title: "Whisper 音频重识别", page: .ai, keywords: "Groq OpenAI 语音 音频 转写"),
        SettingsSearchEntry(id: "ai_config", title: "接口与模型配置", page: .ai, keywords: "API Key 密钥 接口地址 豆包 DeepSeek"),
        SettingsSearchEntry(id: "perm_mic", title: "麦克风权限", page: .permissions, keywords: "隐私 授权 录音"),
        SettingsSearchEntry(id: "perm_speech", title: "语音识别权限", page: .permissions, keywords: "隐私 授权 听写"),
        SettingsSearchEntry(id: "perm_ax", title: "辅助功能权限", page: .permissions, keywords: "全局快捷键 兼容写入"),
        SettingsSearchEntry(id: "repair", title: "输入源修复", page: .permissions, keywords: "重复 输入法 缓存"),
        SettingsSearchEntry(id: "about", title: "关于 ThaiFlow", page: .about, keywords: "版本 隐私 macOS")
    ]

    private var filteredSearchEntries: [SettingsSearchEntry] {
        guard !trimmedQuery.isEmpty else { return [] }
        return searchEntries.filter { entry in
            entry.title.localizedCaseInsensitiveContains(trimmedQuery)
                || entry.page.rawValue.localizedCaseInsensitiveContains(trimmedQuery)
                || entry.keywords.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle()
                .fill(palette.sidebarDivider)
                .frame(width: 1)
            detailPane
        }
        .frame(width: 740, height: 600)
        .background(palette.canvas)
        .onAppear {
            model.refreshPermissions()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            searchInputBox
                .padding(.horizontal, 12)
                .padding(.top, 38)
                .padding(.bottom, 14)

            ScrollView(.vertical, showsIndicators: false) {
                if !trimmedQuery.isEmpty {
                    searchResultsList
                        .padding(.horizontal, 10)
                        .padding(.bottom, 12)
                } else {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(sidebarGroups) { group in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(group.heading)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(palette.textMuted.opacity(0.85))
                                    .padding(.horizontal, 10)
                                    .padding(.bottom, 2)

                                VStack(spacing: 2) {
                                    ForEach(group.pages) { page in
                                        sidebarRow(page)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                }
            }

            Spacer(minLength: 0)

            Rectangle()
                .fill(palette.sidebarDivider)
                .frame(height: 1)

            HStack(spacing: 8) {
                Image(nsImage: AppBrandImage.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 17, height: 17)
                Text("ThaiFlow")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                Circle()
                    .fill(model.inputMethodSelected ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(width: 212)
        .frame(maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [palette.sidebarTop, palette.sidebarBottom],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var searchInputBox: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.iconMuted)

            TextField("搜索设置", text: $uiState.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(palette.text)

            if !uiState.searchQuery.isEmpty {
                Button {
                    uiState.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.iconMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 30)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(palette.searchSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(palette.searchBorder, lineWidth: 0.75)
        )
    }

    private var searchResultsList: some View {
        VStack(alignment: .leading, spacing: 3) {
            if filteredSearchEntries.isEmpty {
                Text("没有匹配的设置项")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textMuted)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 12)
            } else {
                ForEach(filteredSearchEntries) { entry in
                    let isHovered = uiState.hoveredSearchResultID == entry.id
                    Button {
                        model.page = entry.page
                        uiState.searchQuery = ""
                    } label: {
                        HStack(spacing: 9) {
                            SettingsTabIcon(page: entry.page, size: 13, weight: .regular)
                                .foregroundStyle(palette.iconMuted)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(palette.text)
                                    .lineLimit(1)
                                Text(entry.page.rawValue)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.textMuted)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isHovered ? palette.sidebarRowHover : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        uiState.hoveredSearchResultID = hovering ? entry.id : (uiState.hoveredSearchResultID == entry.id ? nil : uiState.hoveredSearchResultID)
                    }
                }
            }
        }
    }

    private func sidebarRow(_ page: Page) -> some View {
        let isSelected = model.page == page
        let isHovered = uiState.hoveredPage == page

        return Button {
            model.page = page
        } label: {
            HStack(spacing: 9) {
                SettingsTabIcon(
                    page: page,
                    size: 13.5,
                    weight: isSelected ? .medium : .regular
                )
                .foregroundStyle(
                    isSelected
                        ? palette.accent
                        : (isHovered ? palette.text : palette.iconMuted)
                )

                Text(page.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected || isHovered ? palette.text : palette.textMuted)
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 31)
            .background(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .fill(
                        isSelected
                            ? palette.sidebarRowSelected
                            : (isHovered ? palette.sidebarRowHover : Color.clear)
                    )
            )
            .overlay(alignment: .leading) {
                if isSelected {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(palette.accent)
                        .frame(width: 2.5, height: 14)
                        .padding(.leading, 3.5)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? LinearGradient(
                                colors: [palette.sidebarSelectedTopRim, palette.sidebarSelectedStroke],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            : LinearGradient(
                                colors: [Color.clear, Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                        lineWidth: 0.75
                    )
            )
            .shadow(
                color: isSelected && !palette.isDark ? Color.black.opacity(0.07) : Color.clear,
                radius: 3,
                x: 0,
                y: 1
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            uiState.hoveredPage = hovering ? page : (uiState.hoveredPage == page ? nil : uiState.hoveredPage)
        }
    }

    // MARK: - Detail Pane

    private var detailPane: some View {
        VStack(spacing: 0) {
            topBreadcrumbBar

            Rectangle()
                .fill(palette.border)
                .frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    switch model.page {
                    case .general:
                        generalSection
                    case .speech:
                        speechSection
                    case .ai:
                        aiSection
                    case .permissions:
                        permissionsSection
                    case .about:
                        aboutSection
                    }
                }
                .padding(.horizontal, 26)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.canvas)
    }

    private var topBreadcrumbBar: some View {
        HStack(spacing: 7) {
            Text("设置")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(palette.textMuted)

            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted.opacity(0.6))

            Text(model.page.rawValue)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.text)

            Spacer()

            if model.page == .ai {
                headerGhostButton(
                    title: settings.isTestingConnection ? "测试中…" : "测试连接",
                    systemImage: "bolt.horizontal",
                    disabled: settings.isTestingConnection
                ) {
                    model.testAIConnection()
                }
            } else if model.page == .permissions {
                headerGhostButton(title: "刷新状态", systemImage: "arrow.clockwise") {
                    model.refreshPermissions()
                }
            }
        }
        .padding(.horizontal, 24)
        .frame(height: 46)
    }

    // MARK: - Tab 1: General

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            settingsSection(title: "输入法与启动") {
                settingsRow(
                    title: model.inputMethodSelected ? "ThaiFlow 系统输入法已激活" : "ThaiFlow 尚未设为当前输入法",
                    subtitle: "按住 \(settings.shortcut.label) 说话，松开自动定稿；按 Esc 取消"
                ) {
                    HStack(spacing: 8) {
                        statusDotBadge(
                            active: model.inputMethodSelected,
                            activeLabel: "使用中",
                            inactiveLabel: "未激活"
                        )
                        if !model.inputMethodSelected {
                            compactActionButton(title: "立即切换", isPrimary: true) {
                                model.selectInputMethod()
                            }
                        }
                    }
                }

                rowDivider

                toggleRow(
                    title: "登录系统时自动启动",
                    subtitle: "开机后在后台保持就绪，切换输入法即可直接语音输入",
                    isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.setLogin($0) }
                    )
                )

                if !settings.loginError.isEmpty {
                    rowDivider
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.orange)
                        Text(settings.loginError)
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }

            settingsSection(title: "快捷键与触发") {
                settingsRow(
                    title: "长按语音快捷键",
                    subtitle: "按住期间在光标处实时流式预览，松开按键定稿上屏"
                ) {
                    Picker("", selection: $settings.shortcut) {
                        ForEach(Shortcut.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 158)
                }

                rowDivider

                toggleRow(
                    title: "全局快捷键模式",
                    subtitle: "在其他输入法下也响应长按触发（需辅助功能权限）",
                    isOn: $settings.globalHotkey
                )
            }

            settingsSection(title: "外观与反馈") {
                settingsRow(title: "界面外观", subtitle: "") {
                    Picker("", selection: $settings.appearance) {
                        Text("跟随系统").tag("system")
                        Text("浅色").tag("light")
                        Text("深色").tag("dark")
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 184)
                }

                rowDivider

                toggleRow(
                    title: "录音开始提示音",
                    subtitle: "开始聆听时播放轻柔提示音",
                    isOn: $settings.sounds
                )

                rowDivider

                toggleRow(
                    title: "菜单栏独立图标",
                    subtitle: "关闭后仍可通过系统输入法菜单打开设置",
                    isOn: $settings.showMenuBarIcon
                )
            }
        }
    }

    // MARK: - Tab 2: Speech & Recognition

    private var speechSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            settingsSection(title: "泰语流式文本净化") {
                toggleRow(
                    title: "无标点智能空格分句",
                    subtitle: "清理误出标点，在停顿、礼貌词及话题句首处自动插入空格",
                    isOn: $settings.punctuation
                )

                rowDivider

                toggleRow(
                    title: "过滤口语连缀词与重复",
                    subtitle: "自动移除 เอ่อ、อ่า、แบบว่า、คือแบบ 等犹豫词及口吃重复",
                    isOn: $settings.removeFillers
                )

                rowDivider

                toggleRow(
                    title: "连续听写自动隔开空格",
                    subtitle: "光标前已有泰语时，新一轮输入自动补一个前置空格",
                    isOn: $settings.separateDictations
                )
            }

            settingsSection(title: "音频与识别引擎") {
                settingsRow(title: "输入麦克风", subtitle: "") {
                    HStack(spacing: 8) {
                        if model.phase == .listening {
                            HStack(spacing: 2.5) {
                                ForEach(0..<6, id: \.self) { i in
                                    let active = model.level > 0 && (Float(i) / 6.0) < model.level
                                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                                        .fill(active ? palette.accent : palette.border)
                                        .frame(width: 3, height: 10)
                                }
                            }
                            .padding(.trailing, 4)
                        }

                        Picker("", selection: $settings.deviceUID) {
                            Text("系统默认麦克风").tag("")
                            ForEach(model.microphones) { mic in
                                Text(mic.name).tag(mic.id)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 186)

                        compactActionButton(title: "刷新") {
                            model.refreshDevices()
                        }
                    }
                }

                rowDivider

                toggleRow(
                    title: "仅使用本机离线识别",
                    subtitle: "关闭后允许使用 Apple 云端泰语模型，通常准确度更高",
                    isOn: $settings.offline
                )
            }

            settingsSection(title: "专属热词表") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("每行填写一个人名、地名或专有名词，同时用于语音识别与 AI 精修")
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.textMuted)

                    TextEditor(text: $settings.terms)
                        .font(.system(size: 12.5))
                        .frame(height: 64)
                        .padding(6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.controlSurface.opacity(0.6))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(palette.border, lineWidth: 0.75)
                        )
                }
                .padding(16)
            }

            settingsSection(title: "实时试说台") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.phase == .listening ? "正在聆听泰语并流式转写…" : "按住或点击开始试说")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(model.phase == .listening ? palette.accent : palette.text)
                            if !model.status.isEmpty {
                                Text(model.status)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(palette.textMuted)
                            }
                        }
                        Spacer()
                        SpeechTestButton(model: model, palette: palette)
                    }

                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.controlSurface.opacity(0.55))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(palette.border, lineWidth: 0.75)
                            )

                        if model.transcript.isEmpty {
                            Text(model.phase == .listening ? "泰语转写结果将实时展开…" : "试说文字仅在此处预览，不会写入其他应用")
                                .font(.system(size: 12.5))
                                .foregroundStyle(palette.textMuted.opacity(0.75))
                                .padding(12)
                        } else {
                            ScrollView {
                                Text(model.transcript)
                                    .font(.system(size: 15))
                                    .foregroundStyle(palette.text)
                                    .lineSpacing(5)
                                    .textSelection(.enabled)
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(minHeight: 88, maxHeight: 138)

                    if !model.correctionNotice.isEmpty {
                        Text(model.correctionNotice)
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.textMuted)
                    }

                    if !model.originalTranscript.isEmpty && model.originalTranscript != model.transcript {
                        DisclosureGroup("对比语音识别原文") {
                            Text(model.originalTranscript)
                                .font(.system(size: 13))
                                .foregroundStyle(palette.textMuted)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)
                        }
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.textMuted)
                    }

                    if !model.transcript.isEmpty {
                        HStack(spacing: 8) {
                            if model.isCorrecting {
                                compactActionButton(title: "使用原文") {
                                    model.useOriginalNow()
                                }
                            }
                            Spacer()
                            compactActionButton(title: "复制文字") { model.copy() }
                            compactActionButton(title: "清空") { model.clear() }
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    // MARK: - Tab 3: AI Refinement

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            settingsSection(title: "精修引擎") {
                toggleRow(
                    title: "启用 AI 泰语精修",
                    subtitle: "松键后自动去除口语连缀词、纠正同音字与自我纠正，并补全泰语空格分句",
                    isOn: $settings.correctionEnabled
                )

                rowDivider

                let supportsWhisper = settings.currentPreset.supportsAudioTranscription
                toggleRow(
                    title: "Whisper 高精度音频重识别",
                    subtitle: supportsWhisper
                        ? "说话时仍保持流式上屏，松键后优先用音频大模型重识别再精修（Groq / OpenAI）"
                        : "当前预设接口暂不支持音频直传；使用 Groq 或 OpenAI 可启用此项",
                    showsLock: !supportsWhisper,
                    isOn: $settings.whisperEnabled
                )
                .disabled(!supportsWhisper)
                .opacity(supportsWhisper ? 1.0 : 0.48)
            }

            settingsSection(title: "服务与模型配置") {
                settingsRow(title: "服务商预设", subtitle: "") {
                    HStack(spacing: 6) {
                        ForEach(AIProviderPreset.allCases) { preset in
                            let selected = settings.currentPreset == preset
                            Button {
                                settings.applyPreset(preset)
                            } label: {
                                Text(preset.label)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                    .foregroundStyle(selected ? palette.accent : palette.textMuted)
                                    .padding(.horizontal, 9)
                                    .frame(height: 26)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                            .fill(selected ? palette.accentSoftFill : palette.controlSurface.opacity(0.65))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                            .strokeBorder(selected ? palette.accentSoftBorder : palette.border, lineWidth: 0.75)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                rowDivider

                VStack(alignment: .leading, spacing: 14) {
                    labeledField(
                        title: "接口地址",
                        placeholder: settings.currentPreset.endpointPlaceholder,
                        text: $settings.correctionEndpoint
                    )

                    labeledField(
                        title: "文本精修模型 ID",
                        placeholder: settings.currentPreset.modelPlaceholder,
                        text: $settings.correctionModel
                    )

                    if settings.whisperEnabled && settings.currentPreset.supportsAudioTranscription {
                        labeledField(
                            title: "语音识别模型 ID（Whisper）",
                            placeholder: settings.currentPreset.defaultAudioModel,
                            text: $settings.whisperModel
                        )
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("API 密钥")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.text)

                        HStack(spacing: 8) {
                            SecureField("密钥仅加密保存在 macOS 钥匙串", text: $settings.correctionKey)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12.5))
                                .padding(.horizontal, 10)
                                .frame(height: 30)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(palette.controlSurface.opacity(0.7))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(palette.border, lineWidth: 0.75)
                                )

                            compactActionButton(title: "保存密钥", isPrimary: true) {
                                settings.saveCorrectionKey()
                            }
                        }

                        if !settings.keyStatus.isEmpty {
                            Text(settings.keyStatus)
                                .font(.system(size: 11.5))
                                .foregroundStyle(palette.accent)
                        }
                    }

                    if !settings.connectionTestStatus.isEmpty {
                        Text(settings.connectionTestStatus)
                            .font(.system(size: 11.5))
                            .foregroundStyle(settings.connectionTestStatus.hasPrefix("连接成功") ? Color.green : Color.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(16)
            }
        }
    }

    // MARK: - Tab 4: Permissions & Maintenance

    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            settingsSection(title: "系统权限") {
                permissionRow(
                    title: "麦克风权限",
                    subtitle: "必需：长按快捷键说话时采集音频",
                    granted: permissions.microphone == .authorized
                ) {
                    if permissions.microphone == .notDetermined {
                        permissions.requestMicrophone()
                    } else {
                        permissions.open("Privacy_Microphone")
                    }
                }

                rowDivider

                permissionRow(
                    title: "语音识别权限",
                    subtitle: "必需：调用系统泰语听写引擎实时流式转写",
                    granted: permissions.speech == .authorized
                ) {
                    if permissions.speech == .notDetermined {
                        permissions.requestSpeech()
                    } else {
                        permissions.open("Privacy_SpeechRecognition")
                    }
                }

                rowDivider

                permissionRow(
                    title: "辅助功能权限",
                    subtitle: "开启全局快捷键与跨应用兼容写入时需要",
                    granted: permissions.accessibility
                ) {
                    permissions.requestAccessibility()
                }
            }

            settingsSection(title: "输入源维护") {
                settingsRow(
                    title: "系统输入源注册",
                    subtitle: model.installationStatus.isEmpty
                        ? "若输入法菜单出现重复项或无法激活，可执行修复"
                        : model.installationStatus
                ) {
                    HStack(spacing: 8) {
                        compactActionButton(title: "在访达中显示") {
                            permissions.revealInstalledApp()
                        }
                        compactActionButton(title: "修复输入源") {
                            model.repairInputMethod()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tab 5: About

    private var aboutSection: some View {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.5.0"
        let buildVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "11"

        return VStack(alignment: .leading, spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(palette.card)

                VStack(spacing: 12) {
                    Image(nsImage: AppBrandImage.icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 76, height: 76)
                        .shadow(
                            color: Color.black.opacity(palette.isDark ? 0.30 : 0.12),
                            radius: 10,
                            x: 0,
                            y: 4
                        )

                    VStack(spacing: 5) {
                        Text("ThaiFlow")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(palette.text)

                        Text("macOS 原生流式泰语语音输入法")
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.textMuted)
                    }
                }
                .padding(.vertical, 26)
                .padding(.horizontal, 20)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
            .shadow(
                color: palette.isDark ? Color.clear : Color.black.opacity(0.025),
                radius: 3,
                x: 0,
                y: 1
            )

            settingsSection(title: "应用信息") {
                aboutKeyValueRow(label: "应用名称", value: "ThaiFlow")
                rowDivider
                aboutKeyValueRow(label: "版本", value: "v\(shortVersion) (\(buildVersion))", monospaced: true)
                rowDivider
                aboutKeyValueRow(label: "运行环境", value: "macOS 13+ · InputMethodKit")
                rowDivider
                aboutKeyValueRow(label: "隐私机制", value: "音频仅在内存处理，密钥存于钥匙串")
            }
        }
    }

    // MARK: - Snippy Structural Primitives

    private func settingsSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(palette.text)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
            .shadow(
                color: palette.isDark ? Color.clear : Color.black.opacity(0.025),
                radius: 3,
                x: 0,
                y: 1
            )
        }
    }

    private func settingsRow<Control: View>(
        title: String,
        subtitle: String,
        showsLock: Bool = false,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: subtitle.isEmpty ? 0 : 3) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.text)

                    if showsLock {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                    }
                }

                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                control()
            }
            .frame(alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func toggleRow(
        title: String,
        subtitle: String,
        showsLock: Bool = false,
        isOn: Binding<Bool>
    ) -> some View {
        settingsRow(title: title, subtitle: subtitle, showsLock: showsLock) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(palette.accent)
        }
    }

    private func permissionRow(
        title: String,
        subtitle: String,
        granted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        settingsRow(title: title, subtitle: subtitle) {
            HStack(spacing: 8) {
                statusDotBadge(active: granted, activeLabel: "已授权", inactiveLabel: "未授权")
                if !granted {
                    compactActionButton(title: "去授权", isPrimary: true, action: action)
                }
            }
        }
    }

    private func statusDotBadge(active: Bool, activeLabel: String, inactiveLabel: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(active ? Color.green : Color.orange)
                .frame(width: 6.5, height: 6.5)
            Text(active ? activeLabel : inactiveLabel)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(active ? Color.green : Color.orange)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill((active ? Color.green : Color.orange).opacity(0.12))
        )
    }

    private func compactActionButton(
        title: String,
        isPrimary: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isPrimary ? Color.white : (disabled ? palette.textMuted.opacity(0.5) : palette.text))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 11)
                .frame(height: 27)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isPrimary ? palette.accent : palette.controlSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(isPrimary ? Color.clear : palette.border, lineWidth: 0.75)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func headerGhostButton(
        title: String,
        systemImage: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(disabled ? palette.textMuted.opacity(0.5) : palette.textMuted)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(palette.controlSurface.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func labeledField(title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.text)

            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(palette.text)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(palette.controlSurface.opacity(0.7))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(palette.border, lineWidth: 0.75)
                )
        }
    }

    private func aboutKeyValueRow(label: String, value: String, monospaced: Bool = false) -> some View {
        HStack(alignment: .center, spacing: 16) {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.text)

            Spacer(minLength: 12)

            Text(value)
                .font(monospaced ? .system(size: 12, weight: .medium, design: .monospaced) : .system(size: 12.5))
                .foregroundStyle(palette.textMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(palette.innerDivider)
            .frame(height: 1)
    }
}

private struct SpeechTestButton: View {
    @ObservedObject var model: AppModel
    let palette: ThaiFlowPalette

    private var isListening: Bool { model.phase == .listening }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isListening ? "stop.fill" : "mic.fill")
                .font(.system(size: 11, weight: .semibold))
            Text(isListening ? "完成 (\(Int(model.elapsed))s)" : "开始试说")
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 13)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isListening ? Color.red : palette.accent)
        )
        .contentShape(Rectangle())
        .opacity(model.phase == .finishing ? 0.5 : 1)
        .allowsHitTesting(model.phase != .finishing)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if model.previewPressStart == nil {
                        model.previewPressDown()
                    }
                }
                .onEnded { _ in
                    model.previewPressUp()
                }
        )
    }
}

// MARK: - Frosted Glass Capsule HUD (Snippy Floating Aesthetic)

private struct AcousticBarMeter: View {
    let level: Float
    let active: Bool
    let accent: Color
    let idle: Color

    private let weights: [CGFloat] = [0.32, 0.52, 0.74, 0.92, 1.0, 0.92, 0.74, 0.52, 0.32]

    var body: some View {
        let clamped = CGFloat(max(0, min(1, level)))
        HStack(spacing: 3) {
            ForEach(0..<weights.count, id: \.self) { index in
                let weight = weights[index]
                let barHeight: CGFloat = active
                    ? max(3.5, 3.5 + clamped * 14.5 * weight)
                    : 3.5
                Capsule(style: .continuous)
                    .fill(active && clamped > 0.04 ? accent : idle)
                    .frame(width: 2.6, height: barHeight)
                    .animation(.interpolatingSpring(stiffness: 340, damping: 24), value: clamped)
            }
        }
        .frame(height: 18)
    }
}

struct CapsuleHUDView: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var colorScheme

    private var theme: ThaiFlowFloatingPalette {
        ThaiFlowFloatingPalette(colorScheme: colorScheme)
    }

    var body: some View {
        HStack(spacing: 9) {
            switch model.phase {
            case .finishing:
                ProgressView()
                    .controlSize(.mini)
                    .frame(width: 12, height: 12)
                Text(model.refiningStage.isEmpty ? "整理中" : model.refiningStage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)

            case .failed:
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.danger)
                Text(model.status.isEmpty ? "录音未完成" : model.status)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .truncationMode(.tail)

            case .listening:
                Circle()
                    .fill(theme.danger)
                    .frame(width: 6, height: 6)
                    .opacity(0.65 + Double(min(1, model.level)) * 0.35)
                AcousticBarMeter(
                    level: model.level,
                    active: true,
                    accent: theme.accent,
                    idle: theme.barIdle
                )

            default:
                AcousticBarMeter(
                    level: 0,
                    active: false,
                    accent: theme.accent,
                    idle: theme.barIdle
                )
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
        .background {
            ZStack {
                Capsule(style: .continuous)
                    .fill(.regularMaterial)
                Capsule(style: .continuous)
                    .fill(theme.surface.opacity(theme.isDark ? 0.78 : 0.86))
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: theme.isDark
                                ? [Color.white.opacity(0.07), Color.white.opacity(0.01)]
                                : [Color.white.opacity(0.88), Color(red: 245 / 255, green: 247 / 255, blue: 251 / 255).opacity(0.72)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .overlay(
            Capsule(style: .continuous)
                .inset(by: 0.75)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(theme.isDark ? 0.16 : 0.72),
                            Color.white.opacity(theme.isDark ? 0.02 : 0.14)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.85
                )
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    theme.isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08),
                    lineWidth: 0.85
                )
        )
        .shadow(color: Color.black.opacity(theme.isDark ? 0.38 : 0.12), radius: 10, x: 0, y: 4)
        .shadow(color: Color.black.opacity(theme.isDark ? 0.20 : 0.05), radius: 2.5, x: 0, y: 1)
        .fixedSize()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

typealias OverlayView = CapsuleHUDView
