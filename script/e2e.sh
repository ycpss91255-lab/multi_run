#!/bin/sh
set -eu

tag="multi-run-e2e:$$-$(od -An -N8 -tx1 /dev/urandom | tr -d ' ')"
cleanup() {
    rc=$?
    docker image rm "$tag" >/dev/null 2>&1 || true
    if [ "$rc" -ne 0 ]; then
        echo "E2E FAIL"
        exit 1
    fi
    echo "E2E PASS"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
cd "${0%/*}/.."
image=$(docker build -q -t "$tag" test/e2e)
docker run --rm --privileged -i --label multi-run.e2e \
    --mount "type=bind,src=$PWD,dst=/source,readonly" \
    --entrypoint bash "$image" -s <<'BASH'
set -euo pipefail
{
cp -a /source/{init.sh,run.sh,stop.sh,script,example} .
source example/expected.env

dockerd --storage-driver=vfs >/tmp/dockerd.log 2>&1 &
for attempt in {1..30}; do
    docker info >/dev/null 2>&1 && break
    sleep 1
done
docker info >/dev/null 2>&1 || { cat /tmp/dockerd.log >&2; exit 1; }

./init.sh --add example/repo_a example/repo_b
list_rc=0
listing=$(./init.sh --list) || list_rc=$?
registered=$(printf '%s\n' "$listing" | grep -c ' → ' || true)
./init.sh
names=$(python3 -c 'import yaml, sys; print(*yaml.safe_load(sys.stdin)["services"], sep="\n")' < .multi_compose.yaml)
mapfile -t services <<< "$names"

./run.sh
up=$(docker ps -q --filter status=running | wc -l)
./stop.sh
left=$(docker ps -aq | wc -l)

result=0
check_count() {
    printf '%s  %s / %s / 0\n' "$1" "$2" "$3"
    [[ "$2" == "$3" ]] || result=1
}

check_count REGISTERED "$registered" "$REGISTERED"
check_count LIST_RC "$list_rc" "$LIST_RC"
check_count SERVICES "${#services[@]}" "$SERVICES"
for name in "${services[@]}"; do
    printf 'SERVICE_NAME  %s / %s / regex\n' "$name" "$SERVICE_NAME_REGEX"
    [[ "$name" =~ $SERVICE_NAME_REGEX ]] || result=1
done
check_count UP_AFTER_RUN "$up" "$UP_AFTER_RUN"
check_count LEFT_AFTER_STOP "$left" "$LEFT_AFTER_STOP"
exit "$result"
}
BASH
