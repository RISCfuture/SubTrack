import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Settings, the Activity Log and About windows, and menu/keyboard-driven commands.
@MainActor
@Suite(.terminatesApp)
struct `Windows` {
  @Test
  func `navigates the Settings tabs`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    // showTab confirms each switch via the window title; assert representative
    // content on the two tabs whose controls reliably surface to accessibility.
    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("Encoding")
    await settings.assertVisible("settings.maxConcurrent")
    await settings.showTab("FFmpeg")
    await settings.assertVisible("settings.ffmpegFormats")
    await settings.showTab("Presets")
    await settings.assertVisible("settings.presetList")
    await settings.showTab("CLI")
    await settings.showTab("General")
  }

  @Test
  func `opens the supported formats sheet`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("FFmpeg")
    await settings.openSupportedFormats()

    await settings.assertSheetAppears()
  }

  @Test
  func `opens the activity log window`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    await MainWindowScreen(app: app).waitUntilLoaded()

    await ActivityLogScreen(app: app).open().assertTableVisible()
  }

  @Test
  func `opens the about window`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    await AboutScreen(app: app).open().assertWindowVisible()
  }

  /// The build's FFmpeg license has to be reachable, which is why About is custom.
  @Test
  func `opens the about license sheet`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    await AboutScreen(app: app).open().openLicense().assertLicenseSheetVisible()
  }

  /**
   The status bar is the only place the queue reports itself as a whole, and
   the progress bar joins it only while work is in flight.
   */
  @Test
  func `summarizes the queue in the status bar`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem, stepDelayMilliseconds: 1500)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await window.assertItemCount(1)
    await window.overallProgress.assertHidden("An idle queue shows no overall progress.")

    await window.startAll()

    await window.overallProgress.assertExists("A running queue should show its overall progress.")
    await window.assertItemFinished()
    try #require(
      await window.statusSummary.waitFor(NSPredicate(format: "value CONTAINS %@", "slimmed")),
      "A finished item should be counted as slimmed."
    )
  }

  /// A finished run measures its output, which the table reports beside the input size.
  @Test
  func `reports the output size of a finished item`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.startAll()
    await window.assertItemFinished()

    try #require(
      !((window.outputSize.value as? String ?? "").isEmpty),
      "A finished item should report the size of what it wrote."
    )
  }

  @Test
  func `starts everything with the keyboard command`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    app.typeKey("r", modifierFlags: .command)

    await window.assertItemFinished()
  }
}
