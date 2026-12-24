# Draft: App Store Text (C19, C30)

- Status: draft. The operator approves each text, then pastes it into App Store Connect.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md), items C19 and C30.
- Examined on 2026-12-24: Rainbrook `6cc6fe3`. Each function in the text exists in that build.
- The French words come from `docs/glossary.md` of musicindex (`6289a45`), which is a draft.
- The text calls a boost an optional gift. It promises no earnings and no rewards (Guideline 3.1.5(v)).

App Store Connect has two French languages, and each one has its own text here: French, and French (Canada). They differ
in the words for a podcast and a playlist. The screens of the app have the two languages, but the labels that
musicindex-lib gives stay in English until its language task 002. The French text does not say that the app is in French.

The keywords of French (Canada) have the word `podcast`, because the subtitle has the word "balados" (recommended value).

## Fields With One Value

| Field | Value |
| --- | --- |
| Primary category | Music |
| Secondary category | None (optional: News or Entertainment) |
| Support URL | `https://musicindex.org/rainbrook/support` (not published yet) |
| Privacy policy URL | `https://musicindex.org/rainbrook/privacy` (not published yet) |
| Marketing URL | Empty (optional) |
| Price | Free |
| Content rights | The app shows content of other publishers. Answer that you have the rights only after the answers in [the station requests](station-permission.md). This question comes from general knowledge. |
| Copyright | `2026 <PUBLISHER NAME>`. Use the year of the first release. App Store Connect adds the symbol. |

## English

Name (maximum 30 characters):

```text
Rainbrook
```

Subtitle (maximum 30 characters):

```text
Radio, music and podcasts
```

Promotional text (maximum 170 characters):

```text
Play live shows, independent music and podcasts from open feeds. No account, no ads. Send an optional gift to the artists you like.
```

Keywords (maximum 100 bytes):

```text
boost,lightning,bitcoin,sats,value4value,rss,feed,stream,station,indie,artist,album,playlist,live
```

Description (maximum 4000 characters):

```text
Rainbrook plays internet radio, music and podcasts from open RSS feeds. It has no account, no ads and no tracking.

LIVE
• See the music shows and podcasts that are live now or start soon.
• Add your own stations with a stream address.
• Audio continues in the background.

MUSIC AND PODCASTS
• Search the open Music Index for releases, artists, tracks, playlists and podcasts.
• Add releases and podcasts to your Library.
• Follow an artist and see new releases.
• Make your own playlists and a queue.
• Download tracks and episodes to play them with no network.
• Add a private feed with its address. That address stays on your iPhone and never goes to Music Index.

BOOSTS: OPTIONAL GIFTS
A boost is a gift of sats, a small unit of bitcoin, from your own Lightning wallet to the artists and podcasters that a feed names. You see the recipients before you send. Rainbrook takes no part of a boost. A boost unlocks nothing, and each function of the app works without one.

Boosts need a Lightning wallet from another provider that supports Nostr Wallet Connect. Rainbrook is not a wallet and holds no funds. Auto-boost is off until you turn it on, and you can set a daily limit.

OPEN
Rainbrook is free software under the GNU AGPL 3.0 license, with a permission for app stores. The source code is public.

The publishers of the feeds and stations supply the content. Some content can contain adult language.
```

## French

Nom (maximum 30 characters):

```text
Rainbrook
```

Sous-titre (maximum 30 characters):

```text
Radio, musique et podcasts
```

Texte promotionnel (maximum 170 characters):

```text
Écoutez des émissions en direct, de la musique indépendante et des podcasts issus de flux ouverts. Sans compte ni publicité. Les dons aux artistes sont facultatifs.
```

Mots-clés (maximum 100 bytes):

```text
boost,lightning,bitcoin,sats,rss,flux,streaming,station,artiste,album,playlist,direct,épisode
```

Description (maximum 4000 characters):

