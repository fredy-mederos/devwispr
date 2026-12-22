//
//  AppConfig.swift
//  DevWispr
//

import Foundation

enum AppConfig {
    static let defaultOpenAIBaseURL = "https://api.openai.com/v1"
    /// Speech-to-text model sent to `audio/transcriptions`. `whisper-1` and the
    /// `gpt-4o-*-transcribe` models are scheduled for shutdown on 2027-02-26.
    static let defaultTranscriptionModel = "gpt-transcribe"
    /// Text model sent to `responses` for automatic translation.
    static let defaultTranslationModel = "gpt-6-luna"
    static let apiKeyURL = "https://platform.openai.com/api-keys"
    static let gitHubRepoOwner = "fredy-mederos"
    static let gitHubRepoName = "devwispr"
    static let gitHubURL = "https://github.com/\(gitHubRepoOwner)/\(gitHubRepoName)"

    /// Minimum recording duration in milliseconds before audio is sent for
    /// transcription. Recordings shorter than this are silently discarded to
    /// prevent Whisper from hallucinating on near-empty audio.
    static let minimumRecordingDurationMs: Int = 1000

    /// Seconds of inactivity after recording stops before the audio engine
    /// is shut down to release the microphone indicator. Set to 0 to keep
    /// the engine always-on (disables napping).
    static let engineIdleTimeoutSeconds: TimeInterval = 15

    /// OpenAI Whisper currently rejects files larger than 25 MB.
    static let whisperMaxUploadBytes: Int = 25 * 1024 * 1024
    /// Target slightly under the max to leave multipart/header headroom.
    static let whisperTargetUploadBytes: Int = 24 * 1024 * 1024
    /// Normalize input audio by transcoding before upload. This avoids
    /// malformed/timing-weird source files from unstable Bluetooth routes.
    static let whisperNormalizeAudioBeforeUpload: Bool = true
    /// Separator used when merging multiple chunk transcriptions.
    static let transcriptionChunkJoinSeparator: String = "\n\n"

    /// Returns the trimmed model name, or `fallback` when it is nil or blank.
    static func resolvedModel(_ model: String?, fallback: String) -> String {
        let trimmed = model?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? fallback : trimmed
    }

#if DEBUG
    /// Debug-only: keep a local copy of captured recordings for manual audio
    /// inspection when diagnosing Bluetooth/input issues.
    static let preserveRecordedAudioDebugCopies: Bool = true
    /// Maximum number of debug recordings to keep.
    static let debugRecordingArchiveLimit: Int = 80
#else
    static let preserveRecordedAudioDebugCopies: Bool = false
    static let debugRecordingArchiveLimit: Int = 0
#endif
}
