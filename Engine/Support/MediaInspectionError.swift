import Foundation

/**
 A failure while reading and decoding a source media file with `ffprobe`.

 All cases share the headline "Couldn't read the video file."; the specific
 cause is carried by ``failureReason``.
 */
enum MediaInspectionError: Error, Sendable {

  /**
   `ffprobe` exited with a non-zero status. `detail` carries the last line it
   wrote to standard error, which is where it explains itself.
   */
  case probeFailed(exitCode: Int32, detail: String?)

  /**
   The file is there, but the system won't hand it over. macOS refuses another
   app's container without prompting, and a process with no bundle identifier
   — which is what the `subtrack` tool is — cannot be granted access to one at
   all.
   */
  case accessDenied(url: URL)

  /**
   `ffprobe` produced no output for the file, which usually means it isn't a
   valid media container.
   */
  case noData(url: URL)

  /// The container has no video stream, which SubTrack requires.
  case noVideoStream(filename: String)

  /**
   `ffprobe` reported a stream whose `codec_type` isn't recognized. Also used
   as an internal signal while dispatching a stream to its concrete type.
   */
  case unknownStreamType(String)

  /// A numeric field in the `ffprobe` output couldn't be parsed.
  case malformedMetadata(field: String)

  /// The `ffprobe` JSON couldn't be decoded into a container.
  case decodingFailed(detail: String)
}

extension MediaInspectionError: LocalizedError {
  var errorDescription: String? {
    String(localized: "Couldn’t read the video file.", bundle: #bundle)
  }

  var failureReason: String? {
    switch self {
      case let .probeFailed(exitCode, detail):
        if let detail {
          String(
            localized:
              "ffprobe exited with code \(exitCode, format: .number.grouping(.never)): \(detail)",
            bundle: #bundle
          )
        } else {
          String(
            localized: "ffprobe exited with code \(exitCode, format: .number.grouping(.never)).",
            bundle: #bundle
          )
        }
      case .accessDenied(let url):
        String(
          localized: "macOS wouldn’t let “\(url.lastPathComponent)” be read.",
          bundle: #bundle
        )
      case .noData(let url):
        String(
          localized: "ffprobe returned no data for “\(url.lastPathComponent)”.",
          bundle: #bundle
        )
      case .noVideoStream(let filename):
        String(localized: "“\(filename)” doesn’t contain a video track.", bundle: #bundle)
      case .unknownStreamType(let type):
        String(localized: "The stream type “\(type)” isn’t recognized.", bundle: #bundle)
      case .malformedMetadata(let field):
        String(
          localized: "The “\(field)” value reported by ffprobe couldn’t be read.",
          bundle: #bundle
        )
      case .decodingFailed(let detail):
        String(localized: "The ffprobe output couldn’t be decoded: \(detail)", bundle: #bundle)
    }
  }

  var recoverySuggestion: String? {
    switch self {
      case .accessDenied:
        String(
          localized: """
            Copy the file somewhere else and add the copy. Reading one in place from another app’s \
            container needs Full Disk Access, granted under Privacy & Security in System Settings. \
            In macOS 27.3 and later it can be granted for just the folder that holds the file.
            """,
          bundle: #bundle
        )
      case .noVideoStream:
        String(localized: "Choose a file that contains a video track.", bundle: #bundle)
      default:
        nil
    }
  }

  /**
   Every way a file can fail to open reads the same to the person holding it,
   so they all land on the one page about that.
   ``noVideoStream(filename:)`` is the exception: it names the problem and the fix in a
   sentence, and has nothing left to explain.
   */
  var helpAnchor: String? {
    switch self {
      case .noVideoStream: nil
      default: HelpAnchor.probeFailed.rawValue
    }
  }
}
