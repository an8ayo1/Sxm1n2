import CoreText
import Foundation

/// 앱에 넣어둔 한글 글꼴(.ttf)을 앱이 켜질 때 등록해요. Info.plist를 고치지 않아도 돼요.
enum FontRegistry {
    static let files = ["BlackHanSans", "Jua", "GowunBatang", "NanumBrushScript", "Gaegu", "YeonSung"]

    static func registerBundledFonts() {
        for name in files {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
