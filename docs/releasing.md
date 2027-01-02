# Branches, betas and releases

```text
feature branch ──PR──▶ develop ──PR──▶ main ──tag v1.4.0──▶ App Store
                          │                        │
                          ▼                        ▼
                  TestFlight 1.4.0 (160)   TestFlight 1.4.0 (171)
                  every app change         the build sent to review
```

## Branches

| Branch | Holds | Gets changes from |
|---|---|---|
| `develop` | The next version; always usable by testers | Pull requests from feature branches and Dependabot |
| `main` | What has been released | Release pull requests from `develop`, and hotfixes |
| `hotfix/1.4.1` | An urgent fix to the released version | Started from `main`, deleted after the release |

There are no release branches: with one maintainer, holding back merges to `develop` for a few days does the same job.

## Versions, build numbers and tags

- Versions are `major.minor.patch`. A normal release raises the minor version, a hotfix the patch version. The major version is for changes users have to know about before updating.
- Only releases are tagged: `v1.4.0`, on a commit of `main`. A pushed tag never moves. If a release build is bad, fix it and tag the next patch version.
- A beta takes the minor version after the newest tag: once `v1.3.0` exists, `develop` builds are 1.4.0. App Store Connect refuses new builds of a version that has been released, so betas have to be ahead of it.
- The build number is the commit count. A release counts the commits of `main` and `develop` together, which puts it above the betas of its version. Each upload's version, build and commit are in the summary of its TestFlight workflow run.

## Testing

| Stage | Who | When | Apple review |
|---|---|---|---|
| Pull request | CI: lint, core tests, UI tests, unsigned Release archive | Every pull request | None |
| Internal TestFlight | The owner and up to 100 App Store Connect users | Automatically, every app change on `develop` | None |
| External TestFlight | Up to 10,000 people, by invitation or public link | By hand: a `develop` build that has held up for a few days, about once per release | First build of each version |
| App Store | Everyone | A tagged build | Always |

Changes to only documentation, tests or other workflows don't upload a build, because the app would be the same. TestFlight builds expire after 90 days.

## Schedule

Release when `develop` has something worth shipping, aiming for every two to four weeks. A date without changes is skipped.

1. **Stop merging features** into `develop`; only fixes go in.
2. **Use the last beta for at least three days**, on a real device with a real database: unlock, edit and save, AutoFill, and opening the saved file in KeePassXC.
3. **Release** with the steps below. Turn on phased release for normal versions, so a bad build can be paused before everyone has it.

Hotfixes skip the wait. Data loss, a crash at launch, failure to unlock and security problems qualify; anything else waits for the next release.

## Making a release

1. Update the listing text in `docs/app-store/metadata/` on `develop` if it needs it.
2. Open a pull request from `develop` to `main` titled "Release 1.4.0" and merge it with a merge commit once CI passes.
3. Tag the merge right away and push the tag, which uploads the build:

   ```sh
   git fetch origin
   git tag v1.4.0 origin/main
   git push origin v1.4.0
   ```

4. In App Store Connect, install that build from TestFlight, check it, then submit it for review.
5. Publish the notes: `gh release create v1.4.0 --verify-tag --generate-notes`.

## Making a hotfix

1. Branch `hotfix/1.4.1` from `main`, fix, and open a pull request to `main`.
2. Merge, tag `v1.4.1` and submit, as above.
3. Merge `main` into `develop` through a pull request, so the fix isn't lost in the next release.

## One-time setup

- **App Store Connect:** in TestFlight, create an internal group with automatic distribution on, and add yourself. Without it, builds upload but nobody is offered them.
- **GitHub, Settings > General:** make `develop` the default branch, so new pull requests target it.
- **GitHub, Settings > Rules:** for `develop` and `main`, require a pull request and the check "Lint, test and profile core packages", and block force pushes and deletion. Don't require the macOS checks: they don't run on documentation-only pull requests, which would then wait forever. Restrict updating and deleting `v*` tags.
- **GitHub, Settings > Environments > testflight:** if branches or tags are restricted there, allow `develop` and `v*`.
- **Signing certificate:** save one development certificate for the TestFlight workflow, or every upload creates a new one until Apple's limit stops them ("Your account has reached the maximum number of certificates").
  1. On the Mac, open Keychain Access > login > My Certificates, right-click the "Apple Development" certificate and export it as a `.p12` with a strong password. If there is none, create it in Xcode > Settings > Accounts > Manage Certificates.
  2. Copy it as text with `base64 -i Certificates.p12 | pbcopy`.
  3. In the `testflight` environment, add the copied text as the secret `SIGNING_CERTIFICATE` and the password as `SIGNING_CERTIFICATE_PASSWORD`, then delete the `.p12`.

  The certificate lasts a year. The workflow warns in the last 30 days; repeat these steps with a new one. Revoking it on Apple's site stops uploads until the secret is replaced.

## How other open-source iOS apps do it

Read from each project's public workflows, branches and tags in December 2026.

| Project | Branches | Test builds | Release tags |
|---|---|---|---|
| Element X | `develop` and `main` | Nightly, tagged `nightly/26.12.4.1394` | `release/26.12.3`; release candidate prepared on Tuesdays for the next Monday |
| WordPress | `trunk`, `release/27.6` | Every push to `trunk` goes to internal testers, the day's last build to nightly testers, a chosen one to the public beta weekly | `27.5`, builds `27.5.0.0` |
| DuckDuckGo | `main`, `release/ios/7.252.0` | Alpha on every app change to `main`; betas from the release branch | Weekly code freeze workflow, on Mondays |
| Wikipedia | `main`, release candidate and hotfix branches | Alpha on every merge to `main`; betas started by hand | `alphas/`, `betas/` and `releases/` prefixes |
| Bitwarden | `main`, `release/2026.12-rc63`, hotfix branches | CI build on every push | `v2026.12.0-bwpm`, about monthly |
| Home Assistant | `main` | Builds and uploads every push to `main` | `release/2026.12.0/2026.3418`, with the build number |
| Signal | `main` | Internal and beta builds, tagged | `8.41.0.2075`, betas `8.41.0.2074-beta` |

What KeePassIO takes from them:

- **Automatic internal builds from the integration branch**, which most of them have.
- **Wider testing by choosing an existing build**, as WordPress does, not by building again.
- **A separate `develop`**, like Element X. Most of the others use one main branch plus release branches, which suits teams preparing a release while others keep merging.
- **Plain `v1.4.0` tags.** Tagging every beta is useful when build numbers come from a CI counter; here they come from git.
- **No calendar versions or weekly trains.** They pay off with a steady stream of changes from many people.
