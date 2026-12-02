# ~/.config/fish/conf.d/aliases.fish
# Practical aliases loaded automatically by Fish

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

# Modern TUI Suite Aliases
if type -q lazygit
    alias lg 'lazygit'
end

if type -q dust
    alias du 'dust'
end

if type -q lazydocker
    alias ld 'lazydocker'
end

if type -q serpl
    alias sr 'serpl'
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
