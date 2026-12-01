# boxed

One-time setup for running AI coding agents inside [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`). Agents get full autonomy inside an isolated microVM instead of on your machine. Orca, T3 Code, VS Code, Cursor or any SSH-capable app connects to the sandbox as a normal SSH host.

## What you get

- One long-lived sandbox named `dev`, reachable over SSH at `dev.sbx`.
- Your `~/Dev` folder mounted read-write inside it, so changes show up on your machine immediately.
- The agents you pick (Claude Code, Codex, OpenCode), all in the same sandbox, signed in with your subscriptions where supported.
- Optional API keys stored on the host by `sbx`. A proxy adds them to requests, so keys never enter the sandbox.
- Ports 3000 and 5173 forwarded to your machine. 4 CPUs, 8 GB memory.

## Supported agents

| Agent | Sign-in | Notes |
|---|---|---|
| Claude Code | Claude subscription via `/login` in the sandbox, or `sbx secret set anthropic` | Docker built-in agent |
| Codex (ChatGPT) | ChatGPT subscription via `sbx secret set openai --oauth` on the host, or `sbx secret set openai` | Docker built-in agent |
| OpenCode | Provider API keys: `sbx secret set anthropic`, `openai`, `google`, `openrouter` and others | Docker built-in agent |

Setup asks which agents you use and which one is your **main** agent. The main agent is the sandbox's built-in agent (Docker installs and wires it). The others are added to the same sandbox as Docker's mixin kits (for example `docker.io/sbx/codex-mixin`), with a credential binding so their host-stored sign-ins work. Orca and T3 Code list them all.

Tested on sbx 0.55 with Claude as main and Codex as extra (ChatGPT sign-in works). Other combinations are untested. If an extra agent misbehaves, make it the main agent.

## Prerequisites

- macOS or Windows 10/11.
- A Docker account (for `sbx login`).
- A subscription or API key for each agent you want (see the table).
- macOS: Homebrew (the script offers to install it).
- Windows: winget and the OpenSSH client (built in on Windows 10/11).

## Folder layout

Clone this repo **next to** your code folder, never inside it:

```
~/Dev/      your projects (mounted into the sandbox)
~/boxed/    this repo (kept outside the mount so agents can't edit their own setup)
```

## Quick start

Both scripts ask which agents you use, which is your main agent and how each signs in. Your answers are written to `local.sbxenv.yaml` (gitignored). Rerun the script to change them. `sbxenv.yaml` is only an example for running `sbx` by hand.

When `sbx login` asks for a network policy, pick **Balanced**.

### macOS

```
git clone https://github.com/mfbernasol/boxed ~/boxed
bash ~/boxed/setup-mac.sh
```

After the agent questions, say yes to set up the rest with defaults, or no to pick each step and customize the sandbox (name, code folder, ports).

### Windows

```
git clone https://github.com/mfbernasol/boxed $HOME\boxed
powershell -ExecutionPolicy Bypass -File $HOME\boxed\setup-windows.ps1
```

Uses the defaults (sandbox `dev`, `..\Dev` next to this repo). Installs `sbx` and T3 Code with winget. Install Orca manually from [its releases page](https://github.com/stablyai/orca/releases).

## Sign in to Claude

If you chose the Claude subscription, run this once after setup:

```
sbx exec -it dev claude
/login
```

The login stays in the `dev` sandbox. If you remove and recreate the sandbox, run `/login` again.

## Connect your apps

Add `dev.sbx` once in each app.

**Orca:** Settings > SSH > Add Target. Host `dev.sbx`, username `_default_user_`, default port, empty identity file. Then pick the sandbox under "Run on" when creating a worktree. Orca installs a relay in the sandbox on first connect and only lists agents installed in the sandbox.

**T3 Code:** Add an SSH environment with host `dev.sbx`, then add a project on that environment and pick the mounted workspace. T3 Code installs its server in the sandbox on first connect, so the first connection takes a while.

**VS Code / Cursor:** Install Remote - SSH, then connect to `dev.sbx`.

App folder pickers may open at `/home/agent`. Navigate to the mounted workspace instead.

## Day-to-day commands

```
sbx exec -it dev bash              # shell into the sandbox
ssh dev.sbx                        # same, over SSH
sbx port publish dev 8080:8080     # forward another port
sbx env plan   ~/boxed/local.sbxenv.yaml   # preview changes to the sandbox
sbx env run    ~/boxed/local.sbxenv.yaml   # create if needed and attach
sbx env rm     ~/boxed/local.sbxenv.yaml   # remove the sandbox
sbx secret set <provider>                  # store or replace an API key
```

Services inside the sandbox must listen on `0.0.0.0` to be reachable from your machine. To forward ports permanently, add them under `ports:` in `local.sbxenv.yaml`.

## Troubleshooting

- **SSH host key verification fails:** delete every block marked `docker sandboxes (managed)` from `~/.ssh/config`, then run `sbx setup ssh` again.
- **VS Code on macOS keeps reconnecting:** set `"remote.SSH.useLocalServer": false`.
- **An env var is missing in the sandbox:** SSH does not forward host environment variables. Set them under `env:` in `local.sbxenv.yaml`.
- **Rerunning setup:** if the sandbox already exists, the script keeps it and checks the rest. To change the main agent, run `sbx env rm ~/boxed/local.sbxenv.yaml` first.
- **Port not reachable:** make sure the service listens on `0.0.0.0`, not `localhost`.
- **Orca can't install its relay:** it needs a C++ compiler. Docker's templates include one; custom templates may not.

## Links

- [Docker Sandboxes docs](https://docs.docker.com/ai/sandboxes/)
- [Orca integration](https://docs.docker.com/ai/sandboxes/integrations/orca/)
- [T3 Code integration](https://docs.docker.com/ai/sandboxes/integrations/t3-code/)
- [Environment files](https://docs.docker.com/ai/sandboxes/configuration/environment-files/)
- [sbx CLI reference](https://docs.docker.com/reference/cli/sbx/)
