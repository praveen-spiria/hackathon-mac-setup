# Hackathon Mac Setup

Installs **Node.js (LTS)** and **Git** on your Mac with one command — no admin password, no Homebrew, no Xcode.

## Install

1. Open **Terminal** (press `⌘ + Space`, type `Terminal`, press Return)
2. Paste this line and press Return:

```sh
curl -fsSL https://raw.githubusercontent.com/praveen-spiria/hackathon-mac-setup/main/hackathon-mac-setup.command | bash
```

3. When it says **Done**, close Terminal, open a **new** Terminal window, and `git`, `node`, and `npm` are ready to use.

Everything is installed into a single folder in your home directory (`~/HackathonTools`). Works on Apple Silicon (M1–M4) and Intel Macs.

**Already have git or Node.js?** The script only installs what's missing — an existing git or Node.js is detected and left completely alone. If you have both, it says so and changes nothing. Safe for everyone on the team to run.

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/praveen-spiria/hackathon-mac-setup/main/hackathon-mac-setup.command | bash -s -- --uninstall
```

This removes `~/HackathonTools` and the PATH entries it added — your Mac is back to how it was.
