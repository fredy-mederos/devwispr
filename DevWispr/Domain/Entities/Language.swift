//
//  Language.swift
//  DevWispr
//

import Foundation

struct Language: Equatable, Hashable, Identifiable, Codable {
    let code: String
    let displayName: String

    var id: String { code }
}

extension Language {
    static let bulgarian   = Language(code: "bg", displayName: "Български")
    static let czech       = Language(code: "cs", displayName: "Česky")
    static let danish      = Language(code: "da", displayName: "Dansk")
    static let german      = Language(code: "de", displayName: "Deutsch")
    static let greek       = Language(code: "el", displayName: "Ελληνικά")
    static let estonian    = Language(code: "et", displayName: "Eesti")
    static let english     = Language(code: "en", displayName: "English")
    static let spanish     = Language(code: "es", displayName: "Español")
    static let french      = Language(code: "fr", displayName: "Français")
    static let croatian    = Language(code: "hr", displayName: "Hrvatski")
    static let italian     = Language(code: "it", displayName: "Italiano")
    static let lithuanian  = Language(code: "lt", displayName: "Lietuvių")
    static let latvian     = Language(code: "lv", displayName: "Latviešu")
    static let hungarian   = Language(code: "hu", displayName: "Magyar")
    static let dutch       = Language(code: "nl", displayName: "Nederlands")
    static let polish      = Language(code: "pl", displayName: "Polski")
    static let portuguese  = Language(code: "pt", displayName: "Portuguese")
    static let romanian    = Language(code: "ro", displayName: "Română")
    static let russian     = Language(code: "ru", displayName: "Русский")
    static let slovak      = Language(code: "sk", displayName: "Slovensko")
    static let serbian     = Language(code: "sr", displayName: "Srpski")
    static let swedish     = Language(code: "sv", displayName: "Svenska")
    static let finnish     = Language(code: "fi", displayName: "Suomi")
    static let ukrainian   = Language(code: "uk", displayName: "Українська")
    static let afrikaans   = Language(code: "af", displayName: "Afrikaans")
    static let arabic      = Language(code: "ar", displayName: "العربية")
    static let armenian    = Language(code: "hy", displayName: "Հայերեն")
    static let azerbaijani = Language(code: "az", displayName: "Azərbaycanca")
    static let belarusian  = Language(code: "be", displayName: "Беларуская")
    static let bosnian     = Language(code: "bs", displayName: "Bosanski")
    static let catalan     = Language(code: "ca", displayName: "Català")
    static let chinese     = Language(code: "zh", displayName: "中文")
    static let galician    = Language(code: "gl", displayName: "Galego")
    static let hebrew      = Language(code: "he", displayName: "עברית")
    static let hindi       = Language(code: "hi", displayName: "हिन्दी")
    static let icelandic   = Language(code: "is", displayName: "Íslenska")
    static let indonesian  = Language(code: "id", displayName: "Bahasa Indonesia")
    static let japanese    = Language(code: "ja", displayName: "日本語")
    static let kannada     = Language(code: "kn", displayName: "ಕನ್ನಡ")
    static let kazakh      = Language(code: "kk", displayName: "Қазақша")
    static let korean      = Language(code: "ko", displayName: "한국어")
    static let macedonian  = Language(code: "mk", displayName: "Македонски")
    static let malay       = Language(code: "ms", displayName: "Bahasa Melayu")
    static let maori       = Language(code: "mi", displayName: "Māori")
    static let marathi     = Language(code: "mr", displayName: "मराठी")
    static let nepali      = Language(code: "ne", displayName: "नेपाली")
    static let norwegian   = Language(code: "no", displayName: "Norsk")
    static let persian     = Language(code: "fa", displayName: "فارسی")
    static let sinhala     = Language(code: "si", displayName: "සිංහල")
    static let slovenian   = Language(code: "sl", displayName: "Slovenščina")
    static let swahili     = Language(code: "sw", displayName: "Kiswahili")
    static let tagalog     = Language(code: "tl", displayName: "Tagalog")
    static let tamil       = Language(code: "ta", displayName: "தமிழ்")
    static let thai        = Language(code: "th", displayName: "ไทย")
    static let turkish     = Language(code: "tr", displayName: "Türkçe")
    static let urdu        = Language(code: "ur", displayName: "اردو")
    static let vietnamese  = Language(code: "vi", displayName: "Tiếng Việt")
    static let welsh       = Language(code: "cy", displayName: "Cymraeg")

    static let common: [Language] = [
        .english,
        .bulgarian,
        .czech,
        .danish,
        .german,
        .greek,
        .estonian,
        .spanish,
        .french,
        .croatian,
        .italian,
        .lithuanian,
        .latvian,
        .hungarian,
        .dutch,
        .polish,
        .portuguese,
        .romanian,
        .russian,
        .slovak,
        .serbian,
        .swedish,
        .finnish,
        .ukrainian,
        .afrikaans,
        .arabic,
        .armenian,
        .azerbaijani,
        .belarusian,
        .bosnian,
        .catalan,
        .chinese,
        .galician,
        .hebrew,
        .hindi,
        .icelandic,
        .indonesian,
        .japanese,
        .kannada,
        .kazakh,
        .korean,
        .macedonian,
        .malay,
        .maori,
        .marathi,
        .nepali,
        .norwegian,
        .persian,
        .sinhala,
        .slovenian,
        .swahili,
        .tagalog,
        .tamil,
        .thai,
        .turkish,
        .urdu,
        .vietnamese,
        .welsh,
    ]

    /// Resolves a language tag such as "tr", "pt-BR" or "zh-Hans". A language
    /// missing from `common` still gets a value, so it is never mistaken for
    /// English and left untranslated.
    static func from(tag: String) -> Language? {
        let primary = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first.map(String.init) ?? ""
        let code = aliases[primary] ?? primary
        guard (2...3).contains(code.count), !["und", "mul", "zxx"].contains(code) else { return nil }
        if let known = common.first(where: { $0.code == code }) { return known }
        let name = Locale(identifier: code).localizedString(forLanguageCode: code) ?? code
        return Language(code: code, displayName: name)
    }

    private static let aliases = ["nb": "no", "nn": "no", "fil": "tl", "iw": "he", "yue": "zh", "cmn": "zh"]
}
