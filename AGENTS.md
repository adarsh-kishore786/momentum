# Repository instructions

## Read-only by default — ask before editing

This repository is **read-only** unless the user has explicitly granted permission for the specific change.

Before **any** action that mutates state — editing, creating, deleting, moving, or renaming files; git operations (branch, commit, stage, checkout, push, rebase); or changes to external systems — you must:

1. **Ask the user explicitly** for permission, naming the exact file(s) and change.
2. **Wait for explicit approval**, e.g. "you can edit" / "yes, go ahead", given in response to that request.
3. Only then make **exactly** the approved change. Do not expand scope or make related "helpful" edits.

Do **not** treat any of the following as permission to edit:

- "Tackle", "fix", "investigate", "look into", or "check" phrasing.
- Questions about what could be done ("what else can we automate?").
- Interest or musings ("that would be useful", "I guess", "sounds good").
- Your own suggestions, plans, or drafts.
- Ambiguous one-word replies that were not in response to a direct permission request.

If in doubt, ask. Permission for one file or one change does **not** carry over to other files or later changes.

Read-only work is always allowed without asking: reading files, searching, `git status` / `git log` / `git diff`, web lookups, and explaining or diagnosing.

## Never modify main directly

Never edit, commit to, or push directly to `main`. Always open a new branch from `main` and get changes reviewed/merged via a pull request, even for small fixes or workflow changes. Follow the branch naming convention specified in `CONTRIBUTING.md`.

## Machine resources — avoid RAM spikes

Heavy Flutter/Gradle commands can push RAM to 99% and freeze the laptop.

- Run tests with limited concurrency: `flutter test --concurrency=1` (or `--concurrency=2`), not the default parallel test suites.
- Stop the Gradle daemon after APK builds: `cd android && ./gradlew --stop`.
- Avoid running `flutter analyze`, `flutter test`, and Gradle builds at the same time.
- `android/gradle.properties` sets `org.gradle.jvmargs=-Xmx8G -XX:MaxMetaspaceSize=4G`; prefer lowering it (e.g. `-Xmx2G -XX:MaxMetaspaceSize=1G`) when editing Gradle config.
- After an interrupted command, check `free -h` and `ps -eo pid,%mem,rss,args --sort=-rss | head` for lingering Gradle/Dart/Flutter processes.
- If RAM usage spikes above 80%, kill the offending process immediately (e.g. `kill <PID>` for the runaway Flutter/Dart/Gradle process) instead of waiting for it to finish.
- After killing a process for RAM usage, do a root cause analysis (RCA): identify which command/process caused the spike and why (e.g. runaway recursion, excessive concurrency, Gradle heap), and fix or document the cause before continuing.
