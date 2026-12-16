import Testing
import XCUIAutomation
import XCUITestKit

/**
 Smoke test proving the UI-test harness pipeline: the app launches in stubbed
 UI-test mode and lands on the empty-queue state.
 */
@MainActor
@Suite(.terminatesApp)
struct `Launch` {
  @Test
  func `shows the empty state`() async {
    let app = await SubTrack.launch()
    await app.descendant(id: "queue.emptyState")
      .assertExists("The empty-queue state should be visible on a fresh launch.")
  }
}
