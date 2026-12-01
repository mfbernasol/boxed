# boxed

One-time setup for running AI coding agents inside [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`). Agents get full autonomy inside an isolated microVM instead of on your machine. Orca, T3 Code, VS Code, Cursor or any SSH-capable app connects to the sandbox as a normal SSH host.

## What you get

- One long-lived sandbox named `dev`, reachable over SSH at `dev.sbx`.
- Your `~/Dev` folder mounted read-write inside it, so changes show up on your machine immediately.
- Claude Code as the default agent, signed in with your Claude subscription (Codex optional).
- Optional API keys stored on the host by `sbx`. A proxy adds them to requests, so keys never enter the sandbox.
- Ports 3000 and 5173 forwarded to your machine. 4 CPUs, 8 GB memory.

## Prerequisites

- macOS or Windows 10/11.
- A Docker account (for `sbx login`).
- A Claude subscription (Pro or Max), or an Anthropic API key if you prefer. An OpenAI key if you want Codex.
- macOS: Homebrew (the script offers to install it).
- Windows: winget and the OpenSSH client (built in on Windows 10/11).

## Folder layout

Clone this repo **next to** your code folder, never inside it:

```
~/Dev/      your projects (mounted into the sandbox)
~/boxed/    this repo (kept outside the mount so agents can't edit their own setup)
```

`sbxenv.yaml` uses the relative path `../Dev`, so the same file works on Mac and Windows.

## Quick start

### macOS

```
git clone https://github.com/mfbernasol/boxed ~/boxed
bash ~/boxed/setup-mac.sh
```

The script asks whether to run the full setup with defaults. Say no to pick each step or to customize the sandbox (name, code folder, agent, ports, T3 kit). Custom settings go to `local.sbxenv.yaml`, which is gitignored, so the shared `sbxenv.yaml` stays untouched.

When `sbx login` asks for a network policy, pick **Balanced**.

### Windows

```
git clone https://github.com/mfbernasol/boxed $HOME\boxed
powershell -ExecutionPolicy Bypass -File $HOME\boxed\setup-windows.ps1
```

The Windows script is not interactive. It installs `sbx` and T3 Code with winget, signs in to Docker, enables SSH and creates the sandbox. Install Orca manually from [its releases page](https://github.com/stablyai/orca/releases). For Codex, run `sbx secret set openai` afterwards.

## Sign in to Claude

Run this once after setup and sign in with your Claude subscription:

```
sbx exec -it dev claude
/login
```

The login stays in the `dev` sandbox. If you remove and recreate the sandbox, run `/login` again.

To use an API key instead, run `sbx secret set anthropic` on the host. The key stays outside the sandbox. On Mac, answer no to the full setup and say yes to the API key step.

## Connect your apps

Add `dev.sbx` once in each app.

**Orca:** Settings > SSH > Add Target. Host `dev.sbx`, username `_default_user_`, default port, empty identity file. Then pick the sandbox under "Run on" when creating a worktree. Orca installs a relay in the sandbox on first connect and only lists agents installed in the sandbox.

**T3 Code:** Add an SSH environment with host `dev.sbx`, then add a project on that environment and pick the mounted workspace. The T3 Code kit in `sbxenv.yaml` pre-installs the server so the first connection is fast.

**VS Code / Cursor:** Install Remote - SSH, then connect to `dev.sbx`.

App folder pickers may open at `/home/agent`. Navigate to the mounted workspace instead.

## Day-to-day commands

```
sbx exec -it dev bash              # shell into the sandbox
ssh dev.sbx                        # same, over SSH
sbx ports dev --publish 8080       # forward another port
sbx env plan   ~/boxed             # preview changes to the sandbox
sbx env run    ~/boxed             # create if needed and attach
sbx env rm     ~/boxed             # remove the sandbox
sbx secret set anthropic           # store or replace an API key (optional)
```

Services inside the sandbox must listen on `0.0.0.0` to be reachable from your machine. To forward ports permanently, add them under `ports:` in `sbxenv.yaml`.

## Troubleshooting

- **SSH host key verification fails:** delete every block marked `docker sandboxes (managed)` from `~/.ssh/config`, then run `sbx setup ssh` again.
- **VS Code on macOS keeps reconnecting:** set `"remote.SSH.useLocalServer": false`.
- **An env var is missing in the sandbox:** SSH does not forward host environment variables. Set them under `env:` in `sbxenv.yaml`.
- **Port not reachable:** make sure the service listens on `0.0.0.0`, not `localhost`.
- **Orca can't install its relay:** it needs a C++ compiler. Docker's templates include one; custom templates may not.

## Links

- [Docker Sandboxes docs](https://docs.docker.com/ai/sandboxes/)
- [Orca integration](https://docs.docker.com/ai/sandboxes/integrations/orca/)
- [T3 Code integration](https://docs.docker.com/ai/sandboxes/integrations/t3-code/)
- [Environment files](https://docs.docker.com/ai/sandboxes/configuration/environment-files/)
- [sbx CLI reference](https://docs.docker.com/reference/cli/sbx/)
