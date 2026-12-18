#!/bin/bash
# Verify that published images match versions.json.
# The minor tag (8.4, latest) must be at or above the floor; the full-version tag
# must report exactly the version it is named for, which is what the CI publishes.
set -euo pipefail

MANIFEST="${MANIFEST:-versions.json}"

ge() {
  # $1 >= $2 using GNU sort -V
  [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]
}

check_image() {
  local repo="$1" tag="$2" php_min="$3" nginx_min="$4" exact="$5"

  echo "=== $repo:$tag ==="
  if [ "${SKIP_PULL:-0}" != "1" ]; then
    if ! docker pull -q "$repo:$tag" >/dev/null; then
      echo "FAIL: cannot pull $repo:$tag"
      return 1
    fi
  fi

  info=$(docker run --rm "$repo:$tag" sh -c 'php -v | head -1; nginx -v 2>&1 || true')
  php_ver=$(printf '%s\n' "$info" | sed -n 's/^PHP \([0-9][0-9.]*\).*/\1/p' | head -1)
  echo "found php=$php_ver"

  if [ -z "$php_ver" ]; then
    echo "FAIL: php version not reported"
    return 1
  fi
  if [ "$exact" = "1" ]; then
    if [ "$php_ver" != "$php_min" ]; then
      echo "FAIL: php $php_ver != $php_min (tag claims an exact version)"
      return 1
    fi
  elif ! ge "$php_ver" "$php_min"; then
    echo "FAIL: php $php_ver < $php_min"
    return 1
  fi

  if [[ "$repo" == *nginx* ]]; then
    nginx_ver=$(printf '%s\n' "$info" | sed -n 's|.*nginx/\([0-9][0-9.]*\).*|\1|p' | head -1)
    echo "found nginx=$nginx_ver"
    if [ -z "$nginx_ver" ] || ! ge "$nginx_ver" "$nginx_min"; then
      echo "FAIL: nginx $nginx_ver < $nginx_min"
      return 1
    fi
  fi

  return 0
}

status=0
while IFS=$'\t' read -r tag php_min nginx_min images; do
  IFS=',' read -ra repos <<< "$images"
  for repo in "${repos[@]}"; do
    # minor / latest tag: must be at or above the floor
    check_image "$repo" "$tag" "$php_min" "$nginx_min" 0 || status=1
    # full-version tag, e.g. coralhl/alpine-nginx-php8:8.4.29
    if [ "$tag" != "latest" ]; then
      check_image "$repo" "$php_min" "$php_min" "$nginx_min" 1 || status=1
    fi
  done
done < <(jq -r 'to_entries[] | [.key, .value.php_min, .value.nginx_min, (.value.images | join(","))] | @tsv' "$MANIFEST")

exit "$status"
