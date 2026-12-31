import Foundation

// Copies workouts and runs to Firestore. The app still saves on the device.
// This code only runs after the Firebase packages are added in Xcode.
#if canImport(FirebaseCore) && canImport(FirebaseAuth) && canImport(FirebaseFirestore)
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
#endif

enum FirebaseSync {
    static func setUp() {
        #if canImport(FirebaseCore) && canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        // Skip if the plist file is missing, so the app does not crash.
        if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            FirebaseApp.configure()
        }
        #endif
    }

    // folder is "workouts" or "runs".
    static func upload<T: Encodable>(_ item: T, id: UUID, folder: String) {
        #if canImport(FirebaseCore) && canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil,
              let data = try? JSONEncoder().encode(item),
              let fields = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }

        Task {
            do {
                if Auth.auth().currentUser == nil {
                    try await Auth.auth().signInAnonymously()
                }
                guard let userId = Auth.auth().currentUser?.uid else { return }
                try await Firestore.firestore()
                    .collection("users").document(userId)
                    .collection(folder).document(id.uuidString)
                    .setData(fields)
            } catch {
                print("Firebase upload failed: \(error.localizedDescription)")
            }
        }
        #endif
    }

    static func delete(id: UUID, folder: String) {
        #if canImport(FirebaseCore) && canImport(FirebaseAuth) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil, let userId = Auth.auth().currentUser?.uid else { return }
        Firestore.firestore()
            .collection("users").document(userId)
            .collection(folder).document(id.uuidString)
            .delete()
        #endif
    }
}
