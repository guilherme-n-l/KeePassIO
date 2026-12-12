import Crypto
import Foundation
import KPModel
import KPSession
import Testing

@testable import KPKDBX

/// Databases that other KeePass apps open but this one can't yet are
/// reported by what they use, not as damaged files.
struct UnsupportedFeatureTests {
    let codec = KDBXCodec()
    let key = CompositeKey(password: "correct horse battery staple")

    @Test func argon2Version10IsReportedAsUnsupported() async throws {
        // The Argon2 version entry of the KDF parameters: type UInt32,
        // name "V", value 0x13.
        let version13: [UInt8] = [0x04, 0x01, 0, 0, 0, 0x56, 0x04, 0, 0, 0, 0x13, 0, 0, 0]
        var version10 = version13
        version10[10] = 0x10
        let data = try await patchedHeader(of: try sampleFile()) { header in
            try replace(version13, with: version10, in: &header)
        }
        await #expect(throws: CodecError.unsupported(.argon2Version10)) {
            _ = try await codec.decode(data, key: key, memoryLimit: nil)
        }
    }

    @Test func twofishIsReportedAsUnsupported() async throws {
        let aes: [UInt8] = [
            0x31, 0xC1, 0xF2, 0xE6, 0xBF, 0x71, 0x43, 0x50, 0xBE, 0x58, 0x05, 0x21, 0x6A, 0xFC, 0x5A, 0xFF,
        ]
        let twofish: [UInt8] = [
            0xAD, 0x68, 0xF2, 0x9F, 0x57, 0x6F, 0x4B, 0xB9, 0xA3, 0x6A, 0xD4, 0x7A, 0xF9, 0x65, 0x34, 0x6C,
        ]
        let data = try await patchedHeader(of: try sampleFile()) { header in
            try replace(aes, with: twofish, in: &header)
        }
        await #expect(throws: CodecError.unsupported(.cipher("Twofish"))) {
            _ = try await codec.decode(data, key: key, memoryLimit: nil)
        }
    }

    @Test func settingsAboveTheLimitsAreReportedAsUnsupported() async throws {
        let strict = KDBXCodec(
            limits: .init(
                maxArgon2Memory: 1 << 30,
                maxArgon2Iterations: 1_000,
                maxArgon2Parallelism: 1,
                maxAESKDFRounds: 1_000
            )
        )
        let settings = EncryptionSettings(
            cipher: .chacha20,
            keyDerivation: .argon2id(iterations: 1, memoryBytes: 1 << 20, parallelism: 2)
        )
        let data = try await codec.encode(Database.empty(name: "Wide"), settings: settings, key: key, context: nil)
        let error = await #expect(throws: CodecError.self) {
            _ = try await strict.decode(data, key: key, memoryLimit: nil)
        }
        guard case .unsupported(.keyDerivationAboveLimits)? = error else {
            Issue.record("Expected settings above the limits, got \(String(describing: error))")
            return
        }
    }

    @Test func chaCha20WithArgon2idOpens() async throws {
        let settings = EncryptionSettings(
            cipher: .chacha20,
            keyDerivation: .argon2id(iterations: 2, memoryBytes: 1 << 20, parallelism: 4)
        )
        let data = try await codec.encode(Database.empty(name: "ChaCha"), settings: settings, key: key, context: nil)
        let decoded = try await codec.decode(data, key: key, memoryLimit: nil)
        #expect(decoded.settings == settings)
    }

    // MARK: Helpers

    private func sampleFile() async throws -> Data {
        try await codec.encode(Database.empty(name: "Sample"), settings: fastSettings, key: key, context: nil)
    }

    /// Edits the outer header of a KDBX 4 file and rewrites its SHA-256,
    /// so the reader gets as far as the edited field.
    private func patchedHeader(of file: Data, _ edit: (inout Data) throws -> Void) async throws -> Data {
        var bytes = [UInt8](file)
        // Signatures and version, then fields: id (1), length (4), value.
        var offset = 12
        while true {
            let id = bytes[offset]
            let length =
                Int(bytes[offset + 1]) | Int(bytes[offset + 2]) << 8 | Int(bytes[offset + 3]) << 16
                | Int(bytes[offset + 4]) << 24
            offset += 5 + length
            if id == 0 { break }
        }
        var header = Data(bytes[..<offset])
        try edit(&header)
        #expect(header.count == offset, "Edits must keep the header's length")
        bytes.replaceSubrange(0..<offset, with: header)
        bytes.replaceSubrange(offset..<offset + 32, with: Array(SHA256.hash(data: header)))
        return Data(bytes)
    }

    private func replace(_ old: [UInt8], with new: [UInt8], in data: inout Data) throws {
        let range = try #require(data.firstRange(of: Data(old)))
        data.replaceSubrange(range, with: new)
    }
}
