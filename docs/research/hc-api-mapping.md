# What each herdr.el backend call maps to in hc 0.1.23

Research for [issue 2](https://github.com/DivineDominion/herdr.el/issues/2). It reports facts and options; where the seam sits, where Spaces come from and what milestone 1 holds are decided elsewhere.

## Sources and conventions

Every claim links to a file at a fixed version: herdr.el at commit `47a7136` (bare file names below), herdr-core at tag `v0.1.23` ("core"), the desktop app at tag `v0.1.21` ("app"), and the `herdr` multiplexer at tag `v0.9.5` ("mux"). Quotation marks hold the source's own words.

**Observed** marks something seen in a live check against hc 0.1.23, run in a throwaway session with its own state and config directories. **Inferred** marks a conclusion drawn from sources rather than stated by one. Everything else was read.

Verdicts: **direct** means one hc call, field or event carries the same thing. **Derivable** means a client can build it from what hc offers. **Missing** means hc has no such concept or operation.

## Summary

- hc has terminals and nothing above them. Workspaces, tabs, panes, splits, order and focus are absent from its 36 methods; the hc manual says it "does not arrange windows; use `herdr-app --skill` for that" ([core src/SKILL.md:9](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/SKILL.md#L9)).
- `session.snapshot` splits in two: agents and panes are derivable from the terminal list, workspaces and tabs are not in it.
- The terminal stream differs in kind, not only in framing: raw program output instead of composed frames, several writers at once instead of one, no scroll command, and credit that the client has to return.
- Status is what the program reports. hc does no detection, so an agent without OSC 7501 support is not recognisable as an agent by status.
- hc relays other machines itself, which covers what the SSH probes and tunnels in `herdr-machines.el` do.
- The desktop app's `herdr-app` document is described in prose, but its JSON shape is not documented or promised to other clients. Terminal labels are the documented way to share state and to place a terminal.

## Transport

| herdr.el | What it uses | hc 0.1.23 | Verdict | Note |
| --- | --- | --- | --- | --- |
| [herdr-api.el:326](https://github.com/roman/herdr.el/blob/47a7136/herdr-api.el#L326) | Socket from an option, `HERDR_SOCKET_PATH`, else `herdr/herdr.sock` in the config home | `HC_SOCKET`, else `socket` in `config.toml`, else `<session>.sock` in the runtime or state directory: "The client socket is named `<session>.sock`" ([core docs/security.md:72](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/security.md#L72)), "`HC_SOCKET` overrides the client endpoint. Otherwise the socket setting in config can override it." ([core docs/security.md:75](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/security.md#L75)) | Derivable | Order in [core src/paths.rs:27](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/paths.rs#L27). Inside an hc terminal the variable is `HC_TERMINAL_SOCKET`, beside `HC_TERMINAL_ID` ([core src/api/run.rs:216](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/api/run.rs#L216)). `hc connect` avoids path discovery and the config lookup altogether. |
| [herdr-api.el:348](https://github.com/roman/herdr.el/blob/47a7136/herdr-api.el#L348) | No socket file means the server is stopped | `hc connect` speaks "the same protocol over stdin/stdout" ([core schema/README.md:25](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L25)) | Derivable | The CLI starts a core when needed: "The CLI starts a background core when it needs one." ([core docs/security.md:10](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/security.md#L10)) A raw socket client does not. **Observed**: even `hc server status` started a stopped core on macOS. |
| [herdr-api.el:465](https://github.com/roman/herdr.el/blob/47a7136/herdr-api.el#L465) | `{id, method, params}`, one line | "JSON-RPC 2.0, one message per line." ([core schema/README.md:28](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L28)) | Direct | Adds `"jsonrpc":"2.0"`. **Observed**: `params` may be left out, which the multiplexer rejects ([herdr-api.el:49](https://github.com/roman/herdr.el/blob/47a7136/herdr-api.el#L49)). |
| [herdr-api.el:445](https://github.com/roman/herdr.el/blob/47a7136/herdr-api.el#L445) | One connection per request | A plain connection stays open and answers requests in turn ([core src/server.rs:183](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/server.rs#L183)) | Direct | One connection per request also works. In framed mode "Calls on it run side by side." ([core schema/README.md:62](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L62)) |
| [herdr-api.el:593](https://github.com/roman/herdr.el/blob/47a7136/herdr-api.el#L593) | `error.code` as a word | Numeric `code` plus `data.kind` and `data.hint`: "Errors are JSON-RPC errors with a stable kind and a hint" ([core schema/README.md:36](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L36)) | Direct | The word to match on moves to `data.kind`. |
| [herdr-session.el:473](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L473) | `snapshot.protocol`; no caller outside the tests | `hello` returns `generation`, `version`, `features` and `methods` ([core hc.openrpc.json:309](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L309)) | Direct | The API is a preview whose rule is "The API only grows." ([core schema/README.md:14](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L14)) |

## Calls

| herdr.el | What it uses | hc 0.1.23 | Verdict | Note |
| --- | --- | --- | --- | --- |
| [herdr-session.el:224](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L224), [herdr-session.el:298](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L298) | `session.snapshot` | `terminal.list`, or the snapshot in the `events.subscribe` reply | Derivable for panes and agents, missing for workspaces and tabs | The subscribe reply is a "snapshot (`seq`, matching terminals)" ([core schema/README.md:117](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L117)), so events apply on top of it without a gap. Both lists include connected machines. |
| [herdr-session.el:179](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L179) | `events.subscribe` with a list of event types | `events.subscribe` filtered by terminal, parent, labels or documents ([core hc.openrpc.json:3995](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L3995)) | Direct | There is no filter by event type. See the event mapping. |
| [herdr-term.el:1340](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1340), [herdr-ui.el:460](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L460) | `pane.list` | `terminal.list` ([core hc.openrpc.json:2029](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2029)) | Direct for the list | Both callers then filter by `tab_id`, which hc lacks. |
| [herdr-ui.el:596](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L596) | `pane.get` | `terminal.get` ([core hc.openrpc.json:2081](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2081)) | Direct | Also answers for finished terminals. |
| [herdr-term.el:316](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L316) | `workspace.create {cwd}`, then opens `root_pane` | `terminal.run {cwd, size, labels}` ([core hc.openrpc.json:1776](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L1776)) | Direct for the terminal, missing for the workspace | "With neither argv nor line: that machine's own shell." ([core hc.openrpc.json:1780](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L1780)) Without `cwd` it is the core's directory. Without `size` it starts at "default 200 columns by 120 rows" ([core hc.openrpc.json:1967](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L1967)). |
| [herdr-term.el:350](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L350) | `pane.split {target_pane_id, direction}` | `terminal.run` with the source terminal's `foreground.cwd` | Derivable for the new shell, missing for the split | The multiplexer follows the split pane's directory itself ([mux src/app/api/panes.rs:67](https://github.com/herdrdev/herdr/blob/v0.9.5/src/app/api/panes.rs#L67)); in hc the client passes it. Nobody records direction or adjacency. |
| [herdr-term.el:404](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L404) | `pane.close` | `terminal.kill` ([core hc.openrpc.json:2138](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2138)) | Direct, wider effect | "Children end with their parent unless started with `--outlive-parent`." ([core README.md:130](https://github.com/herdrdev/herdr-core/blob/v0.1.23/README.md#L130)) **Observed**: killing a parent finished its child too, and both stayed under `terminal.list {all: true}`. `terminal.rm` drops the record; core otherwise keeps up to 500 for 24 hours ([core src/terminals.rs:9](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/terminals.rs#L9)). |
| [herdr-ui.el:404](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L404), [herdr-ui.el:708](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L708) | `tab.list` | None | Missing | |
| [herdr-ui.el:622](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L622) | `tab.create {workspace_id, label}` | `terminal.run` makes the shell | Missing for the tab | Labels `herdr.space` and `herdr.tab` place it in the desktop app; see the layout section. |
| [herdr-ui.el:650](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L650) | `tab.close` | One `terminal.kill` per member | Missing as a unit | Membership has to come from outside hc. |
| [herdr-ui.el:674](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L674) | `tab.rename` | None | Missing | A terminal's own `name` is set by `terminal.run`; none of the 36 methods renames it later. |
| [herdr-term.el:704](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L704) | `herdr terminal session observe` or `control`, `--takeover` | `terminal.attach {observe}` on a framed connection ([core hc.openrpc.json:2451](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2451)) | Direct, different semantics | See the terminal stream section. `hc attach` is no substitute for the control bridge: "attach needs a terminal" ([core src/attach.rs:172](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/attach.rs#L172)) unless it only observes. |
| [herdr-term.el:1316](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1316) | `terminal.input` with base64 bytes | DATA frame with raw bytes | Direct | "The viewer sends keys as DATA on the same channel" ([core schema/README.md:72](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L72)) |
| [herdr-term.el:1187](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1187) | `terminal.resize` | RESIZE frame | Direct for writers, missing for observers | "`observe` viewers never type or resize" ([core schema/README.md:74](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L74)) |
| [herdr-term.el:1122](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1122) | `terminal.scroll {direction, lines, source}` | None | Missing, different model | The viewer holds the scrollback. `history` on attach sends "Scrollback lines to show first (main screen only)." ([core hc.openrpc.json:2495](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2495)) |
| [herdr-machines.el:129](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L129) | `herdr machine list --json` | `machine.list` ([core hc.openrpc.json:4174](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L4174)) | Direct | Also carries the live connection state. |
| [herdr-machines.el:189](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L189) | SSH probe: find `herdr`, `status server --json`, `api snapshot` | `machine.list` for state, `terminal.list` for content | Direct | "Your local core keeps the machine connection and combines terminal lists and events." ([core docs/machines.md:113](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/machines.md#L113)) |
| [herdr-machines.el:540](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L540) | `ssh -N -L` tunnel to the remote socket | Addresses such as `box/t3` in the ordinary calls | Direct, tunnel not needed | "Use the full address when sending, reading, waiting, or attaching from here." ([core docs/machines.md:125](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/machines.md#L125)) |
| [herdr-machines.el:532](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L532) | `ssh target herdr --session S terminal session ...` | `terminal.attach {terminal: "box/t3"}` | Direct | The attach result says per path which features hold ([core hc.openrpc.json:4](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L4)). |
| [herdr-notifications.el:93](https://github.com/roman/herdr.el/blob/47a7136/herdr-notifications.el#L93) | `notification.shown` event | None | Missing | Also absent from the multiplexer's subscription list at 0.9.5 ([mux src/api/schema/events.rs:19](https://github.com/herdrdev/herdr/blob/v0.9.5/src/api/schema/events.rs#L19)); herdr.el already treats a refusal as normal. |
| [herdr-review.el:327](https://github.com/roman/herdr.el/blob/47a7136/herdr-review.el#L327) | `herdr-meat-review open` or `close --workspace ID` | None | Missing | The script is a separate project written for the multiplexer and takes a workspace. Its source is not in this repository and was not read. |
| [herdr-spaces.el:334](https://github.com/roman/herdr.el/blob/47a7136/herdr-spaces.el#L334) | Local `git status` | Unchanged locally; `machine.exec {on, cwd, argv}` for other machines ([core hc.openrpc.json:3390](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L3390)) | Direct | hc reports no git facts. It would make the remote case possible, which herdr.el skips today ([herdr-spaces.el:319](https://github.com/roman/herdr.el/blob/47a7136/herdr-spaces.el#L319)). |
| [herdr-session.el:419](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L419) | Codex `session_index.jsonl`, joined by session id | hc exposes no session id | Missing join | Core keeps resume state privately: the field is `#[schemars(skip)]` ([core src/terminals.rs:117](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/terminals.rs#L117)). |

## Terminal stream

These properties shape `herdr-term.el` more than the call names do.

- **Framing.** Attach needs `hello {"framed": true}` and binary frames: "Every frame: `[channel u32 LE][kind u8][len u32 LE][payload]`" ([core schema/README.md:49](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L49)).
- **Raw output, not frames.** After a first paint the core sends "the program's raw output, minus terminal queries the core already answered" ([core schema/README.md:69](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L69)). The multiplexer sends `terminal.frame` objects with `seq`, `full`, `width` and `height` ([mux src/client/terminal_sessions.rs:133](https://github.com/herdrdev/herdr/blob/v0.9.5/src/client/terminal_sessions.rs#L133)). The `seq` gap check and the full or delta split ([herdr-term.el:908](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L908)) therefore have no counterpart. **Observed**: an alternate-screen switch arrived unmodified, which the multiplexer flattens away according to the [herdr.el baseline](https://github.com/roman/herdr.el/blob/47a7136/docs/baseline.md).
- **Flow control.** "a stream starts with 256 KiB of credit. The viewer sends CREDIT for the bytes it has written out." ([core schema/README.md:105](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L105)) A client that never returns credit stops receiving (**inferred** from that sentence). One that falls more than 4 MiB behind gets a repaint instead of the backlog.
- **Many writers.** hc has no controller and no takeover. **Observed**: two attached viewers both typed into one shell and each saw the other's output. The "take control" command and the read-only marker keep a meaning only as this client's own choice of `observe`.
- **Size follows activity.** "The last active viewer sets the size (active: it attached, typed, resized or gained focus)" ([core schema/README.md:73](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L73)). **Observed**: the grid went from 80x24 to 100x30 when the second viewer typed. An Emacs terminal and the desktop app showing the same terminal will resize it in turn.
- **Observers cannot fit their window.** herdr.el resizes an observed pane by reconnecting with a new size ([herdr-term.el:1188](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1188)); hc ignores an observer's size (**observed**). With `resize_notifications: true` the observer is told the real grid before each repaint ([core schema/README.md:86](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L86)).
- **Replies the emulator generates.** They "use AUTOMATIC_INPUT, not DATA" ([core schema/README.md:76](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L76)), otherwise they count as typing and take the size. herdr.el's input path receives keystrokes and device reports through the same function and does not tell them apart ([herdr-term.el:1228](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1228)).
- **Endings are structured.** CLOSE carries "`{"reason":"exited","exit_code":0,"signal":null}`" ([core schema/README.md:112](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L112)), which replaces matching the reason text ([herdr-term.el:784](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L784)). Attaching to an ended terminal fails with kind `finished`, an unknown one with `not_found`.
- **Kept terminals come back.** Loss ends the stream, and a `keep` terminal later announces `restarted`: "Loss closes existing attach streams with its reason; wait for `restarted` and attach again." ([core schema/README.md:153](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L153)) herdr.el has no such state between live and gone.

## Events

hc sends JSON-RPC notifications, "JSON-RPC messages without an id" ([core schema/README.md:119](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L119)), whose `params` hold `seq`, `type`, `terminal` and `data`. herdr.el uses each multiplexer event only as a sign to take a new snapshot ([herdr-session.el:272](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L272)). hc's events carry enough to patch one instead: the schema README says how to apply each type ([core schema/README.md:127](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L127)).

| Multiplexer event in [herdr-session.el:102](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L102) | hc event | Verdict | Note |
| --- | --- | --- | --- |
| `pane.created` | `created` | Direct | Whole record. |
| `pane.exited` | `finished`, or `lost` for a kept terminal | Direct | With `reason`, `exit_code` and `signal`. |
| `pane.closed` | `removed` | Derivable | hc separates the end of the program from the removal of its record. `terminal.list` hides finished terminals unless `all` is set. |
| `pane.updated` | `title`, `status`, `foreground`, `size`, `labels`, `keep`, `restarted` | Direct | One event per kind of fact. |
| `pane.agent_detected` | First `status` event with `reported: true` | Derivable | Only for programs that report. |
| `pane.agent_status_changed` (left out by herdr.el because it is per pane) | `status`, `turn` | Direct | Covers every terminal in one subscription. |
| `pane.focused`, `tab.focused`, `workspace.focused` | None | Missing | hc has no server-side focus. FOCUS frames go from viewer to core only ([core schema/README.md:58](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L58)). |
| `pane.moved`, `tab.*`, `workspace.*` | None | Missing | If Spaces come from the desktop app's document, a `doc` event says it changed: "The event carries no value; call `doc.get` to read it" ([core schema/README.md:210](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L210)). |
| `worktree.created`, `worktree.opened`, `worktree.removed` | None | Missing | hc knows nothing of git. |
| `notification.shown` in [herdr-notifications.el:93](https://github.com/roman/herdr.el/blob/47a7136/herdr-notifications.el#L93) | None | Missing | `status` with `blocked` and `msg`, plus `turn`, can drive notifications about agents, not arbitrary ones. |

Further differences:

- **Falling behind.** hc sends "`missed` with a fresh snapshot" ([core schema/README.md:177](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L177)) and keeps the subscription. The multiplexer answers with `events_lost` and "closes that subscription connection" ([mux socket-api.mdx:800](https://github.com/herdrdev/herdr/blob/v0.9.5/docs/next/website/src/content/docs/socket-api.mdx#L800)).
- **Liveness.** A `heartbeat` arrives every 15 seconds, so a dead stream can be told from a quiet one.
- **The poll.** herdr.el polls every 5 seconds because a directory change raises no multiplexer event ([herdr-session.el:71](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L71)). hc sends `foreground` events with the folder, "read about twice a second" ([core schema/README.md:142](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L142)), and `title` events, so terminal facts need no poll.
- **Machine state still needs one.** No event type covers a machine's connection. The desktop app calls `machine.list` on a timer ([app src/window.rs:847](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/window.rs#L847)).
- **Restart.** "`seq` restarts with each core process; take a fresh snapshot after reconnecting." ([core schema/README.md:178](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L178)) The notification watermark keyed on the socket's inode ([herdr-notifications.el:65](https://github.com/roman/herdr.el/blob/47a7136/herdr-notifications.el#L65)) has nothing to do here.

## Snapshot fields

These are the fields herdr.el reads. The multiplexer types are `AgentInfo` ([mux src/api/schema/agents.rs:187](https://github.com/herdrdev/herdr/blob/v0.9.5/src/api/schema/agents.rs#L187)), `PaneInfo` ([mux src/api/schema/panes.rs:449](https://github.com/herdrdev/herdr/blob/v0.9.5/src/api/schema/panes.rs#L449)), `TabInfo` ([mux src/api/schema/tabs.rs:40](https://github.com/herdrdev/herdr/blob/v0.9.5/src/api/schema/tabs.rs#L40)) and `WorkspaceInfo` ([mux src/api/schema/workspaces.rs:62](https://github.com/herdrdev/herdr/blob/v0.9.5/src/api/schema/workspaces.rs#L62)). The hc record is `Terminal` ([core hc.openrpc.json:1261](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L1261)).

### Panes and agents

| Field | Read at | hc `Terminal` field | Verdict | Note |
| --- | --- | --- | --- | --- |
| `pane_id` | [herdr-session.el:381](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L381) and most panel rows | `address` | Direct | "`t7`: this terminal forever on this core." ([core hc.openrpc.json:1264](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L1264)) Remote ones read `box/t7`, so an address is unique across machines, which a pane id is not ([herdr-machines.el:383](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L383)). Renaming a machine changes the prefix. |
| `terminal_id` (for age) | [herdr-session.el:636](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L636) | `created_ms` | Direct | Replaces decoding time from an opaque identifier. |
| `workspace_id`, `tab_id` | [herdr-session.el:358](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L358) | None | Missing | Labels `herdr.space` and `herdr.tab` hold ids on terminals the desktop app started or adopted. |
| `focused` | [herdr-ui.el:347](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L347), [herdr-session.el:262](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L262) | None | Missing | `herdr-ui` without an argument picks the focused pane, so it needs another rule. |
| `cwd` | [herdr-session.el:268](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L268), [herdr-term.el:617](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L617) | `foreground.cwd`, falling back to `cwd` | Derivable | `cwd` is the launch folder: "JSON keeps `cwd` as the launch folder" ([core src/SKILL.md:71](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/SKILL.md#L71)). **Observed**: after `cd`, only `foreground.cwd` moved. `foreground` can be null just after a start. |
| `agent` | [herdr-agents.el:227](https://github.com/roman/herdr.el/blob/47a7136/herdr-agents.el#L227), [herdr-term.el:1094](https://github.com/roman/herdr.el/blob/47a7136/herdr-term.el#L1094), [herdr-sound.el:243](https://github.com/roman/herdr.el/blob/47a7136/herdr-sound.el#L243) | `status.app`, else `foreground.name` or `argv` | Derivable, values differ | hc does not "recognize agent brands" ([core README.md:154](https://github.com/herdrdev/herdr-core/blob/v0.1.23/README.md#L154)). The app's program table matches the reported name `claude-code` for Claude ([app defaults/programs.json:5](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/programs.json#L5)), where herdr.el's icons use `claude` ([herdr-agents.el:91](https://github.com/roman/herdr.el/blob/47a7136/herdr-agents.el#L91)). |
| `display_agent` | [herdr-agents.el:228](https://github.com/roman/herdr.el/blob/47a7136/herdr-agents.el#L228) | None | Missing | |
| `agent_status` | [herdr-session.el:576](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L576) | `status.state` | Derivable | See the status mapping. |
| `name` | [herdr-session.el:395](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L395) | `name` | Direct | Unique among live terminals and limited to 32 characters. |
| `title` (reported) | [herdr-session.el:396](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L396) | `status.title`, `status.msg` | Direct | Gone when the status is cleared. |
| `terminal_title_stripped` | [herdr-session.el:405](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L405) | `title` | Derivable | hc stores the title as the program set it ([core src/viewers.rs:232](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/viewers.rs#L232)). The multiplexer removes spinners; a client would strip them itself (**inferred**). |
| `agent_session.value` | [herdr-session.el:413](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L413) | None | Missing | |
| `tokens.summary` | [herdr-review.el:305](https://github.com/roman/herdr.el/blob/47a7136/herdr-review.el#L305) | `status.msg` or a label | Derivable | Requires the review script to report through OSC 7501 or `terminal.label`. |
| Which rows are agents (`agents[]`) | [herdr-session.el:375](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L375) | `status` not null, or `reported` | Derivable | The app defines agents as "terminals whose program reports a status (OSC 7501)" ([app defaults/AGENTS.md:160](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L160)). `reported` means "ever", so it stays true at the shell prompt afterwards (**observed**). |

### Workspaces, tabs and machines

| Field | Read at | hc 0.1.23 | Verdict |
| --- | --- | --- | --- |
| Workspace `label` | [herdr-spaces.el:560](https://github.com/roman/herdr.el/blob/47a7136/herdr-spaces.el#L560) | None in core. The app writes `<space> / <tab>` into the `where` label. | Missing in core |
| Workspace `active_tab_id` | [herdr-spaces.el:628](https://github.com/roman/herdr.el/blob/47a7136/herdr-spaces.el#L628) | None. The app keeps its active tab to itself. | Missing |
| Workspace `tab_count`, tab `number` | [herdr-spaces.el:636](https://github.com/roman/herdr.el/blob/47a7136/herdr-spaces.el#L636), [herdr-ui.el:420](https://github.com/roman/herdr.el/blob/47a7136/herdr-ui.el#L420) | None | Missing |
| Workspace and tab `agent_status` rollup | [herdr-session.el:576](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L576) | None. herdr.el has the priority function already ([herdr-session.el:621](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L621)). | Derivable once groups exist |
| Workspace `worktree.repo_key`, `repo_name`, `checkout_path`, `is_linked_worktree` | [herdr-session.el:627](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L627), [herdr-spaces.el:669](https://github.com/roman/herdr.el/blob/47a7136/herdr-spaces.el#L669) | None. git can answer from `foreground.cwd`, through `machine.exec` when remote. | Derivable |
| Machine `id`, `label`, `target`, `session` | [herdr-machines.el:325](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L325), [herdr-machines.el:523](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L523) | `id`, `name`, `target`, `session` in `MachineView` ([core hc.openrpc.json:604](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L604)) | Direct |
| Machine `enabled` | [herdr-machines.el:153](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L153) | None. A machine is added or forgotten; `temporary` is a different flag. | Missing |
| Machine status `online`, `connecting`, `reconnecting`, `attention` | [herdr-machines.el:586](https://github.com/roman/herdr.el/blob/47a7136/herdr-machines.el#L586) | `state`: `connected`, `connecting`, `unreachable`, `needs_login`, `needs_update` | Derivable |

The published schema names four machine states, but core also returns `needs_update` ([core src/remote.rs:232](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/remote.rs#L232)), so a client has to accept values it does not know.

### Status words

| herdr.el | hc | Note |
| --- | --- | --- |
| `working`, `blocked`, `idle` | The same words | hc adds `kind` (permission, question, auth) and `progress`. |
| `done` | Not the same thing | In the multiplexer, "`done` means idle and not yet seen." ([mux socket-api.mdx:422](https://github.com/herdrdev/herdr/blob/v0.9.5/docs/next/website/src/content/docs/socket-api.mdx#L422)) In hc, `done` is whatever the program said. |
| None | `error` | herdr.el ranks a status it does not know as 0 ([herdr-session.el:617](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L617)). The shared label rules show `blocked` and `error` both as "needs you". |
| `unknown` | `null` | A program that never reported, or a terminal back at its shell. |

"Finished and unseen" is documented for all clients in the app's `docs/labels.md`: an agent that is neither blocked nor working is "**done** when `turn > herdr.seen`" ([app docs/labels.md:24](https://github.com/herdrdev/herdr-app/blob/v0.1.21/docs/labels.md#L24)), and a client shows that by writing `herdr.seen=<turn>` once a person has looked. The document names its audience as "Herdr clients (the desktop app, the phone app, a terminal UI)" ([app docs/labels.md:3](https://github.com/herdrdev/herdr-app/blob/v0.1.21/docs/labels.md#L3)). This can replace herdr.el's own unread table ([herdr-session.el:527](https://github.com/roman/herdr.el/blob/47a7136/herdr-session.el#L527)) and would keep it in step with the desktop app. Pins work the same way through `herdr.pinned`. Two rules matter for a new client: without the label "use your own seen rules for that terminal" ([app docs/labels.md:27](https://github.com/herdrdev/herdr-app/blob/v0.1.21/docs/labels.md#L27)), and a terminal the client starts gets `herdr.seen=0`.

One trap: core clears a status once the terminal's own shell is in the foreground again ([core src/foreground.rs:189](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/foreground.rs#L189)). **Observed**: a status printed by the shell itself vanished within half a second and counted as an ended turn. A script that wants to be listed has to report from a running foreground program.

## The desktop app's layout document

### Is it a contract?

No shape is documented or promised. What exists is this:

- Core treats it as a black box. `doc.get` reads "opaque JSON and its version" ([core schema/README.md:183](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L183)) and "Core never interprets their contents." ([core schema/README.md:192](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L192))
- The app's installed guide describes the contents in prose and sends writers elsewhere: "Each machine keeps its spaces, tabs and splits in its core's `herdr-app` document." ([app defaults/AGENTS.md:101](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L101)) and "Use commands to change structure" ([app defaults/AGENTS.md:103](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L103)).
- The guide does show JSON for layout nodes, but for the files under `layouts/`, which describe a window ([app defaults/AGENTS.md:182](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L182)). The document reuses the same Rust `Node` type ([app src/mirror.rs:34](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/mirror.rs#L34)) without saying so.
- `docs/labels.md` tells clients that "Bigger or app-wide state belongs in documents (`doc.get`, `doc.set`)" ([app docs/labels.md:66](https://github.com/herdrdev/herdr-app/blob/v0.1.21/docs/labels.md#L66)). It does not describe the `herdr-app` document.
- The repository's rules promise to "Preserve compatibility with released versions and installed user data." ([app AGENTS.md:11](https://github.com/herdrdev/herdr-app/blob/v0.1.21/AGENTS.md#L11)) That covers the app reading its own older data. The part locked by a compatibility check is the mod API ([app AGENTS.md:16](https://github.com/herdrdev/herdr-app/blob/v0.1.21/AGENTS.md#L16)), not the document. No version field exists inside it.

### Shape as found in the source

This is read from the app's types ([app src/mirror.rs:10](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/mirror.rs#L10), [app src/layout.rs:326](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/layout.rs#L326)) and is not a specification.

```json
{"spaces": [{"id": "s", "name": "", "folder": "/work", "tabs": [{"id": "t", "name": "", "root": {"id": "t", "type": "row", "children": [{"id": "p", "type": "block", "content": {"terminal": "t1"}}]}}]}]}
```

- Every machine has its own document, with ids and terminal addresses local to it ([app src/mirror.rs:96](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/mirror.rs#L96)). Reading a remote one takes `doc.get {name, on}`.
- An empty name is normal. A space is then called after where its first terminal is now, a tab after its position ([app src/model.rs:270](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/model.rs#L270)), so a reader has to rebuild those names.
- Focus, zoom and the active tab are not in it: "Focus, zoom, recent spaces, settled tabs and seen attention stay on this screen." ([app defaults/AGENTS.md:145](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L145))
- Panes may be mods rather than terminals, and nodes may carry sizes, stacks and floating blocks.

### Write conflicts

Core refuses a stale write: "writes only if the version matches, returning the new version. A stale write fails with kind `conflict`" ([core schema/README.md:185](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/README.md#L185)). **Observed** as described. The app writes its whole document each time. When its write loses, it reads the winner, replaces its model with it and says "Layout changed elsewhere" ([app src/window.rs:2413](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/window.rs#L2413)). In the guide's words, "On simultaneous edits the newest accepted document wins (no merging)" ([app defaults/AGENTS.md:104](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L104)). The losing edit is dropped, including the user's own if a third-party write arrives first.

### What the app does with things it does not know

I checked the field cases by compiling the app's own `mirror.rs`, `model.rs` and `layout.rs` from tag `v0.1.21` and passing documents through a read and a write.

| In the document or the core | Result | Basis |
| --- | --- | --- |
| Unknown field on a space or tab | Kept | "Fields this build doesn't read, kept so a newer build's survive this one's write." ([app src/mirror.rs:22](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/mirror.rs#L22)) Confirmed by the round trip and by the app's own test ([app src/mirror.rs:323](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/mirror.rs#L323)). |
| Unknown field at the top level, on a node or in a pane's `content` | Dropped at the app's next write | Round trip. |
| Unknown node `type` or `content` kind | The whole document fails to parse | Round trip. The app then marks the layout unavailable, shows "Layout unavailable" and stops writing until a document event or reconnect ([app src/window.rs:2383](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/window.rs#L2383), [app src/mirror_sync.rs:32](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/mirror_sync.rs#L32)). A bad third-party write takes away the user's spaces until it is repaired. |
| Pane whose terminal exited, was killed or does not exist | Pane removed | [app src/window.rs:3048](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/window.rs#L3048) |
| Live terminal without a `herdr.space` label and not in the document | Not shown | "Terminals without the labels (another app's) stay out of Herdr's screens" ([app defaults/AGENTS.md:157](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L157)) |
| Live terminal labelled `herdr.space`, not in the document | Adopted: gets a pane, and `keep` is switched on | "**A terminal with those labels shows up there**, even one you start yourself" ([app defaults/AGENTS.md:147](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L147)), and "An id Herdr doesn't know becomes a new space or tab" ([app defaults/AGENTS.md:156](https://github.com/herdrdev/herdr-app/blob/v0.1.21/defaults/AGENTS.md#L156)). |

Adoption is work the app does while it runs. Without the app, nothing copies a labelled terminal into the document (**inferred** from the code being in the window, [app src/window.rs:2637](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/window.rs#L2637)). It also means that deleting a labelled terminal's pane from the document, while the terminal lives, makes the app put it back (**inferred** from the same function).

### Other ways to learn about Spaces

These are the options the sources allow, with what each one gives.

1. **Read the `herdr-app` document.** Full structure and order. Undocumented shape, empty names to resolve, and empty for someone who never ran the desktop app.
2. **Read labels.** `herdr.space` and `herdr.tab` are documented for placing a terminal, but hold ids without names. The app also writes a `where` label, `<space> / <tab>` in words, on every terminal it shows and on sub-agents of those. The source says of the ids and this label that "only this follows renames and moves" ([app src/window.rs:2228](https://github.com/herdrdev/herdr-app/blob/v0.1.21/src/window.rs#L2228)). The hc manual documents the reading side: "`ls` shows the `where` label or the current folder" ([core src/SKILL.md:69](https://github.com/herdrdev/herdr-core/blob/v0.1.23/crates/herdr-core/src/SKILL.md#L69)). It is one string for display, so a name containing ` / ` cannot be split reliably (**inferred**).
3. **Derive groups from the folder or repository** of `foreground.cwd`. Independent of the app, and it will not match the app's spaces.
4. **Group by `parent`.** hc records which terminal started which, for agents and their helpers.
5. **Keep a document of its own.** `doc.set` accepts any name, versions it and announces changes. The app ignores it.
6. **Drive the running app.** `herdr-app do space.new`, `pane.split` and others are documented commands ("Run an action in the open window with `herdr-app do`" ([app docs/commands.md:8](https://github.com/herdrdev/herdr-app/blob/v0.1.21/docs/commands.md#L8))). They need an open window and act on the user's screen.

For writing, labels on `terminal.run` and the app's commands are documented. Writing the document is not.

## hc features without a counterpart in herdr.el

| Feature | hc method or field | What it offers |
| --- | --- | --- |
| Send a message to an agent | `terminal.send` ([core hc.openrpc.json:2630](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2630)) | Pastes and submits, waits for a person's unfinished draft, and refuses a blocked program unless forced. |
| Named keys, interrupt | `terminal.keys`, `terminal.interrupt` | Keys encoded for the program's modes; a stop key with an observed outcome. |
| Wait | `terminal.wait` ([core hc.openrpc.json:2766](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2766)) | Until a turn ends, output appears, or children stop working. |
| Read as text | `terminal.read` ([core hc.openrpc.json:2370](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L2370)) | Screen plus history without attaching, also for finished terminals. |
| Templates | `templates.list`, `terminal.run` ("Save a command and a role once, then start an agent by name with a task." ([core docs/templates.md:3](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/templates.md#L3))) | A list for a "start agent" prompt. |
| Parent and child tree | `parent`, `die_with_parent`, `children_of` filter | Which agent started which helper. |
| Turns, status time, kind, progress, sub-records | `turn`, `status_ms`, `status.kind`, `status.progress`, `records` | "Blocked for 5 minutes on a permission", progress, several reports per program. |
| Exit facts and finished terminals | `exit_code`, `signal`, `reason`, `finished_ms`, `terminal.list {all}` | What ended, how and when, with its last screen readable. |
| Keep and resume | `terminal.keep`, `restarted` ("Kept terminals bring their program back." ([core CHANGELOG.md:6](https://github.com/herdrdev/herdr-core/blob/v0.1.23/CHANGELOG.md#L6))) | New in 0.1.23 for programs that announce a resume command. |
| Labels | `terminal.label`, label filters | Shared seen and pinned state, own metadata. |
| Documents | `doc.get`, `doc.set`, `doc` events | Versioned shared storage. |
| Send a file | `terminal.put` ([core hc.openrpc.json:3041](https://github.com/herdrdev/herdr-core/blob/v0.1.23/schema/hc.openrpc.json#L3041)) | A pasted image placed beside the terminal, also on another machine. |
| Remote commands and files | `machine.exec`, `file.read`, `file.write`, `file.edit` | git and file access on any added machine. |
| Manage machines | `machine.add`, `machine.connect`, `machine.rename`, `machine.rm` | herdr.el only lists them. Password logins need `hc machine login` in a terminal. |
| Machine details | `why`, `since_ms`, `version`, `temporary`, `keeps_running_after_logout` | A reason and a time for a lost connection; a warning when programs stop at logout. |
| Viewer facts | FACTS and FOCUS frames, `display` | Colours and cell size of the viewer, focus passed to the program. |
| Server control | `server.status`, `server.stop`, `server.restart` | Restart without ending programs. |
| Self-description | `rpc.discover`, `hello.methods` | Feature checks at run time. |

In the other direction, these herdr.el features have nothing to stand on in core alone: spaces and tabs with their names and order, the tab line and tab commands, walking to a sibling pane, the focused pane, custom notifications, server-side scrolling, and Codex session titles.

## Not settled

- Whether the maintainers would document the `herdr-app` document, or accept other clients writing it. No source says either way.
- Whether `where` is meant for other clients. The app's comment and the hc manual describe it; `docs/labels.md` does not list it.
- Which agents report through OSC 7501 without extra setup, and under which `app` names. Core states that templates "do not install agents or configure their status reporting" ([core docs/templates.md:4](https://github.com/herdrdev/herdr-core/blob/v0.1.23/docs/templates.md#L4)).
- How the review script would report under hc.
- Behaviour across a real machine connection. Remote claims here come from documentation and source, not from a live check.
