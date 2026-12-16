import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Adding sources to the queue and running them through the stubbed engine.
@MainActor
@Suite(.terminatesApp)
struct `Adding and running sources` {
  @Test
  func `adds files from the toolbar`() async throws {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await window.assertEmptyStateVisible()

    window.addFiles()

    await window.assertRow(named: "Interstellar.mkv")
    await window.assertRow(named: "Arrival.mkv")
    try #require(window.startAllButton.isEnabled, "Start All should enable once files are queued.")
  }

  @Test
  func `adds files from the empty-state button`() async {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.addFilesFromEmptyState()

    await window.assertRow(named: "Interstellar.mkv")
  }

  @Test
  func `adds a folder`() async {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    window.addFolder()

    await window.assertRow(named: "Dune.mkv")
    await window.assertRow(named: "Sicario.mkv")
  }

  @Test
  func `runs an item to completion`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.startAll()

    await window.assertItemFinished()
    try #require(
      !window.outputTrackCountValue.isEmpty,
      "A finished item should report its output track count."
    )
  }

  @Test
  func `cancels a run`() async throws {
    // A long step delay keeps the stubbed run in flight so the cancel lands before
    // it can finish, letting us tell a cancelled item from a completed one.
    let app = await SubTrack.launch(state: .oneReadyItem, stepDelayMilliseconds: 1500)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.startAll()
    window.cancelAll()

    await window.assertNotRunning()
    try #require(!window.doneStatus.exists, "A cancelled item must not report as finished.")
    try #require(window.startAllButton.isEnabled, "A cancelled item is startable again.")
  }

  @Test
  func `surfaces the error of a failed run`() async {
    let app = await SubTrack.launch(state: .oneReadyItem, engine: .fail)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.startAll()

    await window.assertItemFailed()
  }
}
