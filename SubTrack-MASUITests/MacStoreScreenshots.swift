import Foundation
import Testing
import XCUIAutomation
import XCUIPromoKit
import XCUITestKit

/**
 Captures the App Store product page's screenshots from the App Store build, in
 the order the page shows them.

 Runs only under `promokit mac-stills`, which sets `PROMO_LOCALE`; anywhere
 else the suite skips. A machine whose display, accent colour, or accessibility
 settings would change what is drawn skips it too.

 Each still is attached to the result bundle under its name, which
 `promo/storyboard.json` refers to. The storyboard sets the product page's
 order, and the first is what a Mac App Store search result shows — so the
 order is the story: the plan that sets SubTrack apart, the rules that write
 it, a file overriding them, and the queues that hold the work. Every shot
 after the first highlights the part of the window its caption is about.
 */
@MainActor
@Suite(.terminatesApp)
struct MacStoreScreenshots: ScreenshotCapturing {
  /**
   The window every main-window shot is taken in: the sidebar, the table, and
   the inspector side by side, short enough to leave room for a caption above
   it on a 16:10 canvas.
   */
  private static let windowSize = CGSize(width: 1200, height: 630)

  /// The App Store edition, whose windows are captured.
  private static let bundleIdentifier = "codes.tim.SubTrack-MAS"

  /// How long a still may take to stop moving before its capture fails.
  private static let settleLimit: Duration = .seconds(5)

  /// The remux the inspector is opened on, seeded by the harness's `appStore` state.
  private static let featuredFile = "Nightjar (2019).mkv"

  init() throws {
    if ProcessInfo.processInfo.environment[PromoLaunch.localeVariable] == nil {
      try Test.cancel("Only `promokit mac-stills` captures the Mac App Store stills.")
    }
    if !ScreenshotPreconditions.machineCanCapture {
      try Test.cancel(
        "App Store screenshots need a capture-ready Mac: \(ScreenshotPreconditions.unmetRequirement)."
      )
    }
  }
}

@MainActor
extension MacStoreScreenshots {
  /// Every shot, taken in one launch: they are all of the same seeded queue.
  @Test(.tags(.promo))
  func captureStills() async throws {
    let app = await SubTrack.launch(
      state: .appStore,
      appearance: .dark,
      windowSize: Self.windowSize
    )
    let mainWindow = app.windows["SubTrack"]
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    await SidebarScreen(app: app).ensureVisible().selectQueue(named: "Movies")

    try await capturePlan(of: window, mainWindow)
    try await captureRules(of: window, mainWindow)
    try await captureOverride(of: window, mainWindow)
    try await captureQueues(of: window, mainWindow)
  }

  /**
   One remux's whole plan before it runs: every track it holds, the ones the
   rules drop dimmed. The lossless English mix is selected so the detail pane
   below shows what is being kept.
   */
  private func capturePlan(of window: MainWindowScreen, _ mainWindow: XCUIElement) async throws {
    await window.rowNamed(Self.featuredFile)
      .assertExists("Expected a queue row for “\(Self.featuredFile)”.")
      .click()
    await window.showPreview().selectPreviewTrack(1)
    parkPointer(in: window.app)
    try await PromoStill.capture(
      "plan",
      of: mainWindow,
      ownedBy: Self.bundleIdentifier,
      settlingWithin: Self.settleLimit
    )
  }

  /// The queue's rules: languages, commentary, untagged tracks, and preferred codecs.
  private func captureRules(of window: MainWindowScreen, _ mainWindow: XCUIElement) async throws {
    let rules = window.showRules()
    parkPointer(in: window.app)
    try await PromoStill.capture(
      "rules",
      of: mainWindow,
      ownedBy: Self.bundleIdentifier,
      highlighting: [[rules.languagesRow]],
      settlingWithin: Self.settleLimit
    )
  }

  /**
   The same file departing from the rules: its commentary, which the queue
   drops, kept for this one file.
   */
  private func captureOverride(of window: MainWindowScreen, _ mainWindow: XCUIElement) async throws
  {
    let override = window.showOverride()
    await override.selectTrack(2)
    try #require(await !override.toggleInclude(), "The commentary should start out dropped.")
    parkPointer(in: window.app)
    try await PromoStill.capture(
      "override",
      of: mainWindow,
      ownedBy: Self.bundleIdentifier,
      highlighting: [[override.trackPicker], [override.includeToggle]],
      settlingWithin: Self.settleLimit
    )
  }

  /**
   The preset menu, which sits at the top of the Rules tab, open over a window
   whose sidebar holds three queues.
   */
  private func captureQueues(of window: MainWindowScreen, _ mainWindow: XCUIElement) async throws {
    window.showRules()
    PresetsScreen(app: window.app).openMenu()
    await assertOpenMenuFits(inside: mainWindow)
    try await PromoStill.capture(
      "queues",
      of: mainWindow,
      ownedBy: Self.bundleIdentifier,
      highlighting: [[SidebarScreen(app: window.app).queueList], [await window.app.openMenu()]],
      settlingWithin: Self.settleLimit
    )
    window.app.typeKey(.escape, modifierFlags: [])
  }
}