```text
Rainbrook lit des radios sur Internet, de la musique et des podcasts à partir de flux RSS ouverts. Sans compte, sans publicité et sans pistage.

EN DIRECT
• Voyez les émissions musicales et les podcasts qui sont en direct ou sur le point de commencer.
• Ajoutez vos propres stations à l’aide de l’adresse de leur flux audio.
• La lecture continue en arrière-plan.

MUSIQUE ET PODCASTS
• Cherchez des sorties, des artistes, des pistes, des playlists et des podcasts dans Music Index, un index ouvert.
• Ajoutez des sorties et des podcasts à votre bibliothèque.
• Suivez un artiste et découvrez ses nouvelles sorties.
• Créez vos propres playlists et votre file d’attente.
• Téléchargez des pistes et des épisodes pour les écouter sans réseau.
• Ajoutez un flux privé à l’aide de son adresse. Cette adresse reste sur votre iPhone et n’est jamais envoyée à Music Index.

BOOSTS : DES DONS FACULTATIFS
Un boost est un don de sats, une petite unité de bitcoin, que votre propre portefeuille Lightning envoie aux artistes et aux podcasteurs désignés par un flux. Vous voyez les destinataires avant l’envoi. Rainbrook ne prélève rien sur un boost. Un boost ne débloque rien, et toutes les fonctions de l’application restent accessibles sans boost.

Les boosts nécessitent un portefeuille Lightning d’un autre fournisseur, compatible avec Nostr Wallet Connect. Rainbrook n’est pas un portefeuille et ne détient aucun fonds. Le boost automatique reste désactivé tant que vous ne l’activez pas, et vous pouvez fixer une limite quotidienne.

OUVERT
Rainbrook est un logiciel libre sous licence GNU AGPL 3.0, avec une permission pour les boutiques d’applications. Son code source est public.

Les éditeurs des flux et des stations fournissent le contenu. Certains contenus peuvent comporter un langage pour adultes.
```

## French (Canada)

Nom (maximum 30 characters):

```text
Rainbrook
```

Sous-titre (maximum 30 characters):

```text
Radio, musique et balados
```

Texte promotionnel (maximum 170 characters):

```text
Écoutez des émissions en direct, de la musique indépendante et des balados issus de flux ouverts. Sans compte ni publicité. Les dons aux artistes sont facultatifs.
```

Mots-clés (maximum 100 bytes):

```text
boost,lightning,bitcoin,sats,rss,flux,streaming,station,artiste,album,playlist,direct,podcast
```

Description (maximum 4000 characters):

```text
Rainbrook lit des radios sur Internet, de la musique et des balados à partir de flux RSS ouverts. Sans compte, sans publicité et sans pistage.

EN DIRECT
• Voyez les émissions musicales et les balados qui sont en direct ou sur le point de commencer.
• Ajoutez vos propres stations à l’aide de l’adresse de leur flux audio.
• La lecture continue en arrière-plan.

MUSIQUE ET BALADOS
• Cherchez des sorties, des artistes, des pistes, des listes de lecture et des balados dans Music Index, un index ouvert.
• Ajoutez des sorties et des balados à votre bibliothèque.
• Suivez un artiste et découvrez ses nouvelles sorties.
• Créez vos propres listes de lecture et votre file d’attente.
• Téléchargez des pistes et des épisodes de balado pour les écouter sans réseau.
• Ajoutez un flux privé à l’aide de son adresse. Cette adresse reste sur votre iPhone et n’est jamais envoyée à Music Index.

BOOSTS : DES DONS FACULTATIFS
Un boost est un don de sats, une petite unité de bitcoin, que votre propre portefeuille Lightning envoie aux artistes et aux baladodiffuseurs désignés par un flux. Vous voyez les destinataires avant l’envoi. Rainbrook ne prélève rien sur un boost. Un boost ne débloque rien, et toutes les fonctions de l’application restent accessibles sans boost.

Les boosts nécessitent un portefeuille Lightning d’un autre fournisseur, compatible avec Nostr Wallet Connect. Rainbrook n’est pas un portefeuille et ne détient aucun fonds. Le boost automatique reste désactivé tant que vous ne l’activez pas, et vous pouvez fixer une limite quotidienne.

OUVERT
Rainbrook est un logiciel libre sous licence GNU AGPL 3.0, avec une permission pour les boutiques d’applications. Son code source est public.

Les éditeurs des flux et des stations fournissent le contenu. Certains contenus peuvent comporter un langage pour adultes.
```
