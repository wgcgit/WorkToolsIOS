import SwiftUI
import UIKit

@main
struct WorkToolsIOSApp: App {
    @StateObject private var app = AppState()

    init() {
        configureListAppearance()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(app)
        }
    }

    /// List / Form 的背景色。
    ///
    /// iOS 16+ 有 `scrollContentBackground(.hidden)`，可以在每个 List 上精确控制；
    /// iOS 14/15 没有这个 API，只能改 `UITableView` 的全局外观。
    ///
    /// 外观代理必须在任何表格被创建之前设置 —— `App.init` 足够早。
    private func configureListAppearance() {
        if #available(iOS 16.0, *) {
            return
        }
        UITableView.appearance().backgroundColor = UIColor(Theme.background)
        UITableView.appearance().separatorColor = UIColor(Theme.border)
    }
}
