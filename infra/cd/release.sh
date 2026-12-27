#!/usr/bin/env bash
set -euo pipefail
umask 077

[[ ${RELEASE_SHA:-} =~ ^[0-9a-f]{40}$ ]]
: "${POSTGRES_PASSWORD:?}"
: "${SERVICE_TOKEN:?}"
export POSTGRES_PASSWORD SERVICE_TOKEN
export IMAGE_REVISION="$RELEASE_SHA"
export SEED_DEMO=true
export PUBLIC_HOST="${PUBLIC_HOST:-}"

profile=()
if [[ ${DISCORD_ENABLED:-} == true ]]; then
  : "${DISCORD_TOKEN:?}"
  export DISCORD_TOKEN
  profile=(--profile discord)
else
  unset DISCORD_TOKEN
fi
export POSTGRES_DATA_DIR=/srv/dasradio/data/postgres
if [[ -n "$PUBLIC_HOST" ]]; then
  profile+=(--profile public)
  POSTGRES_DATA_DIR=/srv/dasradio/data/postgres-public
fi

# Keep the deployment state on the system disk and verify the database mount.
echo 'H4_STAGE host'
cloud-init status --wait >/dev/null
mountpoint -q /srv/dasradio/data
test -d /srv/dasradio/data/postgres
root=/srv/dasradio/releases
install -d -m 0700 "$root"
exec 9>"$root/deploy.lock"
flock -w 30 9
previous=$(readlink "$root/current" || true)
previous_host=''
if [[ -f "$root/public-host" ]]; then previous_host=$(cat "$root/public-host"); fi
if [[ -n "$previous" && "$previous_host" != "$PUBLIC_HOST" ]]; then
  echo 'H4_ERROR deployment-mode'
  exit 1
fi
mkdir -p -m 0700 "$POSTGRES_DATA_DIR"
release=$(mktemp -d "$root/$RELEASE_SHA.XXXXXXXX")
printf '%s' "$COMPOSE_BUNDLE" | base64 --decode | tar -xz -C "$release"

compose_release() {
  local directory=$1
  shift
  docker compose --env-file /dev/null --project-name cc-dasradio \
    -f "$directory/compose.yaml" -f "$directory/infra/compose.azure.yaml" \
    -f "$directory/images.json" "${profile[@]}" "$@"
}

echo 'H4_STAGE pull'
if ! compose_release "$release" --profile discord pull >/dev/null 2>&1; then
  echo 'H4_ERROR pull'
  exit 1
fi
image_refs=$(compose_release "$release" --profile discord config --images | grep '^ghcr.io/')
mapfile -t image_refs <<< "$image_refs"
if (( ${#image_refs[@]} != 3 )); then
  echo 'H4_ERROR image-count'
  exit 1
fi
for image in "${image_refs[@]}"; do
  if [[ $(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$image") != "$RELEASE_SHA" ]]; then
    echo 'H4_ERROR revision'
    exit 1
  fi
done

# Fresh mount directories are root:root with mode 0700.
# PostgreSQL 18 needs to traverse the parent of its versioned PGDATA.
if [[ $(stat -c '%u' "$POSTGRES_DATA_DIR") == 0 ]]; then
  echo 'H4_STAGE database-directory'
  if ! compose_release "$release" run -T --rm --no-deps --pull never --user 0:0 \
      --entrypoint chown postgres postgres:postgres /var/lib/postgresql >/dev/null 2>&1; then
    echo 'H4_ERROR database-directory'
    exit 1
  fi
fi

start_release() {
  compose_release "$1" up -d --wait --wait-timeout 90 --pull never --no-build >/dev/null 2>&1 &&
    curl --fail --silent --max-time 5 http://127.0.0.1:8000/health >/dev/null &&
    curl --fail --silent --max-time 5 http://127.0.0.1:8080/api/state >/dev/null
}

echo 'H4_STAGE readiness'
if ! start_release "$release"; then
  echo 'H4_ERROR readiness'
  if [[ -n "$previous" ]] && start_release "$previous"; then
    echo 'H4_STAGE rolled-back'
  elif [[ -n "$previous" ]]; then
    echo 'H4_ERROR rollback'
  fi
  exit 1
fi

if [[ -n "$PUBLIC_HOST" ]]; then
  echo 'H4_STAGE public-https'
  https_ready=false
  for attempt in {1..18}; do
    if curl --fail --silent --max-time 5 --resolve "$PUBLIC_HOST:443:127.0.0.1" \
        "https://$PUBLIC_HOST/health" >/dev/null; then
      https_ready=true
      break
    fi
    sleep 5
  done
  if [[ "$https_ready" != true ]]; then
    echo 'H4_ERROR public-https'
    if [[ -n "$previous" ]] && start_release "$previous"; then
      echo 'H4_STAGE rolled-back'
    elif [[ -n "$previous" ]]; then
      echo 'H4_ERROR rollback'
    fi
    exit 1
  fi
fi
if [[ ${DISCORD_ENABLED:-} != true ]]; then
  compose_release "$release" --profile discord stop discord-service >/dev/null 2>&1
fi

printf '%s\n' "$PUBLIC_HOST" > "$root/public-host"
ln -s "$release" "$release/current"
mv -Tf "$release/current" "$root/current"
echo "H4_READY $RELEASE_SHA"
