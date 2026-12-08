import XCTest
#if os(macOS)
import Carbon
#endif

final class PersonalOSUITests: XCTestCase {
    private var app: XCUIApplication!
    #if os(macOS)
    private var previousInputSource: TISInputSource?
    #endif

    override func setUpWithError() throws {
        continueAfterFailure = false
        #if os(macOS)
        previousInputSource=TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        TISSelectInputSource(TISCopyCurrentASCIICapableKeyboardInputSource().takeRetainedValue())
        #endif
        app = XCUIApplication()
        app.launchArguments = ["--ui-test-store", UUID().uuidString]
        app.launch()
        XCTAssertTrue(app.buttons["保存原文"].waitForExistence(timeout: 20), "Dashboard did not launch")
    }

    override func tearDownWithError() throws {
        app.terminate()
        #if os(macOS)
        if let previousInputSource { TISSelectInputSource(previousInputSource) }
        #endif
    }

    private func press(_ element: XCUIElement) {
        if !element.exists { XCTAssertTrue(element.waitForExistence(timeout: 5)) }
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }

    private func text(_ element: XCUIElement) -> String {
        #if os(macOS)
        return (element.value as? String) ?? element.label
        #else
        return element.label
        #endif
    }
    private func field(_ id: String) -> XCUIElement {
        app.descendants(matching:.any).matching(identifier:id).firstMatch
    }
    private func replace(_ element: XCUIElement, with value: String) {
        press(element)
        #if os(macOS)
        element.typeKey("a", modifierFlags: .command)
        #else
        let old=element.value as? String ?? ""
        if !old.isEmpty && old != element.placeholderValue {
            element.press(forDuration:1)
            let selectAll=app.descendants(matching:.any).matching(NSPredicate(format:"label == %@ OR label == %@","Select All","全选")).firstMatch
            XCTAssertTrue(selectAll.waitForExistence(timeout:3),app.debugDescription)
            press(selectAll)
        }
        #endif
        element.typeText(value)
        XCTAssertEqual(element.value as? String,value)
    }
    private func dashboardButton(_ label: String) -> XCUIElement {
        let button=app.buttons[label].firstMatch
        #if !os(macOS)
        for _ in 0..<6 where !button.isHittable { scrollDashboard(up:false) }
        for _ in 0..<10 where !button.isHittable { scrollDashboard(up:true) }
        #endif
        return button
    }
    #if !os(macOS)
    private func scrollDashboard(up: Bool) {
        let scroll=app.scrollViews["dashboard.scroll"]
        // The outer padding avoids dragging the nested timeline scroll view.
        let start=scroll.coordinate(withNormalizedOffset:CGVector(dx:0.01,dy:up ? 0.85 : 0.2))
        let end=scroll.coordinate(withNormalizedOffset:CGVector(dx:0.01,dy:up ? 0.2 : 0.85))
        start.press(forDuration:0.05,thenDragTo:end)
    }
    #endif
    private func button(prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@",prefix)).firstMatch
    }
    private func historyRow(_ kind: String) -> XCUIElement { button(prefix:"history.row.\(kind).") }
    private func create(_ kind: String, title: String) {
        press(dashboardButton("添加\(kind)"))
        let titleField=field("record.title")
        press(titleField); titleField.typeText(title)
        press(app.buttons["保存"])
    }
    private func snapshot(_ name: String) {
        let surface=app.sheets.firstMatch.exists ? app.sheets.firstMatch : app.windows.firstMatch
        let attachment=XCTAttachment(screenshot:surface.screenshot())
        attachment.name=name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func openCategories() {
        press(app.buttons["设置"])
        press(app.buttons["自定义分类与 HEX 颜色"])
        XCTAssertTrue(field("category.name").waitForExistence(timeout:5))
    }

    func testCategoryClassificationUndoAndArchive() {
        openCategories()
        replace(field("category.name"),with:"ScienceUI")
        replace(field("category.hex"),with:"##112233")
        press(app.buttons["category.save"])
        XCTAssertTrue(text(app.staticTexts["category.message"]).contains("保存失败"))
        XCTAssertFalse(app.buttons["category.row.ScienceUI"].exists)
        replace(field("category.hex"),with:"#112233")
        press(app.buttons["category.save"])
        XCTAssertTrue(app.buttons["category.row.ScienceUI"].waitForExistence(timeout:5))
        press(app.buttons["关闭"])
        let raw="ScienceUI original\nKeep this line intact"
        replace(app.textViews["inbox.input"],with:raw)
        press(app.buttons["保存原文"])
        openHistory(); press(historyRow("inbox"))
        press(app.buttons["record.classify"])
        XCTAssertTrue(text(app.staticTexts["classification.current"]).contains("ScienceUI"))
        replace(app.textViews["classification.json"],with:"{\"category_id\":\"00000000-0000-0000-0000-000000000099\",\"project_id\":null,\"goal_id\":null,\"tags\":[]}")
        press(app.buttons["验证并应用分类"])
        XCTAssertTrue(text(app.staticTexts["classification.message"]).contains("未修改记录"))
        XCTAssertTrue(text(app.staticTexts["classification.current"]).contains("ScienceUI"))
        replace(app.textViews["classification.json"],with:"{\"category_id\":null,\"project_id\":null,\"goal_id\":null,\"tags\":[\"local\"]}")
        press(app.buttons["验证并应用分类"])
        XCTAssertTrue(text(app.staticTexts["classification.current"]).contains("未分类"))
        press(app.buttons["撤销上次分类"])
        XCTAssertTrue(text(app.staticTexts["classification.current"]).contains("ScienceUI"))
        snapshot("Classification validation and undo")
        // The phone Form lazily unloads rows above the JSON keyboard. Reopen
        // the sheet to inspect its original text, independently of scroll state.
        press(app.buttons["关闭"]); press(app.buttons["record.classify"])
        XCTAssertTrue(app.staticTexts["classification.original"].waitForExistence(timeout:5))
        XCTAssertEqual(text(app.staticTexts["classification.original"]),raw)
        press(app.buttons["关闭"]); press(app.buttons["取消"])
        openCategories(); press(app.buttons["category.row.ScienceUI"])
        replace(field("category.name"),with:"ScienceUI Renamed")
        #if os(macOS)
        press(app.checkBoxes["category.archive"])
        #else
        press(app.switches["category.archive"])
        #endif
        press(app.buttons["category.save"])
        XCTAssertTrue(app.buttons["category.row.ScienceUI Renamed"].waitForExistence(timeout:5))
        press(app.buttons["关闭"])
        app.terminate(); app.launch()
        openHistory(); press(historyRow("inbox")); press(app.buttons["record.classify"])
        XCTAssertTrue(text(app.staticTexts["classification.current"]).contains("ScienceUI Renamed"))
        XCTAssertEqual(text(app.staticTexts["classification.original"]),raw)
    }

    func testPlanHistoryAndActualRemainIndependent() {
        create("计划",title:"Original plan")
        openHistory(); press(historyRow("plan"))
        replace(field("record.title"),with:"Revised plan")
        replace(field("record.detail"),with:"Plan edit only")
        press(app.buttons["保存"])
        create("实际记录",title:"Independent actual")
        openHistory()
        XCTAssertEqual(app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","history.row.planRevision.")).count,1)
        press(historyRow("actual"))
        replace(field("record.title"),with:"Corrected actual")
        press(app.buttons["保存"])
        openHistory(); press(historyRow("plan"))
        XCTAssertTrue(field("record.title").waitForExistence(timeout:5))
        XCTAssertEqual(field("record.title").value as? String,"Revised plan")
        #if !os(macOS)
        for _ in 0..<6 where !app.staticTexts["plan.history.title"].exists { app.swipeUp() }
        #endif
        XCTAssertEqual(text(app.staticTexts["plan.history.title"]),"Original plan")
        snapshot("Independent plan and prior revision")
        press(app.buttons["保存"])
        openHistory()
        XCTAssertEqual(app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","history.row.planRevision.")).count,1)
        XCTAssertTrue(historyRow("actual").label.contains("Corrected actual"))
    }

    func testTimerPauseRelaunchResumeExtendAndSeparateCompletion() {
        create("任务",title:"Local timer task")
        press(button(prefix:"task.start."))
        press(button(prefix:"timer.pause."))
        let paused=app.staticTexts.matching(NSPredicate(format:"identifier BEGINSWITH %@","timer.elapsed.")).firstMatch
        let elapsed=text(paused)
        app.terminate(); app.launch()
        XCTAssertTrue(button(prefix:"timer.resume.").waitForExistence(timeout:10))
        XCTAssertEqual(text(app.staticTexts.matching(NSPredicate(format:"identifier BEGINSWITH %@","timer.elapsed.")).firstMatch),elapsed)
        press(button(prefix:"timer.resume."))
        press(button(prefix:"timer.extend."))
        let budget=app.staticTexts.matching(NSPredicate(format:"identifier BEGINSWITH %@","timer.budget.")).firstMatch
        XCTAssertTrue(text(budget).contains("预算 75 分钟"))
        snapshot("Resumed timer with extended budget")
        press(button(prefix:"timer.finish."))
        XCTAssertFalse(button(prefix:"timer.finish.").exists)
        let complete=button(prefix:"task.complete.")
        XCTAssertEqual(complete.value as? String,"未完成")
        press(complete)
        XCTAssertEqual(complete.value as? String,"已完成")
        openHistory()
        XCTAssertEqual(app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","history.row.actual.")).count,2)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","history.row.plan.")).count,0)
        press(historyRow("task"))
        XCTAssertTrue(field("record.title").waitForExistence(timeout:5))
        let completion=app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@ OR value CONTAINS %@","完成于","完成于")).firstMatch
        #if !os(macOS)
        for _ in 0..<5 where !completion.exists { app.swipeUp() }
        #endif
        XCTAssertTrue(completion.waitForExistence(timeout:5))
    }

    private func openHistory() {
        let history = app.buttons["history.open"]
        #if !os(macOS)
        for _ in 0..<10 where !history.isHittable {
            scrollDashboard(up:true)
        }
        #endif
        press(history)
    }

    func testCaptureAndRelaunch() {
        let raw = "PersonalOS smoke original\nSecond line stays intact"
        let input = app.textViews["inbox.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        press(input)
        #if os(macOS)
        input.typeKey("a", modifierFlags: .command)
        #endif
        input.typeText(raw)
        XCTAssertEqual(input.value as? String, raw)
        press(app.buttons["保存原文"])
        XCTAssertTrue(app.staticTexts["原文已保存（本地关键词分类，未调用 AI）"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["保存原文"].waitForExistence(timeout: 20))
        openHistory()
        #if os(macOS)
        // AppKit combines a List row's Text children into its Button label.
        // Open the original editor to inspect the full immutable source text.
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "PersonalOS smoke original")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        press(row)
        let original = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "PersonalOS smoke original")).firstMatch
        #else
        let original = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "PersonalOS smoke original")).firstMatch
        #endif
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        #if os(macOS)
        XCTAssertEqual(original.value as? String, raw)
        #else
        XCTAssertEqual(original.label, raw)
        #endif
        let screenshot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        screenshot.name = "Original after relaunch"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testGoalCreateAndEditCancel() {
        press(app.buttons["添加长期目标"])
        let title = app.textFields["record.title"].exists ? app.textFields["record.title"] : app.textViews["record.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        press(title)
        title.typeText("Smoke goal")
        press(app.buttons["保存"])
        let goal = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Smoke goal")).firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        press(goal)
        XCTAssertTrue(app.buttons["取消"].waitForExistence(timeout: 5))
        press(app.buttons["取消"])
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        screenshot.name = "Dashboard with goal"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
