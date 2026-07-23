import Foundation

final class AppSettings: ObservableObject {
    @Published var showsGrid: Bool {
        didSet { userDefaults.set(showsGrid, forKey: Keys.showsGrid) }
    }
    @Published private(set) var hasCompletedFirstRunTutorial: Bool

    private enum Keys {
        static let showsGrid = "showsGrid"
        static let hasCompletedFirstRunTutorial = "hasCompletedFirstRunTutorial"
    }

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        showsGrid = userDefaults.object(forKey: Keys.showsGrid) as? Bool ?? false
        hasCompletedFirstRunTutorial =
            userDefaults.object(forKey: Keys.hasCompletedFirstRunTutorial) as? Bool ?? false
    }

    func completeFirstRunTutorial() {
        hasCompletedFirstRunTutorial = true
        userDefaults.set(true, forKey: Keys.hasCompletedFirstRunTutorial)
    }
}
