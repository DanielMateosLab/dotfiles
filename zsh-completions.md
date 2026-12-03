# Zsh completions

Three independent tools, all from Homebrew:

- **carapace**: completions with descriptions for subcommands and flags of ~1500 CLIs, macOS ones included (`security`, `launchctl`, `diskutil`, `defaults`).
- **fzf-tab**: turns the Tab menu into an fzf picker. Type to filter, Enter to pick, Esc to leave.
- **zsh-autosuggestions**: suggests the rest of the line in grey from your history. → accepts it.

## Install

```sh
brew install fzf carapace fzf-tab zsh-autosuggestions
```

## ~/.zshrc

Order matters:

1. `~/.fzf.zsh` goes before fzf-tab, because both bind Tab and fzf-tab has to win.
2. Every `fpath` change, then **one** `compinit`. Each extra `compinit` with a different `fpath` rebuilds `~/.zcompdump` on every start. Going from three to one cut startup from ~0.4 s to 0.07 s.
3. carapace and fzf-tab right after `compinit`.
4. zsh-autosuggestions as the last line of the file.

Right after `compinit`:

```zsh
zstyle ':completion:*:descriptions' format '[%d]'
source <(carapace _carapace)
zstyle ':completion:*' menu no
source "$HOMEBREW_PREFIX/opt/fzf-tab/share/fzf-tab/fzf-tab.zsh"
```

Last line of the file:

```zsh
source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
```

`$HOMEBREW_PREFIX` comes from `eval "$(brew shellenv zsh)"` in `~/.zprofile`, so the same lines work with Homebrew on macOS and on Linux.

## Check

After `exec zsh`:

| Try | Expect |
|---|---|
| `security add-generic-password -<Tab>` | fzf picker with `-a`, `-s`, `-w`, `-U`… and their descriptions |
| `print $_comps[security]` | `_carapace_completer` |
| `bindkey '^I'` | `fzf-tab-complete` |
| type the start of a command you ran before | the rest in grey |
| `time zsh -ic exit` | under 0.1 s |

## Notes

- `[%d]` instead of the coloured format in carapace's docs, because fzf-tab ignores the colour codes.
- carapace also takes over `git` and `docker`. `psql` isn't in carapace and keeps zsh's own `_postgresql`.
- Docker Desktop appends its own `fpath` + `compinit` block. If another `compinit` appears after an update, keep only one.
- To drop a tool: delete its lines, `brew uninstall <name>`, `exec zsh`.

## Discarded

- **inshellisense**: as-you-type popup in any terminal, but built on Fig's specs, unmaintained since May 2025 and without `security`.
- **Kiro CLI** (formerly Amazon Q): dropped autocomplete in 3.0.0 and needs a login.
- **zsh-autocomplete**: list as you type, but replaces `compinit` and hangs fzf-tab.
- **Warp's built-in completions**: Warp only, and its specs lack `security`, `launchctl` and `diskutil`.
