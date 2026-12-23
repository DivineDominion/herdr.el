# herdr.el

This fork is becoming an Emacs frontend for herdr-core (`hc`) only. The plan is the map at https://github.com/DivineDominion/herdr.el/issues/10. The inherited code targets the `herdr` multiplexer: the map says which files are reused and which only show the intended behaviour.

This file and `docs/agents/` exist only on the fork, `DivineDominion/herdr.el`. Keep them out of anything proposed to `roman/herdr.el`.

## Branches

- `origin` is upstream, `roman/herdr.el`. `fork` is `DivineDominion/herdr.el`, the only remote to push to.
- Work on the hc frontend starts from the fork's `master`. It is not proposed upstream.
- Cut small fixes meant for upstream from `origin/master`, never from the fork's `master`, which carries these files.
- `just check` must pass on every branch. If it cannot find a dependency, set `EMACS_LOAD_PATH` to `-L <dir>` flags that also cover transitive dependencies such as `cond-let`, `llama` and `compat`.

## Testing against a live backend

Never test against the default `hc` session: it holds the user's running terminals. Set `HC_SESSION` to a scratch name, unset `HC_TERMINAL_ID`, and use a separate `emacs -Q` process rather than the user's Emacs server.

## Agent skills

### Issue tracker

GitHub issues on `DivineDominion/herdr.el`, not upstream. See `docs/agents/issue-tracker.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the root. See `docs/agents/domain.md`.
