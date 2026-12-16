import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The Settings window's tabs, driving the controls rather than just finding them.
@MainActor
@Suite(.terminatesApp)
struct `Settings` {
  @Test
  func `changes the simultaneous encodes`() async throws {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("Encoding")
    await settings.choose("4", from: "settings.maxConcurrent")

    try #require(
      settings.value(of: "settings.maxConcurrent") == "4",
      "The concurrency picker should hold the chosen value."
    )
  }

  @Test
  func `changes the default destination`() async throws {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("General")
    await settings.click("settings.generalDestination")

    let destinationLabel = app.staticTexts
      .containing(NSPredicate(format: "value CONTAINS %@", "UITestFixtures/destination"))
      .firstMatch
    try #require(
      await destinationLabel.wait(),
      "The General tab should show the chosen default destination."
    )
  }

  /**
   Choosing a custom `ffmpeg` folder that holds no binaries must say so rather
   than silently accept it — the harness's folder fixture is exactly such a
   folder.
   */
  @Test
  func `reports the missing binaries of a custom FFmpeg folder`() async throws {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("FFmpeg")
    await settings.click("settings.ffmpegModeCustom")

    // Offered alongside Choose…, but not exercised: what it finds depends on
    // what this Mac happens to have installed.
    await settings.assertVisible("settings.ffmpegAutoDetect")
    await settings.assertVisible("settings.ffmpegChoose")
    await settings.click("settings.ffmpegChoose")

    // By value, not label: a SwiftUI Label surfaces its string as the element's value.
    try #require(
      await app.descendant(id: "settings.ffmpegCustomStatus").waitFor(
        NSPredicate(format: "value CONTAINS[c] %@", "must contain")
      ),
      "A folder without ffmpeg and ffprobe should be reported as unusable."
    )
  }

  /**
   The download build offers the CLI installer the App Store build replaces
   with a link (asserted absent in the MAS suite). Install itself opens a
   folder panel this harness doesn't stub, so only the copy path is clicked.
   */
  @Test
  func `offers the CLI install`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("CLI")

    await settings.assertVisible("settings.cliInstall")
    await settings.assertAbsent("settings.fullVersionHelp")
    await settings.click("settings.cliCopyCommand")
  }

  @Test
  func `filters the supported formats sheet`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("FFmpeg")
    await settings.openSupportedFormats()

    let formats = FormatsSheetScreen(app: app)
    await formats.assertEntry("h264")
    await formats.filter("aac")

    await formats.assertEntry("aac")
    await formats.assertNoEntry("h264")
  }
}
