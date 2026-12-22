# Process and gates

## Stages

| # | Stage | Ends with |
|---|---|---|
| 1 | Explore | verified findings |
| 2 | Propose | summary in chat, no files yet. **Gate 1** |
| 3 | Write documents | the phase folder. **Gate 2** |
| 4 | Implement | code, built sub-phase by sub-phase |
| 5 | Hand back for servers | say which to restart and why. **Gate 3** |
| 6 | Test | API **and** UI |
| 7 | Document results | results, coverage, scenario page |

- Never cross a gate without an explicit yes. Silence, a system notification or a sub-agent's report is not consent.
- In Stage 4, stop and report after every sub-phase and wait for a go-ahead.
- One phase and one sub-module at a time, including planning. A phase folder is created when its phase starts.
- A planning-only assignment ends at "documents written". Do not offer to implement.

## Autonomous mode

Applies only when the person says so ("work autonomously" or equivalent), and only for the scope they name (default: the current phase). It lifts the gates and the sub-phase stops. Announce each former gate as you pass it.

It does not lift: no branch operations, no commit or push, no database writes beyond the phase's scripts, faithful reporting, and stopping for a real blocker. It does let Claude start and restart the API and web UI itself. A permission to commit needs its own explicit grant, for that scope only.

## Servers and apps

Outside autonomous mode the person starts and restarts the API and the web UI. The person always launches the desktop app. Say which build to start and wait for "it's up". Stop only processes you started.
