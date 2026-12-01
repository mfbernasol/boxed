#!/usr/bin/env bash
# Interactive one-time setup: Docker Sandboxes + your choice of agents + Orca/T3 Code on macOS.
# Run:  bash ~/boxed/setup-mac.sh
# Written for macOS's built-in bash 3.2.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOCAL_ENV="$SCRIPT_DIR/local.sbxenv.yaml"

# Read answers from the terminal even if the script is piped in.
if (exec </dev/tty) 2>/dev/null; then exec 3</dev/tty; else exec 3<&0; fi

bold() { printf '\n\033[1m%s\033[0m\n' "$1"; }
info() { printf '  %s\n' "$1"; }

# ask "question" y|n  -> returns 0 for yes
ask() {
  local def="${2:-y}" hint ans
  if [ "$def" = y ]; then hint="[Y/n]"; else hint="[y/N]"; fi
  printf '%s %s ' "$1" "$hint" >&2
  read -r -u 3 ans || ans=""
  ans="${ans:-$def}"
  case "$ans" in [Yy]*) return 0 ;; *) return 1 ;; esac
}

# ask_value "question" default  -> prints answer
ask_value() {
  local ans
  printf '%s [%s] ' "$1" "$2" >&2
  read -r -u 3 ans || ans=""
  printf '%s' "${ans:-$2}"
}

yn() { if ask "$1" "$2"; then echo 1; else echo 0; fi; }

# app_installed "glob" cask  -> 0 if the app is in /Applications, ~/Applications or brew
app_installed() {
  local f
  for f in /Applications/$1 "$HOME"/Applications/$1; do [ -e "$f" ] && return 0; done
  brew list --cask "$2" >/dev/null 2>&1
}

SUMMARY=()
done_msg() { SUMMARY+=("done:    $1"); }
skip_msg() { SUMMARY+=("skipped: $1"); }
FAILED=0
fail_msg() { SUMMARY+=("FAILED:  $1"); FAILED=1; }
# try "label" cmd...  -> runs cmd, records done or FAILED
try() { local label="$1"; shift; if "$@"; then done_msg "$label"; else fail_msg "$label"; fi; }

# Credential binding for a service, so the proxy injects host-stored sign-ins
# into extra agents (mixin kits). Domains come from Docker's mixin kits.
binding() {
  case "$1" in
    anthropic) printf '  anthropic:\n    apiKey:\n      domains: [api.anthropic.com, mcp-proxy.anthropic.com, claude.ai, console.anthropic.com]\n    oauth:\n      domains: [platform.claude.com, api.anthropic.com]\n' ;;
    openai)    printf '  openai:\n    apiKey:\n      domains: [api.openai.com, openai.com]\n    oauth:\n      domains: [auth.openai.com, chatgpt.com]\n' ;;
    google)    printf '  google:\n    apiKey:\n      domains: [generativelanguage.googleapis.com, oauth2.googleapis.com, aiplatform.googleapis.com, vertexai.googleapis.com]\n' ;;
    openrouter) printf '  openrouter:\n    apiKey:\n      domains: [openrouter.ai]\n' ;;
  esac
}

# ---------------------------------------------------------------- choose
bold "Docker Sandboxes dev setup (macOS)"

if ! command -v brew >/dev/null 2>&1; then
  info "Homebrew is required but not installed."
  if ask "Install Homebrew now?" y; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
  else
    info "Install Homebrew from https://brew.sh, then rerun."; exit 1
  fi
fi

bold "Agents"
AGENTS=""
ask "Use Claude Code?" y           && AGENTS="$AGENTS claude"
ask "Use Codex (ChatGPT)?" n       && AGENTS="$AGENTS codex"
ask "Use OpenCode?" n              && AGENTS="$AGENTS opencode"
AGENTS="${AGENTS# }"
if [ -z "$AGENTS" ]; then info "Pick at least one agent, then rerun."; exit 1; fi

MAIN="${AGENTS%% *}"
if [ "$AGENTS" != "$MAIN" ]; then
  MAIN=$(ask_value "Main agent, built into the sandbox ($AGENTS)" "$MAIN")
  case " $AGENTS " in *" $MAIN "*) ;; *) info "'$MAIN' isn't one of your picks."; exit 1 ;; esac
fi
EXTRAS=""
for a in $AGENTS; do [ "$a" = "$MAIN" ] || EXTRAS="$EXTRAS $a"; done
EXTRAS="${EXTRAS# }"

