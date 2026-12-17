import Darwin
import SystemConfiguration

/// The interface the Mac uses to reach the internet, and its address.
public struct PrimaryInterface: Sendable, Equatable {
	/// The interface's BSD name, such as `en0`.
	public var name: String
	/// The name macOS shows for it, such as `Wi-Fi`, when it has one.
	public var displayName: String?
	/// Its IPv4 address on the local network, when it has one.
	public var localAddress: String?

	public init(name: String, displayName: String?, localAddress: String?) {
		self.name = name
		self.displayName = displayName
		self.localAddress = localAddress
	}
}

/// Reads the state of the Mac's network connection.
public enum NetworkInfo {
	/// The interface macOS routes internet traffic through, or `nil` when
	/// the Mac is offline.
	public static func primaryInterface() -> PrimaryInterface? {
		guard
			let store = SCDynamicStoreCreate(
				nil, "Linkrate" as CFString, nil, nil),
			let global = SCDynamicStoreCopyValue(
				store, "State:/Network/Global/IPv4" as CFString
			) as? [String: Any],
			let name = global["PrimaryInterface"] as? String
		else { return nil }
		return PrimaryInterface(
			name: name,
			displayName: displayName(of: name),
			localAddress: ipv4Address(of: name)
		)
	}

	private static func displayName(of name: String) -> String? {
		let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface]
		guard
			let interface = interfaces?.first(where: {
				SCNetworkInterfaceGetBSDName($0) as String? == name
			})
		else { return nil }
		return SCNetworkInterfaceGetLocalizedDisplayName(interface) as String?
	}

	private static func ipv4Address(of name: String) -> String? {
		var first: UnsafeMutablePointer<ifaddrs>?
		guard getifaddrs(&first) == 0 else { return nil }
		defer { freeifaddrs(first) }
		for entry in sequence(first: first, next: { $0?.pointee.ifa_next }) {
			guard let entry, let address = entry.pointee.ifa_addr,
				address.pointee.sa_family == UInt8(AF_INET),
				String(cString: entry.pointee.ifa_name) == name
			else { continue }
			var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
			let result = getnameinfo(
				address, socklen_t(address.pointee.sa_len),
				&host, socklen_t(host.count), nil, 0, NI_NUMERICHOST
			)
			guard result == 0 else { continue }
			return String(
				decoding: host.prefix { $0 != 0 }.map {
					UInt8(bitPattern: $0)
				},
				as: UTF8.self
			)
		}
		return nil
	}
}
