# ~/.config/fish/conf.d/aliases.fish
# Practical aliases loaded automatically by Fish
# All aliases live here (moved from config.fish so there is one place for them).

# Core aliases
if type -q eza
    alias ls 'eza --icons --group-directories-first'
    alias ll 'eza -l --icons --git'
end

if type -q bat
    alias cat 'bat'
end

if type -q rg
    alias grep 'rg'
end

if type -q fd
    alias find 'fd'
end

# Navigation & Directory Listing
if type -q eza
    alias la 'eza -la --icons --git --group-directories-first'
    alias lt 'eza --tree --level=2 --icons --group-directories-first'
    alias tree 'eza --tree --icons --group-directories-first'
end

# Git Aliases
if type -q git
    alias g 'git'
    alias gs 'git status -sb'
    alias ga 'git add'
    alias gc 'git commit'
    alias gca 'git commit --amend'
    alias gco 'git checkout'
    alias gb 'git branch'
    alias gl 'git log --oneline --graph --decorate -20'
    alias gd 'git diff'
    alias gdc 'git diff --cached'
    alias gp 'git push'
    alias gpl 'git pull'
end

# TUI Aliases (only the tools actually used)
if type -q dust
    # Shadows the system du on purpose: dust is the disk usage tool used here.
    alias du 'dust'
end

if type -q lazydocker
    alias ld 'lazydocker'
end

if type -q lazysql
    alias lsql 'lazysql'
end

if type -q jless
    alias jl 'jless'
end

if type -q trip
    alias tp 'trip'
end

if type -q gh-dash
    alias ghd 'gh-dash'
end

if type -q glow
    alias doc 'glow'
end

# Dev Tooling
if type -q cargo
    alias c 'cargo'
    alias cb 'cargo build'
    alias cbr 'cargo build --release'
    alias cc 'cargo check'
    alias ct 'cargo test'
    alias cr 'cargo run'
    alias ccl 'cargo clippy'
end

if type -q npm
    alias ni 'npm install'
    alias nr 'npm run'
end

if type -q python3
    alias py 'python3'
end

if type -q uv
    alias venv 'uv venv'
end
