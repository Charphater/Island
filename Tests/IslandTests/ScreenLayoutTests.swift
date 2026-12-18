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
        XCTAssertFalse(layout.contains(globalPoint: CGPoint(x: 830, y: 885), progress: 1))
        for frame in [CGRect(x: 1920, y: 92, width: 1440, height: 900),
                      CGRect(x: -1920, y: -300, width: 1920, height: 1080)] {
            let other = ScreenLayout(frame: frame, topInset: 0, leftArea: nil, rightArea: nil)
            XCTAssertEqual(other.panelFrame.midX, frame.midX)
            XCTAssertEqual(other.panelFrame.maxY, frame.maxY)
            for progress: CGFloat in [0, 0.5, 1] {
                XCTAssertTrue(other.contains(globalPoint: CGPoint(x: frame.midX, y: frame.maxY), progress: progress))
                XCTAssertFalse(other.contains(globalPoint: CGPoint(x: frame.midX - 100, y: frame.maxY - 5), progress: progress))
            }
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
        let local = ScreenLayout(frame: layout.screenFrame, topInset: 32,
                                 leftArea: CGRect(x: 0, y: 950, width: 666, height: 32),
                                 rightArea: CGRect(x: 846, y: 950, width: 666, height: 32))
        XCTAssertEqual(local, layout)
        for progress: CGFloat in [0, 0.2, 0.66, 1] {
            for y in 0...34 {
                XCTAssertTrue(layout.contains(globalPoint: CGPoint(x: 2196, y: 882 - CGFloat(y)), progress: progress))
            }
        }
        XCTAssertTrue(layout.hasNotch)
        XCTAssertEqual(layout.notchWidth, 180)
        XCTAssertEqual(layout.centerX, 2196)
        XCTAssertEqual(layout.panelFrame.maxY, 882)
        XCTAssertEqual(layout.collapsedSize.width, 180)
        for width: CGFloat in [140, 160, 240] {
            var screen = ScreenLayout(frame: layout.screenFrame, topInset: 32,
                leftArea: CGRect(x: 0, y: 950, width: 666, height: 32),
                rightArea: CGRect(x: 846, y: 950, width: 666, height: 32), width: width)
            for active in [false, true] {
                screen.showsActivity = active
                XCTAssertEqual(screen.collapsedSize.width, 180)
                XCTAssertEqual(screen.collapsedSize.height, active ? 56 : 37)
                for step in 0...100 {
                    let progress = CGFloat(step) / 100
                    for side: CGFloat in [-1, 1] {
                        for y: CGFloat in [0, 10, 25, 31.9] {
                            XCTAssertFalse(screen.contains(globalPoint: CGPoint(x: 2196 + side*90.1, y: 882-y), progress: progress))
                            XCTAssertTrue(screen.contains(globalPoint: CGPoint(x: 2196 + side*89.9, y: 882-y), progress: progress))
                        }
                    }
                }
                XCTAssertFalse(screen.contains(globalPoint: CGPoint(x: 2290, y: 848), progress: 0))
                XCTAssertTrue(screen.contains(globalPoint: CGPoint(x: 2330, y: 770), progress: 1))
            }
        }
        XCTAssertGreaterThan(layout.expandedSize.height, layout.notchHeight)
    }
}
