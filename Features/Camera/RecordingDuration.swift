import Foundation

enum RecordingDuration: Int, CaseIterable, Identifiable {
    case seconds15 = 15
    case seconds30 = 30
    case seconds60 = 60
    case seconds120 = 120

    var id: Int { rawValue }
    var title: String { "\(rawValue)s" }
}
