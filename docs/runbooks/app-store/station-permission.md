# Draft: Station Permission (C20, S1)

- Status: draft. The operator sends each request and keeps each answer.
- Owner: [the submission plan](../../plans/app-store-submission-plan.md) §R3, item C20.
- Examined on 2026-12-24: Rainbrook `6cc6fe3`, the live items of Music Index and the three RSS files.

## The App Has No Default Station

The code contains no station and no feed. The list My Stations is empty after an installation (ADR 0054, ADR 0140).

Live > Music and Live > Podcasts show the live items that Music Index knows. An item comes from the public feed of its
publisher. The list changes when a publisher starts or ends a show. Thus the list below is a snapshot. Make it again
immediately before the submission.

## Snapshot Of 2026-12-24

Live > Music shows no item. Live > Podcasts shows three shows:

| Show | Owner in the feed | Public contact in the feed | Stream | State |
| --- | --- | --- | --- | --- |
| Lightning Thrashes | Kolomona Myer, also known as Sir Libre | `kolomona@kolomona.com` | `live.lightningthrashes.com` | Live |
| Homegrown Hits (explicit) | Homegrown Hits, with DuhLaurien and MaryKate Ultra | `show@homegrownhits.xyz` | `stream.bowlafterbowl.com`, `owncast.bowlafterbowl.com` | Starts soon |
| v4vmusic Show | Sir TJ and Sir Libre | None. The email field is empty. | `us1.internet-radio.com/proxy/doerfelstream` | Starts soon |

The feed addresses:

| Show | Feed |
| --- | --- |
| Lightning Thrashes | `https://sirlibre.com/lightning-thrashes-rss.xml` |
| Homegrown Hits | `https://feed.homegrownhits.xyz/feed.xml` |
| v4vmusic Show | `https://cdn.kolomona.com/podcasts/v4vmusic/v4vmusic-rss.xml` |

- Inference: Sir Libre is the same person in two of the feeds. One request to the first address can cover both shows.
- Two streams are on a host with a different name from the show. The request asks the owner to confirm the right to
  that stream.
- The answer covers the show and its stream. It does not prove the rights to each song in the show.

## The Request In English

Subject: `Permission to play <SHOW NAME> in the Rainbrook app`

```text
Hello,

I publish Rainbrook, a free iPhone app that plays internet radio, music feeds and podcasts. The app has no advertisements. Your show <SHOW NAME> appears in its Live tab because your public RSS feed announces a live show.

Apple can ask me for proof that I may play your stream. Do you give permission for these two things?
1. Rainbrook plays the stream and the episodes in your feed, from your own servers.
2. Rainbrook shows the name, the cover and the descriptions in your feed.

Rainbrook does not record your stream. Listeners can send optional gifts to the recipients that your feed names. I take no part of these gifts.

If you agree, please reply: "I have the right to give this permission for <SHOW NAME> and its stream, and I give it." I will show your reply to Apple only if Apple asks. You can end the permission at any time with an email to me.

Thank you,
<NAME>
<CONTACT EMAIL>
```

## The Request In French

Objet : `Autorisation de diffuser <NOM DE L’ÉMISSION> dans l’application Rainbrook`

```text
Bonjour,

Je publie Rainbrook, une application gratuite pour iPhone qui lit des radios sur Internet, des flux de musique et des podcasts. L’application ne contient aucune publicité. Votre émission <NOM DE L’ÉMISSION> apparaît dans son onglet Direct, car votre flux RSS public annonce une émission en direct.

Apple peut me demander de prouver que j’ai le droit de lire votre flux audio. M’autorisez-vous à faire ces deux choses ?
1. Rainbrook lit le flux audio et les épisodes de votre flux RSS, depuis vos propres serveurs.
2. Rainbrook affiche le nom, la pochette et les descriptions qui figurent dans votre flux RSS.

Rainbrook n’enregistre pas votre flux audio. Les auditeurs peuvent envoyer des dons facultatifs aux destinataires que votre flux RSS désigne. Je ne prélève rien sur ces dons.

Si vous êtes d’accord, répondez simplement : « J’ai le droit de donner cette autorisation pour <NOM DE L’ÉMISSION> et son flux audio, et je la donne. » Je ne montrerai votre réponse à Apple que si Apple la demande. Vous pouvez retirer cette autorisation à tout moment en m’écrivant.

Merci,
<NOM>
<ADRESSE E-MAIL>
```

## After An Answer

1. Keep the email and its date outside this public repository.
2. Write the names of the shows that agreed in item 5 of [the review notes](review-notes.md).
3. If an owner refuses, tell the orchestrator. The index must then stop the live item before the submission.
