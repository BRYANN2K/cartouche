# Security policy

How to report a vulnerability in Cartouche, which versions get fixes, and the main security risks. Read by reporters, users and contributors.

## Report a vulnerability

- Use GitHub private vulnerability reporting: open the Security tab of the repository and choose "Report a vulnerability".
- Do not open a public issue for a vulnerability.
- Include the version, your macOS version, the steps to reproduce and the impact.
- You will get an answer as soon as the maintainer can read it. Cartouche is a volunteer project and gives no response time guarantee.
- After a fix is released, the advisory is published and you are credited if you wish.

## Supported versions

Only the latest release gets security fixes. Update through Sparkle or Homebrew.

## Threat overview

This is a short summary. Agent control (P11) is specified in `openspec/specs/agent-control/spec.md`; its section below describes the transport as implemented.

### Code injected into Steam

- Cartouche injects a dylib into the Mac Steam client. This code runs with Steam's rights.
- A bug there can crash Steam or expose Steam data.
- Hooks must fail closed: if one cannot be installed, Steam still starts.
- Review of changes under `dylib/`, `lsteamclient/` and `steam-shim/` is strict.

### Downloaded runners and backends

- Wine builds, DXMT and DXVK are downloaded outside the app release.
- Each file is checked against a SHA-256 in a pinned manifest before use. A mismatch deletes the file.
- The Wine loader, `wineserver` and the `ntdll.dll` files of an installed runner are hashed again later. A changed file marks the runner damaged. Other runner files, and DXMT and DXVK once installed, are trusted as installed.
- Cartouche never downloads or hosts D3DMetal or Game Porting Toolkit files.

### Self-signed signing

- Releases are signed with a self-signed certificate, not notarized. Gatekeeper warns on the first launch.
- The stable identity lets macOS keep permissions across updates.
- The certificate private key and the Sparkle EdDSA key live only in CI secrets.
- Sparkle accepts only updates signed with Cartouche's EdDSA key. The NotProton feed is never contacted.
- Verify downloads against the SHA-256 shown in the release or the Homebrew cask.

### MCP server for agents (P11)

The MCP server lets an AI agent read the library and act on it through the same functions the UI uses. The threat is a malicious or confused agent, or a network party reaching the server.

- The default transport is stdio: a `cartouche-mcp` helper binary the client starts (`claude mcp add cartouche -- cartouche-mcp`). The helper speaks MCP over stdio to the client and reaches the app over a Unix socket at `~/Library/Application Support/Cartouche/agent/mcp.sock`. The socket's folder is 0700 and the socket 0600, and the app accepts a peer only when it runs as the same user (`getpeereid`). It also checks that the peer's executable is the bundled helper (`LOCAL_PEERPID` + `proc_pidpath`), but this is not a boundary: any process of the same user can start that helper and drive it, or connect and then exec it. The real boundary is the 0700 folder, the access level and the per-call approvals. An agent never reaches the app's internals directly.
- The optional HTTP transport listens on 127.0.0.1 only, is off by default and needs a bearer token: 32 bytes from the system CSPRNG, kept in the Keychain. Requests without it get HTTP 401. Remote access from another machine is a non-goal.
- A client's name is only a claim. Approvals, their notifications and the action log show it as "an agent claiming to be …", with its transport, per peer.
- Three access levels: Read only (default), Standard and Full. Every tool belongs to a level; a call above the level set in Settings is refused and names the level it needs. A tool without a level is Read only.
- Tools that install, retry an install, delete or run an executable wait for approval in the app. A notification asks "Allow?" and the tool returns only after Allow, Deny or a timeout. The prompt shows the agent's text on one line, without control characters and capped in length; at most 5 approvals wait at once, and further calls are refused.
- Full level plus one approval of `run_in_prefix` runs a Windows program under Wine with the user's rights. The prompt shows the program and every argument. Shells, launchers, script hosts and file copiers (`cmd`, `start`, `winebrowser`, `explorer`, `rundll32`, `wscript`, `xcopy`, `reg` and the like) are refused, and a batch file's arguments may not carry `cmd` syntax. The program must be inside the prefix or Cartouche's folders. Wine's `Z:` drive still maps the whole disk, because games rely on it: an approved program can read and write any file the user can, and so can reach code execution outside Wine, for example by writing a LaunchAgent. Approve only programs you know. `run_winetricks` takes verb names only (`^[a-z0-9_=.]+$`, no `.verb` files), and `registry_set` shows the key and data it writes.
- Every agent action is logged in Settings > Agents with the client name, the time and its arguments, nested ones included. Configuration changes can be undone from the log, and the undo is itself recorded.
- Every reply and every error passes a scrubber that hides token patterns and cuts paths outside the allowed roots to their file name. A test client scans every read tool's answers, and a test covers error replies.
- File arguments are checked for containment before existence, and every refusal returns the same error, so an agent cannot probe which files exist elsewhere.
- Agents reach RetroArch only through Cartouche's relay: the app starts RetroArch with `--mcp-stdio` only, so there is no RetroArch endpoint to reach. Cartouche applies its access levels before relaying, and refuses input tools while a Hardcore session runs.
- Through its read tools, an agent never receives store tokens, passwords, Keychain items, or files outside the app's data folder and folders the user granted. It cannot act on store accounts beyond what the user signed in to. The exception is a program the user approved through `run_in_prefix` at Full level, as described above.

### Other

- Store sign-in uses each store's own web page. Cartouche stores only tokens, in the Keychain.
- Compatibility data and installer metadata come from outside. The app validates the data against a schema and discards invalid files.
- Installer analysis never executes files from the dropped folder.
- FPS data stays on the Mac unless the user turns on sharing.
- Community contributions leave the Mac only after the user confirmed a preview. A shared fix is applied only after its registry and artifact verify against a key shipped with the app; the key inside a downloaded artifact is never trusted, and nothing in a fix's text is executed.
- The official RetroArch download is pinned by size and SHA-256 and must carry libretro's Developer ID. A core build that differs from the recorded one is held until the user asks again.
- A host that answers 429 or 503 is paused, honoring Retry-After with capped backoff.
- The app's one ATS exception is `lobby.libretro.com` over plain HTTP: libretro's netplay lobby serves its room list only over HTTP (HTTPS does not answer). Cartouche fetches the list when the user opens Join; hosting with the lobby is announced by RetroArch itself. The list is untrusted: it is parsed as JSON into rooms the user picks from, each only a nickname, a game, a core and an address RetroArch connects to. Nothing in it is executed or downloaded.

## Out of scope

- Vulnerabilities in Steam, Wine, games or third-party emulator cores. Report them to their projects.
- Anything that needs a modified or malicious game the user chose to run.
