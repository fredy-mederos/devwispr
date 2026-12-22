//
//  DefaultLanguageDetector.swift
//  DevWispr
//

import Foundation
import NaturalLanguage

final class DefaultLanguageDetector: LanguageDetector {
    /// Short English phrases ("Nice one.") are often ranked as another language
    /// with English close behind, while real foreign text scores near 0 for it.
    private static let plausibleEnglishConfidence = 0.1

    func detectLanguage(for text: String) -> Language? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let language = recognizer.dominantLanguage else { return nil }
        let english = recognizer.languageHypotheses(withMaximum: 10)[.english] ?? 0
        if english >= Self.plausibleEnglishConfidence { return .english }
        return Language.from(tag: language.rawValue)
    }
}