has() { case " $AGENTS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

bold "Sign-in"
CLAUDE_KEY=0; CODEX_OAUTH=0; CODEX_KEY=0; OPENCODE_PROVIDER=none
if has claude && ! ask "Claude: sign in with your Claude subscription (/login)? No = API key" y; then
  CLAUDE_KEY=1
fi
if has codex; then
  if ask "Codex: sign in with your ChatGPT subscription? No = API key" y; then CODEX_OAUTH=1; else CODEX_KEY=1; fi
fi
if has opencode; then
  info "OpenCode uses provider API keys stored with sbx."
  OPENCODE_PROVIDER=$(ask_value "OpenCode: store a key for (anthropic, openai, google, openrouter, none)" "none")
fi

if ask "Set up the rest with defaults (sandbox 'dev', ~/Dev, SSH, T3 Code + Orca, installing them only if missing)?" y; then
  DO_SBX=1; DO_LOGIN=1; DO_SSH=1; DO_T3=1; DO_ORCA=1; DO_SANDBOX=1
  SBX_NAME=dev; CODE_DIR="$HOME/Dev"; PORTS="3000 5173"
else
  bold "Pick what to set up"
  DO_SBX=$(yn     "Install / update the sbx CLI?" y)
  DO_LOGIN=$(yn   "Sign in to Docker (sbx login)?" y)
  DO_SSH=$(yn     "Enable SSH access to sandboxes (needed for Orca/T3)?" y)
  DO_T3=$(yn      "Use T3 Code? (installed only if missing)" y)
  DO_ORCA=$(yn    "Use Orca? (installed only if missing)" y)
  DO_SANDBOX=$(yn "Create the sandbox?" y)
  bold "Sandbox settings"
  SBX_NAME=$(ask_value "Sandbox name (SSH host becomes <name>.sbx)" "dev")
  CODE_DIR=$(ask_value "Code folder to mount" "$HOME/Dev")
  CODE_DIR="${CODE_DIR/#\~/$HOME}"
  PORTS=$(ask_value "Ports to forward to your Mac (space separated, blank for none)" "3000 5173")
fi

# ------------------------------------------------- write local.sbxenv.yaml
mkdir -p "$CODE_DIR"
CODE_DIR="$(cd "$CODE_DIR" && pwd)"
case "$SCRIPT_DIR/" in
  "$CODE_DIR"/*)
    info "This folder ($SCRIPT_DIR) is inside $CODE_DIR."
    info "Move this repo outside your code folder so agents can't edit it, then rerun."
    exit 1 ;;
esac

{
  echo "# Generated by setup-mac.sh from your answers. Rerun the script to change it."
  echo 'schemaVersion: "1"'
  echo "name: $SBX_NAME"
  echo "agent: $MAIN"
  echo "workspace: \"$CODE_DIR\""
  if [ -n "$EXTRAS" ]; then
    echo "kits:"
    for a in $EXTRAS; do echo "  - docker.io/sbx/$a-mixin:latest"; done
    SERVICES=""
    for a in $EXTRAS; do
      case "$a" in
        claude)   SERVICES="$SERVICES anthropic" ;;
        codex)    SERVICES="$SERVICES openai" ;;
        opencode) SERVICES="$SERVICES $OPENCODE_PROVIDER" ;;
      esac
    done
    if [ -n "$(for svc in $SERVICES; do binding "$svc"; done)" ]; then
      echo "bindings:"
      for svc in $(printf '%s\n' $SERVICES | sort -u); do binding "$svc"; done
    fi
  fi
  if [ -n "${PORTS// /}" ]; then
    echo "ports:"
    for p in $PORTS; do
      echo "  - sandbox: $p"
      echo "    host: $p"
    done
  fi
  echo "sandboxOptions:"
  echo "  cpus: 4"
  echo "  memory: 8g"
} > "$LOCAL_ENV"
info "Wrote $LOCAL_ENV (main agent: $MAIN)"

# ---------------------------------------------------------------- run
if [ "$DO_SBX" = 1 ]; then
  bold "Installing sbx"
  if command -v sbx >/dev/null 2>&1; then
    brew upgrade docker/tap/sbx || true
  else
    brew trust docker/tap
    brew install docker/tap/sbx
  fi
  done_msg "sbx CLI"
else skip_msg "sbx CLI"; fi

DO_SECRETS=1
if ! command -v sbx >/dev/null 2>&1; then
  info "sbx isn't installed, so the remaining sbx steps can't run."
  DO_LOGIN=0; DO_SECRETS=0; DO_SSH=0; DO_SANDBOX=0
fi

if [ "$DO_LOGIN" = 1 ]; then
  bold "Signing in to Docker (pick 'Balanced' network policy if asked)"
  try "Docker sign-in" sbx login
else skip_msg "Docker sign-in"; fi

# has_secret service  -> 0 if sbx already stores a global secret for it (skips a repeat ChatGPT sign-in)
has_secret() { sbx secret ls --global 2>/dev/null | awk '{print $3}' | grep -qx "$1"; }

if [ "$DO_SECRETS" = 1 ]; then
  if has codex && has_secret openai; then
    CODEX_OAUTH=0; CODEX_KEY=0; skip_msg "OpenAI sign-in (already stored in sbx)"
  fi
  if [ "$CLAUDE_KEY" = 1 ]; then
    bold "Anthropic API key"
    try "Anthropic key" sbx secret set anthropic
  fi
  if [ "$CODEX_OAUTH" = 1 ]; then
    bold "ChatGPT sign-in for Codex (opens your browser)"
    try "ChatGPT sign-in" sbx secret set openai --oauth
  fi
  if [ "$CODEX_KEY" = 1 ]; then
    bold "OpenAI API key"
    try "OpenAI key" sbx secret set openai
  fi
  case "$OPENCODE_PROVIDER" in
    none|"") ;;
    *) bold "API key for OpenCode ($OPENCODE_PROVIDER)"
       try "$OPENCODE_PROVIDER key" sbx secret set "$OPENCODE_PROVIDER" ;;
  esac
fi

if [ "$DO_SSH" = 1 ]; then
  bold "Enabling SSH (<name>.sbx hosts)"
  try "SSH access" sbx setup ssh
else skip_msg "SSH access"; fi

if [ "$DO_T3" = 1 ] && app_installed 'T3*Code*.app' t3-code; then
  skip_msg "T3 Code app (already installed)"
elif [ "$DO_T3" = 1 ]; then
  bold "Installing T3 Code"
  brew install --cask t3-code || info "T3 Code install failed."
  done_msg "T3 Code app"
else skip_msg "T3 Code app"; fi

if [ "$DO_ORCA" = 1 ] && app_installed 'Orca*.app' stablyai/orca/orca; then
  skip_msg "Orca app (already installed)"
elif [ "$DO_ORCA" = 1 ]; then
  bold "Installing Orca"
  brew install --cask stablyai/orca/orca || info "Orca install failed."
  done_msg "Orca app"
else skip_msg "Orca app"; fi

if [ "$DO_SANDBOX" = 1 ]; then
  bold "Creating sandbox '$SBX_NAME' ($MAIN)"
  SANDBOX_OK=0
  if sbx ls -q 2>/dev/null | grep -qx "$SBX_NAME"; then
    info "'$SBX_NAME' already exists. To rebuild it: sbx env rm $LOCAL_ENV, then rerun."
    skip_msg "Sandbox '$SBX_NAME' (already exists)"; SANDBOX_OK=1
  elif sbx env create --force "$LOCAL_ENV"; then
    done_msg "Sandbox '$SBX_NAME'"; SANDBOX_OK=1
  else
    fail_msg "Sandbox '$SBX_NAME'. Try: sbx env create --force $LOCAL_ENV"
  fi
fi
if [ "${SANDBOX_OK:-0}" = 1 ]; then
  for a in $EXTRAS; do
    try "$a in sandbox" sbx exec "$SBX_NAME" bash -lc "command -v $a >/dev/null"
  done
  if [ "$DO_SSH" = 1 ] || grep -q 'docker sandboxes (managed)' "$HOME/.ssh/config" 2>/dev/null; then
    try "SSH to $SBX_NAME.sbx" ssh "$SBX_NAME.sbx" 'echo "  SSH works"'
  fi
elif [ "$DO_SANDBOX" = 0 ]; then skip_msg "Sandbox"; fi

# ---------------------------------------------------------------- summary
bold "Summary"
for line in ${SUMMARY[@]+"${SUMMARY[@]}"}; do info "$line"; done

if [ "${SANDBOX_OK:-0}" = 1 ]; then
  bold "Last steps"
  [ "$DO_ORCA" = 1 ] && info "Orca:     Settings > SSH > Add Target, host $SBX_NAME.sbx, user _default_user_"
  [ "$DO_T3" = 1 ]   && info "T3 Code:  Add SSH environment, host $SBX_NAME.sbx"
  if has claude && [ "$CLAUDE_KEY" = 0 ]; then
    info "Claude:   run 'sbx exec -it $SBX_NAME claude', then /login with your Claude subscription"
  fi
  if has opencode && [ "$OPENCODE_PROVIDER" = none ]; then
    info "OpenCode: store a provider key with 'sbx secret set <provider>' before using it"
  fi
fi
echo
if [ "$FAILED" = 1 ]; then
  info "Some steps FAILED (see the summary). Fix them, then rerun this script."
  exit 1
fi
