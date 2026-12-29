#!/usr/bin/env bash
set -euo pipefail

repo=$(dirname -- "$(realpath -- "${BASH_SOURCE[0]}")")
bin="$HOME/.local/bin"
config="$HOME/.config/tenqz-dotfiles"
export PATH="$bin:$PATH"

if [[ -n ${SUDO_USER:-} && $EUID -eq 0 ]]; then
    echo "Запусти bash install.sh от своего пользователя. Для пакетов скрипт сам вызовет sudo." >&2
    exit 1
fi

packages=()
for cmd in fzf zoxide; do
    command -v "$cmd" >/dev/null || packages+=("$cmd")
done
command -v nvim >/dev/null || packages+=(neovim)
command -v batcat >/dev/null || command -v bat >/dev/null || packages+=(bat)

if ! command -v oh-my-posh >/dev/null || ! command -v eza >/dev/null; then
    command -v curl >/dev/null || packages+=(curl)
    if [[ ! -s /etc/ssl/certs/ca-certificates.crt && ! -s /etc/pki/tls/certs/ca-bundle.crt ]]; then
        packages+=(ca-certificates)
    fi
fi

if (( ${#packages[@]} )) || ! command -v eza >/dev/null; then
    elevate=()
    if (( EUID != 0 )); then elevate=(sudo); fi
    if command -v apt-get >/dev/null; then
        "${elevate[@]}" apt-get update
        if ! command -v eza >/dev/null && LC_ALL=C apt-cache policy eza | grep -Eq 'Candidate: [0-9]'; then
            packages+=(eza)
        fi
        if (( ${#packages[@]} )); then
            "${elevate[@]}" apt-get install -y --no-install-recommends "${packages[@]}"
        fi
    elif command -v dnf >/dev/null; then
        command -v eza >/dev/null || packages+=(eza)
        "${elevate[@]}" dnf install -y "${packages[@]}"
    elif command -v pacman >/dev/null; then
        command -v eza >/dev/null || packages+=(eza)
        "${elevate[@]}" pacman -S --needed "${packages[@]}"
    else
        echo "Для системных пакетов нужен apt-get, dnf или pacman." >&2
        exit 1
    fi
fi

# Install GitHub release assets as the current user. Verify before unpacking or running.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

download() {
    local url=$1 checksum=$2 target=$3
    curl --fail --location --silent --show-error --retry 2 -o "$target" "$url"
    printf '%s  %s\n' "$checksum" "$target" | sha256sum --check --status || {
        echo "Контрольная сумма не совпала: $url" >&2
        return 1
    }
}

if ! command -v eza >/dev/null || ! command -v oh-my-posh >/dev/null; then
    case "$(uname -m)" in
        x86_64)
            posh_arch=amd64
            posh_sha=a6676a888f5708b22b80b85eababe671ab069072a91fae6e237fdfc1479675f8
            eza_target=x86_64-unknown-linux-musl
            eza_sha=e06eebab74b73d6b7d51a796a353824b001bea82df077706382e100815d28904
            ;;
        aarch64)
            posh_arch=arm64
            posh_sha=72e55dd09bb38325e2ca1cd7e36c72705737e1113e617bd0a766be1fc2f5a12d
            eza_target=aarch64-unknown-linux-gnu_no_libgit
            eza_sha=1c01b578b5bd3f23b7de5a4b41936cde20fb16ff16a03e63266317ac1eb821e0
            ;;
        *)
            echo "Для загрузки готовых сборок с GitHub нужен Linux x86_64 или aarch64." >&2
            exit 1
            ;;
    esac
    mkdir -p -- "$bin"
    if ! command -v eza >/dev/null; then
        download "https://github.com/eza-community/eza/releases/download/v0.23.5/eza_$eza_target.tar.gz" "$eza_sha" "$tmp/eza.tar.gz"
        tar -xzf "$tmp/eza.tar.gz" -C "$tmp"
        "$tmp/eza" --version >/dev/null
        install -m 755 "$tmp/eza" "$bin/eza"
    fi
    if ! command -v oh-my-posh >/dev/null; then
        download "https://github.com/JanDeDobbeleer/oh-my-posh/releases/download/v33.6.1/posh-linux-$posh_arch" "$posh_sha" "$tmp/oh-my-posh"
        chmod +x "$tmp/oh-my-posh"
        "$tmp/oh-my-posh" version >/dev/null
        install -m 755 "$tmp/oh-my-posh" "$bin/oh-my-posh"
    fi
fi

mkdir -p -- "$config/themes"
if [[ ! $repo -ef $config ]]; then
    install -m 644 "$repo/themes/agnoster.omp.json" "$repo/themes/COPYING" "$config/themes/"
    install -m 644 "$repo/.bashrc" "$config/.bashrc"
fi

rc="$HOME/.bashrc"
hook='[[ -r "$HOME/.config/tenqz-dotfiles/.bashrc" ]] && source "$HOME/.config/tenqz-dotfiles/.bashrc"'
if [[ ! $rc -ef $repo/.bashrc && ! $rc -ef $config/.bashrc ]]; then
    {
        flock -x 9
        if ! grep -Fxq -- "$hook" "$rc"; then
            printf '\n%s\n' "$hook" >&9
        fi
    } 9>>"$rc"
fi

echo 'Готово. Открой новый Bash или выполни source ~/.bashrc.'
