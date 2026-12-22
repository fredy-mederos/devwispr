//
//  AVAudioRecorderService.swift
//  DevWispr
//

import AVFoundation
import Combine
import Foundation

final class AVAudioRecorderService: NSObject, AudioRecorder {
    // Mutable so it can be recreated when the engine enters an irrecoverable
    // zombie state (e.g. after multiple rapid Bluetooth route changes that
    // leave the HAL IO thread stale).
    private var engine = AVAudioEngine()
    private var outputFile: AVAudioFile?
    private var recordingURL: URL?
    private var isRecordingActive: Bool = false
    private var recordingWriteError: Error?
    private var maxObservedRMSDuringRecording: Double = 0
    private(set) var isEngineRunning: Bool = false
    private var preRollBuffers: [AVAudioPCMBuffer] = []
    private var preRollFrameCount: AVAudioFrameCount = 0
    private let preRollDuration: TimeInterval = 1.0
    private let lock = NSLock()

    // MARK: - AudioRecorder typed publishers
    private let _audioLevelSubject = PassthroughSubject<Double, Never>()
    private let _recordingReadySubject = PassthroughSubject<Void, Never>()
    private let _recordingStoppedSubject = PassthroughSubject<Void, Never>()

    var audioLevelPublisher: AnyPublisher<Double, Never> {
        _audioLevelSubject.receive(on: DispatchQueue.main).eraseToAnyPublisher()
    }
    var recordingReadyPublisher: AnyPublisher<Void, Never> {
        _recordingReadySubject.receive(on: DispatchQueue.main).eraseToAnyPublisher()
    }
    var recordingStoppedPublisher: AnyPublisher<Void, Never> {
        _recordingStoppedSubject.receive(on: DispatchQueue.main).eraseToAnyPublisher()
    }
    // Timestamp of the most recent tap callback — used to detect a zombie
    // engine that claims to be running but isn't delivering audio (e.g. after
    // a Bluetooth route change where the HAL proxy hasn't fully recovered).
    // Written on the audio tap thread and read on the main thread, so all
    // access is serialised through `lock`.
    private var _lastTapTime: Date?
    private var lastTapTime: Date? {
        get { lock.lock(); defer { lock.unlock() }; return _lastTapTime }
        set { lock.lock(); defer { lock.unlock() }; _lastTapTime = newValue }
    }
    // Incremented each time the engine is recreated. Pending retry closures
    // capture the generation at scheduling time and bail if it has changed,
    // so stale retries from the old engine don't interfere with the new one.
    private var engineGeneration: Int = 0
    // Periodic timer that checks whether the tap is still delivering buffers.
    // If the engine enters a zombie state (isRunning=true but no audio),
    // the timer detects it and triggers full engine recreation.
    private var healthCheckTimer: Timer?
    // Timer that stops the engine after an idle timeout to release the microphone.
    private var napTimer: Timer?
    // Set to true when the engine is intentionally stopped (napping). Prevents
    // the route-change recovery path from restarting an engine we chose to stop.
    private var isNapping: Bool = false

    private(set) var isRecording: Bool = false
    private var recordingStartTime: Date?
    // Keep conservative silence detection, but low enough to avoid rejecting
    // quiet/AGC-compressed Bluetooth microphones.
    private let minimumDetectedRMSForValidInput: Double = 0.00005
    private var consecutiveNoAudioDetections: Int = 0
    private let crashReporter: CrashReporting

    init(crashReporter: CrashReporting = FirebaseCrashReporter.shared) {
        self.crashReporter = crashReporter
        super.init()
    }

    func currentInputDiagnostics() -> AudioInputDiagnostics {
        let format = engine.inputNode.outputFormat(forBus: 0)
        let sampleRateHz = max(0, Int(format.sampleRate.rounded()))
        let channelCount = max(0, Int(format.channelCount))
        let deviceName = AVCaptureDevice.default(for: .audio)?.localizedName ?? "unknown"
        return AudioInputDiagnostics(
            deviceName: deviceName,
            sampleRateHz: sampleRateHz,
            channelCount: channelCount
        )
    }

