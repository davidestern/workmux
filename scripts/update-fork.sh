#!/usr/bin/env bash
# Rebase the fork's fix onto upstream's newest release and install it in ~/.local/bin.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
branch="fix/grouped-session-duplicate-panes"
export PATH="/opt/homebrew/opt/rustup/bin:$PATH"
cd "$repo"

if [[ "$(git branch --show-current)" != "$branch" ]]; then
  echo "Checka ut $branch först." >&2
  exit 1
fi
if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "Det finns ocommittade ändringar i $repo." >&2
  exit 1
fi

git fetch --quiet upstream --tags
base="$(git describe --tags --abbrev=0 --match 'v*' HEAD)"
latest="$(git tag --list 'v*' --sort=-v:refname | head -1)"

if [[ "$base" == "$latest" ]]; then
  echo "Forken bygger redan på $latest. Inget att göra."
  exit 0
fi

if ! git show "$latest:src/multiplexer/tmux.rs" | grep -q 'if panes.insert(pane_id.clone(), info).is_some()'; then
  echo "Obs: dubblettkontrollen i $latest ser annorlunda ut än i $base. Upstream kan ha rättat felet;"
  echo "i så fall räcker det att ta bort ~/.local/bin/workmux och köra brew upgrade workmux."
fi

echo "Flyttar $branch från $base till $latest ..."
if ! git rebase --quiet --onto "$latest" "$base" "$branch"; then
  git rebase --abort
  echo "Rebasen fick konflikter och är avbruten; forken är orörd. Lös den för hand." >&2
  exit 1
fi

cargo test --quiet --bin workmux
cargo install --quiet --locked --path . --root "$HOME/.local"
echo "Installerat: $("$HOME/.local/bin/workmux" --version)"

if "$HOME/.local/bin/workmux" status --all --json >/dev/null; then
  echo "workmux status --all --json fungerar."
else
  echo "workmux status --all --json misslyckades; se felet ovan." >&2
  exit 1
fi
