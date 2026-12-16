import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// Destination, multi-queue workspace, and removing items.
@MainActor
@Suite(.terminatesApp)
struct `Queue management` {
  @Test
  func `changes the destination`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    await MainWindowScreen(app: app).waitUntilLoaded()

    app.buttons["destination.change"].click()

    // The destination bar now shows the chosen fixture folder's path.
    try #require(
      await app.descendant(id: "destination.path").waitFor(
        NSPredicate(format: "value CONTAINS %@", "UITestFixtures/destination")
      ),
      "The destination bar should show the chosen folder."
    )
  }

  @Test
  func `creates and deletes a queue`() async throws {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()
    let sidebar = await SidebarScreen(app: app).ensureVisible()
    await sidebar.assertQueueExists(named: "Queue 1")

    // New Queue (⌘N) creates and selects "Queue 2".
    sidebar.newQueue()
    await sidebar.assertQueueExists(named: "Queue 2")
    try #require(sidebar.queueRowCount == 2)

    // Delete the selected (empty) queue; an empty queue deletes without a prompt.
    await sidebar.deleteSelectedQueue()
    await sidebar.assertQueueGone(named: "Queue 2")
    try #require(sidebar.queueRowCount == 1)
  }

  @Test
  func `removes the selected item`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()

    app.typeKey(.delete, modifierFlags: [])

    await window.assertEmptyStateVisible()
  }

  @Test
  func `clears completed items`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await window.startAll()
    await window.assertItemFinished()

    await app.clickMenuItem("Clear Completed", in: "Queue")

    await window.assertEmptyStateVisible()
  }

  // MARK: - The workspace

  /**
   Each queue holds its own items, so selecting one in the sidebar has to swap
   what the window is showing. Only "Movies" is seeded with a file, which is
   what makes the switch observable.
   */
  @Test
  func `swaps the contents when a queue is selected`() async {
    let app = await SubTrack.launch(state: .multiQueue)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let sidebar = await SidebarScreen(app: app).ensureVisible()
    await window.assertEmptyStateVisible()

    await sidebar.selectQueue(named: "Movies")
    await window.assertRow(named: "Interstellar.mkv")

    await sidebar.selectQueue(named: "TV Shows")
    await window.assertEmptyStateVisible()
  }

  @Test
  func `creates a queue from the sidebar button`() async throws {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()
    let sidebar = await SidebarScreen(app: app).ensureVisible()

    await sidebar.newQueueFromButton()

    await sidebar.assertQueueExists(named: "Queue 2")
    try #require(sidebar.queueRowCount == 2)
  }

  // Renaming a queue is not UI-tested: the inline rename `TextField` in a `List`
  // row does not surface to the accessibility tree (`sidebar.renameField` is
  // never found), so the flow can't be driven from out of process. The binding
  // behind it is thin and `Workspace.renameQueue` is covered by unit tests.

  /**
   Deleting a queue that still has work in it would cancel that work, so it
   asks first — unlike the empty queue in "creates and deletes a queue", which
   goes without a prompt.
   */
  @Test
  func `asks before deleting a queue with work in it`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    await MainWindowScreen(app: app).waitUntilLoaded()
    let sidebar = await SidebarScreen(app: app).ensureVisible()
    // A second queue, so deleting the seeded one leaves something behind: the
    // workspace always holds at least one queue and would otherwise replace it
    // with a fresh "Queue 1", which reads exactly like a deletion that failed.
    sidebar.newQueue()
    await sidebar.selectQueue(named: "Queue 1")

    await sidebar.deleteSelectedQueue()

    await sidebar.assertDeletionConfirmationShown()
    await sidebar.confirmQueueDeletion()
    await sidebar.assertQueueGone(named: "Queue 1")
    await sidebar.assertQueueExists(named: "Queue 2")
  }

  // MARK: - Row actions

  @Test
  func `starts an item from its row menu`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.rowMenu("Start", on: "Interstellar.mkv")

    await window.assertItemFinished()
  }

  @Test
  func `removes an item from its row menu`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.rowMenu("Remove", on: "Interstellar.mkv")

    await window.assertEmptyStateVisible()
  }

  /**
   Removing an encoding item cancels it, so the row menu says so — where the
   test above, whose item is merely ready, gets the plain name. The encode is
   stalled long enough for the menu to be read while it is still in flight.
   */
  @Test
  func `names the cancellation in the row menu of a running item`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem, stepDelayMilliseconds: 1500)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await window.startAll()

    await window.rowNamed("Interstellar.mkv")
      .assertExists("The queue should hold the seeded item.")
      .rightClick()

    await app.menuItems["Cancel and Remove"]
      .assertExists("An encoding item's removal should name the cancellation.")
    try #require(
      !(app.menuItems["Remove"].exists),
      "The plain name must not be offered while the item is encoding."
    )
  }

  /**
   A re-scan reads the file's tracks again, so the item passes back through
   being inspected. The probe is stalled far longer than the test needs so the
   transient state can't be raced.
   */
  @Test
  func `rescans an item from its row menu`() async {
    let app = await SubTrack.launch(state: .oneReadyItem, probeDelayMilliseconds: 120_000)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.rowMenu("Re-scan", on: "Interstellar.mkv")

    await app.descendant(id: "queue.status.probing")
      .assertExists("A re-scanned item should report being inspected.")
  }

  @Test
  func `cancels everything with the keyboard command`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem, stepDelayMilliseconds: 1500)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await window.startAll()

    window.cancelAllViaKeyboard()

    await window.assertNotRunning()
    try #require(!window.doneStatus.exists, "A cancelled item must not report as finished.")
  }

  @Test
  func `starts the selection with the keyboard command`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()

    window.startSelectedViaKeyboard()

    await window.assertItemFinished()
  }

  /**
   An ingest paced to sleep between chunks, so it is still running when the
   sheet is looked for and the app stays idle enough to answer the queries
   that find it. Cancelling it stops the ingest rather than merely hiding the
   sheet.

   Twenty chunks a second apart keep the ingest up for twenty seconds, far
   longer than finding the sheet and its button takes on any runner, and
   cancelling ends it within a second.
   */
  @Test
  func `reports and cancels a folder add in the ingest sheet`() async {
    let app = await SubTrack.launch(
      state: .empty,
      largeFolderSize: 400,
      ingestPauseMilliseconds: 1000
    )
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    window.addFolder()

    await window.ingestSheet.assertExists("Adding a large folder should report its progress.")
    // The sheet's own button, not `ingest.cancel`: an identifier on a Button
    // inside a SwiftUI sheet doesn't reach the accessibility tree.
    await app.sheets.firstMatch.buttons.firstMatch
      .assertExists("The ingest sheet has no Cancel button.")
      .click()

    await window.ingestSheet.assertHidden("Cancelling the ingest should dismiss its sheet.")
  }
}
