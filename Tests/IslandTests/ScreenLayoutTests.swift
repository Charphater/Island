import AppKit

func XCTAssertTrue(_ value: Bool) { precondition(value) }
func XCTAssertFalse(_ value: Bool) { precondition(!value) }
func XCTAssertEqual<T: Equatable>(_ a: T, _ b: T) { precondition(a == b, "Expected \(a) == \(b)") }
func XCTAssertGreaterThan<T: Comparable>(_ a: T, _ b: T) { precondition(a > b) }

@main
struct ScreenLayoutTests {
    static func main() {
        let tests = ScreenLayoutTests()
        tests.testFloatingPillAndTransparentCorners()
        tests.testNotchOnOffsetDisplay()
        print("PASS: floating pill, transparent corners, expanded hit region, offset notch geometry")
    }
    func testFloatingPillAndTransparentCorners() {
        let layout = ScreenLayout(frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                                  topInset: 0, leftArea: nil, rightArea: nil)
        let centered = ScreenLayout(frame: layout.screenFrame, topInset: 0, leftArea: nil, rightArea: nil,
                                    slot: CGRect(x: 632, y: 870, width: 196, height: 30))
        XCTAssertEqual(centered.panelFrame.midX, 720)
        for frame in [CGRect(x: 60, y: 870, width: 206, height: 30),
                      CGRect(x: 631, y: 870, width: 230, height: 30),
                      CGRect(x: 740, y: 840, width: 206, height: 30)] {
            let transient = ScreenLayout(frame: layout.screenFrame, topInset: 0,
                                         leftArea: nil, rightArea: nil, slot: frame)
            XCTAssertEqual(transient.panelFrame.midX, 720)
        }
        XCTAssertFalse(centered.contains(globalPoint: CGPoint(x: 830, y: 885), progress: 1))
        let moved = ScreenLayout(frame: layout.screenFrame, topInset: 0, leftArea: nil, rightArea: nil,
                                 slot: CGRect(x: 564, y: 870, width: 112, height: 30))
        XCTAssertEqual(moved.panelFrame.midX, 620)
        for progress: CGFloat in [0, 0.5, 1] {
            XCTAssertFalse(moved.contains(globalPoint: CGPoint(x: 690, y: 885), progress: progress))
            XCTAssertTrue(moved.contains(globalPoint: CGPoint(x: 620, y: 885), progress: progress))
        }
        XCTAssertFalse(layout.hasNotch)
        XCTAssertEqual(layout.panelFrame.midX, 720)
        XCTAssertEqual(layout.panelFrame.maxY, 900)
        XCTAssertTrue(layout.contains(globalPoint: CGPoint(x: 720, y: 900), progress: 0))
        XCTAssertTrue(layout.contains(globalPoint: CGPoint(x: 644, y: 900), progress: 0))
        XCTAssertFalse(layout.contains(globalPoint: CGPoint(x: 647, y: 871), progress: 0))
        XCTAssertTrue(layout.contains(globalPoint: CGPoint(x: 720, y: 880), progress: 0))
        XCTAssertFalse(layout.contains(globalPoint: CGPoint(x: 641, y: 895), progress: 0))
        XCTAssertFalse(layout.contains(globalPoint: CGPoint(x: 550, y: 800), progress: 0))
        XCTAssertTrue(layout.contains(globalPoint: CGPoint(x: 550, y: 830), progress: 1))
    }

    func testNotchOnOffsetDisplay() {
        let layout = ScreenLayout(frame: CGRect(x: 1440, y: -100, width: 1512, height: 982),
                                  topInset: 32,
                                  leftArea: CGRect(x: 1440, y: 850, width: 666, height: 32),
                                  rightArea: CGRect(x: 2286, y: 850, width: 666, height: 32))
        XCTAssertTrue(layout.hasNotch)
        XCTAssertEqual(layout.notchWidth, 180)
        XCTAssertEqual(layout.centerX, 2196)
        XCTAssertEqual(layout.panelFrame.maxY, 882)
        XCTAssertEqual(layout.collapsedSize.width, 280)
        XCTAssertGreaterThan(layout.expandedSize.height, layout.notchHeight)
    }
}
