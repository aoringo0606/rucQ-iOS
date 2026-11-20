import XCTest

final class SmokeUITests: XCTestCase {
    var app: XCUIApplication!
    private let apiBase = ProcessInfo.processInfo.environment["RUCQ_BASE_URL"]! + "/api"

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    private func waitFor(_ e: XCUIElement, _ timeout: TimeInterval = 15, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(e.waitForExistence(timeout: timeout), "not found: \(e)", file: file, line: line)
    }

    private func tab(_ name: String) {
        let b = app.tabBars.buttons[name]
        waitFor(b)
        b.tap()
    }

    private func text(_ s: String) -> XCUIElement { app.staticTexts[s].firstMatch }

    private func api(_ path: String) -> String {
        let sem = DispatchSemaphore(value: 0)
        var body = ""
        URLSession.shared.dataTask(with: URL(string: apiBase + path)!) { data, _, _ in
            body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            sem.signal()
        }.resume()
        sem.wait()
        return body
    }

    private func restore(_ method: String, _ path: String, _ json: String) {
        var req = URLRequest(url: URL(string: apiBase + path)!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = Data(json.utf8)
        let sem = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: req) { _, _, _ in sem.signal() }.resume()
        sem.wait()
    }

    private func eventually(_ path: String, contains needle: String, timeout: TimeInterval = 15,
                            file: StaticString = #filePath, line: UInt = #line) {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if api(path).contains(needle) { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTFail("\(path) に \(needle) が含まれない: \(api(path))", file: file, line: line)
    }

    func test01_TopGuidebookMenu() {
        waitFor(text("目次"))
        waitFor(text("夜間の外出は禁止です。"))

        app.buttons["headerMenu"].tap()
        waitFor(app.buttons["トップページに戻る"])
        app.buttons["トップページに戻る"].tap()

        waitFor(app.buttons["latestCamp"])
        waitFor(text("合宿アーカイブ"))
        waitFor(text("2025年度夏合宿"))

        app.buttons["latestCamp"].tap()
        waitFor(text("合宿への参加"))
        XCTAssertTrue(app.tabBars.buttons["User"].isSelected)

        app.buttons["headerMenu"].tap()
        app.buttons["トップページに戻る"].tap()
        waitFor(text("2025年度夏合宿"))
        text("2025年度夏合宿").tap()
        waitFor(text("合宿オプション"))
        tab("Guide")
        waitFor(text("終了した合宿です。"))
        tab("Schedule")
        XCTAssertFalse(app.buttons["newEvent"].exists, "終了済み合宿では作成不可")
        tab("Room")
        waitFor(text("2025年度夏合宿の部屋割は未定です"))
    }

    func test02_Schedule() {
        tab("Schedule")
        waitFor(text("Day 1 - 3/05"))
        waitFor(text("集合・出発"))
        waitFor(text("夕食"))

        text("ボードゲーム大会").tap()
        waitFor(text("持ち寄りで遊ぶ"))
        waitFor(text("@alice"))
        waitFor(text("3/05 (金)"))

        app.buttons["editEvent"].tap()
        waitFor(app.buttons["deleteEvent"])
        app.buttons["概 要"].tap()
        waitFor(app.textViews["eventDescription"])
        app.buttons["closeEditor"].tap()

        waitFor(app.buttons["newEvent"])
        app.buttons["newEvent"].tap()
        let title = app.textFields["eventTitle"]
        waitFor(title)
        XCTAssertFalse(app.buttons["saveEvent"].isEnabled)
        title.tap(); title.typeText("UIテスト企画")
        let loc = app.textFields["eventLocation"]
        loc.tap(); loc.typeText("体育館")

        app.buttons["startTime"].tap()
        waitFor(app.buttons["confirmTime"])
        let wheels = app.datePickers.pickerWheels
        wheels.element(boundBy: 0).adjust(toPickerWheelValue: "15")
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: "00")
        app.buttons["confirmTime"].tap()

        app.buttons["endTime"].tap()
        waitFor(app.buttons["confirmTime"])
        app.datePickers.pickerWheels.element(boundBy: 0).adjust(toPickerWheelValue: "16")
        app.datePickers.pickerWheels.element(boundBy: 1).adjust(toPickerWheelValue: "30")
        app.buttons["confirmTime"].tap()

