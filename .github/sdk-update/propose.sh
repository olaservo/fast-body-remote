#!/usr/bin/env bash
# Open a pull request that moves the SDK constant in index.html to npm's latest
# release. Merging it deploys, and merge-sdk-update.yml merges it after a day.
# A version whose pull request was closed is not proposed again.
set -euo pipefail

package=@pollen-robotics/reachy-mini-sdk
current=$(sed -n "s|.*const SDK = \".*/$package@\([0-9.]*\)\";.*|\1|p" index.html)
latest=$(npm view "$package" dist-tags.latest)
[[ "$current" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ "$latest" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
newer() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]; }

if ! newer "$latest" "$current"; then
  echo "The page has $current and npm has $latest."
  exit 0
fi
if [ -n "${DRY_RUN:-}" ]; then
  echo "Would propose $current -> $latest."
  exit 0
fi
if [ -z "${GH_TOKEN:-}" ]; then
  echo "UPDATE_TOKEN is not set. Add it as a secret on the update environment."
  exit 1
fi

branch="update/reachy-mini-sdk-v$latest"
existing=$(gh pr list --repo "$GITHUB_REPOSITORY" --head "$branch" --state all --json url --jq '.[0].url // empty')
if [ -n "$existing" ]; then
  echo "A pull request for $latest already exists: $existing"
  exit 0
fi

git checkout -q -b "$branch"
sed -i "s|\(const SDK = \".*/$package@\)$current\"|\1$latest\"|" index.html
git -c user.name="fast-body-remote update check" -c user.email=fast-body-remote-update@users.noreply.github.com \
  commit -q -am "Update the Reachy Mini SDK to $latest"
git push -q "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "$branch"

# The upstream release notes, with mentions and pull request links in code
# spans so the pull request notifies no one and adds no backlinks upstream.
# Headings drop a level to sit under the version heading.
body=$(mktemp)
{
  echo "npm has [$package $latest](https://www.npmjs.com/package/$package/v/$latest) and the page has $current. The SDK shares a protocol with the robot's daemon, and ci does not talk to a robot. This merges itself once it has been open for a day with ci passing, and merging deploys the Space. Close it to stop that."
  gh release list --repo pollen-robotics/reachy_mini --exclude-drafts --exclude-pre-releases --limit 50 \
    --json tagName --jq '.[].tagName' | sort -V | while read -r tag; do
    version=${tag#v}
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || continue
    newer "$version" "$current" || continue
    newer "$version" "$latest" && continue
    echo
    echo "## $tag"
    echo
    gh release view "$tag" --repo pollen-robotics/reachy_mini --json body --jq .body |
      sed -E -e 's/(^|[^`[:alnum:]])@([[:alnum:]][[:alnum:]-]*)/\1`@\2`/g' \
        -e 's#https://github\.com/pollen-robotics/reachy_mini/(pull|issues)/([0-9]+)#`reachy_mini\#\2`#g' |
      awk '/^(```|~~~)/ { fence = !fence } !fence && /^#+ / { $0 = "#" $0 } { print }'
  done
} > "$body"
url=$(gh pr create --repo "$GITHUB_REPOSITORY" --base main --head "$branch" \
  --title "Update the Reachy Mini SDK to $latest" --body-file "$body")
echo "$url"

# For the notify job, which runs only for a pull request opened in this run.
IFS=. read -r cmajor cminor _ <<< "$current"
IFS=. read -r lmajor lminor _ <<< "$latest"
if [ "$cmajor" != "$lmajor" ]; then kind=major; elif [ "$cminor" != "$lminor" ]; then kind=minor; else kind=patch; fi
{
  echo "pr_url=$url"
  echo "current=$current"
  echo "latest=$latest"
  echo "kind=$kind"
} >> "$GITHUB_OUTPUT"
