import Foundation

/// Text that carries the language it is written in, for VoiceOver.
///
/// A translation is by definition not in the interface's language, and with
/// nothing on it to say so VoiceOver may read German with the English voice
/// (review 2026-12-23, A18). macOS has no `accessibilitySpeechLanguage`; that
/// key is iOS's. What macOS 12 and later has is Foundation's
/// `languageIdentifier`, so that is what the text carries.
///
/// Only a language that is known is ever set: the target of an answer. A
/// lyric's own language and a detected source are guesses
/// (`LanguageDetection` falls back to English), and a wrong voice is worse
/// than the interface's, so those stay unmarked.
enum SpokenLanguage {
    /// `text` marked as being in `code` ("de", "zh-Hans"), or unmarked when the
    /// language is not known.
    static func marked(_ text: String, as code: String?) -> AttributedString {
        var marked = AttributedString(text)
        if let code { marked.languageIdentifier = code }
        return marked
    }

    /// A line and its translation read as one label: only the translation
    /// carries a language.
    static func pair(_ text: String, separator: String, translation: String, language: String?) -> AttributedString {
        AttributedString(text + separator) + marked(translation, as: language)
    }
}
