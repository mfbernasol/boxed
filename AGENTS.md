# boxed

One-time, reusable setup for running AI coding agents inside Docker Sandboxes (`sbx`), with agent GUIs like Orca and T3 Code (or any SSH-capable editor) connecting to the sandbox.

Side project on limited free time, so keep it simple and small.

## Goal

Clone this repo to `~/boxed` (next to `~/Dev`, never inside it) on a new Mac or Windows machine, run one setup script, add `dev.sbx` once in each app, done. Agents then run with full autonomy inside an isolated microVM instead of on the host.

## How it works

- Docker Sandboxes runs each agent in its own microVM with a private Docker engine. The project folder is mounted read-write, so changes show up on the host immediately.
- `sbx setup ssh` writes a managed `Host *.sbx` block to `~/.ssh/config`. Every sandbox is then reachable at `<name>.sbx`.
- Orca and T3 Code have no dedicated sbx integration. They treat the sandbox as a normal SSH host:
  - **Orca:** Settings > SSH > Add Target. Host `dev.sbx`, username `_default_user_`, default port, empty identity file. Then pick the sandbox under "Run on" when creating a worktree. Orca installs a relay in the sandbox on first connect. It needs a C++ compiler (`node-pty`), which Docker templates include. Orca only lists agents installed in the sandbox.
  - **T3 Code:** Add an SSH environment with host `dev.sbx`, then add a project on that environment and pick the mounted workspace. The `docker.io/sbx/t3code-kit` kit pre-installs the build toolchain and the `t3` package so the first connection is fast.
  - **Others:** VS Code and Cursor (Remote - SSH), Claude Desktop and ChatGPT also connect via `<name>.sbx`. Zed or JetBrains Gateway should work the same way but are not documented by Docker.
- Credentials are stored on the host with `sbx secret set <provider>`. A proxy adds them to requests, so keys never enter the sandbox.
- SSH does not forward host environment variables into the sandbox.
- Ports: publish with `ports:` in sbxenv.yaml or `sbx ports <name> --publish <host>:<sandbox>`. Services must listen on `0.0.0.0`.
- App folder pickers may open at `/home/agent` instead of the workspace.

## Design decisions

- **One long-lived sandbox (`dev`) mounting the whole `~/Dev` folder.** Apps need one SSH target per sandbox, so one shared sandbox means adding the target once. Tradeoff: less isolation between projects. Fine for side projects.
- **`sbxenv.yaml` uses relative paths** (`workspace: ../Dev`). Relative paths resolve from the file's directory, so the same file works on Mac and Windows.
- **The repo must live outside the code folder** (e.g. `~/boxed`, with code in `~/Dev`). Otherwise the sandbox mounts it and agents could edit their own setup. Docker recommends keeping env files outside mounted directories. `setup-mac.sh` enforces this for custom setups.
- **Custom Mac settings go to `local.sbxenv.yaml`** (absolute paths, gitignored). The shared `sbxenv.yaml` stays untouched.
- **No secrets in the repo.** Keys live in the sbx secret store on each machine.
- **Default agent: Claude, signed in with a Claude subscription** via `/login` inside the sandbox (`sbx exec -it dev claude`). An Anthropic API key is optional. Codex is optional and needs `sbx secret set openai`.

## Files

| File | Status | Purpose |
|---|---|---|
| `sbxenv.yaml` | done | Shared sandbox definition: name `dev`, agent `claude`, workspace `../Dev`, T3 kit, ports 3000 and 5173, 4 CPUs, 8 GB |
| `setup-mac.sh` | done | Interactive. "Full setup with defaults?" or pick each step (sbx install, login, optional Anthropic key (default no), OpenAI key, SSH, T3 Code, Orca, sandbox). Custom sandbox settings (name, code folder, agent, ports, T3 kit) are written to `local.sbxenv.yaml`. Bash 3.2 compatible (macOS default). Reads answers from `/dev/tty`. |
| `setup-windows.ps1` | done, not interactive | Installs sbx (winget), login, SSH, T3 Code (winget), creates sandbox. Orca must be installed manually from GitHub releases (no confirmed winget id). |
| `README.md` | done | Overview, prerequisites, quick start per OS, app connection steps, day-to-day commands, troubleshooting |
| `.gitignore` | done | Ignores `local.sbxenv.yaml` |
| `CLAUDE.md` | done | One-line `@AGENTS.md` import so Claude Code loads this file. Keep all context here, not there. |

## Key commands

```
# install
brew trust docker/tap && brew install docker/tap/sbx      # macOS
winget install Docker.sbx                                 # Windows
curl -fsSL https://get.docker.com | sudo SBX=1 sh         # Linux

sbx login                       # choose "Balanced" network policy
sbx secret set anthropic        # optional; or openai
sbx setup ssh
sbx env plan  <dir|file>        # preview changes
sbx env create <dir|file>       # create without attaching
sbx env run   <dir|file>        # create if needed and attach
sbx env rm    <dir|file>        # remove
sbx exec -it dev bash           # shell into sandbox
sbx ports dev --publish 3000    # forward a port
ssh dev.sbx                     # test SSH
```

App installs: `brew install --cask t3-code`, `brew install --cask stablyai/orca/orca`, `winget install T3Tools.T3Code`.

## sbxenv.yaml notes

- `schemaVersion: "1"` required; `agent` required.
- `workspace` (string or `{path, clone}`), `additionalWorkspaces` (`path`, `target`, `readOnly`), `kits`, `env`, `ports` (`sandbox`, `host`, `protocol`, `hostIP`), `sandboxOptions` (`template`, `cpus`, `memory`, ...), `lifecycle` (`initialize`, `postCreate`, `preRemove`).
- `env` only expands `${{ env.args.NAME }}`, `${{ env.projectDir }}`, `${{ env.fileDir }}`. No `${VAR}`.
- `~` expansion and Windows path syntax inside YAML are not documented, so avoid them in the shared file.
- `~/.sbxenv.yaml` holds user defaults and merges with project files.

## TODO

1. Optional: make `setup-windows.ps1` interactive to match the Mac script.
2. Optional: let scripts offer other apps (VS Code, Cursor) instead of only Orca and T3 Code.
3. Test on a real Mac and Windows machine. Scripts were only tested with stubbed `sbx`/`brew`/`ssh` commands.

## Known caveats

- `sbx`, its kits and T3 Code move fast. Verify flags against the docs before changing scripts. Docker serves Markdown for any docs URL by appending `.md`.
- macOS VS Code can loop on reconnect: set `"remote.SSH.useLocalServer": false`.
- If SSH host key verification fails, delete every block marked `docker sandboxes (managed)` from `~/.ssh/config` and rerun `sbx setup ssh`.

## Style

- Keep explanations concise.
- Never use em dashes in code, comments or docs.
- Push back on scope creep. Default to the simplest version.

## Sources

- https://docs.docker.com/ai/sandboxes/
- https://docs.docker.com/ai/sandboxes/usage/
- https://docs.docker.com/ai/sandboxes/integrations/
- https://docs.docker.com/ai/sandboxes/integrations/orca/
- https://docs.docker.com/ai/sandboxes/integrations/t3-code/
- https://docs.docker.com/ai/sandboxes/configuration/environment-files/
- https://docs.docker.com/reference/cli/sbx/
- https://hub.docker.com/r/sbx/t3code-kit
- https://github.com/pingdotgg/t3code
- https://github.com/stablyai/orca
