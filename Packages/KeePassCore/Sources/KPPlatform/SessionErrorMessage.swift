#if canImport(Darwin)
    import Foundation
    import KPSession

    extension SessionError {
        /// What went wrong, for the person unlocking or saving.
        public var userMessage: String {
            switch self {
            case .invalidKey:
                String(localized: "The master password or key file is wrong.")
            case .invalidKeyFile:
                String(localized: "The key file is damaged: its checksum doesn't match the key it contains.")
            case .unsupported(let feature):
                String(
                    localized:
                        "This database uses \(feature.name), which KeePassIO doesn't support yet. The file itself is fine."
                )
            case .unsupportedFormat(let detail):
                String(
                    localized:
                        "This database format isn't supported (\(detail)). Open it in KeePassXC and change Database Settings → Security → Encryption → Database format to KDBX 4."
                )
            case .corrupted:
                String(localized: "The file is damaged or isn't a KeePass database.")
            case .keyDerivationTooExpensive:
                String(
                    localized: "This database needs more memory to unlock than is available here. Open it in the app."
                )
            case .file(.notFound):
                String(localized: "The file can't be found. It may have been moved or deleted.")
            case .file(.accessDenied):
                String(localized: "The app no longer has permission to open this file. Remove it and add it again.")
            case .file, .other, .changedOnDisk:
                String(localized: "The file couldn't be read.")
            case .locked, .emptyKey, .edit:
                String(localized: "Something went wrong. Try again.")
            }
        }
    }

    extension UnsupportedFeature {
        /// What the database uses, to complete "This database uses …".
        public var name: String {
            switch self {
            case .cipher(let name?):
                String(localized: "the \(name) cipher")
            case .cipher(nil):
                String(localized: "an encryption cipher other than AES-256 and ChaCha20")
            case .keyDerivation:
                String(localized: "a key derivation function other than Argon2 and AES-KDF")
            case .compression:
                String(localized: "a compression method other than gzip")
            case .argon2Version10:
                String(localized: "Argon2 version 1.0 for key derivation")
            case .argon2SecretOrAssociatedData:
                String(localized: "an Argon2 secret key or associated data")
            case .keyDerivationAboveLimits:
                String(localized: "key derivation settings above KeePassIO's safety limits")
            case .keyDerivationMemory(let bytes):
                String(
                    localized:
                        "\(Int64(clamping: bytes).formatted(.byteCount(style: .memory))) of key derivation memory, more than this device could provide"
                )
            }
        }
    }
#endif
