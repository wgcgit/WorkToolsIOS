import XCTest

/// UI 冒烟测试。
///
/// 这套测试的目的**不是**验证业务功能（那是 `WorkToolsCore` 的单元测试在做的事），
/// 而是回答一个一直没被回答过的问题：**这个 App 真的跑得起来吗？**
///
/// CI 到目前为止只做 `xcodebuild build` —— 编译通过不等于能跑。
/// SwiftUI 的坑大多在运行时才暴露：
/// - `body` 求值时崩溃（`if/else` 分支里的强制解包、越界、找不到资源）
/// - `@EnvironmentObject` 没注入，访问时直接崩
/// - `NavigationLink` 的目标视图构造失败
/// - `AnyView` 包着的目标在导航时炸掉
///
/// 所以这里把 App 真的启动起来，逐个页面点进去看一眼。
///
/// 定位元素优先用 `accessibilityIdentifier`（见各 View 里的 `.accessibilityIdentifier(...)`）；
/// 拿不到标识符时退回中文文案。**不要**依赖中文文案做定位 —— 文案一改测试就瞎。
final class WorkToolsIOSUITests: XCTestCase {

    private var app: XCUIApplication!

    /// 首页标题（首页导航栏）。
    private let homeTitle = "办公常用工具"

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    // MARK: - 首页

    /// 首页能打开，五个工具卡片都在。
    func testHomeShowsAllFiveTools() {
        XCTAssertTrue(
            waitForPage(homeTitle, timeout: 30),
            "首页导航栏没出现，App 可能启动就崩了"
        )

        for identifier in [
            "tool.pdfWatermark",
            "tool.pdfToImage",
            "tool.pdfCompress",
            "tool.videoToAudio",
            "tool.audioToText",
        ] {
            XCTAssertTrue(
                findButton(identifier) != nil,
                "首页缺少卡片 \(identifier)"
            )
        }

        attachScreenshot("01-home")
    }

    // MARK: - 逐个工具页

    /// 五个工具页都能点进去、都能退回来。
    ///
    /// 这是整套测试里最有价值的一条：它把每个页面的 `body` 都实际求值了一遍。
    func testEveryToolPageOpensAndGoesBack() {
        let tools: [(id: String, title: String)] = [
            ("tool.pdfWatermark", "PDF 加水印"),
            ("tool.pdfToImage", "PDF 转图片 PDF"),
            ("tool.pdfCompress", "PDF 压缩"),
            ("tool.videoToAudio", "视频转音频"),
            ("tool.audioToText", "音视频文案提取"),
        ]

        for tool in tools {
            // 每次都从首页开始：先确认还站在首页上。
            XCTAssertTrue(
                waitForPage(homeTitle, timeout: 20),
                "进「\(tool.title)」之前不在首页上"
            )

            guard let card = findButton(tool.id) else {
                XCTFail("首页找不到卡片 \(tool.id)")
                return
            }
            card.tap()

            // 子页面的导航栏换成了自己的标题 —— 这说明导航真的发生了，
            // 而且目标视图构造成功（构造失败的话这里会超时）。
            XCTAssertTrue(
                waitForPage(tool.title, timeout: 20),
                "点 \(tool.id) 进不去「\(tool.title)」页"
            )
            // 每个工具页都该有「选择文件」空状态 —— 首页没有这个元素，
            // 所以它同时也是「确实离开首页了」的旁证。
            XCTAssertTrue(
                findButton("picker.chooseFile", label: "选择文件") != nil,
                "「\(tool.title)」页缺空状态"
            )

            attachScreenshot("02-" + tool.id.replacingOccurrences(of: ".", with: "-"))

            goBack(from: tool.title, to: homeTitle)
        }
    }

    // MARK: - 设置

