#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

setup() {
    load "${BATS_TEST_DIRNAME}/test_helper"
    REPO_ROOT="/source"
    # Clean up workspace symlinks between tests
    find "${REPO_ROOT}/workspace/" -type l -delete 2>/dev/null || true
    rm -f "${REPO_ROOT}/.multi_compose.yaml" "${REPO_ROOT}/.multi_compose.yaml.pending" "${REPO_ROOT}/.multi_state"
}

# ════════════════════════════════════════════════════════════════════
# File existence + executable
# ════════════════════════════════════════════════════════════════════

@test "init.sh exists and is executable" {
    assert [ -f "${REPO_ROOT}/init.sh" ]
    assert [ -x "${REPO_ROOT}/init.sh" ]
}

@test "run.sh exists and is executable" {
    assert [ -f "${REPO_ROOT}/run.sh" ]
    assert [ -x "${REPO_ROOT}/run.sh" ]
}

@test "exec.sh exists and is executable" {
    assert [ -f "${REPO_ROOT}/exec.sh" ]
    assert [ -x "${REPO_ROOT}/exec.sh" ]
}

@test "stop.sh exists and is executable" {
    assert [ -f "${REPO_ROOT}/stop.sh" ]
    assert [ -x "${REPO_ROOT}/stop.sh" ]
}

@test "status.sh exists and is executable" {
    assert [ -f "${REPO_ROOT}/status.sh" ]
    assert [ -x "${REPO_ROOT}/status.sh" ]
}

# ════════════════════════════════════════════════════════════════════
# Shell conventions: set -euo pipefail
# ════════════════════════════════════════════════════════════════════

@test "init.sh uses set -euo pipefail" {
    run grep "set -euo pipefail" "${REPO_ROOT}/init.sh"
    assert_success
}

@test "run.sh uses set -euo pipefail" {
    run grep "set -euo pipefail" "${REPO_ROOT}/run.sh"
    assert_success
}

@test "exec.sh uses set -euo pipefail" {
    run grep "set -euo pipefail" "${REPO_ROOT}/exec.sh"
    assert_success
}

@test "stop.sh uses set -euo pipefail" {
    run grep "set -euo pipefail" "${REPO_ROOT}/stop.sh"
    assert_success
}

@test "status.sh uses set -euo pipefail" {
    run grep "set -euo pipefail" "${REPO_ROOT}/status.sh"
    assert_success
}

# ════════════════════════════════════════════════════════════════════
# Help flag
# ════════════════════════════════════════════════════════════════════

@test "init.sh -h exits 0" {
    run bash "${REPO_ROOT}/init.sh" -h
    assert_success
}

@test "run.sh -h exits 0" {
    run bash "${REPO_ROOT}/run.sh" -h
    assert_success
}

@test "exec.sh -h exits 0" {
    run bash "${REPO_ROOT}/exec.sh" -h
    assert_success
}

@test "stop.sh -h exits 0" {
    run bash "${REPO_ROOT}/stop.sh" -h
    assert_success
}

@test "status.sh -h exits 0" {
    run bash "${REPO_ROOT}/status.sh" -h
    assert_success
}

@test "init.sh --list works" {
    run bash "${REPO_ROOT}/init.sh" --list
    assert_success
    assert_output --partial "Registered"
}

@test "init.sh -h prints usage" {
    run bash "${REPO_ROOT}/init.sh" -h
    assert_line --partial "Usage:"
}

# ════════════════════════════════════════════════════════════════════
# init.sh --add / --remove
# ════════════════════════════════════════════════════════════════════

@test "init.sh --add creates symlink in workspace/" {
    local test_dir="${BATS_TEST_TMPDIR}/fake_repo"
    mkdir -p "${test_dir}"
    WORKSPACE_DIR="${BATS_TEST_TMPDIR}/ws" run bash "${REPO_ROOT}/init.sh" --add "${test_dir}"
    assert_success
    assert [ -L "${BATS_TEST_TMPDIR}/ws/fake_repo" ]
}

@test "init.sh --remove deletes symlink from workspace/" {
    local ws_dir="${BATS_TEST_TMPDIR}/ws"
    mkdir -p "${ws_dir}"
    ln -sf /tmp "${ws_dir}/test_link"
    WORKSPACE_DIR="${ws_dir}" run bash "${REPO_ROOT}/init.sh" --remove test_link
    assert_success
    assert [ ! -L "${ws_dir}/test_link" ]
}

