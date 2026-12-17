import Darwin

/// The byte counters of one network interface, as the system reports them.
///
/// The counters count from when the interface came up, and go back to zero
/// when it goes away and comes back, such as when a USB adapter is
/// replugged.
public struct InterfaceCounters: Sendable, Equatable {
	/// The interface's BSD name, such as `en0`.
	public var name: String
	/// Whether the interface is up and running.
	public var isActive: Bool
	/// Whether the interface is the loopback interface, `lo0`.
	public var isLoopback: Bool
	/// Bytes received since the interface came up.
	public var receivedBytes: UInt64
	/// Bytes sent since the interface came up.
	public var sentBytes: UInt64

	public init(
		name: String,
		isActive: Bool = true,
		isLoopback: Bool = false,
		receivedBytes: UInt64,
		sentBytes: UInt64
	) {
		self.name = name
		self.isActive = isActive
		self.isLoopback = isLoopback
		self.receivedBytes = receivedBytes
		self.sentBytes = sentBytes
	}
}

/// Why the system's interface counters couldn't be read.
public enum CounterReadError: Error, Equatable {
	/// The system couldn't list its interfaces; `errno` says why.
	case interfaceListFailed(errno: Int32)
}

/// Reads the byte counters of every network interface.
public enum InterfaceCounterReader {
	/// Reads the byte counters of every network interface, active or not.
	///
	/// It reads each interface's entry in the interface MIB
	/// (`net.link.generic.ifdata`), as `netstat -ib` does. The routing
	/// socket's `NET_RT_IFLIST2` has 64-bit fields too, but current macOS
	/// fills them with 32-bit values that wrap at 4 GB.
	public static func read() throws(CounterReadError) -> [InterfaceCounters] {
		guard let list = if_nameindex() else {
			throw .interfaceListFailed(errno: errno)
		}
		defer { if_freenameindex(list) }

		var interfaces: [InterfaceCounters] = []
		var entry = list
		while entry.pointee.if_index != 0 {
			// An interface can go away between the list and its read; skip
			// it, as if it had gone a moment earlier.
			if let counters = counters(index: entry.pointee.if_index) {
				interfaces.append(counters)
			}
			entry += 1
		}
		return interfaces
	}

	private static func counters(index: UInt32) -> InterfaceCounters? {
		var mib: [Int32] = [
			CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, Int32(index),
			IFDATA_GENERAL,
		]
		var data = ifmibdata()
		var size = MemoryLayout<ifmibdata>.size
		guard sysctl(&mib, UInt32(mib.count), &data, &size, nil, 0) == 0
		else { return nil }

		let name = withUnsafeBytes(of: data.ifmd_name) { bytes in
			String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
		}
		let flags = Int32(truncatingIfNeeded: data.ifmd_flags)
		let running = IFF_UP | IFF_RUNNING
		return InterfaceCounters(
			name: name,
			isActive: flags & running == running,
			isLoopback: flags & IFF_LOOPBACK != 0,
			receivedBytes: data.ifmd_data.ifi_ibytes,
			sentBytes: data.ifmd_data.ifi_obytes
		)
	}
}
