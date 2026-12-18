import SwiftUI
import Darwin

struct UsageSample {
    let time = ProcessInfo.processInfo.systemUptime
    var ticks = [UInt32]()
    var used: Double?
    var received: UInt64 = 0
    var sent: UInt64 = 0
    init() {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var cpu = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: cpu)/4)
        let cpuResult = withUnsafeMutablePointer(to: &cpu) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        if cpuResult == KERN_SUCCESS { ticks = [cpu.cpu_ticks.0,cpu.cpu_ticks.1,cpu.cpu_ticks.2,cpu.cpu_ticks.3] }
        var vm = vm_statistics64_data_t()
        count = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm)/4)
        let vmResult = withUnsafeMutablePointer(to: &vm) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        if vmResult == KERN_SUCCESS {
            let pages = Double(vm.active_count) + Double(vm.wire_count) + Double(vm.compressor_page_count)
            used = pages * Double(vm_kernel_page_size)/1e9
        }
        var list: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&list) == 0, let list {
            defer { freeifaddrs(list) }
            var cursor: UnsafeMutablePointer<ifaddrs>? = list
            while let row = cursor?.pointee {
                cursor = row.ifa_next
                guard row.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), String(cString:row.ifa_name).hasPrefix("en"),
                      let data = row.ifa_data?.assumingMemoryBound(to: if_data.self).pointee else { continue }
                received += UInt64(data.ifi_ibytes)
                sent += UInt64(data.ifi_obytes)
            }
        }
    }
    func cpu(_ last: UsageSample) -> String {
        let delta = zip(ticks,last.ticks).map { Double($0 &- $1) }
        let total = delta.reduce(0,+)
        guard delta.count == 4, total > 0 else { return "—" }
        return "\(Int(100*(total-delta[2])/total))%"
    }
}
struct SystemStrip: View {
    @State private var previous = UsageSample()
    @State private var current = UsageSample()
    private var thermal: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Normal"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }
    private func rate(_ now: UInt64,_ before: UInt64) -> String {
        let value = Double(now - min(now,before))/max(0.1,current.time-previous.time)
        return ByteCountFormatter.string(fromByteCount: Int64(value), countStyle:.decimal)+"/s"
    }
    var body: some View {
        VStack(spacing: 9) {
            HStack {
                Text("CPU  " + current.cpu(previous))
                Spacer()
                Text("RAM  " + (current.used.map { String(format:"%.1f GB",$0) } ?? "—"))
            }.font(.headline)
            HStack {
                Text("↓ " + rate(current.received,previous.received))
                Spacer()
                Text("↑ " + rate(current.sent,previous.sent))
            }.font(.callout)
            Label("Thermal state · " + thermal, systemImage: "thermometer.medium").foregroundStyle(.secondary)
        }.monospacedDigit().task {
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 2_000_000_000) } catch { break }
                previous = current
                current = UsageSample()
            }
        }
    }
}
