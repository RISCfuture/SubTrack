import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The preset menu and the Settings tab that manages what it lists.
@MainActor
@Suite(.terminatesApp)
struct `Presets` {
  /// The starter preset whose rules differ from the default in a visible toggle.
  private let keepUntaggedPreset = "Blu-ray Rip — Keep Untagged Tracks"

  @Test
  func `lists the current rules saved as a preset`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let presets = PresetsScreen(app: app)
    await presets.saveCurrentAsPreset(named: "Everything But French")

    await presets.assertPresetListed("Everything But French")
  }

  /**
   Applying a preset has to move the queue's rules, not just tick a menu: the
   chosen starter is the one that keeps untagged tracks, so the Rules tab's
   toggle is what proves it landed.
   */
  @Test
  func `changes the rules when a preset is applied`() async throws {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()
    await inspector.setKeepUntagged(false)

    await PresetsScreen(app: app).apply(keepUntaggedPreset)

    try #require(
      await inspector.keepUntaggedToggle.waitFor(NSPredicate(format: "value == 1")),
      "Applying the keep-untagged preset should turn its rule on."
    )
  }

  /**
   Which preset is "active" follows what the rules *are*, so editing away from
   an applied preset must stop the menu claiming it.
   */
  @Test
  func `leaves the preset behind when the rules are edited`() async {
    let app = await SubTrack.launch(state: .empty)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let presets = PresetsScreen(app: app)
    await presets.apply(keepUntaggedPreset)
    await presets.assertActivePreset(keepUntaggedPreset)

    let inspector = window.showRules()
    await inspector.setKeepUntagged(false)

    await presets.assertNotActivePreset(keepUntaggedPreset)
  }

  // MARK: - Settings ▸ Presets

  @Test
  func `renames a preset in the menu`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("Presets")
    await PresetsSettingsScreen(app: app)
      .select(keepUntaggedPreset)
      .rename(to: "Keep Everything")

    settings.close()
    await PresetsScreen(app: app).assertPresetListed("Keep Everything")
  }

  @Test
  func `edits a preset’s rules from Settings`() async throws {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("Presets")
    let presets = await PresetsSettingsScreen(app: app).select(keepUntaggedPreset)

    // The preset editor hosts the same rules form as the inspector, so the
    // toggle is edited the same way and written straight through to the store.
    let toggle = await app.descendant(id: "rules.keepUntagged")
      .assertExists("The preset editor has no keep-untagged toggle.")
    try #require(toggle.isOn, "The starter preset should keep untagged tracks.")
    toggle.click()

    try #require(!toggle.isOn, "Editing a preset’s rule should stick.")
    await presets.assertListed(keepUntaggedPreset)
  }

  @Test
  func `removes a deleted preset from the menu`() async {
    let app = await SubTrack.launch(state: .empty)
    await MainWindowScreen(app: app).waitUntilLoaded()

    let settings = await SettingsScreen(app: app).open()
    await settings.showTab("Presets")
    await PresetsSettingsScreen(app: app)
      .select(keepUntaggedPreset)
      .deleteSelected()
      .assertNotListed(keepUntaggedPreset)

    settings.close()
    await PresetsScreen(app: app).assertPresetNotListed(keepUntaggedPreset)
  }
}
