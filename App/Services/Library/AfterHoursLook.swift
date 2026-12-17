import Foundation

/// A bundled look uses the same video project format as an imported wallpaper.
enum AfterHoursLook: String, CaseIterable, Identifiable {
    case rainTerminal = "RainTerminal"
    case sleepMode = "SleepMode"
    case lastTrain = "LastTrain"

    var id: String { "phosphor-park-\(rawValue.lowercased())" }

    var channelCode: String {
        switch self {
        case .rainTerminal: "01"
        case .sleepMode: "02"
        case .lastTrain: "03"
        }
    }

    var title: String {
        switch self {
        case .rainTerminal: "Rain Terminal"
        case .sleepMode: "Sleep Mode"
        case .lastTrain: "Last Train"
        }
    }

    var summary: String {
        switch self {
        case .rainTerminal: String(localized: "Rain-streaked station sign · Low motion")
        case .sleepMode: String(localized: "Quiet server room · Low motion")
        case .lastTrain: String(localized: "Passing lit train windows · Loop")
        }
    }

    func resource(named name: String, bundle: Bundle = .main) -> URL? {
        bundle.resourceURL?.appendingPathComponent("AfterHours/\(rawValue)/\(name)")
    }

    /// Existing installs can pick up a new bundled look without re-adding any they removed.
    func install(from bundle: Bundle = .main, into library: URL) throws {
        guard let source = resource(named: "", bundle: bundle) else { return }
        let files = FileManager.default
        let marker = library.appendingPathComponent(".\(id)-installed")
        guard !files.fileExists(atPath: marker.path) else { return }
        let destination = library.appendingPathComponent(id, isDirectory: true)
        if !files.fileExists(atPath: destination.path) {
            let staged = library.appendingPathComponent(".\(id)-\(UUID().uuidString)", isDirectory: true)
            defer { try? files.removeItem(at: staged) }
            try files.copyItem(at: source, to: staged)
            try files.moveItem(at: staged, to: destination)
        }
        try Data().write(to: marker, options: .atomic)
    }
}
