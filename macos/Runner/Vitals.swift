import Cocoa
import DiskArbitration
import FlutterMacOS
import IOKit
import IOKit.ps

/// Answers the "iris/vitals" channel (lib/macos/mac_vitals.dart) with one
/// reading of every system vital. Sampled on its own queue: reading volumes
/// can take long enough to drop a frame.
final class Vitals {
  private let queue = DispatchQueue(label: "iris.vitals", qos: .utility)
  private let cpu = CpuLoad()
  private let network = NetworkRate()

  func listen(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "iris/vitals", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "sample", let vitals = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      vitals.queue.async {
        let reading = vitals.reading()
        DispatchQueue.main.async { result(reading) }
      }
    }
  }

  private func reading() -> [String: Any] {
    let rate = network.sample()
    return [
      "cpu": cpu.sample(),
      "memory": Memory.usedPercent(),
      "gpu": Gpu.busiestPercent(),
      "rx": rate.rx,
      "tx": rate.tx,
      "battery": Battery.reading(),
      "disks": Disks.all(),
    ]
  }
}

/// Busy share of processor time between two calls.
private final class CpuLoad {
  private var previous: host_cpu_load_info?

  func sample() -> Double {
    var info = host_cpu_load_info()
    let size = MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride
    var count = mach_msg_type_number_t(size)
    let status = withUnsafeMutablePointer(to: &info) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: size) {
        host_statistics64(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
      }
    }
    guard status == KERN_SUCCESS else { return 0 }
    defer { previous = info }
    guard let before = previous else { return 0 }
    let user = Double(info.cpu_ticks.0 &- before.cpu_ticks.0)
    let system = Double(info.cpu_ticks.1 &- before.cpu_ticks.1)
    let idle = Double(info.cpu_ticks.2 &- before.cpu_ticks.2)
    let nice = Double(info.cpu_ticks.3 &- before.cpu_ticks.3)
    let total = user + system + nice + idle
    return total > 0 ? (user + system + nice) / total * 100 : 0
  }
}

private enum Memory {
  /// Active, wired and compressed pages over physical memory, 0–100.
  static func usedPercent() -> Double {
    var stats = vm_statistics64()
    let size = MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride
    var count = mach_msg_type_number_t(size)
    let status = withUnsafeMutablePointer(to: &stats) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: size) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    guard status == KERN_SUCCESS else { return 0 }
    let pages = Double(stats.active_count) + Double(stats.wire_count)
      + Double(stats.compressor_page_count)
    let total = Double(ProcessInfo.processInfo.physicalMemory)
    guard total > 0 else { return 0 }
    return min(max(pages * Double(vm_kernel_page_size) / total, 0), 1) * 100
  }
}

private enum Gpu {
  /// The busiest accelerator's "Device Utilization %"; 0 when none reports.
  static func busiestPercent() -> Double {
    var iterator: io_iterator_t = 0
    let matching = IOServiceMatching("IOAccelerator")
    guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS
    else { return 0 }
    defer { IOObjectRelease(iterator) }
    var busiest = 0.0
    while case let service = IOIteratorNext(iterator), service != 0 {
      defer { IOObjectRelease(service) }
      busiest = max(busiest, utilization(of: service) ?? 0)
    }
    return busiest
  }

  private static func utilization(of service: io_registry_entry_t) -> Double? {
    var unmanaged: Unmanaged<CFMutableDictionary>?
    guard IORegistryEntryCreateCFProperties(service, &unmanaged, kCFAllocatorDefault, 0)
        == KERN_SUCCESS,
      let properties = unmanaged?.takeRetainedValue() as? [String: Any],
      let statistics = properties["PerformanceStatistics"] as? [String: Any],
      let percent = statistics["Device Utilization %"] as? NSNumber
    else { return nil }
    return percent.doubleValue
  }
}

private enum Battery {
  private static let absent: [String: Any] = ["present": false]

  static func reading() -> [String: Any] {
    guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
      let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
    else { return absent }
    for source in sources {
      guard
        let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue()
          as? [String: Any],
        info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
      else { continue }
      let current = info[kIOPSCurrentCapacityKey] as? Int ?? 0
      let maximum = info[kIOPSMaxCapacityKey] as? Int ?? 100
      return [
        "present": true,
        "percent": maximum > 0 ? Double(current) / Double(maximum) * 100 : 0,
        "charging": info[kIOPSIsChargingKey] as? Bool ?? false,
      ]
    }
    return absent
  }
}