# ════════════════════════════════════════════════════════════════════
# lib.sh: _path_id
# ════════════════════════════════════════════════════════════════════

@test "_path_id generates unique ID from path" {
    skip "tested via bash -c below"
    source "${REPO_ROOT}/script/lib.sh"
    local test_dir="${BATS_TEST_TMPDIR}/fake_repo"
    mkdir -p "${test_dir}"
    echo "IMAGE_NAME=test_image" > "${test_dir}/.env"
    local result
    result="$(_path_id "${test_dir}")"
    assert [ -n "${result}" ]
    [[ "${result}" == test_image_* ]]
}

@test "_path_id reads IMAGE_NAME from .env.generated when present" {
    local d="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${d}"
    echo "IMAGE_NAME=from_env" > "${d}/.env"
    echo "IMAGE_NAME=from_generated" > "${d}/.env.generated"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _path_id '${d}'"
    assert_success
    assert_output --partial "from_generated_"
}

# ════════════════════════════════════════════════════════════════════
# lib.sh: _env_file (prefer .env.generated over .env, #17)
# ════════════════════════════════════════════════════════════════════

@test "_env_file prefers .env.generated when present" {
    local d="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${d}"
    : > "${d}/.env"
    : > "${d}/.env.generated"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _env_file '${d}'"
    assert_success
    assert_output "${d}/.env.generated"
}

@test "_env_file falls back to .env when no .env.generated" {
    local d="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${d}"
    : > "${d}/.env"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _env_file '${d}'"
    assert_success
    assert_output "${d}/.env"
}

# ════════════════════════════════════════════════════════════════════
# lib.sh: _setup_wrapper (probe new then legacy setup entry, #17)
# ════════════════════════════════════════════════════════════════════

@test "_setup_wrapper prefers new script/docker/setup.sh over legacy template path" {
    local d="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${d}/script/docker" "${d}/template/script/docker"
    : > "${d}/script/docker/setup.sh"
    : > "${d}/template/script/docker/setup.sh"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _setup_wrapper '${d}'"
    assert_success
    assert_output "${d}/script/docker/setup.sh"
}

@test "_setup_wrapper falls back to legacy template setup.sh" {
    local d="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${d}/template/script/docker"
    : > "${d}/template/script/docker/setup.sh"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _setup_wrapper '${d}'"
    assert_success
    assert_output "${d}/template/script/docker/setup.sh"
}

@test "_setup_wrapper fails when no setup entry exists" {
    local d="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${d}"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _setup_wrapper '${d}'"
    assert_failure
}

# ════════════════════════════════════════════════════════════════════
# lib.sh: _log / _error
# ════════════════════════════════════════════════════════════════════

@test "_log outputs [multi] prefix" {
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _log 'hello world'"
    assert_success
    assert_output "[multi] hello world"
}

@test "_error outputs ERROR prefix and exits 1" {
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _error 'something broke'"
    assert_failure
    assert_output --partial "[multi] ERROR: something broke"
}

# ════════════════════════════════════════════════════════════════════
# lib.sh: _get_workspace_paths
# ════════════════════════════════════════════════════════════════════

@test "_get_workspace_paths returns empty for empty workspace dir" {
    local ws="${BATS_TEST_TMPDIR}/empty_ws"
    mkdir -p "${ws}"
    run bash -c "WORKSPACE_DIR=${ws} source ${REPO_ROOT}/script/lib.sh; _get_workspace_paths"
    assert_success
    assert_output ""
}

@test "_get_workspace_paths returns symlink targets" {
    local ws="${BATS_TEST_TMPDIR}/ws_scan"
    local target="${BATS_TEST_TMPDIR}/fake_target"
    mkdir -p "${ws}" "${target}"
    ln -sf "${target}" "${ws}/my_repo"
    run bash -c "export WORKSPACE_DIR=${ws}; source ${REPO_ROOT}/script/lib.sh; WORKSPACE_DIR=${ws}; _get_workspace_paths"
    assert_success
    assert_output "${target}"
}

@test "_get_workspace_paths ignores non-symlinks" {
    local ws="${BATS_TEST_TMPDIR}/ws_mixed"
    local target="${BATS_TEST_TMPDIR}/real_target"
    mkdir -p "${ws}" "${target}" "${ws}/not_a_link"
    ln -sf "${target}" "${ws}/is_a_link"
    run bash -c "export WORKSPACE_DIR=${ws}; source ${REPO_ROOT}/script/lib.sh; WORKSPACE_DIR=${ws}; _get_workspace_paths"
    assert_success
    assert_output "${target}"
}

