import Foundation
import Combine
import CoreLocation
import SwiftUI

// MARK: - Run recording
// Get the user location and calculate the run distance.

@MainActor
final class RunRecorder: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var route: [RunPoint] = []
    @Published var distanceM: Double = 0
    @Published var elapsedSec: Int = 0
    @Published var isRecording = false
    @Published var isPaused = false
    @Published var locationPermissionDenied = false
    @Published var gpsLost = false

    private let manager = CLLocationManager()
    private var startedAt = Date()
    private var lastTick = Date()
    private var savedSeconds = 0
    private var skipNextSegment = false

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.distanceFilter = 5
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func start() {
        guard CLLocationManager.locationServicesEnabled() else {
            locationPermissionDenied = true
            return
        }
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            requestPermission()
            return
        }
        route = []
        distanceM = 0
        elapsedSec = 0
        startedAt = Date()
        lastTick = Date()
        isRecording = true
        isPaused = false
        gpsLost = false
        savedSeconds = 0
        skipNextSegment = false
        manager.startUpdatingLocation()
    }

    func pause() {
        guard isRecording else { return }
        updateElapsedTime()
        savedSeconds = elapsedSec
        isPaused = true
        skipNextSegment = true
        manager.stopUpdatingLocation()
    }

    func resume() {
        guard isRecording else { return }
        isPaused = false
        lastTick = Date()
        manager.startUpdatingLocation()
    }

    func finish() -> RunSession? {
        guard isRecording else { return nil }
        updateElapsedTime()
        // A short run keeps recording so it is not lost.
        guard distanceM >= 100, elapsedSec >= 60 else { return nil }
        isRecording = false
        manager.stopUpdatingLocation()

        return RunSession(
            userId: "CURRENT_USER",
            name: "My Run",
            startedAt: startedAt,
            durationSec: elapsedSec,
            distanceM: distanceM,
            visibility: "private",
            route: route,
            raceResults: []
        )
    }

    func discard() {
        isRecording = false
        isPaused = false
        manager.stopUpdatingLocation()
        route = []
        distanceM = 0
        elapsedSec = 0
    }

    // Update the run time every second.
    func updateElapsedTime() {
        guard isRecording && !isPaused else { return }
        elapsedSec = savedSeconds + Int(Date().timeIntervalSince(lastTick))
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        locationPermissionDenied = status == .denied || status == .restricted
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isRecording && !isPaused, let location = locations.last else { return }
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 50,
              location.timestamp >= startedAt else { return }

        if let previous = route.last {
            let oldLocation = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
            let segment = location.distance(from: oldLocation)
            // Ignore location points that are too far away.
            if segment < 100 && !skipNextSegment {
                distanceM += segment
            }
        }

        skipNextSegment = false
        route.append(RunPoint(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            timestamp: location.timestamp
        ))
        gpsLost = false
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        gpsLost = true
    }
}

