import AppKit
import Speech
import AVFoundation
import AudioToolbox
import ThaiFlowCore

final class SpeechEngine {
    var onResult: ((String, Bool) -> Void)?
    var onError: ((String) -> Void)?
    var onLevel: ((Float) -> Void)?
    var onBands: (([Float]) -> Void)?
    
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "th-TH"))
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapped = false
    private var generation = UUID() // main-thread callback fence
    private var audioGeneration = UUID() // audioQueue only
    private var audioObserver: NSObjectProtocol?
    private let audioQueue = DispatchQueue(label: "app.thaiflow.audio", qos: .userInteractive)

    // In-memory 16kHz mono Int16 capture for optional Whisper re-transcription (never persisted to disk)
    private var captureAudio = false
    private var pcmData = Data()
    private let maxPCMBytes = 16_000 * 2 * 60
    private var audioConverter: AVAudioConverter?
    private let targetAudioFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
    
    func start(settings: Settings) {
        let token = UUID()
        generation = token
        let offline = settings.offline
        let deviceUID = settings.deviceUID
        let punctuation = settings.punctuation
        let removeFillers = settings.removeFillers
        let terms = TextPolicy.terms(settings.terms)
        let shouldCaptureWAV = settings.correctionEnabled && settings.whisperEnabled

        audioQueue.async { [weak self] in
            guard let self else { return }
            self.audioGeneration = token
            self.stopCurrentSession()
            self.captureAudio = shouldCaptureWAV
            self.pcmData.removeAll(keepingCapacity: false)
            
            guard let recognizer = self.recognizer, recognizer.isAvailable else {
                DispatchQueue.main.async {
                    guard self.generation == token else { return }
                    self.onError?("泰语识别服务暂不可用，请稍后重试。")
                }
                return
            }
            
            if offline && !recognizer.supportsOnDeviceRecognition {
                DispatchQueue.main.async {
                    guard self.generation == token else { return }
                    self.onError?("本机暂不支持离线泰语识别，可在设置中开启联网识别。")
                }
                return
            }
            
            let audio = AVAudioEngine()
            self.engine = audio
            let input = audio.inputNode
            
            if !deviceUID.isEmpty {
                if let device = Microphone.all().first(where: { $0.id == deviceUID }),
                   let unit = input.audioUnit {
                    var currentDevice: AudioDeviceID = 0
                    var propertySize = UInt32(MemoryLayout<AudioDeviceID>.size)
                    let status = AudioUnitGetProperty(
                        unit,
                        kAudioOutputUnitProperty_CurrentDevice,
                        kAudioUnitScope_Global,
                        0,
                        &currentDevice,
                        &propertySize
                    )
                    if status != noErr || currentDevice != device.deviceID {
                        var deviceID = device.deviceID
                        _ = AudioUnitSetProperty(
                            unit,
                            kAudioOutputUnitProperty_CurrentDevice,
                            kAudioUnitScope_Global,
                            0,
                            &deviceID,
                            UInt32(MemoryLayout<AudioDeviceID>.size)
                        )
                    }
                }
            }
            
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 && format.channelCount > 0 else {
                DispatchQueue.main.async {
                    guard self.generation == token else { return }
                    self.onError?("未检测到有效麦克风，请检查音频输入设备。")
                }
                return
            }

            if shouldCaptureWAV {
                self.audioConverter = AVAudioConverter(from: format, to: self.targetAudioFormat)
            } else {
                self.audioConverter = nil
            }
            let activeConverter = self.audioConverter
            let targetFormat = self.targetAudioFormat
            
            let request = SFSpeechAudioBufferRecognitionRequest()
            self.request = request
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = offline
            request.addsPunctuation = false
            request.taskHint = .dictation
            request.contextualStrings = terms
            
            self.task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self, self.generation == token else { return }
                    if let result {
                        let transcription = result.bestTranscription
                        // Preserve the original ranges until all spacing edits are done.
                        // Partial timestamps may still change; never reflow marked text.
                        let text = result.isFinal
                            ? ThaiTextFormatter.format(transcription.formattedString, enabled: punctuation, removeFillers: removeFillers,
                                segments: transcription.segments.map {
                                    ThaiTextFormatter.Segment(range: $0.substringRange,
                                                              timestamp: $0.timestamp, duration: $0.duration)
                                })
                            : ThaiTextFormatter.formatStreaming(transcription.formattedString, enabled: punctuation, removeFillers: removeFillers)
                        self.onResult?(text, result.isFinal)
                        if result.isFinal { return }
                    }
                    if let error {
                        let nsError = error as NSError
                        // Locally cancelled tasks are already rejected by generation.
                        // A terminal service error must not leave a live microphone.
                        if nsError.code == 1110 {
                            self.onError?("未检测到语音，请靠近麦克风后重新长按")
                        } else if nsError.code == 201 {
                            self.onError?("系统听写受限或离线模型不可用，请在设置中关闭离线识别使用联网模式。")
                        } else {
                            self.onError?("识别未完成：\(error.localizedDescription)")
                        }
                    }
                }
            }
            
            var bufferCounter = 0
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                request.append(buffer)

                if shouldCaptureWAV, let activeConverter {
                    let ratio = targetFormat.sampleRate / max(1, format.sampleRate)
                    let capacity = AVAudioFrameCount(max(64, ceil(Double(buffer.frameLength) * ratio) + 32))
                    if let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) {
                        var provided = false
                        var err: NSError?
                        let status = activeConverter.convert(to: outBuffer, error: &err) { _, outStatus in
                            if provided {
                                outStatus.pointee = .noDataNow
                                return nil
                            }
                            provided = true
                            outStatus.pointee = .haveData
                            return buffer
                        }
                        if (status == .haveData || status == .inputRanDry),
                           outBuffer.frameLength > 0,
                           let ptr = outBuffer.int16ChannelData?[0] {
                            let byteCount = Int(outBuffer.frameLength) * 2
                            let chunk = Data(bytes: ptr, count: byteCount)
                            self?.audioQueue.async { [weak self] in
                                guard let self, self.audioGeneration == token, self.captureAudio else { return }
                                let remaining = self.maxPCMBytes - self.pcmData.count
                                if remaining > 0 {
                                    self.pcmData.append(chunk.prefix(remaining))
                                }
                            }
                        }
                    }
                }

                bufferCounter += 1
                guard bufferCounter % 2 == 0, let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
                let count = Int(buffer.frameLength)
                var sum: Float = 0
                for i in 0..<count { sum += samples[i] * samples[i] }
                let rms = sqrt(sum / Float(count))
                let db = 20 * log10(max(rms, 0.00001))
                let norm = max(0, min(1, (db + 46) / 34))
                let level = pow(norm, 0.78)

                // Compute 5 real sub-frame energies + consonant transient contrast for organic speech waveform
                let sliceCount = 5
                let step = max(1, count / sliceCount)
                var bands = [Float](repeating: 0, count: sliceCount)
                for b in 0..<sliceCount {
                    let start = b * step
                    let end = (b == sliceCount - 1) ? count : min(count, start + step)
                    guard end > start else { continue }
                    var sSum: Float = 0
                    var diffSum: Float = 0
                    var prev = samples[start]
                    for i in start..<end {
                        let v = samples[i]
                        sSum += v * v
                        diffSum += abs(v - prev)
                        prev = v
                    }
                    let sliceLen = Float(end - start)
                    let sRMS = sqrt(sSum / sliceLen)
                    let sDB = 20 * log10(max(sRMS, 0.00001))
                    let sNorm = max(0, min(1, (sDB + 46) / 34))
                    let transient = min(0.18, (diffSum / sliceLen) * 1.4)
                    bands[b] = min(1, pow(sNorm, 0.76) + (sNorm > 0.05 ? transient : 0))
                }

                DispatchQueue.main.async { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.onLevel?(level)
                    self.onBands?(bands)
                }
            }
            self.tapped = true
            
            self.audioObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: audio,
                queue: nil
            ) { [weak self] _ in
                self?.audioQueue.async { [weak self] in
                    guard let self, self.audioGeneration == token,
                          let engine = self.engine, !engine.isRunning else { return }
                    DispatchQueue.main.async {
                        guard self.generation == token else { return }
                        self.onError?("音频设备已断开，录音已停止。")
                    }
                }
            }
            
            do {
                audio.prepare()
                try audio.start()
            } catch {
                DispatchQueue.main.async {
                    guard self.generation == token else { return }
                    self.onError?("启动麦克风失败：\(error.localizedDescription)")
                }
            }
        }
    }

    func consumeCapturedWAV() -> Data? {
        var pcm = Data()
        audioQueue.sync {
            pcm = self.pcmData
            self.pcmData.removeAll(keepingCapacity: false)
            self.captureAudio = false
        }
        guard pcm.count >= 8_000 else { return nil }
        return Self.makeWAVData(fromPCM16Mono16kHz: pcm)
    }

    private static func makeWAVData(fromPCM16Mono16kHz pcm: Data) -> Data {
        var wav = Data()
        wav.reserveCapacity(44 + pcm.count)

        func appendUInt32LE(_ value: UInt32) {
            var le = value.littleEndian
            wav.append(Data(bytes: &le, count: 4))
        }
        func appendUInt16LE(_ value: UInt16) {
            var le = value.littleEndian
            wav.append(Data(bytes: &le, count: 2))
        }

        let sampleRate: UInt32 = 16_000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign = channels * (bitsPerSample / 8)
        let dataSize = UInt32(pcm.count)

        wav.append(Data("RIFF".utf8))
        appendUInt32LE(36 + dataSize)
        wav.append(Data("WAVE".utf8))
        wav.append(Data("fmt ".utf8))
        appendUInt32LE(16) // PCM chunk size
        appendUInt16LE(1)  // PCM format
        appendUInt16LE(channels)
        appendUInt32LE(sampleRate)
        appendUInt32LE(byteRate)
        appendUInt16LE(blockAlign)
        appendUInt16LE(bitsPerSample)
        wav.append(Data("data".utf8))
        appendUInt32LE(dataSize)
        wav.append(pcm)
        return wav
    }
    
    private func stopCurrentSession() {
        if let audioObserver {
            NotificationCenter.default.removeObserver(audioObserver)
            self.audioObserver = nil
        }
        if tapped {
            engine?.inputNode.removeTap(onBus: 0)
            tapped = false
        }
        engine?.stop()
        engine = nil
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        audioConverter = nil
        captureAudio = false
        pcmData.removeAll(keepingCapacity: false)
    }
    
    func endAudio() {
        let currentToken = generation
        audioQueue.asyncAfter(deadline: .now() + 0.10) { [weak self] in
            guard let self, self.audioGeneration == currentToken else { return }
            if self.tapped {
                self.engine?.inputNode.removeTap(onBus: 0)
                self.tapped = false
            }
            self.engine?.stop()
            self.request?.endAudio()
        }
    }
    
    func cancel() {
        generation = UUID()
        audioQueue.async { [weak self] in
            self?.stopCurrentSession()
        }
    }
    
    deinit {
        cancel()
    }
}
