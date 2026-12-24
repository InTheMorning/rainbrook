# Draft: Encryption In Rainbrook (C4, D5, L1)

- Status: draft. The operator approves the answers and pastes them into App Store Connect. It is not legal advice.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §B3, item C4 and decision D5.
- Examined on 2026-12-24: Rainbrook `6cc6fe3` with musicindex-lib `2034e2d`. The list comes from `cargo tree` for the
  target `aarch64-apple-ios` and from the symbols of the app binary.
- Do this examination again when the lib pin changes the version of a crate below.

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

Apple does not publish the exact text of these questions. The question words below come from posts of other
developers, so the page can show different words.

| Question | Answer | Reason |
| --- | --- | --- |
| Does the app use encryption? | Yes | `ITSAppUsesNonExemptEncryption` is `YES` in both plists. The app encrypts the wallet messages with its own code. |
| What type of encryption algorithms does the app implement? | Standard encryption algorithms instead of, or in addition to, the encryption in the operating system of Apple | Each algorithm in the table is published. The app contains no secret or new algorithm. |
| Is the app available in France? | Decision D5 | See below. |

Inference: NIP-44 and NIP-04 are not "proprietary" encryption. They are public protocols on published algorithms, and
the US rule about "non-standard cryptography" excludes published protocols. Apple writes "not accepted by
international standard bodies" for its proprietary category. Counsel can confirm this reading in L1.

### Decision D5: France

Apple's table gives this step for a standard algorithm that iOS does not supply: "Upload your French
encryption declaration in App Store Connect." A note limits the step to apps in the French store.

| Option | Good | Bad |
| --- | --- | --- |
| Remove France first, and add it after the declaration (recommended) | The first release does not wait for ANSSI. | People with a French store account cannot get the app at first. |
| File the declaration before the first release | The app is in France from the first day. | The release waits. The French decree gives one month for the declaration, and Apple then examines the document. |

French as a language of the app does not depend on this decision. Canada, Belgium and Switzerland stay available.

The declaration goes to ANSSI, the French agency for computer security. The online form is here:

```text
https://demarche.numerique.gouv.fr/commencer/declaration-relative-a-un-moyen-de-cryptologie
```

The ANSSI site refuses automated reading. This session did not read the form, so its fields are not in this draft. The
text below is for the fields that ask for a description of the product and of its cryptography.

```text
Produit : Rainbrook, application gratuite pour iPhone, distribuée sur l’App Store d’Apple. Version : <VERSION>.

Fonction principale : lecture de stations de radio sur Internet et de flux RSS de musique et de podcasts. La cryptologie n’est pas la fonction principale du produit.

Usage de la cryptologie : l’application chiffre et signe les messages qu’elle échange avec le portefeuille Lightning de l’utilisateur (protocole public Nostr Wallet Connect, NIP-47). Ces messages demandent au portefeuille de payer un don facultatif à un artiste ou à un podcasteur. L’application ne chiffre ni la musique, ni les fichiers de l’utilisateur, ni des conversations.

Algorithmes : échange de clés ECDH sur la courbe secp256k1 (256 bits) ; signature de Schnorr BIP-340 sur secp256k1 (256 bits) ; chiffrement ChaCha20 (clé de 256 bits) avec HMAC-SHA-256 et HKDF-SHA-256 (protocole NIP-44, version 2) ; chiffrement AES-256 en mode CBC (protocole NIP-04, pour les portefeuilles qui ne prennent pas en charge NIP-44).

Gestion des clés : la clé privée provient de la chaîne de connexion créée par le portefeuille de l’utilisateur. L’application la garde dans le trousseau (Keychain) d’iOS, sur l’appareil uniquement. L’éditeur ne reçoit aucune clé.

Autres fonctions : les connexions HTTPS et WSS utilisent le protocole TLS fourni par iOS.

Code source public : https://github.com/InTheMorning/rainbrook et https://github.com/InTheMorning/musicindex-lib
```

After the declaration, open Apps > Rainbrook > App Information > App Encryption Documentation and add the document of
ANSSI. Apple examines it and gives a key value. An agent then puts that value in `ITSEncryptionExportComplianceCode`.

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