# ════════════════════════════════════════════════════════════════════
# init.sh --add: edge cases
# ════════════════════════════════════════════════════════════════════

@test "init.sh --add fails without arguments" {
    run bash "${REPO_ROOT}/init.sh" --add
    assert_failure
    assert_output --partial "Missing path"
}

@test "init.sh --add fails for non-existent path" {
    run bash "${REPO_ROOT}/init.sh" --add /nonexistent/path
    assert_failure
}

@test "init.sh --add reports already exists for duplicate" {
    local test_dir="${BATS_TEST_TMPDIR}/dup_repo"
    mkdir -p "${test_dir}"
    local ws="${BATS_TEST_TMPDIR}/ws_dup"
    WORKSPACE_DIR="${ws}" run bash "${REPO_ROOT}/init.sh" --add "${test_dir}"
    assert_success
    WORKSPACE_DIR="${ws}" run bash "${REPO_ROOT}/init.sh" --add "${test_dir}"
    assert_success
    assert_output --partial "Already exists"
}

# ════════════════════════════════════════════════════════════════════
# init.sh --remove: edge cases
# ════════════════════════════════════════════════════════════════════

@test "init.sh --remove fails without arguments" {
    run bash "${REPO_ROOT}/init.sh" --remove
    assert_failure
    assert_output --partial "Missing name"
}

@test "init.sh --remove fails for non-existent name" {
    local ws="${BATS_TEST_TMPDIR}/ws_rm"
    mkdir -p "${ws}"
    WORKSPACE_DIR="${ws}" run bash "${REPO_ROOT}/init.sh" --remove nonexistent
    assert_failure
    assert_output --partial "Not found"
}

# ════════════════════════════════════════════════════════════════════
# run.sh / stop.sh / status.sh: error without compose
# ════════════════════════════════════════════════════════════════════

@test "run.sh -h prints usage" {
    run bash "${REPO_ROOT}/run.sh" -h
    assert_line --partial "Usage:"
}

@test "stop.sh -h prints usage" {
    run bash "${REPO_ROOT}/stop.sh" -h
    assert_line --partial "Usage:"
}

@test "status.sh -h prints usage" {
    run bash "${REPO_ROOT}/status.sh" -h
    assert_line --partial "Usage:"
}

# ════════════════════════════════════════════════════════════════════
# _path_id (continued)
# ════════════════════════════════════════════════════════════════════

@test "_path_id falls back to dirname when no .env" {
    local test_dir="${BATS_TEST_TMPDIR}/no_env_repo"
    mkdir -p "${test_dir}"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _path_id ${test_dir}"
    assert_success
    assert_output --regexp "^no_env_repo_[0-9a-f]{4}$"
}

@test "_path_id generates different ID for same repo different ws" {
    local dir_a="${BATS_TEST_TMPDIR}/ws_a/docker_ros"
    local dir_b="${BATS_TEST_TMPDIR}/ws_b/docker_ros"
    mkdir -p "${dir_a}" "${dir_b}"
    echo "IMAGE_NAME=ros_noetic" > "${dir_a}/.env"
    echo "IMAGE_NAME=ros_noetic" > "${dir_b}/.env"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _path_id ${BATS_TEST_TMPDIR}/ws_a/docker_ros"
    id_a="${output}"
    run bash -c "source ${REPO_ROOT}/script/lib.sh; _path_id ${BATS_TEST_TMPDIR}/ws_b/docker_ros"
    id_b="${output}"
    assert [ "${id_a}" != "${id_b}" ]
}

# ════════════════════════════════════════════════════════════════════
# Integration tests (requires Docker daemon — DinD)
# ════════════════════════════════════════════════════════════════════

@test "full lifecycle: init → run → status → exec → stop with mock repo" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_repo"

    # Init (direct path mode)
    run bash "${REPO_ROOT}/init.sh" "${mock}"
    assert_success
    assert_output --partial "Generated"

    # Run
    run bash "${REPO_ROOT}/run.sh"
    assert_success

    # Status — should show running container and workspace path
    run bash "${REPO_ROOT}/status.sh"
    assert_success
    assert_output --partial "mock_repo"

    # Exec — run a command inside the container
    local svc_name
    svc_name=$(grep -oP 'mock_repo_[0-9a-f]+' "${REPO_ROOT}/.multi_compose.yaml" | head -1)
    run bash "${REPO_ROOT}/exec.sh" "${svc_name}" echo "hello from container"
    assert_success
    assert_output --partial "hello from container"

    # Stop
    run bash "${REPO_ROOT}/stop.sh"
    assert_success
}

