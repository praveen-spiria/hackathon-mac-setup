#!/bin/bash
# ============================================================
#  Hackathon macOS setup — portable Node.js + Git
#  Installs into ~/HackathonTools. No admin password, no
#  Homebrew, no Xcode. Safe to run more than once.
#
#  Run it either way:
#    - double-click this file, or
#    - paste in Terminal:  curl -fsSL <hosted-url> | bash
# ============================================================
set -euo pipefail

TOOLS="$HOME/HackathonTools"

# ---------- Uninstall: run with --uninstall to remove everything ----------
if [ "${1:-}" = "--uninstall" ]; then
  echo "Removing hackathon tools..."
  # undo the credential-helper setting only if it is the one we added
  GITBIN="$TOOLS/bin/git"; [ -x "$GITBIN" ] || GITBIN="git"
  if [ "$("$GITBIN" config --global credential.helper 2>/dev/null)" = "manager" ]; then
    "$GITBIN" config --global --unset credential.helper 2>/dev/null || true
  fi
  rm -rf "$TOOLS"
  for RC in "$HOME/.zprofile" "$HOME/.bash_profile"; do
    [ -f "$RC" ] && sed -i '' '/HackathonTools/d; /# Added by hackathon setup/d' "$RC"
  done
  echo "Done. Everything is removed; your Mac is back to how it was."
  echo "(Your git name/email settings were kept in case you use git again.)"
  exit 0
fi

# ---------- What's already here? ----------
# Skip anything this Mac already has that we didn't install ourselves:
# a real git (Xcode Command Line Tools or similar) and a recent Node.js.
NEED_GIT=1; NEED_NODE=1
xcode-select -p >/dev/null 2>&1 && NEED_GIT=""
NODE_NOW="$(command -v node 2>/dev/null || true)"
case "$NODE_NOW" in
  ""|"$TOOLS"*) ;;  # no node yet, or ours from a previous run: (re)install
  *) NODE_MAJOR="$(node -v 2>/dev/null | sed 's/^v//; s/\..*$//')"
     [ "${NODE_MAJOR:-0}" -ge 18 ] 2>/dev/null && NEED_NODE="" ;;
esac
if [ -z "$NEED_GIT" ] && [ -z "$NEED_NODE" ]; then
  echo ""
  echo "Good news — this Mac already has git and Node.js $(node -v 2>/dev/null)."
  echo "Nothing to install; you're ready for the hackathon as-is."
  exit 0
fi

ARCH="$(uname -m)"
case "$ARCH" in
  arm64)  NODE_ARCH="arm64"; GIT_ARCH="arm64" ;;
  x86_64) NODE_ARCH="x64";   GIT_ARCH="x64" ;;
  *) echo "Sorry, unsupported CPU type: $ARCH"; exit 1 ;;
esac

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo ""
echo "Setting up hackathon tools in $TOOLS  (CPU: $ARCH)"
echo "This downloads what's missing (up to ~90 MB) and takes a couple of minutes."
echo ""
mkdir -p "$TOOLS/bin"

# ---------- Node.js (latest LTS from nodejs.org) ----------
if [ -n "$NEED_NODE" ]; then
  # (|| true: the early-exiting reader SIGPIPEs curl, which pipefail would
  # otherwise turn into a fatal error even though the value was captured)
  NODE_VERSION="$(curl -fsSL https://nodejs.org/dist/index.tab 2>/dev/null | awk 'NR>1 && $10 != "-" {print $1; exit}')" || true
  [ -n "$NODE_VERSION" ] || NODE_VERSION="v24.4.1"
  echo "[1/3] Downloading Node.js $NODE_VERSION ..."
  curl -fL --retry 3 --progress-bar \
    "https://nodejs.org/dist/${NODE_VERSION}/node-${NODE_VERSION}-darwin-${NODE_ARCH}.tar.gz" \
    -o "$WORK/node.tar.gz"
  rm -rf "$TOOLS/node"
  mkdir -p "$TOOLS/node"
  tar xzf "$WORK/node.tar.gz" -C "$TOOLS/node" --strip-components 1
else
  echo "[1/3] Node.js $(node -v 2>/dev/null) already installed — skipping."
fi

