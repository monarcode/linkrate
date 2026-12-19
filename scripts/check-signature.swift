// Checks a file's EdDSA signature against a public key, as Sparkle does
// before it installs an update.
//
//   xcrun swift scripts/check-signature.swift PUBLIC_KEY SIGNATURE FILE
//
// PUBLIC_KEY and SIGNATURE are base64, as SUPublicEDKey and sign_update
// give them. Exits 0 when the signature is good, 1 when it isn't.
import CryptoKit
import Foundation

let arguments = CommandLine.arguments.dropFirst()
guard arguments.count == 3,
	let keyData = Data(base64Encoded: arguments[arguments.startIndex]),
	let signature = Data(base64Encoded: arguments[arguments.startIndex + 1]),
	let file = FileManager.default.contents(atPath: arguments[arguments.startIndex + 2]),
	let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData)
else {
	FileHandle.standardError.write(
		Data("usage: check-signature.swift PUBLIC_KEY SIGNATURE FILE\n".utf8))
	exit(2)
}
exit(key.isValidSignature(signature, for: file) ? 0 : 1)
