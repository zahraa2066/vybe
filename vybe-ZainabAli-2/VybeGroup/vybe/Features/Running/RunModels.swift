import Foundation
import CoreLocation
import Combine

// MARK: - Run models
// Save the route points and their time for the map.

struct RunPoint: Codable, Identifiable {
    var id = UUID()
    var latitude: Double
    var longitude: Double
    var timestamp: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct RunSession: Codable, Identifiable {
    var id = UUID()
    var userId: String
    var name: String
    var startedAt: Date
    var durationSec: Int
    var distanceM: Double
    var visibility: String
    var route: [RunPoint]
    var raceResults: [RunRaceResult]

    var averagePaceText: String {
        guard distanceM > 0 else { return "--" }
        let secondsPerKm = Double(durationSec) / (distanceM / 1000)
        let minutes = Int(secondsPerKm) / 60
        let seconds = Int(secondsPerKm) % 60
        return String(format: "%d:%02d min/km", minutes, seconds)
    }
}

struct RunRaceResult: Codable, Identifiable {
    var id = UUID()
    var result: String
    var differenceSec: Int
    var createdAt: Date
}
