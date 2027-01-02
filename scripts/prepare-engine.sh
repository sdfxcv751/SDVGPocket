#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "$0")/.." && pwd)"
dest="${1:-}"
mode="${2:-full}"
commit="b0c24f8b7646aeda6dba23bdbb1c71d778ef904f"
url="https://github.com/AngelAuraMC/Amethyst-Android.git"

if [[ -z "$dest" || -e "$dest" || -L "$dest" ]]; then
  printf '%s\n' 'Give an unused directory, e.g. ./engine. An existing path will not be modified.' >&2
  exit 2
fi
git init -q -- "$dest"
git -C "$dest" remote add upstream "$url"
if [[ "$mode" == --source-only ]]; then
  git -C "$dest" config remote.upstream.promisor true
  git -C "$dest" config remote.upstream.partialclonefilter blob:none
  git -C "$dest" fetch --no-tags --depth=1 --filter=blob:none upstream "$commit"
  git -C "$dest" update-ref --no-deref HEAD "$commit"
  tracked=()
  pids=()
  while IFS= read -r file; do
    case "$file" in /*|..|../*|*/../*|*/..) exit 2 ;; esac
    if expected="$(git -C "$dest" rev-parse --verify --quiet "$commit:$file")"; then
      tracked+=("$file")
      (
        mkdir -p "$dest/$(dirname "$file")"
        curl -fsSL --retry 2 --max-time 25 \
          "https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/$commit/$file" \
          -o "$dest/$file"
        test "$(git -C "$dest" hash-object "$file")" = "$expected"
      ) &
      pids+=("$!")
    fi
  done < <({ sed -n 's|^diff --git a/\([^ ]*\) b/.*|\1|p' "$root/patches/0001-sdvg-pocket.patch"; cat "$root/editions/engine-source-paths.txt"; } | sort -u)
  test "${#tracked[@]}" -ge 10
  for pid in "${pids[@]}"; do wait "$pid"; done
  git -C "$dest" add -- "${tracked[@]}"
elif [[ "$mode" == full ]]; then
  git -C "$dest" fetch --no-tags --depth=1 upstream "$commit"
  git -C "$dest" checkout --detach "$commit"
else
  printf '%s\n' 'Use full or --source-only.' >&2
  exit 2
fi
test "$(git -C "$dest" rev-parse HEAD)" = "$commit"
git -C "$dest" apply --check -- "$root/patches/0001-sdvg-pocket.patch"
git -C "$dest" apply -- "$root/patches/0001-sdvg-pocket.patch"
python3 "$root/tests/verify_overlay.py" "$dest"
python3 "$root/scripts/apply-pocket-editions.py" "$dest"
python3 "$root/tests/verify_editions.py" "$dest"
if [[ "$mode" == full ]]; then
  git -C "$dest" submodule update --init --recursive --depth=1
fi
printf 'Prepared: %s (%s)\n' "$dest" "$commit"