    /// 工具页右上角的「更多」能进设置页。
    func testSettingsOpensFromToolbar() {
        openTool("tool.pdfWatermark", title: "PDF 加水印")

        guard let more = findButton("nav.more", label: "更多") else {
            XCTFail("工具页右上角没有「更多」")
            return
        }
        more.tap()

        XCTAssertTrue(
            waitForPage("设置"),
            "「更多」进不去设置页"
        )
        // 设置页的几个关键行都在。
        XCTAssertTrue(app.switches["数字规范化"].exists, "设置页缺「数字规范化」开关")
        XCTAssertTrue(findButton("settings.terms", label: "术语表") != nil, "设置页缺「术语表」入口")
        XCTAssertTrue(app.staticTexts["模型占用空间"].exists, "设置页缺「模型占用空间」")
        XCTAssertTrue(app.staticTexts["版本"].exists, "设置页缺「版本」")

        attachScreenshot("03-settings")
    }

    /// 设置页 → 术语表。
    func testTermsEditorOpensFromSettings() {
        openTool("tool.pdfWatermark", title: "PDF 加水印")
        findButton("nav.more", label: "更多")?.tap()
        XCTAssertTrue(waitForPage("设置"))

        findButton("settings.terms", label: "术语表")?.tap()
        XCTAssertTrue(
            waitForPage("术语表"),
            "进不去术语表页"
        )
        XCTAssertTrue(app.textFields.firstMatch.exists, "术语表页缺输入框")

        attachScreenshot("04-terms")
    }

    // MARK: - 文案提取 / 历史

    /// 文案提取页：模型状态卡片、空状态、底部按钮都要在。
    ///
    /// 模型不在仓库里（`App/Resources/models/` 被 gitignore），所以 CI 里
    /// 一定是「还没下载」状态 —— 这里正好把那段文案也验了。
    func testAudioToTextPageShowsModelAndEmptyState() {
        openTool("tool.audioToText", title: "音视频文案提取")

        let missing = app.staticTexts["还没下载识别模型（约 231 MB，下载后即可离线识别）"]
        let ready = app.staticTexts["本地识别模型已就绪"]
        XCTAssertTrue(
            missing.waitForExistence(timeout: 20) || ready.exists,
            "文案提取页没渲染模型状态卡片"
        )

        // 空状态：能点「选择文件」，页面底部有「下载模型」和「开始提取」。
        XCTAssertTrue(findButton("picker.chooseFile", label: "选择文件") != nil, "文案提取页缺空状态")
        XCTAssertTrue(findButton("asr.downloadModel", label: "下载模型") != nil, "文案提取页缺「下载模型」按钮")
        XCTAssertTrue(
            findButtonScrollingDown("primary.开始提取", label: "开始提取") != nil,
            "文案提取页缺「开始提取」按钮"
        )

        attachScreenshot("05-audio-to-text")
    }

    /// 文案提取页 → 历史文案页，空态和「一键清空」都在。
    ///
    /// 「历史」按钮在页面最下面，屏幕放不下 —— 得先滚。
    func testHistoryPageOpensFromAudioToText() {
        openTool("tool.audioToText", title: "音视频文案提取")

        guard let history = findButtonScrollingDown("asr.history", label: "历史") else {
            XCTFail("文案提取页缺「历史」按钮")
            return
        }
        makeHittable(history)
        history.tap()

        XCTAssertTrue(
            waitForPage("历史文案"),
            "进不去历史文案页"
        )
        XCTAssertTrue(app.staticTexts["暂无历史记录"].exists, "历史页缺空态文案")
        XCTAssertTrue(app.staticTexts["共 0 条记录"].exists, "历史页缺条数统计")
        XCTAssertTrue(
            findButton("history.clearAll", label: "清空历史记录") != nil,
            "历史页缺「清空历史记录」按钮"
        )

        attachScreenshot("06-history")

        // 点「清空历史记录」应该弹确认框（不确认，别真删）。
        findButton("history.clearAll", label: "清空历史记录")?.tap()
        XCTAssertTrue(
            app.buttons["清空"].firstMatch.waitForExistence(timeout: 10),
            "「清空历史记录」没弹确认框"
        )
        XCTAssertTrue(app.buttons["取消"].exists, "确认框缺「取消」按钮")

        attachScreenshot("07-clear-confirm")
    }

    // MARK: - 辅助

