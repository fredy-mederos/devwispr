//
//  AudioDisplayLevelTests.swift
//  DevWisprTests
//

import Testing
@testable import DevWispr

@Suite("Audio display level Tests")
@MainActor
struct AudioDisplayLevelTests {
    @Test("Silence and room noise stay flat")
    func silenceIsFlat() {
        #expect(AVAudioRecorderService.displayLevel(forRMS: 0) == 0)
        #expect(AVAudioRecorderService.displayLevel(forRMS: 0.001) == 0)
    }

    @Test("Normal speech is clearly visible")
    func speechIsVisible() {
        let level = AVAudioRecorderService.displayLevel(forRMS: 0.02)
        #expect(level > 0.4 && level < 0.6)
    }

    @Test("Loud input is clamped to 1")
    func loudInputIsClamped() {
        #expect(AVAudioRecorderService.displayLevel(forRMS: 0.5) == 1)
    }
}
