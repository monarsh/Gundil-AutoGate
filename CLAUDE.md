# Claude Work Rules

## Reply style (Simplified Technical English)
Reply language: English.
1. Answer first. Then reason. Then steps.
2. Fit in one screen. Maximum 15 lines.
3. One idea per sentence. Maximum 20 words.
4. Use active voice. Write steps as commands.
5. One word for one meaning. No synonyms.
6. No preamble, idioms or empty sentences.
7. Do not repeat the user's question.

## Versions (semantic versioning)
1. Versions are `MAJOR.MINOR.PATCH`. MAJOR: breaking change. MINOR: new feature. PATCH: fix.
2. The target version is `version:` in `pubspec.yaml`. Raise it to match the largest change since the last production.
3. Every fix and change is published as a tagged pre-release `vX.Y.Z-pre.N`. Do not ask.
4. Publish a production release `vX.Y.Z` only when the owner asks.
5. A production release concludes all pre-releases of `X.Y.Z`.
6. After a production release, raise `version:` in `pubspec.yaml` before the next change.

## After every fix and change
1. Add the change to `releases.md`, under "### vX.Y.Z-pre.N" in "Next production".
   N = number of existing `vX.Y.Z-pre.*` tags + 1.
2. Update `README.md` if the use, setup or structure changes.
3. Update `HANDOVER.md`: "Current status" for a new session, and a change log entry.
4. Commit and push to `main`.
5. Push to `main` starts "Build APK". It publishes the pre-release. Wait for it. Check that it passed.
6. If the build fails, fix it and push again until the pre-release is published.

## Production release (only on the owner's request)
1. In `releases.md`, rename "## Next production: vX.Y.Z (not released)" to "## vX.Y.Z (production, <date>)".
2. Write concluded notes at the top of that section: all fixes and changes of its pre-releases.
3. Update `HANDOVER.md`. Commit and push. (This push makes one more pre-release.)
4. Start "Build APK" with input `production=true` (workflow_dispatch). Check the release is marked Latest.
5. Raise `version:` in `pubspec.yaml` for the next changes. Add a new "Next production" section.

## Runners
1. Public repository: use the GitHub-hosted runner (`runs-on: ubuntu-latest`).
2. Private repository: use a self-hosted runner (`runs-on: self-hosted`).
3. Check: `gh api repos/monarsh/Gundil-AutoGate --jq .visibility`.
4. Do not build release APKs in the Claude session. Send the user the APK from the GitHub release.
5. Local checks are allowed: `flutter analyze`, `flutter test` and the README screenshot test.