@test "init.sh resolves interpolation vars from .env.generated (base #502)" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_repo_generated"

    run bash "${REPO_ROOT}/init.sh" "${mock}"
    assert_success
    assert_output --partial "Generated"

    # Interpolation must come from .env.generated (IMAGE_NAME=genimg), not the
    # comments-only .env -- which would leave vars empty and fall back to the
    # compose defaults (test/mock). The service id (from _path_id) and the
    # resolved image both carry genimg only when .env.generated was read.
    run cat "${REPO_ROOT}/.multi_compose.yaml"
    assert_success
    assert_output --partial "genimg"
}

@test "workspace scan mode: add → init (no args) → run → stop" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_repo"
    local test_ws="${BATS_TEST_TMPDIR}/ws_scan"
    mkdir -p "${test_ws}"

    # Add workspace via init.sh --add (using isolated workspace dir)
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --add "${mock}"
    assert_success

    # Init without args — should scan workspace/
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh"
    assert_success
    assert_output --partial "Generated"

    # Run
    run bash "${REPO_ROOT}/run.sh"
    assert_success

    # Stop
    run bash "${REPO_ROOT}/stop.sh"
    assert_success
}

@test "exec.sh fails without arguments" {
    run bash "${REPO_ROOT}/exec.sh"
    assert_failure
    assert_output --partial "ERROR"
}

@test "init.sh fails with invalid workspace path" {
    run bash "${REPO_ROOT}/init.sh" "/nonexistent/path"
    assert_failure
    assert_output --partial "Directory not found"
}

@test "init.sh fails for repo without .env and no setup.sh" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_no_env"
    run bash "${REPO_ROOT}/init.sh" "${mock}"
    assert_failure
    assert_output --partial "No .env"
}

@test "e2e: init.sh uses real template setup.sh to generate .env" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"
    [[ -d "${REPO_ROOT}/template" ]] || skip "template subtree not present"

    # Scaffold a template-based repo using real template/init.sh
    local fake_repo="${BATS_TEST_TMPDIR}/tmpl_repo"
    mkdir -p "${fake_repo}"
    cp -a "${REPO_ROOT}/template" "${fake_repo}/template"
    ( cd "${fake_repo}" && ./template/init.sh >/dev/null 2>&1 )

    # Verify template scaffold is complete and matches real repo layout
    assert [ -f "${fake_repo}/Dockerfile" ]
    assert [ -f "${fake_repo}/compose.yaml" ]
    assert [ -x "${fake_repo}/template/script/docker/setup.sh" ]
    assert [ ! -f "${fake_repo}/.env" ]

    # multi_run should auto-generate .env by calling template/script/docker/setup.sh
    run bash "${REPO_ROOT}/init.sh" "${fake_repo}"
    assert_success
    assert [ -f "${fake_repo}/.env" ]
    run grep -E '^IMAGE_NAME=' "${fake_repo}/.env"
    assert_success
}

@test "status.sh shows no active session when compose file missing" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"

    # Ensure no compose file
    rm -f "${REPO_ROOT}/.multi_compose.yaml"
    run bash "${REPO_ROOT}/status.sh"
    assert_success
    assert_output --partial "No active session"
}

@test "init.sh --list exits 0 and lists both registered repositories" {
    local test_ws="${BATS_TEST_TMPDIR}/workspace"
    local fixture="${REPO_ROOT}/test/fixture"
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --add "${fixture}/mock_repo"
    assert_success
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --add "${fixture}/mock_repo_b"
    assert_success

    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --list
    assert_line --regexp '\bmock_repo\b'
    assert_line --regexp '\bmock_repo_b\b'
    assert_success
}

@test "init.sh --list exits 0 for an empty workspace directory" {
    local test_ws="${BATS_TEST_TMPDIR}/workspace"
    mkdir -p "${test_ws}"
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --list
    assert_success
    assert_output --partial "(empty)"
}

@test "init.sh --list exits 0 for a missing workspace directory" {
    local test_ws="${BATS_TEST_TMPDIR}/workspace"
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --list
    assert_success
    assert_output --partial "(empty)"
}

