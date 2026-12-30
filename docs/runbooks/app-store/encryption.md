# Encryption In Rainbrook (C4, D5, L1)

- Status: active. The operator approves the answers and pastes them into App Store Connect. It is not legal advice.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §B3, item C4 and decision D5.
- Examined on 2026-12-24: Rainbrook `6cc6fe3` with musicindex-lib `2034e2d`. The list comes from `cargo tree` for the
  target `aarch64-apple-ios` and from the symbols of the app binary.
- Examined again on 2026-12-26 with the lib pin `f12efea`: the crates and the versions of the table are the same.
- Examined again on 2026-12-27 with the lib pin `96567f7`: the crates and the versions of the table are the same. The lib
  has one new use of SHA-256 that encrypts nothing.
- Examined again on 2026-12-29 with the lib pin `e9d63cf`: `Cargo.toml` and `Cargo.lock` are the same as with the pin
  `f342652`.
- Examined again on 2026-12-30 with the lib pin `22df047`: `Cargo.toml`, `Cargo.lock` and `nwc/` are the same as with the
  pin `e9d63cf`.
- The declaration to ANSSI has the number 36327001. A change of the cryptography is a stop
  (§Stop: A Change Of The Cryptography).

## What The App Encrypts

The app encrypts one type of data itself: the Nostr Wallet Connect messages (NIP-47) between the app and the wallet of
the listener. Each request and each answer is a signed Nostr event with encrypted content.

- The wallet lists its encryption types. If the wallet lists `nip44_v2`, the app uses NIP-44 version 2. If not, it
  uses NIP-04 (`nwc/src/wallet.rs:181-212` in the lib).
- The private key is the secret of the connection string. The Keychain of iOS stores it
  (`Rainbrook/KeychainSecretStore.swift:74`).
- iOS supplies the TLS of each HTTPS and WebSocket connection. The app has no TLS code of its own.

## Algorithms That The App Uses

"Own copy" means that iOS also supplies the algorithm, but the app binary contains its own code for it.

| Algorithm | Use | Key length | Crate and version | Supplied by iOS | Published standard |
| --- | --- | --- | --- | --- | --- |
| ECDH on the curve secp256k1 | Makes the shared message key for NIP-44 and NIP-04 | 256 bits | `secp256k1` 0.30.0, `secp256k1-sys` 0.10.1 | No | SEC 1 and SEC 2 |
| Schnorr signature on secp256k1 | Signs and verifies each Nostr event | 256 bits | The same crates | No | BIP-340 (open specification) |
| ChaCha20 | Encrypts the message in NIP-44 | 256 bits, with a nonce of 96 bits | `chacha20` 0.9.1 | Only as ChaCha20-Poly1305 | RFC 8439 |
| HMAC-SHA-256 | Authenticates the message in NIP-44 | 256 bits | `bitcoin_hashes` 1.2.0 | Yes, own copy | RFC 2104, FIPS 198-1 |
| HKDF-SHA-256 | Makes the NIP-44 keys from the shared key | 256 bits | `nostr` 0.45.10 on `bitcoin_hashes` 1.2.0 | Yes, own copy | RFC 5869 |
| AES-256 in CBC mode | Encrypts the message in NIP-04 | 256 bits, with an IV of 128 bits | `aes` 0.8.4, `cbc` 0.1.2, `block-padding` 0.3.3 | Yes, own copy | FIPS 197, SP 800-38A |
| SHA-256 | Event identifiers and signature tags | None | `bitcoin_hashes` 1.2.0 | Yes, own copy | FIPS 180-4 |
| SHA-256 | The address of a cover copy. This use encrypts nothing. | None | `sha2` 0.10.9 | Yes, own copy | FIPS 180-4 |
| SHA-256 | The digest of a push registration, to find a change. This use encrypts nothing. | None | `sha2` 0.10.9 | Yes, own copy | FIPS 180-4 |

The random numbers come from iOS (`getrandom` calls `CCRandomGenerateBytes`).

The numbers of the standards come from general knowledge. This session did not open each standard.

## Algorithms In The Binary With No Use In The App

The crates also contain this code. Inference: no path of the app calls it.

- AES with keys of 128 and 192 bits (`aes`).
- ECDSA helper functions and the RFC 6979 nonce function (`secp256k1-sys`).
- SHA-1, SHA-512, SHA-512/256, RIPEMD-160 and SipHash-2-4 (`bitcoin_hashes`).

## Source Addresses

| Crate | Source |
| --- | --- |
| `nostr` | `https://github.com/nostrdevkit/nostr` |
| `secp256k1`, `secp256k1-sys` | `https://github.com/rust-bitcoin/rust-secp256k1/` |
| `bitcoin_hashes` | `https://github.com/rust-bitcoin/rust-bitcoin` |
| `chacha20` | `https://github.com/RustCrypto/stream-ciphers` |
| `aes` | `https://github.com/RustCrypto/block-ciphers` |
| `cbc` | `https://github.com/RustCrypto/block-modes` |
| `sha2` | `https://github.com/RustCrypto/hashes` |
| The app | `https://github.com/InTheMorning/rainbrook` |
| The lib | `https://github.com/InTheMorning/musicindex-lib` |

