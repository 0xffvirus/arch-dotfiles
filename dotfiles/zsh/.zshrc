# If not running interactively, don't do anything
[[ -o interactive ]] || return

# ===== History (better than defaults) =====
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt APPEND_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt INC_APPEND_HISTORY

# Keybindings: Emacs mode (macOS-like)
bindkey -e

# ===== Aliases =====
alias ls='ls --color=auto'
alias grep='grep --color=auto'

# ===== Completion (smarter + extra completions) =====
fpath=(/usr/share/zsh/site-functions $fpath)

autoload -Uz compinit
# Use a cache so compinit is fast
compinit -d ~/.zcompdump

# Case-insensitive completion + menu
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' menu select

# ===== Make `cd Downloads` work from anywhere =====
# zsh will search these for directories
cdpath=(~ /home $cdpath)

# ===== Directory memory / jump (like “it remembers where I’ve been”) =====
eval "$(zoxide init zsh)"
# usage: z down / z proj / z docs

# ===== FZF (Ctrl+R history search + completion integration) =====
[ -f /usr/share/fzf/key-bindings.zsh ] && source /usr/share/fzf/key-bindings.zsh
[ -f /usr/share/fzf/completion.zsh ] && source /usr/share/fzf/completion.zsh

# ===== Autosuggestions (gray inline suggestions) =====
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
# Accept suggestion with Right Arrow
bindkey '^[[C' autosuggest-accept
bindkey "^[[C" forward-char


# ===== Syntax highlighting (MUST be near the end) =====
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

# ===== Starship prompt =====
eval "$(starship init zsh)"
export PATH="$HOME/.local/bin:$PATH"


export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$HOME/Android/Sdk"
export PATH="$PATH:$ANDROID_HOME/platform-tools"
export PATH="$PATH:$ANDROID_HOME/cmdline-tools/latest/bin"


# ── Multi-model Claude Code launcher (Anthropic-compatible endpoint) ──
# TODO: set ANTHROPIC_AUTH_TOKEN to your provider key (e.g. Alibaba DashScope)
# TODO: set ANTHROPIC_BASE_URL if your provider differs from the default below
_ali() {
  ANTHROPIC_BASE_URL="https://coding-intl.dashscope.aliyuncs.com/apps/anthropic" \
  ANTHROPIC_AUTH_TOKEN="${ANTHROPIC_AUTH_TOKEN:-CHANGE_ME}" \
  ANTHROPIC_DEFAULT_SONNET_MODEL="$1" \
  ANTHROPIC_DEFAULT_OPUS_MODEL="$1" \
  ANTHROPIC_DEFAULT_HAIKU_MODEL="$1" \
  claude "${@:2}"
}


qwen()      { _ali qwen3.5-plus "$@" }
qwencoder() { _ali qwen3-coder-next "$@" }
glm()       { _ali glm-5 "$@" }
kimi()      { _ali kimi-k2.5 "$@" }
