# Willowbrook standalone browser server

See the [project quickstart](../../../README.md). The server defaults to loopback and needs no external game checkout. All runtime code and game catalogs are included; keep the accounts directory outside both the checkout and the web output. The account mode is opt-in. Test only with fresh disposable data, never a real server state directory.

Only one server or setup process can write to each persistent account directory, even with Family Desk disabled. Stop older servers before upgrading. Use separate directories for simultaneous servers on a local filesystem that supports file locking. Leave `.willowbrook-family-desk-lock.sqlite` in place. The operating system releases the lock when the process exits, including after a crash.

Run `node game/network/browser/test-standalone-runtime.mjs` from the project root for the relocated runtime smoke test. The test uses synthetic accounts and disposable local ports. See the [contributor quickstart](../../../CONTRIBUTING.md#quick-start-for-contributors) for the local Godot checks and optional browser regressions.
