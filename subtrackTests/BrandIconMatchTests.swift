import Testing
@testable import subtrack

struct BrandIconMatchTests {
    private func matches(app: String, query: String) -> Bool {
        BrandIconService.isConfidentMatch(
            appWords: BrandIconService.words(app),
            queryWords: BrandIconService.words(query)
        )
    }

    @Test(arguments: [
        ("Spotify - Music and Podcasts", "Spotify"),
        ("Claude by Anthropic", "Claude"),
        ("YouTube", "YouTube Premium"),
        ("Netflix", "Netflix Aile"),
        ("Disney+", "Disney Plus"),
        ("ChatGPT", "chatgpt"),
    ])
    func acceptsRealBrands(app: String, query: String) {
        #expect(matches(app: app, query: query))
    }

    @Test(arguments: [
        ("Kiraz Market", "Kira"),
        ("Go", "Go Fitness Salonu"),
        ("My Bank", "My Newsletter"),
    ])
    func rejectsLookalikes(app: String, query: String) {
        #expect(!matches(app: app, query: query))
    }

    @Test func wordsFoldsDiacriticsAndPlus() {
        #expect(BrandIconService.words("Disney+ Hotstar") == ["disney", "plus", "hotstar"])
        #expect(BrandIconService.words("Şahin Gıda") == ["sahin", "gida"])
    }
}
