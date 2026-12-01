# fzf git shortcuts
source ~/scripts/fzf-git/fzf-git.sh

# theme for fzf
# source ~/tokyonight.nvim/extras/fzf/tokyonight_night.sh

# Install zinit
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
[ ! -d $ZINIT_HOME ] && mkdir -p "$(dirname $ZINIT_HOME)"
[ ! -d $ZINIT_HOME/.git ] && git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
source "${ZINIT_HOME}/zinit.zsh"

# Needed before the first prompt
zinit light-mode for \
  OMZL::key-bindings.zsh

# Completions missing/broken? Run: rm ~/.zcompdump* && exec zsh

# Git and Rails aliases, loaded right after the prompt appears
zinit wait lucid light-mode for \
  OMZL::git.zsh \
  OMZP::git \
  OMZP::rails

# Completion system and interactive plugins
zinit wait lucid light-mode for \
  blockf atpull'zinit creinstall -q .' \
    zsh-users/zsh-completions \
  atinit"zicompinit; zicdreplay" \
    Aloxaf/fzf-tab \
  atload"_zsh_autosuggest_start" \
    zsh-users/zsh-autosuggestions \
  zsh-users/zsh-syntax-highlighting

eval "$(mise activate zsh)"

# eval "$(zellij setup --generate-auto-start zsh)"
