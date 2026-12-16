import Foundation
import Testing
import XCUIAutomation
import XCUITestKit

/// The inspector's Rules and Override tabs.
@MainActor
@Suite(.terminatesApp)
struct `Inspector` {
  @Test
  func `edits a rule with its toggle`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()

    await inspector.setKeepUntagged(true)
    try #require(
      inspector.keepUntaggedToggle.isOn,
      "The rule toggle should reflect being turned on."
    )
    await inspector.setKeepUntagged(false)
    try #require(
      !inspector.keepUntaggedToggle.isOn,
      "The rule toggle should reflect being turned off."
    )
  }

  /**
   A file the queue hasn't finished inspecting still has to read as the file the
   user selected: the Override tab reports it as being inspected rather than
   claiming nothing is selected.

   The probe is stalled for far longer than the test needs rather than for a
   plausible probe duration: the seeded item starts being inspected as the app
   launches, so a window sized to the probe would be racing the launch itself.
   The other Override tests all run with instant probes, so the tab giving way
   to the tracks is covered by every one of them.
   */
  @Test
  func `names the file the override tab is still inspecting`() async {
    let app = await SubTrack.launch(state: .oneReadyItem, probeDelayMilliseconds: 120_000)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()
    let inspector = window.showOverride()

    await inspector.inspectingFile
      .assertExists("A file still being inspected should say so in the Override tab.")
    await inspector.noFileSelected
      .assertHidden(
        "The Override tab shouldn’t report an empty selection while a file is selected."
      )
  }

  @Test
  func `changes the output track count when a track is skipped`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()
    let inspector = window.showOverride()

    try #require(await window.outputTrackCount.wait())
    let before = window.outputTrackCountValue

    // Flip one subtitle track's include/skip; the planned output-track count must move.
    await inspector.selectTrack(4)
    await inspector.toggleInclude()

    try #require(
      await window.outputTrackCount.waitFor(NSPredicate(format: "value != %@", before)),
      "Editing a track's include/skip should change the planned output tracks."
    )
  }

  @Test
  func `blocks the queue until colliding output names are resolved`() async throws {
    let app = await SubTrack.launch(state: .duplicateNames)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()

    await inspector.nameFormatConflict
      .assertExists("Two sources sharing an output name should be reported on the format.")
    try #require(
      await window.startAllButton.waitFor(NSPredicate(format: "isEnabled == false")),
      "Start All should be disabled while two files would be saved as the same name."
    )

    await inspector.addNameToken("n")

    await inspector.nameFormatConflict.assertHidden(
      "Numbering the output should resolve the collision."
    )
    try #require(
      await window.startAllButton.waitFor(NSPredicate(format: "isEnabled == true")),
      "Start All should come back once the names are distinct."
    )
  }

  @Test
  func `offers a convert target for an included track`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()
    let inspector = window.showOverride()

    // The kept video track (stream 0) exposes a capability-driven "Convert to…" picker.
    await inspector.selectTrack(0)
    await inspector.convertPicker.assertExists(
      "An included track should offer a convert-to picker."
    )
  }

  /**
   Handing the name back to the queue's format has to undo the rename, not
   just grey the field out.
   */
  @Test
  func `restores the queue’s format with the default name`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()
    let inspector = window.showOverride()
    await inspector.setCustomName("Interstellar (trimmed)")
    try #require(
      await window.destination.waitFor(
        NSPredicate(format: "value BEGINSWITH %@", "Interstellar (trimmed)")
      )
    )

    await inspector.useDefaultName()

    try #require(
      await window.destination.waitFor(
        NSPredicate(
          format: "value BEGINSWITH %@ AND NOT (value CONTAINS %@)",
          "Interstellar",
          "trimmed"
        )
      ),
      "Choosing the default name should put the queue’s format back."
    )
  }

  /**
   A file's own track edits are a departure from the queue's rules, so there
   has to be a way back: resetting drops them and the reset itself goes away
   with them.
   */
  @Test
  func `returns a file to the queue’s rules on reset`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()
    let inspector = window.showOverride()

    try #require(await window.outputTrackCount.wait())
    let before = window.outputTrackCountValue
    await inspector.selectTrack(4)
    await inspector.toggleInclude()
    try #require(
      await window.outputTrackCount.waitFor(NSPredicate(format: "value != %@", before)),
      "The override should have moved the planned track count."
    )

    await inspector.resetToRules()

    try #require(
      await window.outputTrackCount.waitFor(NSPredicate(format: "value == %@", before)),
      "Resetting should put the rules’ own plan back."
    )
    await inspector.resetButton.assertHidden("A file back on the rules has nothing to reset.")
  }

  @Test
  func `switches tabs from the segmented control`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()

    await window.showTabFromPicker("Override").noFileSelected
      .assertExists("The Override tab should be showing.")

    await window.showTabFromPicker("Preview").previewNoFileSelected
      .assertExists("The Preview tab should be showing.")

    await window.showTabFromPicker("Rules").keepUntaggedToggle
      .assertExists("The Rules tab should be showing.")
  }

  /**
   The Preview tab is a view of the output, not of the file: dropping a track
   has to take that track's position away and close the numbering up over it,
   or the positions would describe a file the run never writes.
   */
  @Test
  func `renumbers the preview output around a dropped track`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()

    // The fixture's English audio (stream 1) and English subtitle (stream 3) are
    // both kept by the default rules, the subtitle behind the audio.
    let inspector = window.showPreview()
    let audioPosition = await inspector.previewPosition(ofTrack: 1)
    try #require(audioPosition != "—", "The English audio should start out in the output.")
    try #require(
      await inspector.previewPosition(ofTrack: 3) != audioPosition,
      "The English subtitle should start out behind it."
    )

    await window.showOverride().selectTrack(1)
    await inspector.toggleInclude()
    window.showPreview()

    try #require(
      await inspector.previewPosition(ofTrack: 1) == "—",
      "A dropped track should still be listed, with no position in the output."
    )
    try #require(
      await inspector.previewPosition(ofTrack: 3) == audioPosition,
      "The tracks behind it should move up into the gap."
    )
  }

  @Test
  func `hides and shows the inspector from the toolbar button`() async {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    let inspector = window.showRules()
    await inspector.keepUntaggedToggle.assertExists("The inspector should start visible.")

    await window.toggleInspectorFromToolbar()
    await inspector.keepUntaggedToggle.assertHidden("The toolbar button should hide the inspector.")

    await window.toggleInspectorFromToolbar()
    await inspector.keepUntaggedToggle.assertExists("The toolbar button should bring it back.")
  }

  @Test
  func `renames only the output of the file given a custom name`() async throws {
    let app = await SubTrack.launch(state: .oneReadyItem)
    let window = await MainWindowScreen(app: app).waitUntilLoaded()
    window.rowNamed("Interstellar.mkv").click()

    await window.showOverride().setCustomName("Interstellar (trimmed)")

    try #require(
      await window.destination.waitFor(
        NSPredicate(format: "value BEGINSWITH %@", "Interstellar (trimmed)")
      ),
      "Naming the file should rename the output it is queued to write."
    )
  }
}
