import Testing
import XCUIAutomation
import XCUITestKit

/**
 Asserts the App Store build gates off the features App-Store policy forbids —
 a custom ffmpeg location and the CLI installer — replacing each with a link to
 the downloadable build. The full flow behaviour is covered by the download
 suite; this asserts only the differences.
 */
@MainActor
@Suite(.terminatesApp)
struct `App Store gating` {
  @Test
  func `locks the FFmpeg location`() async {
    let app = await SubTrack.launch()
    let settings = await MASSettingsScreen(app: app).open()
    await settings.showTab("FFmpeg")

    // The App Store build replaces the custom-location controls with a link to
    // the downloadable build; the download build shows no such link here.
    await settings.assertVisible("settings.fullVersionHelp")
    await settings.assertAbsent("settings.ffmpegChoose")
  }

  @Test
  func `makes the CLI install unavailable`() async {
    let app = await SubTrack.launch()
    let settings = await MASSettingsScreen(app: app).open()
    await settings.showTab("CLI")

    await settings.assertVisible("settings.fullVersionHelp")
    await settings.assertAbsent("settings.cliInstall")
  }

  @Test
  func `links the codec set to the full version`() async {
    let app = await SubTrack.launch()
    let settings = await MASSettingsScreen(app: app).open()
    await settings.showTab("Encoding")

    await settings.assertVisible("settings.fullVersionHelp")
  }
}
