# Release Signing And Upload To TestFlight

- Status: active. [ADR 0059](../../adr/0059-github-actions-makes-the-testflight-build.md) selects the path. The
  workflow made the first TestFlight build on 2026-12-24. No run has made a build with the push entitlement yet.
- Owner of the upload step: [the submission plan](../../plans/app-store-submission-plan.md) item C31.
- Operator items A1, A2, A3 and R3: `research_notes/client-apps/store-compliance-operator-actions.md` in
  `~/build/musicindex-research`.

## Scope

The workflow `.github/workflows/testflight.yml` builds the app with Xcode on a macOS runner of GitHub Actions. It signs
the app for the App Store and uploads it to TestFlight. Notarization does not apply to an iPhone app.

Agents do not ask for, see, type or store an Apple password, an API key or a certificate. The operator puts each
secret in its location. An agent sees only the result of a run.

## Secrets And Values

| Name in GitHub | Type | Value |
| --- | --- | --- |
| `ASC_KEY_P8` | Repository secret | The full text of the file `AuthKey_….p8`, with its first and last line |
| `ASC_KEY_ID` | Repository secret | The key ID, 10 characters |
| `ASC_ISSUER_ID` | Repository secret | The issuer ID, a UUID |
| `APPLE_TEAM_ID` | Repository variable | The team ID, 10 characters. It is not a secret, but no tracked file holds it. |

The key is a Team Key with the role **Admin**. The role table of Apple gives Admin full access to distribution
certificates and cloud-managed certificates. App Manager and Developer need one more permission for them. A key with the
role Admin can change all data of the account in App Store Connect, so keep the file private.

Xcode makes the certificate of the type Apple Distribution and the App Store profile through the key.

## Set Up One Time

The App Store Connect record **Rainbrook** exists from 2026-12-24. It has the explicit App ID `org.musicindex.rainbrook`.
On 2026-12-24, the App ID had no capabilities. The Free Apps Agreement is active (report of the orchestrator session).

### The Team ID

Open the membership page and copy the **Team ID**. Do not write it in a tracked file.

```text
https://developer.apple.com/account#MembershipDetailsCard
```

### The Push Notifications Capability

The Account Holder or an Admin does these steps before the first build with the push entitlement (musicindex ADR 0172).

1. Open the list of identifiers.

   ```text
   https://developer.apple.com/account/resources/identifiers/list
   ```

2. Select the App ID `org.musicindex.rainbrook`. If the page shows **Edit**, click it.
3. Select the checkbox **Push Notifications**.
4. Click **Save**. If a warning dialog appears, click **Confirm**.

Make no push certificate. The push sender uses an APNs key.

Apple says that this change makes each profile of the App ID invalid. Xcode manages the App Store profile, and that
profile does not show in the developer account. The export uses `-allowProvisioningUpdates`, so it can get a new
profile. No run has proved this for push yet. If the export or the signature check fails, give the message to the agent.

### The Tester Group With Only The Operator

A build with the push entitlement goes only to the operator until the steps of musicindex ADR 0172 R-PUSH-8 are done.
Do these steps before the run, because a group with automatic distribution gets each new build.

1. In App Store Connect, click **Apps**, **Rainbrook**, then **TestFlight**.
2. Open each group below **Internal Testing** and **External Testing**. Write down its testers and if it gets builds
   automatically.
3. If a group with other persons gets builds automatically, stop. Tell the agent before you start a run.
4. Click the add button (**+**) next to **Internal Testing**. Type the name `Push test`.
5. Clear the checkbox **Enable automatic distribution**. Click **Create**.
6. Click **Invite Testers**. Select only your account, then click **Add**.

### The API Key

1. Open the API page of App Store Connect.

   ```text
   https://appstoreconnect.apple.com/access/integrations/api
   ```

2. If the page shows **Request Access**, click it. Read the terms, select the checkbox and click **Submit**. Only the
   Account Holder can do this step.
3. Click **Team Keys**. Click **Generate API Key**, or the add button (**+**) if a key exists.
4. In **Name**, type `Rainbrook TestFlight`. In **Access**, select **Admin**. Click **Generate**.
5. Copy the **Issuer ID** above the list and the **Key ID** in the row of the key.
6. Download the key file. Apple gives this file only one time.

### The Values In GitHub

1. Open the secrets page of the repository. The path is **Settings**, **Secrets and variables**, **Actions**.

   ```text
   https://github.com/InTheMorning/rainbrook/settings/secrets/actions
   ```

2. Click **New repository secret**. In **Name**, type `ASC_KEY_P8`. Open the key file in a text editor, copy all of its
   text into **Secret**, and click **Add secret**.
3. Do step 2 again for `ASC_KEY_ID` with the key ID.
4. Do step 2 again for `ASC_ISSUER_ID` with the issuer ID.
5. Click the tab **Variables**, then **New repository variable**. In **Name**, type `APPLE_TEAM_ID`. In **Value**, type
   the team ID. Click **Add variable**.
