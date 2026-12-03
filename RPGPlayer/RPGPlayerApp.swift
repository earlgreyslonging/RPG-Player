import SwiftUI
import CoreText

@main
struct RPGPlayerApp: App {
    init() {
        if let url = Bundle.main.url(
            forResource: "finalf",
            withExtension: "ttf"
        ) {
            CTFontManagerRegisterFontsForURL(
                url as CFURL,
                .process,
                nil
            )
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}