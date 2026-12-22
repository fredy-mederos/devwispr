//
//  LanguageDetectorTests.swift
//  DevWisprTests
//

import Testing
@testable import DevWispr

@Suite("LanguageDetector Tests")
struct LanguageDetectorTests {
    private let detector = DefaultLanguageDetector()

    @Test("Detects English text")
    func detectsEnglish() {
        let lang = detector.detectLanguage(for: "This is a long English sentence that should be easily recognizable by the language detector.")
        #expect(lang == .english)
    }

    @Test("Detects Spanish text")
    func detectsSpanish() {
        let lang = detector.detectLanguage(for: "Esta es una oración larga en español que debería ser fácilmente reconocible por el detector de idiomas.")
        #expect(lang == .spanish)
    }

    @Test("Detects German text")
    func detectsGerman() {
        let lang = detector.detectLanguage(for: "Dies ist ein langer deutscher Satz, der vom Sprachdetektor leicht erkennbar sein sollte.")
        #expect(lang == .german)
    }

    @Test("Detects French text")
    func detectsFrench() {
        let lang = detector.detectLanguage(for: "Ceci est une longue phrase en français qui devrait être facilement reconnaissable par le détecteur de langue.")
        #expect(lang == .french)
    }

    @Test("Detects Chinese text")
    func detectsChinese() {
        let lang = detector.detectLanguage(for: "这是一个很长的中文句子，语言检测器应该能够轻松识别它。")
        #expect(lang == .chinese)
    }

    @Test("Detects Turkish text, short or long", arguments: ["Teşekkürler.", "Merhaba, bugün toplantı saat kaçta başlıyor?"])
    func detectsTurkish(text: String) {
        #expect(detector.detectLanguage(for: text) == .turkish)
    }

    @Test("Detects Sinhala, Tamil, Ukrainian and Polish", arguments: [
        ("ආයුබෝවන්, අද වාර්තාව පරීක්ෂා කළ හැකිද?", "si"),
        ("வணக்கம், இன்று அறிக்கையை சரிபார்க்க முடியுமா?", "ta"),
        ("Привіт, перевір звіт сьогодні, будь ласка.", "uk"),
        ("Cześć, sprawdź dzisiaj raport, proszę.", "pl"),
    ])
    func detectsRequestedLanguages(text: String, code: String) {
        #expect(detector.detectLanguage(for: text)?.code == code)
    }

    @Test("Short English is not mistaken for another language", arguments: ["Nice one.", "Super, thanks Fredy.", "Sounds good, thanks."])
    func shortEnglishStaysEnglish(text: String) {
        #expect(detector.detectLanguage(for: text) == .english)
    }

    @Test("Short Spanish is still Spanish", arguments: ["Gracias.", "Ok, perfecto.", "Haz merge del branch y luego deploy a QA."])
    func shortSpanishStaysSpanish(text: String) {
        #expect(detector.detectLanguage(for: text) == .spanish)
    }

    @Test("Resolves language tags", arguments: [("tr", "tr"), ("pt-BR", "pt"), ("zh-Hans", "zh"), ("nb", "no"), ("EN", "en"), ("ka", "ka")])
    func resolvesTags(tag: String, code: String) {
        #expect(Language.from(tag: tag)?.code == code)
    }

    @Test("Rejects unusable language tags", arguments: ["", "und", "x", "english"])
    func rejectsUnusableTags(tag: String) {
        #expect(Language.from(tag: tag) == nil)
    }

    @Test("Language codes are unique")
    func codesAreUnique() {
        #expect(Set(Language.common.map(\.code)).count == Language.common.count)
    }

    @Test("Empty string returns nil")
    func emptyStringReturnsNil() {
        let lang = detector.detectLanguage(for: "")
        #expect(lang == nil)
    }
}