        waitFor(text("15:00"))
        waitFor(text("16:30"))
        app.buttons["概 要"].tap()
        let desc = app.textViews["eventDescription"]
        waitFor(desc)
        desc.tap(); desc.typeText("説明テキスト")
        XCTAssertTrue(app.buttons["saveEvent"].isEnabled)
        app.buttons["saveEvent"].tap()

        waitFor(text("UIテスト企画"))
        eventually("/camps/4/events", contains: "UIテスト企画")
        text("UIテスト企画").tap()
        waitFor(text("説明テキスト"))
        waitFor(text("@traq"))
        app.buttons["editEvent"].tap()
        waitFor(app.buttons["deleteEvent"])
        app.buttons["deleteEvent"].tap()
        waitFor(app.alerts["イベントを削除"])
        app.alerts["イベントを削除"].buttons["削除"].tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: text("UIテスト企画"))
        waitForExpectations(timeout: 10)
        XCTAssertFalse(api("/camps/4/events").contains("UIテスト企画"))
    }

    func test03_UserInfo() {
        tab("User")
        waitFor(text("参加登録済み"))
        waitFor(text("201"))
        waitFor(text("合宿オプション"))
        waitFor(text("参加に関する質問"))

        app.buttons["unregister"].tap()
        waitFor(app.alerts["参加取り消しの確認"])
        app.alerts["参加取り消しの確認"].buttons["キャンセル"].tap()

        for _ in 0..<3 where !text("24").exists {
            app.scrollViews.firstMatch.swipeDown()
            _ = text("24").waitForExistence(timeout: 5)
        }
        waitFor(text("24"))
        app.buttons["editQuestionGroup-1"].tap()
        waitFor(app.buttons["saveAnswers-1"])
        let age = app.textFields["answer-5"]
        waitFor(age)
        age.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        age.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "25")
        app.buttons["saveAnswers-1"].tap()
        waitFor(text("25"))
        eventually("/me/question-groups/1/answers", contains: #""content":25"#)
        restore("PUT", "/answers/24", #"{"type":"free_number","questionId":5,"content":24}"#)

        app.buttons["showAnswers-1"].tap()
        waitFor(text("元気です"))
        text("宿泊棟はどこが良いですか").tap()
        waitFor(text("東棟"))
        app.buttons["closeAnswers"].tap()
    }

    func test04_Rooms() {
        tab("Room")
        waitFor(text("東棟"))
        waitFor(text("ボドゲ中"))

        app.buttons["room-101"].tap()
        waitFor(app.buttons["showHistory"])
        app.buttons["showHistory"].tap()
        waitFor(text("alice").exists ? text("alice") : text("アクティブ"))
        app.buttons["closeRoomStatus"].tap()

        app.buttons["room-201"].tap()
        waitFor(app.buttons["updateRoomStatus"])
        XCTAssertFalse(app.buttons["updateRoomStatus"].isEnabled, "変更なしは無効")
        app.buttons["radio-active"].tap()
        let topic = app.textFields["roomTopic"]
        topic.tap()
        let current = (topic.value as? String) ?? ""
        topic.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + "UIテスト中")
        app.buttons["updateRoomStatus"].tap()
        waitFor(text("UIテスト中"))
        eventually("/camps/4/room-groups", contains: #""topic":"UIテスト中","type":"active""#)
        restore("PUT", "/rooms/3/status", #"{"type":null,"topic":""}"#)
    }

    func test05_ActivitiesRollCall() {
        tab("Activity")
        waitFor(text("朝の点呼"))
        waitFor(text("12,000 円の支払いが作成されました"))
        waitFor(text("回答項目「アレルギー調査」"))

        app.buttons["rollCall-1"].tap()
        waitFor(text("食堂に集まれる人は参加を押してください"))
        waitFor(app.buttons["option-遅れる"])
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: app.buttons["option-参加"])
        waitForExpectations(timeout: 15)
        app.buttons["option-遅れる"].tap()
        eventually("/roll-calls/1/reactions", contains: #""content":"遅れる","id":15"#)
        app.buttons["option-参加"].tap()
        eventually("/roll-calls/1/reactions", contains: #""content":"参加","id":15"#)
        app.buttons["closeRollCall"].tap()

        waitFor(app.buttons["rollCall-2"])
        app.buttons["rollCall-2"].tap()
        waitFor(text("点呼の対象外です"))
        app.buttons["closeRollCall"].tap()
        waitFor(text("朝の点呼"))
    }
}
