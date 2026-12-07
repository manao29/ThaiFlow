import AppKit
import SwiftUI
import Combine
import Carbon
import os
import ThaiFlowCore

final class AppModel: ObservableObject {
    private let log = Logger(subsystem: "app.thaiflow.inputmethod.ThaiFlow", category: "VoiceSession")
    let settings = Settings()
    let permissions = Permissions()
    let hotkey = HotkeyMonitor()
    private let speech = SpeechEngine()
    private var session = Session()
    @Published var page: Page = .general
    private var delivered = false
    private var previewSession = false
    private var awaitingIME = false
    private var armDeadline = Date()
    @Published var phase: SessionPhase = .idle
    @Published var transcript = ""
    @Published var originalTranscript = ""
    @Published var isCorrecting = false
    @Published var refiningStage = ""
    @Published var correctionNotice = ""
    private var correctionTask: Task<Void, Never>?
    private var pendingDelivery = false
    private let corrector = TextCorrector()
    @Published var status = "准备就绪，按住快捷键即可说泰语"
    @Published var level: Float = 0
    @Published var waveformLevels: [Float] = Array(repeating: 0, count: 11)
    @Published var elapsed = 0.0
    @Published var shortcutWorking = false
    @Published var destination = "实时转写预览"
    @Published var microphones = Microphone.all()
    var showOverlay: (() -> Void)?
    var hideOverlay: (() -> Void)?
    var openSettings: (() -> Void)?
    private var target: InsertionTarget?
    private var imeTarget: IMEDestination?
    @Published var inputMethodSelected = false
    @Published var installationStatus = ""
    @Published var previewPressStart: Date?
    @Published var wasPreviewListening = false
    private var armWork: DispatchWorkItem?
    private var fastFinalizeWork: DispatchWorkItem?
    private var finishWork: DispatchWorkItem?
    private var timer: Timer?
    private var permissionTimer: Timer?
    private var began = Date()
    private var lastVoice = Date()
    private var heardVoice = false
    private var subscriptions = Set<AnyCancellable>()
    private var observers: [NSObjectProtocol] = []
    
    var active: Bool { phase == .arming || phase == .listening || phase == .finishing }
    
