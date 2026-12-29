alias gs="git status"
alias gl="git log --oneline"
alias gd="git diff"
alias ga="git add"
alias gc="git commit -m"
alias gb="git branch"
alias gp="git push"
alias gpl="git pull"

[[ $- == *i* ]] || return 0

case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

if command -v eza >/dev/null; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -l --icons --group-directories-first'
fi

if command -v batcat >/dev/null; then
    alias cat='batcat --paging=never'
elif command -v bat >/dev/null; then
    alias cat='bat --paging=never'
fi

if command -v nvim >/dev/null; then
    alias vi='nvim'
fi

if command -v zoxide >/dev/null; then
    eval "$(zoxide init bash)"
fi

if command -v oh-my-posh >/dev/null; then
    _dotfiles_theme="$(dirname -- "${BASH_SOURCE[0]}")/themes/agnoster.omp.json"
    if [[ -r $_dotfiles_theme ]]; then
        eval "$(oh-my-posh init bash --config "$(realpath -- "$_dotfiles_theme")")"
    fi
    unset _dotfiles_theme
fi

if command -v fzf >/dev/null; then
    _dotfiles_fzf_history() {
        local selected
        selected=$(HISTTIMEFORMAT= builtin history |
            sed -E 's/^[[:blank:]]*[0-9]+[* ] //' |
            fzf --tac --height 40% --reverse --border) || return 0
        [[ -n $selected ]] || return 0
        READLINE_LINE=$selected
        READLINE_POINT=${#selected}
    }
    bind -x '"\C-r": _dotfiles_fzf_history'
fi
