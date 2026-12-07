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

## Git workflow
1. For every fix and change, update `README.md` and `HANDOVER.md` first.
2. Commit the change.
3. Push to the `main` branch.
4. Publish a new release after every change. Do not ask. Self-update needs a new release.
5. Each push to `main` starts the "Build APK" workflow. It publishes release `v1.0.<run number>`.
6. Wait for the workflow. Check that it passed and that the new release is marked Latest.
7. If a fix fails the build, fix it and push again until a release is published.
8. If no push is needed, start the workflow by hand (workflow_dispatch).
9. For every release, add the fixes and changes to "Release notes" in `README.md`.
10. Use the next run number as the version. Check it: last run number + 1.

## Builds
1. Build APKs only on the GitHub-hosted runner (`runs-on: ubuntu-latest`).
2. Do not build release APKs in the Claude session. Send the user the APK from the GitHub release.
3. Local checks are allowed: `flutter analyze`, `flutter test` and the README screenshot test.