# ---------- Git (dugite-native: the portable git build GitHub Desktop ships) ----------
if [ -n "$NEED_GIT" ]; then
  echo "[2/3] Downloading portable Git ..."
  GIT_URL="$(curl -fsSL https://api.github.com/repos/desktop/dugite-native/releases/latest 2>/dev/null \
    | grep -o "\"browser_download_url\": *\"[^\"]*macOS-${GIT_ARCH}\.lzma\"" \
    | grep -o 'https[^"]*' | head -1)" || true
  [ -n "$GIT_URL" ] || GIT_URL="https://github.com/desktop/dugite-native/releases/download/v2.53.0-3/dugite-native-v2.53.0-f49d009-macOS-${GIT_ARCH}.lzma"
  curl -fL --retry 3 --progress-bar "$GIT_URL" -o "$WORK/git.tar.lzma"
  rm -rf "$TOOLS/git"
  mkdir -p "$TOOLS/git"
  tar xf "$WORK/git.tar.lzma" -C "$TOOLS/git"

  # dugite-native expects its host app to point git at its helpers,
  # so install a small wrapper that does the same thing.
  cat > "$TOOLS/bin/git" <<'WRAPPER'
#!/bin/bash
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../git" && pwd)"
export GIT_EXEC_PATH="$ROOT/libexec/git-core"
export GIT_TEMPLATE_DIR="$ROOT/share/git-core/templates"
export GIT_CONFIG_SYSTEM="$ROOT/etc/gitconfig"
exec "$ROOT/bin/git" "$@"
WRAPPER
  chmod +x "$TOOLS/bin/git"
else
  echo "[2/3] Git already installed — skipping."
fi

# If these files arrived via a browser/AirDrop zip instead of this
# script's own downloads, clear Gatekeeper quarantine so they run.
xattr -dr com.apple.quarantine "$TOOLS" 2>/dev/null || true

# ---------- Put the tools on PATH for future Terminal windows ----------
echo "[3/3] Adding tools to your PATH ..."
PATH_LINE='export PATH="$HOME/HackathonTools/bin:$HOME/HackathonTools/node/bin:$PATH"'
for RC in "$HOME/.zprofile" "$HOME/.bash_profile"; do
  touch "$RC"
  if ! grep -qF 'HackathonTools/bin' "$RC"; then
    # make sure the file ends with a newline before appending, so our
    # lines never merge with existing content (and removal is clean)
    [ -s "$RC" ] && [ "$(tail -c1 "$RC")" != "" ] && echo >> "$RC"
    printf '# Added by hackathon setup\n%s\n' "$PATH_LINE" >> "$RC"
  fi
done
export PATH="$TOOLS/bin:$TOOLS/node/bin:$PATH"

# ---------- Verify ----------
echo ""
echo "Checking that everything works:"
echo "  git:  $(git --version)"
echo "  node: $(node -v)"
echo "  npm:  $(npm -v)"

# Use the bundled Git Credential Manager so pushing to GitHub opens a
# normal browser login instead of asking for tokens in the terminal.
# (only with our portable git — a pre-existing system git has no "manager")
if [ -n "$NEED_GIT" ] && ! git config --global credential.helper >/dev/null 2>&1; then
  git config --global credential.helper manager
fi

# ---------- Git identity (needed before the first commit) ----------
# The GUI app passes these in; the terminal flow prompts instead.
[ -n "${GIT_USER_NAME:-}" ]  && git config --global user.name  "$GIT_USER_NAME"
[ -n "${GIT_USER_EMAIL:-}" ] && git config --global user.email "$GIT_USER_EMAIL"
if ! git config --global user.name >/dev/null 2>&1; then
  # (prompts go to stdout: read -p writes to stderr, which is invisible
  #  when this block needs its errors silenced for no-tty runs)
  if { : < /dev/tty; } 2>/dev/null; then
    echo ""
    printf 'Your name (shown on your git commits): '
    read -r GIT_NAME < /dev/tty || GIT_NAME=""
    printf 'Your email (shown on your git commits): '
    read -r GIT_EMAIL < /dev/tty || GIT_EMAIL=""
    [ -n "${GIT_NAME:-}" ]  && git config --global user.name  "$GIT_NAME"  || true
    [ -n "${GIT_EMAIL:-}" ] && git config --global user.email "$GIT_EMAIL" || true
  else
    echo ""
    echo "One thing left to do before your first commit — run:"
    echo '  git config --global user.name "Your Name"'
    echo '  git config --global user.email "you@example.com"'
  fi
fi

echo ""
echo "=========================================================="
echo "  Done! Close this window, open a NEW Terminal window,"
echo "  and git, node, and npm will be ready to use."
echo "=========================================================="