    func startEngine() throws {
        cancelEngineNap()
        isNapping = false
        guard !isEngineRunning else { return }

        do {
            try startEngineInternal()
            registerEngineObserver()
        } catch {
            guard isRecoverableEngineStartError(error) else {
                throw error
            }

            debugLog("Recoverable engine start error (\((error as NSError).domain):\((error as NSError).code)) — attempting immediate engine recreation")
            crashReporter.log("AudioEngine: recoverable_start_error gen=\(engineGeneration) domain=\((error as NSError).domain) code=\((error as NSError).code)")
            crashReporter.record(error: error, userInfo: engineCrashContext(reason: "start_engine_recoverable_error"))
            if tryRecoverEngineImmediatelyAfterStartFailure() {
                return
            }

            // Kick off background retries and fail this attempt gracefully.
            recreateEngine()
            throw AudioRecorderError.engineNotReady
        }
    }

    // Register the configuration-change observer on whatever engine instance
    // is current. Called after startEngine() and after engine recreation.
    private func registerEngineObserver() {
        NotificationCenter.default.removeObserver(self, name: .AVAudioEngineConfigurationChange, object: nil)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleEngineConfigurationChange),
            name: .AVAudioEngineConfigurationChange,
            object: engine
        )
    }

    private func startEngineInternal() throws {
        let input = engine.inputNode

        let preInputFormat = input.inputFormat(forBus: 0)
        let preOutputFormat = input.outputFormat(forBus: 0)
        debugLog(
            "Preparing engine start (gen \(engineGeneration)) — inputFormat: \(preInputFormat.sampleRate) Hz/\(preInputFormat.channelCount) ch, outputFormat: \(preOutputFormat.sampleRate) Hz/\(preOutputFormat.channelCount) ch"
        )
        debugLog("Engine start strategy: post-start tap attach (route-safe)")
        updateCrashReporterState(
            reason: "start_engine_internal",
            inputFormat: preInputFormat,
            outputFormat: preOutputFormat
        )

        // Always remove any existing tap first. If a previous startEngineInternal()
        // call failed after installTap but before/during engine.start(), or if a
        // retry fires without a preceding removeTap, calling installTap again
        // crashes with "nullptr == Tap()".
        input.removeTap(onBus: 0)

        engine.prepare()
        try engine.start()

        // Install the tap only after start(). During rapid Bluetooth route
        // churn, pre-start taps can bind to a stale graph format and trigger
        // -10868 when HW input diverges.
        // Use the hardware input format explicitly (not output format / nil),
        // otherwise AVFAudio may pick a 48 kHz graph format while the physical
        // input is 16/24 kHz and raise an Objective-C exception.
        let tapFormat = input.inputFormat(forBus: 0)
        debugLog("Installing tap with input format: \(tapFormat.sampleRate) Hz/\(tapFormat.channelCount) ch")
        if let installError = ObjectiveCExceptionBridge.catchException({
            input.installTap(onBus: 0, bufferSize: 1024, format: tapFormat) { [weak self] buffer, _ in
                guard let self else { return }
                self.handleTap(buffer: buffer)
            }
        }) {
            crashReporter.log(
                "AudioEngine: install_tap_exception gen=\(engineGeneration) input=\(tapFormat.sampleRate)Hz/\(tapFormat.channelCount)ch"
            )
            crashReporter.record(
                error: installError,
                userInfo: engineCrashContext(
                    reason: "install_tap_exception",
                    inputFormat: tapFormat,
                    outputFormat: preOutputFormat
                )
            )
            lastTapTime = nil
            isEngineRunning = false
            if engine.isRunning { engine.stop() }
            throw installError
        }

        isEngineRunning = true
        let fmt = engine.inputNode.outputFormat(forBus: 0)
        infoLog("Audio engine started (gen \(engineGeneration)) — format: \(fmt.sampleRate) Hz, \(fmt.channelCount) ch, isRunning=\(engine.isRunning)")
        startHealthCheckTimer()
    }

    private func isCoreAudioFormatError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == "com.apple.coreaudio.avaudio" && nsError.code == -10868
    }

    private func isObjectiveCInstallTapError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == ObjectiveCExceptionBridge.errorDomain
    }

    private func isRecoverableEngineStartError(_ error: Error) -> Bool {
        isCoreAudioFormatError(error) || isObjectiveCInstallTapError(error)
    }

    private func tryRecoverEngineImmediatelyAfterStartFailure() -> Bool {
        stopHealthCheckTimer()
        NotificationCenter.default.removeObserver(self, name: .AVAudioEngineConfigurationChange, object: engine)
        engine.inputNode.removeTap(onBus: 0)
        if engine.isRunning { engine.stop() }

        engineGeneration += 1
        engine = AVAudioEngine()
        isEngineRunning = false
        lastTapTime = nil

        do {
            try startEngineInternal()
            registerEngineObserver()
            debugLog("Immediate engine recovery succeeded (gen \(engineGeneration))")
            return true
        } catch {
            debugLog("Immediate engine recovery failed: \(error)")
            return false
        }
    }

    @objc private func handleEngineConfigurationChange(_ notification: Notification) {
        // The engine has already stopped itself at this point.
        // Per Apple docs, do NOT deallocate the engine from this callback.
        debugLog("AVAudioEngineConfigurationChange received (gen \(engineGeneration)) — isRunning=\(engine.isRunning), lastTapTime=\(lastTapTime?.description ?? "nil")")
        crashReporter.log("AudioEngine: configuration_change gen=\(engineGeneration) running=\(engine.isRunning)")
        crashReporter.setCustomValue(engineGeneration, forKey: "audio_engine_generation")
        // Do NOT cancel the nap timer here. If a nap was scheduled (or already
        // fired), we want it to remain active so the mic is still released after
        // recovery. Cancelling it here would leave the engine running forever
        // after route changes (e.g. AirPods connect/disconnect).
        isEngineRunning = false
        lastTapTime = nil
        engine.inputNode.removeTap(onBus: 0)

        // Debounce: wait a short moment so rapid successive notifications
        // (common during Bluetooth reconnection) collapse into one recovery.
        // The recreation path handles the case where the engine instance is
        // truly irrecoverable (stale HAL IO thread after AirPods close/reopen).
        let gen = engineGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.engineGeneration == gen, !self.isEngineRunning else { return }
            self.recreateEngine()
        }
    }

    // Tear down the current engine instance and create a brand-new one.
    // This is the nuclear option for when the HAL IO thread is stale and
    // no amount of stop/start on the same instance will fix it.
    private func recreateEngine() {
        debugLog("Recreating AVAudioEngine (gen \(engineGeneration) → \(engineGeneration + 1))")
        crashReporter.log("AudioEngine: recreate_engine from_gen=\(engineGeneration) to_gen=\(engineGeneration + 1)")

        // Do NOT cancel the nap timer here — if one is pending, we want it to
        // fire and stop the engine after recovery too.
        stopHealthCheckTimer()

        // Detach observer from the dying instance before replacing it.
        NotificationCenter.default.removeObserver(self, name: .AVAudioEngineConfigurationChange, object: engine)

        // Stop and clean up the old instance while we still hold a reference.
        // Do this on the main thread (we already are) so it's not inside the
        // notification callback (Apple's constraint).
        engine.inputNode.removeTap(onBus: 0)
        if engine.isRunning { engine.stop() }

        // Replace the instance — the old one will be released here.
        engineGeneration += 1
        engine = AVAudioEngine()
        isEngineRunning = false
        lastTapTime = nil

        // Bluetooth devices need time for the HAL proxy to settle after the
        // route change before the new engine can start successfully.
        restartEngineWithRetry(attempts: 6, delay: 1.0, generation: engineGeneration)
    }

    // MARK: - Health check timer

    private func startHealthCheckTimer() {
        stopHealthCheckTimer()
        let gen = engineGeneration
        // Check every 3 s. The tap fires ~46 times/sec at 48 kHz / 1024 frames,
        // so 3 s without a buffer means the engine is definitely dead.
        let timer = Timer(timeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self, self.engineGeneration == gen else { return }
            guard self.isEngineRunning else { return }
            if !self.isEngineHealthy {
                debugLog("Health check: engine (gen \(gen)) not delivering audio — recreating")
                self.recreateEngine()
            } else {
                let age = self.lastTapTime.map { Date().timeIntervalSince($0) } ?? -1
                debugLog("Health check: engine (gen \(gen)) OK — lastTapAge=\(String(format: "%.2f", age))s")
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        healthCheckTimer = timer
        debugLog("Health check timer started (gen \(gen))")
    }

    private func stopHealthCheckTimer() {
        healthCheckTimer?.invalidate()
        healthCheckTimer = nil
    }

    // MARK: - Engine Nap (idle mic release)

    /// Schedules the engine to stop after the idle timeout, releasing the microphone.
    /// Cancels any previously scheduled nap. No-op if the timeout is 0.
    private func scheduleEngineNap() {
        cancelEngineNap()
        let timeout = AppConfig.engineIdleTimeoutSeconds
        guard timeout > 0 else { return }

        debugLog("Engine nap scheduled in \(timeout)s")
        let timer = Timer(timeInterval: timeout, repeats: false) { [weak self] _ in
            guard let self else { return }
            guard !self.isRecording else { return }
            infoLog("Engine idle timeout expired — stopping engine to release microphone")
            self.isNapping = true
            self.stopEngine()
        }
        RunLoop.main.add(timer, forMode: .common)
        napTimer = timer
    }

    /// Cancels any pending nap, keeping the engine running.
    private func cancelEngineNap() {
        if napTimer != nil {
            debugLog("Engine nap cancelled")
        }
        napTimer?.invalidate()
        napTimer = nil
    }

    private func restartEngineWithRetry(attempts: Int, delay: TimeInterval, generation: Int) {
        debugLog("Scheduling engine restart in \(delay)s (gen \(generation), attempts remaining: \(attempts))")
        crashReporter.log("AudioEngine: schedule_restart gen=\(generation) attempts=\(attempts) delay=\(delay)")
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.engineGeneration == generation, !self.isEngineRunning else {
                debugLog("Engine restart skipped — generation changed or already running")
                return
            }
            guard !self.isNapping else {
                debugLog("Engine restart skipped — engine is intentionally napping")
                return
            }
            debugLog("Attempting engine restart (gen \(generation), attempts remaining: \(attempts))…")
            do {
                try self.startEngineInternal()
                // Re-register so we continue to track future route changes on this instance.
                self.registerEngineObserver()
                debugLog("Engine restart succeeded (gen \(generation)) — healthy=\(self.isEngineHealthy), isRunning=\(self.engine.isRunning)")
                self.crashReporter.log("AudioEngine: restart_succeeded gen=\(generation)")
            } catch {
                debugLog("Engine restart attempt failed (gen \(generation), \(attempts) left): \(error)")
                self.crashReporter.record(
                    error: error,
                    userInfo: self.engineCrashContext(reason: "restart_attempt_failed")
                )
                if attempts > 1 {
                    self.restartEngineWithRetry(attempts: attempts - 1, delay: delay + 0.5, generation: generation)
                } else {
                    // All retry attempts exhausted. The HAL may still be
                    // settling (e.g. after a long sleep/wake or coreaudiod
                    // restart). Schedule a full recreation after 30 s so the
                    // app can self-heal without requiring a relaunch.
                    debugLog("All restart attempts failed (gen \(generation)) — will retry via full recreation in 30 s")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 30.0) { [weak self] in
                        guard let self, self.engineGeneration == generation, !self.isEngineRunning else { return }
                        debugLog("30 s recovery: recreating engine (gen \(generation))")
                        self.crashReporter.log("AudioEngine: delayed_recreate gen=\(generation)")
                        self.recreateEngine()
                    }
                }
            }
        }
    }

    func stopEngine() {
        cancelEngineNap()
        stopHealthCheckTimer()
        NotificationCenter.default.removeObserver(self, name: .AVAudioEngineConfigurationChange, object: nil)
        engine.inputNode.removeTap(onBus: 0)
        if engine.isRunning { engine.stop() }
        isEngineRunning = false

        lock.lock()
        preRollBuffers.removeAll()
        preRollFrameCount = 0
        lock.unlock()

        debugLog("Audio engine stopped")
    }

    /// Returns true if the engine is running AND the tap has delivered a buffer
    /// recently, confirming the HAL is actually providing audio data.
    var isEngineHealthy: Bool {
        guard isEngineRunning else { return false }
        guard let last = lastTapTime else { return false }
        return Date().timeIntervalSince(last) < 2.0
    }

    func startRecording() throws {
        cancelEngineNap()
        guard !isRecording else { return }

        // Track whether the engine was just started so we can skip the health
        // check on a cold start — the first tap buffer hasn't arrived yet but
        // will within milliseconds, and the pre-roll will simply be empty.
        var coldStart = false
        if !isEngineRunning {
            try startEngine()
            coldStart = true
        }

        let tapAge = lastTapTime.map { Date().timeIntervalSince($0) }
        debugLog("startRecording — isEngineRunning=\(isEngineRunning), engine.isRunning=\(engine.isRunning), lastTapAge=\(tapAge.map { String(format: "%.2fs", $0) } ?? "never"), healthy=\(isEngineHealthy), coldStart=\(coldStart)")

        if !coldStart {
            guard isEngineHealthy else {
                debugLog("Engine not healthy — throwing engineNotReady")
                throw AudioRecorderError.engineNotReady
            }
        }

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        let recordingFile = try createRecordingFile(for: format)
        outputFile = recordingFile.file
        recordingURL = recordingFile.url
        lock.lock()
        isRecording = true
        recordingWriteError = nil
        maxObservedRMSDuringRecording = 0
        lock.unlock()
        recordingStartTime = Date()

        activateRecording()
    }

    private func createRecordingFile(for inputFormat: AVAudioFormat) throws -> (file: AVAudioFile, url: URL) {
        let tempDir = FileManager.default.temporaryDirectory
        let channels = max(1, min(Int(inputFormat.channelCount), 2))
        let inputSampleRate = inputFormat.sampleRate > 0 ? inputFormat.sampleRate : 44_100

        var lastError: Error?
        let url = tempDir.appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: inputSampleRate,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitRateKey: 64_000,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
        ]
        do {
            let file = try AVAudioFile(forWriting: url, settings: settings)
            debugLog("Recording file configured as AAC (\(Int(inputSampleRate)) Hz, \(channels) ch)")
            return (file, url)
        } catch {
            lastError = error
            debugLog("AAC recording file setup failed (\(Int(inputSampleRate)) Hz, \(channels) ch): \(error)")
            debugLog("Falling back to native PCM capture to avoid BT sample-rate distortion")
        }

        // Last-resort fallback: capture in the native device PCM format, then
        // let the transcription preprocessing stage transcode to m4a.
        do {
            let url = tempDir.appendingPathComponent(UUID().uuidString).appendingPathExtension("caf")
            let file = try AVAudioFile(forWriting: url, settings: inputFormat.settings)
            debugLog("Recording file fallback configured as native CAF (\(Int(inputFormat.sampleRate)) Hz, \(inputFormat.channelCount) ch)")
            return (file, url)
        } catch {
            throw lastError ?? error
        }
    }

    func stopRecording() throws -> URL {
        guard isRecording else {
            throw AudioRecorderError.notRecording
        }

        let duration = recordingStartTime.map { Date().timeIntervalSince($0) } ?? 0
        debugLog("Recording duration: \(String(format: "%.2f", duration))s")
        let capturedMaxRMS: Double
        let writeError: Error?
        lock.lock()
        isRecording = false
        isRecordingActive = false
        capturedMaxRMS = maxObservedRMSDuringRecording
        maxObservedRMSDuringRecording = 0
        writeError = recordingWriteError
        recordingWriteError = nil
        lock.unlock()
        recordingStartTime = nil

        // Keep engine running briefly for pre-roll on rapid re-recordings,
        // then nap (stop) to release the microphone indicator.
        scheduleEngineNap()

        _recordingStoppedSubject.send()
        guard let url = recordingURL else {
            throw AudioRecorderError.noRecordingURL
        }

        if let writeError {
            outputFile = nil
            recordingURL = nil
            throw AudioRecorderError.writeFailed(writeError.localizedDescription)
        }

        if capturedMaxRMS < minimumDetectedRMSForValidInput {
            debugLog("No meaningful input detected during recording (maxRMS=\(String(format: "%.5f", capturedMaxRMS)))")
            consecutiveNoAudioDetections += 1
            if consecutiveNoAudioDetections >= 1 {
                debugLog("No-audio detection count=\(consecutiveNoAudioDetections). Recreating engine to recover from possible stale input route.")
                recreateEngine()
            }
            outputFile = nil
            recordingURL = nil
            throw AudioRecorderError.noAudioDetected
        }
        consecutiveNoAudioDetections = 0

        outputFile = nil
        recordingURL = nil
        return url
    }

    private func handleTap(buffer: AVAudioPCMBuffer) {
        let copy = copyBuffer(buffer)
        let rawRMS = normalizedRMS(buffer)
        let level = Self.displayLevel(forRMS: rawRMS)

        lock.lock()
        let wasNil = _lastTapTime == nil
        _lastTapTime = Date()
        let shouldWrite = isRecordingActive

        if !shouldWrite {
            // Not actively recording — fill pre-roll buffer
            preRollBuffers.append(copy)
            preRollFrameCount += copy.frameLength
            trimPreRoll(for: buffer.format)
        } else {
            // Serialize all writes under the lock so they cannot interleave
            // with pre-roll flushes happening on the main thread.
            do {
                try outputFile?.write(from: copy)
            } catch {
                if recordingWriteError == nil { recordingWriteError = error }
            }
            maxObservedRMSDuringRecording = max(maxObservedRMSDuringRecording, rawRMS)
        }
        lock.unlock()

        if wasNil {
            infoLog("First tap buffer received — engine is delivering audio (\(buffer.format.sampleRate) Hz, \(buffer.format.channelCount) ch)")
        }

        _audioLevelSubject.send(level)
    }

    private func activateRecording() {
        lock.lock()
        guard isRecording else {
            lock.unlock()
            return
        }
        isRecordingActive = true
        _recordingReadySubject.send()
        let buffers = preRollBuffers
        preRollBuffers.removeAll()
        preRollFrameCount = 0
        let file = outputFile

        // Flush pre-roll buffers while still holding the lock so that
        // concurrent tap writes cannot interleave with these writes.
        // AVAudioFile is not thread-safe, so all writes must be serialised.
        debugLog("Flushing \(buffers.count) pre-roll buffers to recording file")
        for buffer in buffers {
            do {
                try file?.write(from: buffer)
            } catch {
                if recordingWriteError == nil { recordingWriteError = error }
            }
        }
        lock.unlock()
    }

    private func trimPreRoll(for format: AVAudioFormat) {
        let maxFrames = AVAudioFrameCount(format.sampleRate * preRollDuration)
        while preRollFrameCount > maxFrames, !preRollBuffers.isEmpty {
            let removed = preRollBuffers.removeFirst()
            preRollFrameCount = max(0, preRollFrameCount - removed.frameLength)
        }
    }

    private func copyBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer {
        let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameCapacity) ?? buffer
        copy.frameLength = buffer.frameLength
        let channels = Int(buffer.format.channelCount)
        let frames = Int(buffer.frameLength)

        if let src = buffer.floatChannelData, let dst = copy.floatChannelData {
            for channel in 0..<channels {
                dst[channel].update(from: src[channel], count: frames)
            }
            return copy
        }

        if let src = buffer.int16ChannelData, let dst = copy.int16ChannelData {
            for channel in 0..<channels {
                dst[channel].update(from: src[channel], count: frames)
            }
            return copy
        }

        if let src = buffer.int32ChannelData, let dst = copy.int32ChannelData {
            for channel in 0..<channels {
                dst[channel].update(from: src[channel], count: frames)
            }
            return copy
        }

        // Fallback for interleaved or uncommon linear PCM layouts where
        // channel helpers are nil: copy raw bytes from each AudioBuffer.
        let srcList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: buffer.audioBufferList))
        let dstList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: copy.audioBufferList))
        let count = min(srcList.count, dstList.count)
        for idx in 0..<count {
            guard
                let srcData = srcList[idx].mData,
                let dstData = dstList[idx].mData
            else {
                continue
            }
            let bytes = min(Int(srcList[idx].mDataByteSize), Int(dstList[idx].mDataByteSize))
            memcpy(dstData, srcData, bytes)
        }
        return copy
    }

    /// Maps a linear RMS value to a 0...1 level for the waveform. Uses a dB
    /// scale because normal speech is only ~0.01-0.05 RMS, which looks like a
    /// flat line on a linear scale.
    static func displayLevel(forRMS rms: Double) -> Double {
        let floorDB = -50.0
        let ceilingDB = -15.0
        guard rms > 0 else { return 0 }
        let db = 20 * log10(rms)
        return min(max((db - floorDB) / (ceilingDB - floorDB), 0), 1)
    }

    private func normalizedRMS(_ buffer: AVAudioPCMBuffer) -> Double {
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return 0 }

        let format = buffer.format
        let channels = max(1, Int(format.channelCount))

        if let data = buffer.floatChannelData {
            var sum: Double = 0
            let sampleCount = frames * channels
            if format.isInterleaved {
                let channel = data[0]
                for i in 0..<sampleCount {
                    let value = Double(channel[i])
                    sum += value * value
                }
                return sqrt(sum / Double(sampleCount))
            }
            for channelIndex in 0..<channels {
                let channel = data[channelIndex]
                for i in 0..<frames {
                    let value = Double(channel[i])
                    sum += value * value
                }
            }
            return sqrt(sum / Double(sampleCount))
        }

        if let data = buffer.int16ChannelData {
            var sum: Double = 0
            let sampleCount = frames * channels
            let scale = Double(Int16.max)
            if format.isInterleaved {
                let channel = data[0]
                for i in 0..<sampleCount {
                    let value = Double(channel[i]) / scale
                    sum += value * value
                }
                return sqrt(sum / Double(sampleCount))
            }
            for channelIndex in 0..<channels {
                let channel = data[channelIndex]
                for i in 0..<frames {
                    let value = Double(channel[i]) / scale
                    sum += value * value
                }
            }
            return sqrt(sum / Double(sampleCount))
        }

        if let data = buffer.int32ChannelData {
            var sum: Double = 0
            let sampleCount = frames * channels
            let scale = Double(Int32.max)
            if format.isInterleaved {
                let channel = data[0]
                for i in 0..<sampleCount {
                    let value = Double(channel[i]) / scale
                    sum += value * value
                }
                return sqrt(sum / Double(sampleCount))
            }
            for channelIndex in 0..<channels {
                let channel = data[channelIndex]
                for i in 0..<frames {
                    let value = Double(channel[i]) / scale
                    sum += value * value
                }
            }
            return sqrt(sum / Double(sampleCount))
        }

        return 0
    }

    private func updateCrashReporterState(
        reason: String,
        inputFormat: AVAudioFormat? = nil,
        outputFormat: AVAudioFormat? = nil
    ) {
        crashReporter.setCustomValue(reason, forKey: "audio_engine_reason")
        crashReporter.setCustomValue(engineGeneration, forKey: "audio_engine_generation")
        crashReporter.setCustomValue(isEngineRunning, forKey: "audio_engine_running")
        crashReporter.setCustomValue(isNapping, forKey: "audio_engine_napping")
        if let inputFormat {
            crashReporter.setCustomValue(inputFormat.sampleRate, forKey: "audio_input_sample_rate")
            crashReporter.setCustomValue(inputFormat.channelCount, forKey: "audio_input_channel_count")
        }
        if let outputFormat {
            crashReporter.setCustomValue(outputFormat.sampleRate, forKey: "audio_output_sample_rate")
            crashReporter.setCustomValue(outputFormat.channelCount, forKey: "audio_output_channel_count")
        }
    }

    private func engineCrashContext(
        reason: String,
        inputFormat: AVAudioFormat? = nil,
        outputFormat: AVAudioFormat? = nil
    ) -> [String: Any] {
        var userInfo: [String: Any] = [
            "reason": reason,
            "engineGeneration": engineGeneration,
            "isEngineRunning": isEngineRunning,
            "isNapping": isNapping,
            "isRecording": isRecording,
        ]
        if let inputFormat {
            userInfo["inputSampleRate"] = inputFormat.sampleRate
            userInfo["inputChannelCount"] = inputFormat.channelCount
        }
        if let outputFormat {
            userInfo["outputSampleRate"] = outputFormat.sampleRate
            userInfo["outputChannelCount"] = outputFormat.channelCount
        }
        return userInfo
    }
}