    init() {
        hotkey.shouldHandleGlobalEvent = {
            !InputMethodBridge.isSelected()
        }
        hotkey.onDown = { [weak self] in self?.arm() }
        hotkey.onUp = { [weak self] in self?.release() }
        hotkey.onCancel = { [weak self] in if self?.active == true { self?.cancel() } }
        hotkey.isSessionActive = { [weak self] in self?.active ?? false }
        hotkey.onFailure = { [weak self] in self?.status = "快捷键监听已恢复，请重新长按" }
        
        settings.$shortcut.dropFirst().sink { [weak self] value in
            self?.cancelIfActive()
            self?.hotkey.shortcut = value
        }.store(in: &subscriptions)

        settings.$globalHotkey.dropFirst().sink { [weak self] _ in
            self?.refreshPermissions()
        }.store(in: &subscriptions)
        
        settings.$offline.dropFirst().sink { [weak self] _ in
            self?.cancelIfActive()
        }.store(in: &subscriptions)

        settings.$removeFillers.dropFirst().sink { [weak self] _ in
            self?.cancelIfActive()
        }.store(in: &subscriptions)

        settings.$correctionEnabled.dropFirst().sink { [weak self] _ in self?.cancelIfActive() }.store(in: &subscriptions)
        settings.$correctionEndpoint.dropFirst().sink { [weak self] _ in self?.cancelIfActive() }.store(in: &subscriptions)
        settings.$correctionModel.dropFirst().sink { [weak self] _ in self?.cancelIfActive() }.store(in: &subscriptions)
        settings.$correctionKey.dropFirst().sink { [weak self] _ in self?.cancelIfActive() }.store(in: &subscriptions)
        settings.$whisperEnabled.dropFirst().sink { [weak self] _ in self?.cancelIfActive() }.store(in: &subscriptions)
        settings.$whisperModel.dropFirst().sink { [weak self] _ in self?.cancelIfActive() }.store(in: &subscriptions)
        
        settings.$deviceUID.dropFirst().sink { [weak self] _ in
            self?.cancelIfActive()
        }.store(in: &subscriptions)
        
        settings.$enabled.dropFirst().sink { [weak self] value in
            self?.cancelIfActive()
            self?.hotkey.enabled = value
            self?.refreshPermissions()
        }.store(in: &subscriptions)
        
        speech.onLevel = { [weak self] value in
            guard let self, self.phase == .listening else { return }
            self.level = value
            if value > 0.12 {
                self.lastVoice = Date()
                self.heardVoice = true
            }
        }
        speech.onBands = { [weak self] bands in
            guard let self, self.phase == .listening, bands.count >= 5 else { return }
            self.updateWaveform(fromBands: bands)
        }
        speech.onResult = { [weak self] text, final in
            self?.receive(text, final: final)
        }
        speech.onError = { [weak self] message in
            self?.fail(message)
        }
        
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.cancelIfActive()
            })
        }
        observers.append(workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.phase == .listening || self.phase == .finishing, self.target != nil else { return }
            if !self.target!.unchanged() {
                self.target = nil
                self.destination = "焦点已改变 · 结束后保留文字"
            }
        })
        
        // Listen immediately to input method switching via distributed center and local center
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDistributedCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, observer, _, _, _ in
                guard let observer else { return }
                let model = Unmanaged<AppModel>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async {
                    model.refreshPermissions()
                }
            },
            kTISNotifySelectedKeyboardInputSourceChanged,
            nil,
            .deliverImmediately
        )
        observers.append(NotificationCenter.default.addObserver(
            forName: NSTextInputContext.keyboardSelectionDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshPermissions()
        })
        
        // Refresh permissions conservatively to avoid IPC pressure
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshPermissions()
        }
        refreshPermissions()
    }
    
    deinit {
        CFNotificationCenterRemoveObserver(
            CFNotificationCenterGetDistributedCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            CFNotificationName(kTISNotifySelectedKeyboardInputSourceChanged),
            nil
        )
    }
    
    func refreshPermissions() {
        permissions.refresh()
        hotkey.shortcut = settings.shortcut
        hotkey.enabled = settings.enabled
        inputMethodSelected = InputMethodBridge.isSelected()
        
        if inputMethodSelected {
            // When ThaiFlow is the active input method, ensure hotkey monitor is active
            // if accessibility is granted so the shortcut works immediately on the first press
            // without waiting for the client application to initialize IMK.
            if settings.enabled && permissions.accessibility {
                if !hotkey.installed { _ = hotkey.install() }
                shortcutWorking = hotkey.installed
            } else {
                shortcutWorking = settings.enabled
            }
        } else {
            // Global hotkey interception is opt-in so that other IMs' own voice
            // features (e.g. Doubao) never get a competing ThaiFlow HUD.
            if settings.enabled && settings.globalHotkey && permissions.accessibility {
                if !hotkey.installed {
                    shortcutWorking = hotkey.install()
                } else {
                    shortcutWorking = true
                }
            } else {
                if hotkey.installed { hotkey.stop() }
                shortcutWorking = false
                if active { cancelIfActive() }
            }
        }
        if active && !permissions.ready {
            fail("麦克风或语音识别权限受限，请在设置中检查。")
        }
    }
    
    func inputMethodActivated() {
        inputMethodSelected = true
        shortcutWorking = settings.enabled
        if settings.enabled && permissions.accessibility && !hotkey.installed {
            _ = hotkey.install()
        }
    }
    
    func inputMethodDeactivated() {
        imeTarget?.clearMarkedText()
        imeTarget = nil
        if active && !awaitingIME && !previewSession { fail("输入焦点已改变，已停止录音并保留文字") }
        inputMethodSelected = InputMethodBridge.isSelected()
        refreshPermissions()
    }
    
    func invalidateInputMethodTarget() {
        imeTarget?.clearMarkedText()
        imeTarget = nil
    }
    
    func registerInputMethod() {
        installationStatus = InputMethodBridge.repairInstalled()
        refreshPermissions()
    }
    
    func repairInputMethod() {
        installationStatus = InputMethodBridge.repairInstalled()
        refreshPermissions()
    }
    
    func selectInputMethod() {
        if InputMethodBridge.selectInputSource() {
            inputMethodSelected = true
            installationStatus = "已成功切换至 ThaiFlow 系统输入法"
            refreshPermissions()
        } else {
            registerInputMethod()
        }
    }
    
    func refreshDevices() { microphones = Microphone.all() }
    
    func arm() {
        guard settings.enabled, !active else { return }
        guard InputMethodBridge.isSelected() || settings.globalHotkey else { return }
        guard permissions.ready else {
            if permissions.microphone == .notDetermined { permissions.requestMicrophone() }
            if permissions.speech == .notDetermined { permissions.requestSpeech() }
            status = "请先在“权限与维护”中允许麦克风与语音识别"
            page = .permissions
            openSettings?()
            return
        }
        
        delivered = false
        previewSession = false
        transcript = ""
        originalTranscript = ""
        correctionNotice = ""
        
        guard let token = session.arm() else { return }
        log.notice("Voice arming; waiting for input destination")
        phase = .arming
        status = "正在准备语音输入…"
        awaitingIME = InputMethodBridge.isSelected()
        armDeadline = Date().addingTimeInterval(max(settings.holdDelay, 0.1) + 0.8)
        // Present before any synchronous client/AX calls, then let AppKit draw.
        showOverlay?()
        let work = DispatchWorkItem { [weak self] in self?.prepareDestination(token) }
        armWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(settings.holdDelay, 0.1), execute: work)
    }

    private func prepareDestination(_ token: UUID) {
        guard session.id == token, phase == .arming else { return }
        if awaitingIME {
            guard InputMethodBridge.isSelected() else { cancel(); return }
            imeTarget = IMEDestination()
            if imeTarget == nil {
                guard Date() < armDeadline else {
                    fail("输入框尚未就绪，请点击文本框后重新长按快捷键")
                    return
                }
                let work = DispatchWorkItem { [weak self] in self?.prepareDestination(token) }
                armWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: work)
                return
            }
            target = nil
        } else {
            target = InsertionTarget.capture()
        }
        awaitingIME = false
        destination = imeTarget != nil ? "通过系统输入法写入当前输入框" : target.map { "输入到 \($0.appName)" } ?? "浮窗实时转写 · 结束后可复制"
        begin(token)
    }
    
    func togglePreview() {
        if phase == .listening {
            stopPreview()
        } else {
            startPreview()
        }
    }
    
    func previewPressDown() {
        previewPressStart = Date()
        wasPreviewListening = (phase == .listening)
        if phase != .listening {
            startPreview()
        }
    }
    
    func previewPressUp() {
        guard let start = previewPressStart else { return }
        let duration = Date().timeIntervalSince(start)
        previewPressStart = nil
        
        if duration >= 0.35 {
            // User held down to speak and released
            if phase == .listening {
                stopPreview()
            }
        } else {
            // Short tap:
            // If it was already recording when the tap started, stop it now
            if wasPreviewListening && phase == .listening {
                stopPreview()
            }
            // If it just started, keep recording so the user can speak and tap again to stop
        }
    }
    
    func startPreview() {
        cancelIfActive()
        if !permissions.ready {
            if permissions.microphone == .notDetermined { permissions.requestMicrophone() }
            if permissions.speech == .notDetermined { permissions.requestSpeech() }
            if permissions.microphone != .authorized || permissions.speech != .authorized {
                status = "请先允许麦克风与语音识别权限"
                page = .permissions
                return
            }
        }
        
        previewSession = true
        target = nil
        imeTarget = nil
        guard let token = session.arm() else { return }
        guard session.begin(token) else { return }
        log.notice("Voice listening")
        phase = .listening
        status = "正在试说录音，请说泰语…"
        delivered = false
        transcript = ""
        originalTranscript = ""
        correctionNotice = ""
        level = 0
        waveformLevels = Array(repeating: 0, count: 11)
        elapsed = 0
        began = Date()
        lastVoice = began
        heardVoice = false
        
        speech.start(settings: settings)
        
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.elapsed = Date().timeIntervalSince(self.began)
            if self.elapsed >= 35 {
                self.stopPreview()
            }
        }
    }
    
    func stopPreview() {
        release()
    }
    
    private func begin(_ token: UUID) {
        guard session.begin(token) else { return }
        log.notice("Voice listening")
        phase = .listening
        status = "正在聆听泰语…"
        elapsed = 0
        level = 0
        waveformLevels = Array(repeating: 0, count: 11)
        began = Date()
        lastVoice = began
        heardVoice = false
        showOverlay?()
        
        speech.start(settings: settings)
        if settings.sounds { NSSound(named: "Tink")?.play() }
        
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.elapsed = Date().timeIntervalSince(self.began)
            if self.elapsed >= 55 {
                self.release()
            } else if self.settings.silenceStop && self.heardVoice && Date().timeIntervalSince(self.lastVoice) >= 2.5 {
                self.release()
            }
        }
    }
    
    func release() {
        armWork?.cancel()
        armWork = nil
        if phase == .arming {
            session.cancel()
            phase = .idle
            target = nil
            imeTarget = nil
            awaitingIME = false
            hideOverlay?()
            return
        }
        guard session.finish() else { return }
        phase = .finishing
        status = "正在完成转写…"
        timer?.invalidate()
        timer = nil
        level = 0
        waveformLevels = Array(repeating: 0, count: 11)
        speech.endAudio()
        
        let token = session.id
        fastFinalizeWork?.cancel()
        let fastWork = DispatchWorkItem { [weak self] in
            guard let self, self.session.id == token, self.phase == .finishing else { return }
            let draft = self.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !draft.isEmpty else { return }
            self.log.notice("Fast-finalizing streaming transcript after key release")
            self.receive(draft, final: true)
        }
        fastFinalizeWork = fastWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25, execute: fastWork)

        finishWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.session.id == token, self.phase == .finishing else { return }
            self.fail(self.transcript.isEmpty ? "未收到泰语识别结果，请靠近麦克风重试" : "转写已收尾，文字已保留，可直接复制")
        }
        finishWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }
    
    private func receive(_ text: String, final: Bool) {
        guard session.result(text, final: final, token: session.id) else { return }
        transcript = session.text
        
        // STREAMING INLINE MARKED TEXT AT THE CURSOR LOCATION IN REAL TIME!
        if !final {
            if settings.autoInsert && !previewSession { imeTarget?.updateMarkedText(session.text) }
            return
        }

        let wavData = (settings.correctionEnabled && settings.whisperEnabled) ? speech.consumeCapturedWAV() : nil

        fastFinalizeWork?.cancel()
        fastFinalizeWork = nil
        finishWork?.cancel()
        finishWork = nil
        timer?.invalidate()
        timer = nil
        speech.cancel()
        level = 0
        waveformLevels = Array(repeating: 0, count: 11)

        if settings.punctuation || settings.removeFillers {
            transcript = ThaiTextFormatter.format(
                transcript,
                enabled: settings.punctuation,
                removeFillers: settings.removeFillers
            )
        }
        
        let deliver = session.canDeliver && settings.autoInsert && !previewSession
        session.review()
        originalTranscript = transcript
        if settings.correctionEnabled && (!transcript.isEmpty || wavData != nil) {
            let configuration = settings.correctionConfiguration
            do { _ = try configuration.url() } catch {
                correctionNotice = "AI 未配置，已使用原文"
                finishDelivery(deliver)
                return
            }
            phase = .finishing
            isCorrecting = true
            refiningStage = wavData != nil && !configuration.audioModel.isEmpty ? "音频转写中" : "精修中"
            pendingDelivery = deliver
            status = "正在精修…"
            imeTarget?.freezeSelection()
            let token = session.id
            let original = transcript
            let terms = TextPolicy.terms(settings.terms)
            let punctuationEnabled = settings.punctuation
            let fillersEnabled = settings.removeFillers
            correctionTask = Task { @MainActor [weak self] in
                guard let self else { return }
                var refinementInput = original
                var whisperText: String?
                if let wavData, !configuration.audioModel.isEmpty {
                    do {
                        let rawWhisper = try await self.corrector.transcribeAudio(wavData, terms: terms, configuration: configuration)
                        try Task.checkCancellation()
                        guard self.session.id == token, self.isCorrecting else { return }
                        let formattedWhisper = (punctuationEnabled || fillersEnabled)
                            ? ThaiTextFormatter.format(rawWhisper, enabled: punctuationEnabled, removeFillers: fillersEnabled)
                            : rawWhisper
                        if !formattedWhisper.isEmpty {
                            whisperText = formattedWhisper
                            refinementInput = formattedWhisper
                        }
                    } catch {
                        // Silent fallback to streaming/Apple Speech transcript
                    }
                }
                guard !Task.isCancelled, self.session.id == token, self.isCorrecting else { return }
                if refinementInput.isEmpty {
                    self.refiningStage = ""
                    self.isCorrecting = false
                    self.correctionTask = nil
                    self.finishDelivery(deliver)
                    return
                }
                self.refiningStage = "精修中"
                do {
                    var corrected = try await self.corrector.correct(refinementInput, terms: terms, configuration: configuration)
                    guard !Task.isCancelled, self.session.id == token, self.isCorrecting else { return }
                    if punctuationEnabled {
                        corrected = ThaiTextFormatter.sanitizeThaiPunctuation(corrected)
                    }
                    self.transcript = corrected
                    if whisperText != nil {
                        self.correctionNotice = "Whisper 重识别 + AI 精修完成"
                    } else {
                        self.correctionNotice = corrected == original ? "AI 已检查，无需修改" : "AI 已纠错，可在下方对照原文"
                    }
                } catch {
                    guard !Task.isCancelled, self.session.id == token, self.isCorrecting else { return }
                    if let whisperText {
                        self.transcript = whisperText
                        self.correctionNotice = "Whisper 转写完成（LLM 精修跳过）"
                    } else {
                        self.correctionNotice = "\(error.localizedDescription)；已使用原文"
                    }
                }
                self.refiningStage = ""
                self.isCorrecting = false
                self.correctionTask = nil
                self.finishDelivery(deliver)
            }
            return
        }
        finishDelivery(deliver)
    }

    func testAIConnection() {
        let configuration = settings.correctionConfiguration
        do {
            _ = try configuration.url()
        } catch {
            settings.connectionTestStatus = "请先填写完整的 HTTPS 接口地址、模型 ID 和 API 密钥"
            return
        }
        settings.isTestingConnection = true
        settings.connectionTestStatus = "正在测试 AI 精修接口…"
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let output = try await self.corrector.testConnection(configuration: configuration)
                self.settings.connectionTestStatus = "连接成功 · 示例输出：\(output)"
            } catch {
                self.settings.connectionTestStatus = "连接失败：\(error.localizedDescription)"
            }
            self.settings.isTestingConnection = false
        }
    }

    func useOriginalNow() {
        guard isCorrecting else { return }
        correctionTask?.cancel()
        correctionTask = nil
        isCorrecting = false
        refiningStage = ""
        transcript = originalTranscript
        correctionNotice = "已跳过 AI，使用原文"
        finishDelivery(pendingDelivery)
    }

    private func finishDelivery(_ deliver: Bool) {
        phase = .review
        
        if transcript.isEmpty {
            imeTarget?.clearMarkedText()
            status = "未检测到有效泰语，请重试"
        } else if deliver, let imeTarget, imeTarget.commit(ThaiTextFormatter.joining(transcript, after: imeTarget.precedingText, enabled: settings.separateDictations)) {
            status = "已通过系统输入法写入"
            delivered = true
        } else if deliver, let target, let message = target.insert(ThaiTextFormatter.joining(transcript, after: target.precedingText, enabled: settings.separateDictations), pasteFallback: settings.pasteFallback) {
            status = message
            delivered = true
        } else {
            imeTarget?.clearMarkedText()
            status = "泰语转写已完成，已保留供复制"
        }
        
        target = nil
        imeTarget = nil
        
        // A previous session must never hide a newer session’s HUD.
        let overlayToken = session.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            if self?.session.id == overlayToken, self?.phase == .review || self?.phase == .idle {
                self?.hideOverlay?()
            }
        }
    }
    
    func fail(_ message: String) {
        guard active else { return }
        correctionTask?.cancel()
        correctionTask = nil
        isCorrecting = false
        refiningStage = ""
        log.notice("Voice stopped: \(message, privacy: .public)")
        awaitingIME = false
        armWork?.cancel()
        fastFinalizeWork?.cancel()
        fastFinalizeWork = nil
        finishWork?.cancel()
        finishWork = nil
        timer?.invalidate()
        timer = nil
        speech.cancel()
        level = 0
        waveformLevels = Array(repeating: 0, count: 11)
        imeTarget?.clearMarkedText()
        session.fail()
        phase = .failed
        status = message
        target = nil
        imeTarget = nil
        
        let overlayToken = session.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            if self?.session.id == overlayToken, self?.phase == .failed {
                self?.hideOverlay?()
            }
        }
    }
    
    func cancelIfActive() { if active { cancel() } }
    
    func cancel() {
        correctionTask?.cancel()
        correctionTask = nil
        isCorrecting = false
        refiningStage = ""
        armWork?.cancel()
        fastFinalizeWork?.cancel()
        fastFinalizeWork = nil
        finishWork?.cancel()
        finishWork = nil
        timer?.invalidate()
        timer = nil
        speech.cancel()
        imeTarget?.clearMarkedText()
        session.cancel()
        awaitingIME = false
        previewSession = false
        delivered = false
        phase = .idle
        transcript = ""
        originalTranscript = ""
        correctionNotice = ""
        target = nil
        imeTarget = nil
        level = 0
        waveformLevels = Array(repeating: 0, count: 11)
        elapsed = 0
        status = "已取消本次录音"
        hideOverlay?()
    }
    
    func clear() {
        cancel()
        status = "准备就绪，随时说泰语"
    }
    
    func copy() {
        guard !transcript.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(transcript, forType: .string)
        status = "已复制泰语文字到剪贴板"
    }
    
    private func updateWaveform(fromBands bands: [Float]) {
        var next = waveformLevels
        if next.count != 11 {
            next = Array(repeating: 0, count: 11)
        }
        // Shift outward from center (index 5) so spoken syllables ripple across the capsule
        let prev = next
        let centerRaw = bands[2]
        let centerTarget: Float = centerRaw < 0.03 ? 0 : centerRaw
        next[5] = prev[5] + (centerTarget - prev[5]) * (centerTarget > prev[5] ? 0.68 : 0.34)

        let offsets: [(idx: Int, src: Int, band: Int)] = [
            (4, 5, 1), (6, 5, 3),
            (3, 4, 0), (7, 6, 4),
            (2, 3, 1), (8, 7, 3),
            (1, 2, 0), (9, 8, 4),
            (0, 1, 2), (10, 9, 2)
        ]
        for item in offsets {
            let energy = bands[item.band]
            let target = energy < 0.03 ? prev[item.src] * 0.65 : (prev[item.src] * 0.55 + energy * 0.45)
            let rate: Float = target > prev[item.idx] ? 0.65 : 0.32
            next[item.idx] = prev[item.idx] + (target - prev[item.idx]) * rate
        }
        waveformLevels = next
    }

    func shutdown() {
        ClipboardBridge.shared.restore()
        cancel()
        hotkey.stop()
        permissionTimer?.invalidate()
    }
}