@test "init.sh --list shows registered workspace" {
    local test_ws="${BATS_TEST_TMPDIR}/ws_list"
    mkdir -p "${test_ws}"
    ln -sf /tmp "${test_ws}/test_list_link"
    run env WORKSPACE_DIR="${test_ws}" bash "${REPO_ROOT}/init.sh" --list
    assert_success
    assert_output --partial "test_list_link"
}

@test "init.sh --list shows empty when workspace dir missing" {
    run env WORKSPACE_DIR="/nonexistent" bash "${REPO_ROOT}/init.sh" --list
    assert_success
    assert_output --partial "(empty)"
}

# ════════════════════════════════════════════════════════════════════
# Error-message regressions — message wording is part of the UX
# ════════════════════════════════════════════════════════════════════

# ════════════════════════════════════════════════════════════════════
# Network isolation: .multi_network.yaml
# ════════════════════════════════════════════════════════════════════

@test "init.sh -h shows network isolation section" {
    run bash "${REPO_ROOT}/init.sh" -h
    assert_line --partial "multi_network.yaml"
}

@test "init.sh generates networks section when .multi_network.yaml exists" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_repo"
    cat > "${REPO_ROOT}/.multi_network.yaml" <<'EOF'
groups:
  test_net:
    - mock_repo
EOF
    run bash "${REPO_ROOT}/init.sh" "${mock}"
    assert_success
    run grep "networks:" "${REPO_ROOT}/.multi_compose.yaml"
    assert_success
    run grep "test_net:" "${REPO_ROOT}/.multi_compose.yaml"
    assert_success
    rm -f "${REPO_ROOT}/.multi_network.yaml"
}

@test "init.sh preserves host mode for ungrouped containers" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_repo"
    # Empty groups — no container is grouped
    cat > "${REPO_ROOT}/.multi_network.yaml" <<'EOF'
groups:
  some_other: []
EOF
    run bash "${REPO_ROOT}/init.sh" "${mock}"
    assert_success
    # No top-level networks section should appear for ungrouped containers
    run grep "^networks:" "${REPO_ROOT}/.multi_compose.yaml"
    assert_failure
    rm -f "${REPO_ROOT}/.multi_network.yaml"
}

@test "init.sh rejects malformed .multi_network.yaml without leaving default networks" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local fixture="${REPO_ROOT}/test/fixture"
    run "${REPO_ROOT}/init.sh" --add "${fixture}/mock_repo" "${fixture}/mock_repo_b"
    assert_success

    printf '%s\n' 'groups: [' > "${REPO_ROOT}/.multi_network.yaml"
    run --separate-stderr "${REPO_ROOT}/init.sh"
    rm -f "${REPO_ROOT}/.multi_network.yaml"
    assert_failure
    [[ "${stderr}" == *ERROR* ]]
    [[ "${stderr}" == *.multi_network.yaml* ]]
    if [[ -f "${REPO_ROOT}/.multi_compose.yaml" ]]; then
        run grep -F 'default: null' "${REPO_ROOT}/.multi_compose.yaml"
        assert_failure 1
    fi
}

@test "init.sh rejects an unknown network member and blocks run.sh" {
    init_mock_session
    run "${REPO_ROOT}/init.sh" --add "${mock_repo}" "${REPO_ROOT}/test/fixture/mock_repo_b"
    assert_success

    printf '%s\n' 'groups: {n1: [mockrepo]}' > "${REPO_ROOT}/.multi_network.yaml"
    run --separate-stderr "${REPO_ROOT}/init.sh"
    echo "init.sh rc=${status}, stderr=${stderr}"
    assert_failure
    [[ "${stderr}" == *ERROR* ]]
    [[ "${stderr}" == *mockrepo* ]]
    [[ "${stderr}" == *.multi_network.yaml* ]]
    assert_run_blocked
}

@test "init.sh reports ERROR for an empty network member without a bash error" {
    init_mock_session
    run "${REPO_ROOT}/init.sh" --add "${mock_repo}" "${REPO_ROOT}/test/fixture/mock_repo_b"
    assert_success

    printf '%s\n' 'groups: {n1: [""]}' > "${REPO_ROOT}/.multi_network.yaml"
    run "${REPO_ROOT}/init.sh"
    assert_failure
    refute_output --partial "bad array subscript"
    assert_output --partial "ERROR"
}

