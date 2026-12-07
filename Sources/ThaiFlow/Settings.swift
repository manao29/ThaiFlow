import AppKit
import SwiftUI
import Speech
import AVFoundation
import ServiceManagement
import ThaiFlowCore

final class Settings: ObservableObject {
    private let defaults = UserDefaults(suiteName: "app.thaiflow.mac")!
    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "enabled") } }
    @Published var shortcut: Shortcut { didSet { defaults.set(shortcut.rawValue, forKey: "shortcut") } }
    @Published var globalHotkey: Bool { didSet { defaults.set(globalHotkey, forKey: "globalHotkey") } }
    @Published var holdDelay: Double { didSet { defaults.set(holdDelay, forKey: "holdDelay") } }
    @Published var offline: Bool { didSet { defaults.set(offline, forKey: "offline") } }
    @Published var punctuation: Bool { didSet { defaults.set(punctuation, forKey: "punctuation") } }
    @Published var removeFillers: Bool { didSet { defaults.set(removeFillers, forKey: "removeFillers") } }
    @Published var silenceStop: Bool { didSet { defaults.set(silenceStop, forKey: "silenceStop") } }
    @Published var autoInsert: Bool { didSet { defaults.set(autoInsert, forKey: "autoInsert") } }
    @Published var separateDictations: Bool { didSet { defaults.set(separateDictations, forKey: "separateDictations") } }
    @Published var pasteFallback: Bool { didSet { defaults.set(pasteFallback, forKey: "pasteFallback") } }
    @Published var sounds: Bool { didSet { defaults.set(sounds, forKey: "sounds") } }
    @Published var appearance: String { didSet { defaults.set(appearance, forKey: "appearance"); applyAppearance() } }
    @Published var terms: String { didSet { defaults.set(terms, forKey: "terms") } }
    @Published var deviceUID: String { didSet { defaults.set(deviceUID, forKey: "deviceUID") } }
    @Published var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginError = ""
    @Published var correctionEnabled: Bool { didSet { defaults.set(correctionEnabled, forKey: "correctionEnabled") } }
    @Published var aiPreset: String { didSet { defaults.set(aiPreset, forKey: "aiPreset") } }
    @Published var correctionEndpoint: String { didSet { defaults.set(correctionEndpoint, forKey: "correctionEndpoint") } }
    @Published var correctionModel: String { didSet { defaults.set(correctionModel, forKey: "correctionModel") } }
    @Published var whisperEnabled: Bool { didSet { defaults.set(whisperEnabled, forKey: "whisperEnabled") } }
    @Published var whisperModel: String { didSet { defaults.set(whisperModel, forKey: "whisperModel") } }
    @Published var keyboardPrediction: Bool { didSet { defaults.set(keyboardPrediction, forKey: "keyboardPrediction") } }
    @Published var correctionKey = CorrectionKeychain.read()
    @Published var keyStatus = ""
    @Published var connectionTestStatus = ""
    @Published var isTestingConnection = false

    var currentPreset: AIProviderPreset {
        AIProviderPreset(rawValue: aiPreset) ?? .custom
    }

    var effectiveWhisperModel: String {
        let trimmed = whisperModel.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? currentPreset.defaultAudioModel : trimmed
    }

    var correctionConfiguration: CorrectionConfiguration {
        CorrectionConfiguration(
            endpoint: correctionEndpoint,
            model: correctionModel,
            key: correctionKey,
            audioModel: effectiveWhisperModel
        )
    }

    func applyPreset(_ preset: AIProviderPreset) {
        aiPreset = preset.rawValue
        if preset != .custom {
            correctionEndpoint = preset.defaultEndpoint
        }
        let knownDefaults = Set(AIProviderPreset.allCases.map(\.suggestedModel).filter { !$0.isEmpty })
        let trimmedModel = correctionModel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !preset.suggestedModel.isEmpty && (trimmedModel.isEmpty || knownDefaults.contains(trimmedModel)) {
            correctionModel = preset.suggestedModel
        }
        if !preset.supportsAudioTranscription {
            whisperEnabled = false
        } else {
            let knownAudioDefaults = Set(AIProviderPreset.allCases.map(\.defaultAudioModel).filter { !$0.isEmpty })
            let trimmedAudio = whisperModel.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedAudio.isEmpty || knownAudioDefaults.contains(trimmedAudio) {
                whisperModel = preset.defaultAudioModel
            }
        }
        connectionTestStatus = ""
    }

    func saveCorrectionKey() {
        keyStatus = CorrectionKeychain.save(correctionKey) ? "密钥已存入钥匙串" : "未能保存密钥，请检查钥匙串权限"
    }

    init() {
        defaults.register(defaults: [
            "enabled": true,
            "shortcut": "rightOption",
            "globalHotkey": false,
            "holdDelay": 0.08,
            "offline": true,
            "punctuation": true,
            "removeFillers": true,
            "silenceStop": false,
            "autoInsert": true,
            "separateDictations": true,
            "pasteFallback": true,
            "sounds": false,
            "appearance": "system",
            "terms": "",
            "deviceUID": "",
            "showMenuBarIcon": false,
            "aiPreset": AIProviderPreset.doubao.rawValue,
            "whisperEnabled": false,
            "whisperModel": "",
            "keyboardPrediction": true
        ])
        if defaults.object(forKey: "enabled") == nil {
            enabled = true
        } else {
            enabled = defaults.bool(forKey: "enabled")
        }
        shortcut = Shortcut(rawValue: defaults.string(forKey: "shortcut") ?? "") ?? .rightOption
        globalHotkey = defaults.bool(forKey: "globalHotkey")
        let savedDelay = defaults.double(forKey: "holdDelay")
        holdDelay = min(0.8, max(0.05, savedDelay == 0 ? 0.08 : savedDelay))
        offline = defaults.bool(forKey: "offline")
        punctuation = defaults.bool(forKey: "punctuation")
        removeFillers = defaults.bool(forKey: "removeFillers")
        silenceStop = defaults.bool(forKey: "silenceStop")
        autoInsert = true
        separateDictations = defaults.bool(forKey: "separateDictations")
        pasteFallback = true
        sounds = defaults.bool(forKey: "sounds")
        appearance = defaults.string(forKey: "appearance") ?? "system"
        terms = defaults.string(forKey: "terms") ?? ""
        deviceUID = defaults.string(forKey: "deviceUID") ?? ""
        showMenuBarIcon = defaults.bool(forKey: "showMenuBarIcon")
        correctionEnabled = defaults.bool(forKey: "correctionEnabled")
        let savedPreset = defaults.string(forKey: "aiPreset") ?? AIProviderPreset.doubao.rawValue
        aiPreset = savedPreset
        let savedEndpoint = defaults.string(forKey: "correctionEndpoint") ?? ""
        if savedEndpoint.isEmpty, let preset = AIProviderPreset(rawValue: savedPreset), preset != .custom {
            correctionEndpoint = preset.defaultEndpoint
        } else {
            correctionEndpoint = savedEndpoint
        }
        correctionModel = defaults.string(forKey: "correctionModel") ?? ""
        whisperEnabled = defaults.bool(forKey: "whisperEnabled")
        whisperModel = defaults.string(forKey: "whisperModel") ?? ""
        keyboardPrediction = defaults.object(forKey: "keyboardPrediction") == nil ? true : defaults.bool(forKey: "keyboardPrediction")
    }

    func applyAppearance() {
        NSApp.appearance = appearance == "system" ? nil : NSAppearance(named: appearance == "dark" ? .darkAqua : .aqua)
    }

    func setLogin(_ value: Bool) {
        do {
            if value {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
            loginError = SMAppService.mainApp.status == .requiresApproval ? "请在系统设置 → 通用 → 登录项中允许 ThaiFlow。" : ""
        } catch {
            loginError = "无法更改登录项：\(error.localizedDescription)"
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

final class Permissions: ObservableObject {
    @Published var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
    @Published var speech = SFSpeechRecognizer.authorizationStatus()
    @Published var accessibility = AXIsProcessTrusted()
    @Published var inputMonitoring = CGPreflightListenEventAccess()

    var ready: Bool { microphone == .authorized && speech == .authorized }

    func refresh() {
        microphone = AVCaptureDevice.authorizationStatus(for: .audio)
        speech = SFSpeechRecognizer.authorizationStatus()
        accessibility = AXIsProcessTrusted()
        inputMonitoring = CGPreflightListenEventAccess()
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        accessibility = AXIsProcessTrustedWithOptions(options)
        open("Privacy_Accessibility")
    }

    func revealInstalledApp() {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Input Methods/ThaiFlow.app")
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        }
    }

    func resetAccessibility() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        task.arguments = ["reset", "Accessibility", "app.thaiflow.inputmethod.ThaiFlow"]
        try? task.run()
        task.waitUntilExit()
        refresh()
    }

    func requestMicrophone() {
        AVCaptureDevice.requestAccess(for: .audio) { _ in
            DispatchQueue.main.async { self.refresh() }
        }
    }

    func requestSpeech() {
        SFSpeechRecognizer.requestAuthorization { _ in
            DispatchQueue.main.async { self.refresh() }
        }
    }

    func open(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