private enum Disks {
  private static let keys: [URLResourceKey] = [
    .volumeLocalizedNameKey,
    .volumeAvailableCapacityForImportantUsageKey,
    .volumeTotalCapacityKey,
    .volumeUUIDStringKey,
    .volumeIsRootFileSystemKey,
    .volumeIsBrowsableKey,
  ]
  private static let diskImage = "Disk Image"

  /// Every browsable mounted volume with a size, mounted disk images aside.
  static func all() -> [[String: Any]] {
    let urls = FileManager.default.mountedVolumeURLs(
      includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes])
    let session = DASessionCreate(kCFAllocatorDefault)
    return (urls ?? []).compactMap { volume(at: $0, session: session) }
  }

  private static func volume(at url: URL, session: DASession?) -> [String: Any]? {
    guard let values = try? url.resourceValues(forKeys: Set(keys)),
      values.volumeIsBrowsable == true,
      let total = values.volumeTotalCapacity, total > 0
    else { return nil }
    let isSystem = values.volumeIsRootFileSystem ?? false
    if !isSystem, isDiskImage(url, session: session) { return nil }
    return [
      "id": values.volumeUUIDString ?? url.path,
      "name": values.volumeLocalizedName ?? url.lastPathComponent,
      "free": Int(values.volumeAvailableCapacityForImportantUsage ?? 0),
      "total": total,
      "system": isSystem,
    ]
  }

  private static func isDiskImage(_ url: URL, session: DASession?) -> Bool {
    guard let session,
      let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, url as CFURL),
      let description = DADiskCopyDescription(disk) as? [String: Any]
    else { return false }
    let model = description[kDADiskDescriptionDeviceModelKey as String] as? String
    let transport = description[kDADiskDescriptionDeviceProtocolKey as String] as? String
    return [model, transport].contains {
      $0?.caseInsensitiveCompare(diskImage) == .orderedSame
    }
  }
}

/// Bytes per second over every interface but loopback, between two calls.
private final class NetworkRate {
  private var previous: (rx: UInt64, tx: UInt64, at: Date)?

  func sample() -> (rx: Double, tx: Double) {
    let now = Date()
    let counters = Self.counters()
    defer { previous = (counters.rx, counters.tx, now) }
    guard let before = previous else { return (0, 0) }
    let seconds = now.timeIntervalSince(before.at)
    // A counter that went backwards (an interface reset) reads as no traffic.
    guard seconds > 0, counters.rx >= before.rx, counters.tx >= before.tx else { return (0, 0) }
    return (Double(counters.rx - before.rx) / seconds, Double(counters.tx - before.tx) / seconds)
  }

  private static func counters() -> (rx: UInt64, tx: UInt64) {
    var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
    var length = 0
    guard sysctl(&mib, 6, nil, &length, nil, 0) == 0, length > 0 else { return (0, 0) }
    var buffer = [UInt8](repeating: 0, count: length)
    guard sysctl(&mib, 6, &buffer, &length, nil, 0) == 0 else { return (0, 0) }
    return buffer.withUnsafeBytes { sum(messages: $0, length: length) }
  }

  private static func sum(messages raw: UnsafeRawBufferPointer, length: Int) -> (
    rx: UInt64, tx: UInt64
  ) {
    var rx: UInt64 = 0
    var tx: UInt64 = 0
    var offset = 0
    while offset + MemoryLayout<if_msghdr>.size <= length {
      let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
      guard header.ifm_msglen > 0 else { break }
      if Int32(header.ifm_type) == RTM_IFINFO2,
        offset + MemoryLayout<if_msghdr2>.size <= length
      {
        let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
        if Int32(message.ifm_flags) & IFF_LOOPBACK == 0 {
          rx &+= message.ifm_data.ifi_ibytes
          tx &+= message.ifm_data.ifi_obytes
        }
      }
      offset += Int(header.ifm_msglen)
    }
    return (rx, tx)
  }
}
