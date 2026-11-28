# Releases

Each release is a GitHub release on `simon-curtis/Datum` named `v<version>`, holding `datum.exe` and `latest.json`, its signed manifest.

## Publishing
Pushing a tag `v<version>`, such as `v0.1.0`, runs `.github/workflows/release.yml` on a Windows runner. It installs the Low compiler release named by `LOW_VERSION`, runs the `release` and `update` tests, and runs `scripts/release.ps1`, then publishes `out/datum.exe` and `out/latest.json` as the tag's release. A version with a pre-release part, such as `0.2.0-rc.1`, is published as a pre-release, which installed copies do not see.

`scripts/release.ps1 -Version <version> -Out <folder>` builds a release anywhere `DATUM_SIGNING_KEY` is set. It writes the version into `src/datum/release.json` for the build and puts the file back afterwards. It builds `datum.exe` and the `datum-release` signer, signs `latest.json` for `v<version>/datum.exe`, and checks the manifest against the release key built into `datum.exe`.

## Keys
`src/datum/release.json` holds the public release key. The secret signing key is the repository secret `DATUM_SIGNING_KEY`, with a copy in the release maintainer's Windows Credential Manager under `datum-release-signing-key`. Every installed copy trusts only manifests signed with that key, so losing it leaves them unable to update. `datum-release keygen`, from `low build -c release -o datum-release.exe --subsystem console ./src/release`, makes a new pair.

## Updates
A build from a checkout carries an empty `version` in `release.json`, so it never updates. A `debug` build, the default of `low build` and `low run`, shows the `dev` badge in its title bar; a `release` build, the default of `low install` and what `scripts/release.ps1` builds, shows none. A released Datum removes the copy an earlier update set aside, then checks `https://github.com/simon-curtis/Datum/releases/latest/download/latest.json` half a minute after its window opens and every six hours after. A newer release with a valid signature downloads into the data folder's `updates`, and the title bar offers Restart to update. The update installs then, or the next time Datum starts: the running program is renamed to `datum.old`, the new one copied into its place, and Datum restarts into it.

`scripts/update-check.ps1` runs that path end to end with throwaway keys. It builds 0.0.1-test.1 and 0.0.1-test.2 against a feed served on `127.0.0.1`, with the data folder in a temporary directory. It checks that test.1 stages test.2, installs it, hands over to it, and that test.2 removes `datum.old`.
