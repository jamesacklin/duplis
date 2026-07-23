import Foundation

final class AppSettings: ObservableObject {
    @Published var showsGrid: Bool {
        didSet { UserDefaults.standard.set(showsGrid, forKey: Keys.showsGrid) }
    }

    private enum Keys {
        static let showsGrid = "showsGrid"
    }

    init() {
        showsGrid = UserDefaults.standard.object(forKey: Keys.showsGrid) as? Bool ?? false
    }
}