@test "init.sh works normally without .multi_network.yaml" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local mock="${REPO_ROOT}/test/fixture/mock_repo"
    rm -f "${REPO_ROOT}/.multi_network.yaml"
    run bash "${REPO_ROOT}/init.sh" "${mock}"
    assert_success
    run grep "^networks:" "${REPO_ROOT}/.multi_compose.yaml"
    assert_failure
}

# ════════════════════════════════════════════════════════════════════
# Error-message regressions — message wording is part of the UX
# ════════════════════════════════════════════════════════════════════

@test "init.sh (no args, empty workspace) fails with 'No workspace found'" {
    local empty_ws="${BATS_TEST_TMPDIR}/empty_ws"
    mkdir -p "${empty_ws}"
    run env WORKSPACE_DIR="${empty_ws}" bash "${REPO_ROOT}/init.sh"
    assert_failure
    assert_output --partial "No workspace found"
}

@test "init.sh fails with 'No compose.yaml' when repo lacks compose.yaml" {
    local bare_repo="${BATS_TEST_TMPDIR}/bare_repo"
    mkdir -p "${bare_repo}"
    run bash "${REPO_ROOT}/init.sh" "${bare_repo}"
    assert_failure
    assert_output --partial "No compose.yaml"
}

@test "init.sh fails with 'Failed to resolve compose' on malformed compose.yaml" {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    local bad_repo="${BATS_TEST_TMPDIR}/bad_repo"
    mkdir -p "${bad_repo}"
    # Malformed YAML — docker compose config should fail
    printf 'services:\n  devel:\n    image: [unclosed\n' > "${bad_repo}/compose.yaml"
    echo "IMAGE_NAME=bad" > "${bad_repo}/.env"
    run bash "${REPO_ROOT}/init.sh" "${bad_repo}"
    assert_failure
    assert_output --partial "Failed to resolve compose"
}

init_mock_session() {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    export COMPOSE_PROJECT_NAME="reinit_${BATS_TEST_NUMBER}"
    mock_repo="${REPO_ROOT}/test/fixture/mock_repo"
    teardown() {
        rm -f "${REPO_ROOT}/.multi_network.yaml"
        if [[ -f "${REPO_ROOT}/.multi_compose.yaml" ]]; then
            docker compose -f "${REPO_ROOT}/.multi_compose.yaml" down
        fi
    }

    run "${REPO_ROOT}/init.sh" "${mock_repo}"
    assert_success
}

fail_network_init() {
    printf '%s\n' 'groups: [' > "${REPO_ROOT}/.multi_network.yaml"
    run "${REPO_ROOT}/init.sh" "${mock_repo}"
    assert_failure
    assert_output --partial "Failed to parse"
    assert_output --partial ".multi_network.yaml"
}

session_containers() {
    docker ps "$@" --quiet --filter "label=com.docker.compose.project=${COMPOSE_PROJECT_NAME}"
}

assert_run_blocked() {
    run --separate-stderr "${REPO_ROOT}/run.sh"
    local containers
    containers=$(session_containers --all)
    echo "run.sh rc=${status}, containers=${containers}, stderr=${stderr}"
    assert_failure
    [[ "${stderr}" == *ERROR* ]]
    [[ "${stderr}" == *./init.sh* ]]
    [[ "${stderr,,}" == *fail* ]]
    [[ -z "${containers}" ]]
}

@test "run.sh refuses to start after reinit fails on malformed network config" {
    init_mock_session
    fail_network_init
    assert_run_blocked
}

@test "run.sh refuses to start after reinit fails to resolve a repo compose file" {
    init_mock_session
    local bad_repo="${BATS_TEST_TMPDIR}/bad_repo"
    mkdir -p "${bad_repo}"
    printf 'services:\n  devel:\n    image: [unclosed\n' > "${bad_repo}/compose.yaml"
    echo "IMAGE_NAME=bad" > "${bad_repo}/.env"

    run "${REPO_ROOT}/init.sh" "${mock_repo}" "${bad_repo}"
    assert_failure
    assert_output --partial "Failed to resolve compose"
    assert_run_blocked
}

@test "stop.sh removes containers started before a failed reinit" {
    init_mock_session
    run "${REPO_ROOT}/run.sh"
    assert_success
    run session_containers
    assert_success
    refute_output ""

    fail_network_init
    run "${REPO_ROOT}/stop.sh"
    assert_success
    run session_containers --all
    assert_success
    assert_output ""
}