6. Keep the key file in a password manager, or delete it. Do not put it in a chat or in a repository.

## Upload A Build

1. Push `main` of musicindex-lib, if its pinned commit is not on GitHub. Then push `main` of Rainbrook.
2. Open the workflow page.

   ```text
   https://github.com/InTheMorning/rainbrook/actions/workflows/testflight.yml
   ```

3. Click **Run workflow**. Keep the branch `main`. Click the green button **Run workflow**.
4. Wait for the green check mark. If a step fails, give the run number to the agent.
5. Open App Store Connect, click **Rainbrook**, then **TestFlight**. Apple processes the build before it shows as
   ready.
6. The build shows **Missing Compliance**. Answer the export compliance questions for each build with
   [the encryption runbook](encryption.md). Then the build shows **Ready to Submit**. Add no tester in France while
   France is not in the countries of the app.
7. Read the email messages of Apple. Give each `ITMS` code to the agent.
8. For a push test, open the group **Push test** and click **Add Builds**. Select the build and click **Next**. Type a
   text in **What to Test**, then click **Add**. Do not add the build to a different group.
9. On the iPhone, open the TestFlight app and tap **Rainbrook**. Tap **Install** or **Update**. For a first invitation,
   open the email message, tap **View in TestFlight**, then tap **Accept**.

## The Check That Proves The Signature

The workflow runs `scripts/check-release-signature.py` on the exported IPA before the upload. The script stops the run
if one of these conditions is not true:

- `codesign --verify` accepts the app.
- The first authority is `Apple Distribution`. The second is
  `Apple Worldwide Developer Relations Certification Authority`.
- The entitlement `get-task-allow` is false or absent.
- The entitlement `beta-reports-active` is true. TestFlight needs it.
- `application-identifier` is the team ID, a period and `org.musicindex.rainbrook`.
- The entitlement `aps-environment` is `production` (musicindex ADR 0172).
- The profile has no `ProvisionedDevices` key and no `ProvisionsAllDevices` key.
- The profile permits each entitlement of the app.

The script reads the exported IPA, not the build in App Store Connect. The upload signs the same archive again with the
same options (ADR 0059 item 6). The push test on an iPhone is the check for the push entitlement of the uploaded build.

The last check is the upload. App Store Connect accepts the build, and the build shows in TestFlight with no `ITMS`
error (plan item C31, operator item R3).

## When A Run Fails

| Step | Possible cause | Correction |
| --- | --- | --- |
| Check the secrets and the variable | A name or a value is missing. | Add the value that the message names. |
| Get musicindex-lib, or Build the binding | The pinned commit is not on GitHub. | Push musicindex-lib, then run the workflow again. |
| Make the archive | The app does not compile with the Xcode of the runner, or the runner has no such Xcode version. | An agent reads the log and corrects the code or `DEVELOPER_DIR`. |
| Sign and export the app | The key, its role, an open agreement or the team ID is incorrect. | Examine the agreements in the **Business** section of App Store Connect, the role **Admin** and the four values. |
| Put the entitlements in the archive | The app contains a framework with no signature, or the entitlements file is incorrect. | An agent reads the log and corrects the step. |
| Check the signature, with `aps-environment` | The App ID has no Push Notifications capability, or the export dropped the entitlement. | Do the section "The Push Notifications Capability". If the capability is on, an agent examines the export. |
| Check the signature | The export did not give an App Store signature. | An agent reads the message. Do not upload the build by another path. |
| Upload to App Store Connect, with "Invalid Export Compliance Code" | The plist has `ITSAppUsesNonExemptEncryption` with `YES`, and it has no key value of Apple or an incorrect one. | An agent compares the plists with [the encryption runbook](encryption.md), §The Answers In App Store Connect. |
| Upload to App Store Connect | The app record is missing, or Apple refuses the binary. | Examine the app record. Give the `ITMS` code to the agent. |

## If The Key Is Lost Or Public

Open the API page of App Store Connect, find the key and revoke it. Then make a new key and replace the two secrets
`ASC_KEY_P8` and `ASC_KEY_ID`.

## Sources

- Apple role table, read on 2026-12-24.

  ```text
  https://developer.apple.com/help/account/access/roles/
  ```

- Apple help, read on 2026-12-28: the App ID capabilities and the internal testers. A summary tool read the second page,
  so compare its control names with the screen.

  ```text
  https://developer.apple.com/help/account/identifiers/enable-app-capabilities/
  https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/
  ```

- The entitlement after an unsigned archive, and the ad hoc signature that keeps it. These are reports of other
  projects, not statements of Apple.

  ```text
  https://github.com/BytePioneer-AI/codex-host/pull/2941
  https://github.com/smirea/procrastimate/pull/293
  ```

- App Store Connect help: upload tools, and the API keys.

  ```text
  https://developer.apple.com/help/app-store-connect/reference/upload-tools
  https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api
  ```

- GitHub documentation: secrets and a run by hand.

  ```text
  https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets
  https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow
  ```
