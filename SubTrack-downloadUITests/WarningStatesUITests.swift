import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/**
 The states that tell the user something would go wrong: a source that has gone
 away, a plan the resolved build can't encode, a plan that would leave the
 output silent, two files that would be written to one path — and the one that
 is about no file at all, a store the app cannot write.
 */
@MainActor
@Suite(.terminatesApp)
struct `Warning states` {
  /**
   A deleted source is flagged on its row without the user doing anything — the
   file monitor notices it going away.

   Only the row is asserted. The Override tab's `sourceMissing` state needs an
   item that is *both* missing and unprobed, which happens when a queue is
   restored from persistence before it re-probes; a file deleted after it was
   added keeps the tracks already read from it, so that tab correctly still
   describes them.
   */
  @Test
  func `reports a missing source`() async {
    let app = await SubTrack.launch(state: .missingSource)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.missingStatus
      .assertExists("A source that has gone away should be flagged on its row.")
  }

  /**
   An item the selected build can't encode must be flagged before a run rather
   than failing in the middle of one, and must not be startable.
   */
  @Test
  func `flags an incompatible plan and blocks the run`() async throws {
    let app = await SubTrack.launch(state: .incompatible)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.incompatibleStatus
      .assertExists("A plan needing an unavailable encoder should be flagged.")
    try #require(
      await window.startAllButton.waitFor(NSPredicate(format: "isEnabled == false")),
      "An incompatible item isn’t startable."
    )
  }

  /// A plan that keeps none of the source's audio says so on the row.
  @Test
  func `notes silent output on the row`() async {
    let app = await SubTrack.launch(state: .audioLoss)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.notice
      .assertExists("Dropping every audio track should be noted on the row.")
  }

  /**
   A store that cannot be written is the one failure that belongs to no queued
   file, so it is reported in the only place that is about the app rather than
   about an item — and the full text of it survives where every other failure's
   does.
   */
  @Test
  func `reports an unwritable store`() async {
    let app = await SubTrack.launch(state: .oneReadyItem, storage: .failing)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.persistenceFailure
      .assertExists("A queue that is not being saved should say so in the status bar.")

    window.persistenceFailure.click()
    await ActivityLogScreen(app: app).assertPersistenceFailureShown()
  }

  /**
   The Activity Log's whole design is what it declines to write down. A queue
   whose files inspect cleanly has had no trouble, so the log says so rather
   than listing a line per file — which is the state that would make the window
   need a filter to be readable.
   */
  @Test
  func `keeps the activity log quiet about files that behave`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    await MainWindowScreen(app: app).waitUntilLoaded()

    await ActivityLogScreen(app: app).open().assertNothingToReport()
  }

  /**
   A source that goes away mid-session is exactly what an unattended run comes
   back to, so it earns a line.
   */
  @Test
  func `records a source going away in the activity log`() async {
    let app = await SubTrack.launch(state: .missingSource)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await window.missingStatus.assertExists(
      "The source should have gone away before the log is read."
    )

    await ActivityLogScreen(app: app).open().assertEventShown()
  }

  /**
   A collision is reported where it is caused: the Rules tab covers the format
   that caused it, and the Override tab reports it against each file caught up
   in it.
   */
  @Test
  func `reports a colliding name on the file`() async {
    let app = await SubTrack.launch(state: .duplicateNames)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Show.mkv").click()

    await window.showOverride().nameConflict
      .assertExists("A file whose output collides should say so in its own tab.")
  }
}
