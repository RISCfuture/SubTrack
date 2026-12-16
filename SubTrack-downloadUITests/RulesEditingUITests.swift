import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/**
 The Rules tab's list editors — the languages kept, in priority order. The
 preferred-codec rows are the same ``StringListEditor`` over a different list,
 so they are covered by these rather than repeated three more times.
 */
@MainActor
@Suite(.terminatesApp)
struct `Rules editing` {
  @Test
  func `adds and removes a language`() async throws {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()

    await inspector.openLanguages().addLanguage("jpn")

    await inspector.assertLanguageRow("jpn")
    try #require(
      await inspector.languagesSummary.waitFor(
        NSPredicate(format: "value CONTAINS %@", "Japanese")
      ),
      "A recognized code should be summarized by its language name."
    )

    await inspector.removeLanguage("jpn")

    await inspector.assertNoLanguageRow("jpn")
    try #require(
      !(inspector.languagesSummaryValue.contains("Japanese")),
      "A removed language should leave the summary."
    )
  }

  /// An unrecognized code is kept — it just can't be resolved to a name.
  @Test
  func `flags an unknown language code`() async {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()

    await inspector.openLanguages().addLanguage("zzz")

    await inspector.assertLanguageRow("zzz")
    await app.images["Unrecognized code"].firstMatch
      .assertExists("An unrecognized code should be flagged as such.")
  }

  /**
   There are hundreds of codes, so the `+` menu opens a searchable browser
   rather than listing them; choosing there has to land in the list.
   */
  @Test
  func `adds a language chosen in the browser`() async throws {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()

    await inspector.openLanguages().browseForLanguage("swe", searching: "Swedish")

    try #require(
      await inspector.languagesSummary.waitFor(NSPredicate(format: "value CONTAINS %@", "Swedish")),
      "A language chosen in the browser should join the kept languages."
    )
  }
}
