image_namespace := "ghcr.io/huntedraven7/kyanite"
profiles := env("BUILD_PROFILES", "base,bootc")
filesystem := env("BUILD_FILESYSTEM", "ext4")
image_full := env("IMAGE_FULL", "ghcr.io/huntedraven7/kyanite-base:latest")

# Build the requested profile together with the bootc output profile.
build profile=profiles:
    #!/usr/bin/env bash
    set -euo pipefail
    selected=""
    IFS=, read -ra requested <<< "{{profile}}"
    for entry in "${requested[@]}"; do
        entry="${entry//[[:space:]]/}"
        if [[ -z "$entry" || "$entry" == "bootc" ]]; then
            continue
        fi
        selected+="${selected:+,}$entry"
    done
    mkdir -p packages/repo
    mkosi --profile="${selected},bootc" build

build-base:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p packages/repo
    mkosi --profile=base,bootc build

build-workstation:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p packages/repo
    mkosi --profile=workstation,bootc build

load:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -n "${KYANITE_LOAD_PATH:-}" ]]; then
        podman load -i "$KYANITE_LOAD_PATH"
    else
        podman load -i "$(find mkosi.output -maxdepth 1 -type d -name 'kyanite-base_*' | sort -nr | head -n1)"
    fi

lint:
    #!/usr/bin/env bash
    set -euo pipefail
    IMAGE="{{image_full}}"
    podman run --rm --entrypoint=bootc "$IMAGE" container lint

# Run an arbitrary bootc subcommand inside the built image.
_bootc *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    podman run --rm --entrypoint=bootc "{{image_full}}" {{ARGS}}

generate-image:
    #!/usr/bin/env bash
    set -euo pipefail
    podman run --rm --privileged \
        -v "$PWD/mkosi.output:/output" \
        quay.io/containers/bootc-image-builder:latest \
        --rootfs {{filesystem}} --type disk \
        --imgref "{{image_namespace}}/kyanite-base:latest" \
        "{{image_full}}"

rechunk:
    #!/usr/bin/env bash
    set -euo pipefail
    podman run --rm --privileged \
        -v "$PWD/mkosi.output:/output" \
        "{{image_full}}" bootc image rechunk \
        --rootfs {{filesystem}} --output /output

packages:
    #!/usr/bin/env bash
    set -euo pipefail
    # build-all.sh discovers packages itself and inherits the caller's
    # KYANITE_* environment (builder image, output root, architecture).
    exec scripts/packages/build-all.sh

cache-setup:
    build_scripts/cache/setup-pacman-cache.sh

cache-sync profile="base":
    build_scripts/cache/sync-pacman-cache.sh {{profile}}

check:
    mkdir -p packages/repo
    mkosi cat-config --debug --profile=base,bootc
    mkosi cat-config --debug --profile=workstation,bootc
    just test

test:
    bats tests/bats
    pytest -q tests/pytest

clean:
    rm -rf mkosi.output/ mkosi.cache/ mkosi.tools/ mkosi.builddir/ mkosi.version mkosi.local/ .cache/