@test "run.sh starts containers after fixing network config and reinitializing" {
    init_mock_session
    fail_network_init
    rm -f "${REPO_ROOT}/.multi_network.yaml"
    run "${REPO_ROOT}/init.sh" "${mock_repo}"
    assert_success
    run "${REPO_ROOT}/run.sh"
    assert_success
    run session_containers
    assert_success
    refute_output ""
}

start_stop_session() {
    command -v docker >/dev/null 2>&1 || skip "Docker not available"
    docker info >/dev/null 2>&1 || skip "Docker daemon not running"

    export COMPOSE_PROJECT_NAME="stop_${BATS_TEST_NUMBER}"
    export WORKSPACE_DIR="${BATS_TEST_TMPDIR}/workspace"
    run "${REPO_ROOT}/init.sh" --add "$@"
    assert_success
    teardown() {
        if [[ -f "${BATS_TEST_TMPDIR}/original.yaml" ]]; then
            command docker compose -f "${BATS_TEST_TMPDIR}/original.yaml" down --remove-orphans
        fi
        rm -f "${REPO_ROOT}/.multi_compose.yaml" "${REPO_ROOT}/.multi_state" "${REPO_ROOT}/.multi_network.yaml"
    }
    if [[ -f "${BATS_TEST_TMPDIR}/groups.yaml" ]]; then
        cp "${BATS_TEST_TMPDIR}/groups.yaml" "${REPO_ROOT}/.multi_network.yaml"
    fi
    run "${REPO_ROOT}/init.sh"
    assert_success
    cp "${REPO_ROOT}/.multi_compose.yaml" "${BATS_TEST_TMPDIR}/original.yaml"

    run "${REPO_ROOT}/run.sh"
    assert_success
    run session_containers
    assert_success
    assert_equal "${#lines[@]}" "$#"
}

@test "stop.sh removes all project containers and networks after workspace shrink" {
    local fixture="${REPO_ROOT}/test/fixture"
    start_stop_session "${fixture}/mock_repo" "${fixture}/mock_repo_b"
    run "${REPO_ROOT}/init.sh" --remove mock_repo_b
    assert_success
    run "${REPO_ROOT}/init.sh"
    assert_success

    run "${REPO_ROOT}/stop.sh"
    assert_success
    run docker ps -a --filter "label=com.docker.compose.project=${COMPOSE_PROJECT_NAME}" --format '{{.Names}}'
    assert_success
    assert_output ""
    run docker network ls --filter "label=com.docker.compose.project=${COMPOSE_PROJECT_NAME}" --quiet
    assert_success
    assert_output ""
}

@test "stop.sh reports ERROR and keeps session files when down succeeds but containers remain" {
    start_stop_session "${REPO_ROOT}/test/fixture/mock_repo"
    docker() {
        if [[ "$1" == compose && " $* " == *" down "* ]]; then
            return 0
        fi
        command docker "$@"
    }
    export -f docker

    run "${REPO_ROOT}/stop.sh"
    assert_failure
    assert_output --partial "ERROR"
    assert [ -f "${REPO_ROOT}/.multi_compose.yaml" ]
    assert [ -f "${REPO_ROOT}/.multi_state" ]
}

@test "stop.sh removes all project networks after workspace shrink drops a network group" {
    local fixture="${REPO_ROOT}/test/fixture"
    cat > "${BATS_TEST_TMPDIR}/groups.yaml" <<'EOF'
groups:
  left: [mock_repo]
  right1: [mock_repo_b]
EOF
    start_stop_session "${fixture}/mock_repo" "${fixture}/mock_repo_b"
    local project_filter="label=com.docker.compose.project=${COMPOSE_PROJECT_NAME}"
    run docker network ls --filter "${project_filter}" --format '{{.Name}}'
    assert_success
    assert_line "${COMPOSE_PROJECT_NAME}_left"
    assert_line "${COMPOSE_PROJECT_NAME}_right1"

    run "${REPO_ROOT}/init.sh" --remove mock_repo_b
    assert_success
    printf '%s\n' 'groups: {left: [mock_repo]}' > "${REPO_ROOT}/.multi_network.yaml"
    run "${REPO_ROOT}/init.sh"
    assert_success
    run "${REPO_ROOT}/stop.sh"
    assert_success
    run docker network ls --filter "${project_filter}" --format '{{.Name}}'
    assert_success
    assert_output ""
}
