//
//  AudioRecorderError.swift
//  DevWispr
//

import Foundation

enum AudioRecorderError: LocalizedError {
    case notRecording
    case noRecordingURL
    case engineNotReady
    case noAudioDetected
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case .notRecording:
            return String(localized: "Not recording")
        case .noRecordingURL:
            return String(localized: "No recording URL")
        case .engineNotReady:
            return String(localized: "Microphone not ready. The audio device may have changed — please try again.")
        case .noAudioDetected:
            return String(localized: "No microphone input detected. Try reconnecting the Bluetooth device or selecting a different microphone.")
        case .writeFailed(let message):
            return String(localized: "Recording failed while writing audio data: \(message)")
        }
    }
}
