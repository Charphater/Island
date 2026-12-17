import Foundation
@main struct BatteryTests {
    static func main() {
        func drain(_ n: Int) -> Battery { Battery(percent: n, plugged: false, charging: false) }
        let plugged = Battery(percent: 19, plugged: true, charging: false)
        let charging = Battery(percent: 19, plugged: true, charging: true)
        precondition(!drain(80).shouldShow(after: nil))
        precondition(drain(20).shouldShow(after: nil))
        precondition(!drain(19).shouldShow(after: drain(20)))
        precondition(drain(9).shouldShow(after: drain(12)))
        precondition(drain(5).shouldShow(after: drain(6)))
        precondition(plugged.shouldShow(after: drain(19)))
        precondition(charging.shouldShow(after: plugged))
        precondition(!charging.shouldShow(after: charging))
        precondition(drain(19).shouldShow(after: charging))
        print("PASS: battery transitions. Current reading:", Battery.read() as Any)
    }
}