    /// 按无障碍标识符找按钮；找不到就退回按文案找。
    ///
    /// SwiftUI 里 `NavigationLink` 有时暴露成 button、有时暴露成 other，
    /// 所以标识符这一路查不到就换类型再查，最后才退回文案。
    private func findButton(_ identifier: String, label: String? = nil) -> XCUIElement? {
        // 一律用 `firstMatch`：标识符可能同时挂到容器和它的子元素上，
        // 不加 `firstMatch` 的话 `tap()` 会因为「匹配到多个」直接抛错。
        let byIdentifier = app.buttons[identifier].firstMatch
        if byIdentifier.exists { return byIdentifier }

        let other = app.otherElements[identifier].firstMatch
        if other.exists { return other }

        guard let label else { return nil }

        let byLabel = app.buttons[label].firstMatch
        if byLabel.exists { return byLabel }

        let otherByLabel = app.otherElements[label].firstMatch
        if otherByLabel.exists { return otherByLabel }

        // 最后连 staticText 都试一下 —— `NavigationLink` 在 List 里被包成一行时，
        // 标识符和按钮都可能挂不到链接本身，只能点它里面的文字。
        let text = app.staticTexts[label].firstMatch
        if text.exists { return text }

        return nil
    }

    /// 当前是否停在标题为 `title` 的页面上。
    ///
    /// SwiftUI 会把导航栏标题写成导航栏的标识符，但不同 iOS 版本表现不一致，
    /// 所以再查一遍导航栏里的 staticText。
    private func isOnPage(_ title: String) -> Bool {
        if app.navigationBars[title].exists { return true }
        return app.navigationBars.firstMatch.staticTexts[title].exists
    }

    /// 等到停在标题为 `title` 的页面上。
    private func waitForPage(_ title: String, timeout: TimeInterval = 20) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if isOnPage(title) { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return isOnPage(title)
    }

    /// 从首页点进某个工具页，并确认真的进去了。
    private func openTool(_ identifier: String, title: String) {
        XCTAssertTrue(waitForPage(homeTitle, timeout: 30), "不在首页上")
        guard let card = findButton(identifier) else {
            XCTFail("首页找不到 \(identifier)")
            return
        }
        card.tap()
        XCTAssertTrue(waitForPage(title), "进不去「\(title)」页")
    }

    /// 从当前页返回到标题为 `title` 的页面。
    ///
    /// SwiftUI 的返回按钮标签就是父页面的导航标题，但偶尔会被截断成「返回」，
    /// 所以这里按顺序试几种方式。
    private func goBack(from currentPage: String, to title: String) {
        let navBar = app.navigationBars[currentPage].firstMatch.exists
            ? app.navigationBars[currentPage].firstMatch
            : app.navigationBars.firstMatch

        let backByTitle = navBar.buttons[title].firstMatch
        if backByTitle.exists {
            backByTitle.tap()
        } else if navBar.buttons.element(boundBy: 0).exists {
            navBar.buttons.element(boundBy: 0).tap()
        } else {
            // 最后兜底：从屏幕左边缘往右拖，触发系统级的返回手势。
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
        }

        XCTAssertTrue(waitForPage(title), "退回「\(title)」失败")
    }

    /// 往下滚着找元素。
    ///
    /// ScrollView 里屏幕外的控件通常还在无障碍树里（`exists` 为真、
    /// `isHittable` 为假），但万一不在，就先滚一段再找。
    private func findButtonScrollingDown(_ identifier: String, label: String? = nil) -> XCUIElement? {
        if let element = findButton(identifier, label: label) { return element }
        for _ in 0..<8 {
            app.swipeUp()
            if let element = findButton(identifier, label: label) { return element }
        }
        return nil
    }

    /// 元素存在但不在屏幕可见范围时，滚一滚把它带进视野。
    private func makeHittable(_ element: XCUIElement) {
        guard element.exists, !element.isHittable else { return }
        for _ in 0..<8 {
            app.swipeUp()
            if element.isHittable { return }
        }
        for _ in 0..<8 {
            app.swipeDown()
            if element.isHittable { return }
        }
    }

    /// 把当前屏幕截图存进测试结果，CI 里可以捞出来看。
    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
