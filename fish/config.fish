# ~/.config/fish/config.fish
# Personal Fish configuration

# -----------------------------
# Environment
# -----------------------------
set -gx SYSTEMD_PAGER ""
set -gx EDITOR "hx"

# -----------------------------
# PATH
# -----------------------------
fish_add_path --move --path \
    "$HOME/.local/bin" \
    "$HOME/bin" \
    "$HOME/.cargo/bin" \
    "$HOME/go/bin" \
    "$HOME/.dotnet/tools" \
    "$HOME/.local/share/swiftly/bin"

# -----------------------------
# Tool initialization
# -----------------------------
if type -q mise
    mise activate fish | source
end

if type -q zoxide
    zoxide init fish | source
end

# Starship disabled in favor of a native ultra-minimal Fish prompt.

# -----------------------------
# Zellij auto-start
# -----------------------------
# Start a fresh Zellij session (clean panes, default layout) in interactive
# local terminals.
# Set ENABLE_AUTO_PROJ=1 (or AUTO_PROJ=1) to start straight into the project picker layout.
# Set DISABLE_AUTO_ZELLIJ=1 to launch a plain Fish shell without Zellij.
if status is-interactive
    and type -q zellij
    and not set -q ZELLIJ
    and not set -q SSH_CONNECTION
    and not set -q SSH_TTY
    and test "$TERM" != "dumb"
    and not set -q fish_private_mode
    and not set -q DISABLE_AUTO_ZELLIJ
    and test (count $argv) -eq 0
    if set -q ENABLE_AUTO_PROJ; or set -q AUTO_PROJ
        zellij --new-session-with-layout proj
    else
        zellij --new-session-with-layout default
    end
    exit
end