NIP-04, NIP-44 and NIP-47 are public specifications at `https://github.com/nostr-protocol/nips`. No international
standards body published them. They combine the published algorithms of the table above.

## The Answers In App Store Connect

Operator choice, 2026-12-24: the two plists have no `ITSAppUsesNonExemptEncryption` key while Apple examines the
statement of ANSSI. With the value `YES` and no key value of Apple, the upload failed. Without the key, App Store Connect
asks the encryption questions for each build ([Apple documentation][apple-encryption]). On 2026-12-24, the upload from
`2fff811` without the key passed. Build 4.2 showed Missing Compliance. After the operator gave the answers for standard
algorithms and No for France, the state was Ready to Submit.

The operator answers the questions with the table below for each build. While France is not in the countries of the app,
the answer for France is No, and no tester is in France.

[apple-encryption]: https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations

Apple does not publish the exact text of these questions. The question words below come from posts of other
developers, so the page can show different words.

| Question | Answer | Reason |
| --- | --- | --- |
| Does the app use encryption? | Yes | The app encrypts the wallet messages with its own code. |
| What type of encryption algorithms does the app implement? | Standard encryption algorithms instead of, or in addition to, the encryption in the operating system of Apple | Each algorithm in the table is published. The app contains no secret or new algorithm. |
| Is the app available in France? | No, while France is not in the countries of the app | Decision D5 below. |

Inference: NIP-44 and NIP-04 are not "proprietary" encryption. They are public protocols on published algorithms, and
the US rule about "non-standard cryptography" excludes published protocols. Apple writes "not accepted by
international standard bodies" for its proprietary category. Counsel can confirm this reading in L1.

### Decision D5: France

Apple's table gives this step for a standard algorithm that iOS does not supply: "Upload your French
encryption declaration in App Store Connect." A note limits the step to apps in the French store.

Operator choice, 2026-12-24: the first release leaves out France. The operator adds France after the declaration is in
App Store Connect. French as a language of the app does not depend on this decision.

The operator sent the declaration on 2026-12-24. ANSSI, the French agency for computer security, recorded it on the
same day with the number 36327001. ANSSI also gave the statement "Attestation de déclaration" (decree 2007-663,
article 5).

- The statement, the two brochures and the signed form are in `research_notes/client-apps/anssi-declaration/` of
  `~/build/musicindex-research`. They contain the answers and the text of the declaration.
- The record of the declaration is item D5 of `research_notes/client-apps/store-compliance-operator-actions.md` in the
  same repository.
- The declared algorithms are ECDH on secp256k1, Schnorr BIP-340, ChaCha20, HMAC-SHA-256, HKDF-SHA-256, AES-256-CBC and
  SHA-256. The declaration also names the TLS of iOS.

The operator uploaded the statement to App Store Connect on 2026-12-24. The record in Apps > Rainbrook > App
Information > App Encryption Documentation shows Processing, with no key value.

Open steps:

1. Apple examines the statement and gives a key value.
2. An agent adds two keys to `Rainbrook/Info.plist` and `Configuration/xtool-info.plist`:
   `ITSAppUsesNonExemptEncryption` with `YES`, and `ITSEncryptionExportComplianceCode` with the key value.
3. The operator adds France to the countries of the app.

## Stop: A Change Of The Cryptography

The statement of ANSSI applies to a subsequent version only while the cryptography of the app does not change. The
operator signed that they tell ANSSI about each change without delay.

Do this check each time the lib pin moves, and for each change of the app that adds cryptography:

1. Compare `Cargo.lock` and the folder `nwc/` of the old and the new lib commit.
2. Compare the result with the table in §Algorithms That The App Uses.
3. Find each encryption algorithm or key length that the change adds, removes or changes.
4. If you find one, stop. Report it to the orchestrator session before the release. The operator then tells ANSSI.
5. If only the version of a crate changes, correct the table. The declaration also names the crate versions, so report
   the new version too.

No test makes this check, because a list of crates does not show a different key length. No incident exists.

## The Annual US Report (L1)

This part is for counsel. The session read the rule text at Cornell Law School, not the answers page of BIS.

- 15 CFR 740.17(e)(3) asks for a yearly report on some items. For mass-market items it names "encryption components"
  and "executable software". Inference: a usual phone app for the public is not one of these items.
- 15 CFR 742.15(b): public source code for encryption is not subject to the export rules. It asks for a notice only
  for "non-standard cryptography".
- Apple writes that the self-classification report is not necessary when the developer gives encryption documents to
  Apple. Inference: that sentence does not cover an app that leaves France out and gives no document.

Question for counsel: "Rainbrook is a free phone app with public source code. It uses the published algorithms in this
document to encrypt wallet messages. Must its publisher send the yearly report of 15 CFR 740.17(e)(3)?"
