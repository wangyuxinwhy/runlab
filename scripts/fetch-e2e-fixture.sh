#!/usr/bin/env bash

set -euo pipefail

fail() {
    echo "fetch-e2e-fixture: $*" >&2
    exit 1
}

sha256_file() {
    local file_path="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$file_path" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$file_path" | awk '{print $1}'
    else
        openssl dgst -sha256 "$file_path" | awk '{print $NF}'
    fi
}

sha256_stdin() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 | awk '{print $1}'
    else
        openssl dgst -sha256 | awk '{print $NF}'
    fi
}

architecture=""
output_directory=""
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --architecture) architecture="$2"; shift 2 ;;
        --output) output_directory="$2"; shift 2 ;;
        *) fail "unknown argument: $1" ;;
    esac
done

[[ -n "$architecture" ]] || fail "--architecture is required"
[[ -n "$output_directory" ]] || fail "--output is required"

alpine_branch="v3.22"
alpine_version="3.22.8"
case "$architecture" in
    x86_64)
        oci_architecture="amd64"
        archive_name="alpine-minirootfs-${alpine_version}-x86_64.tar.gz"
        expected_sha256="2d7f46af9b7e86ad64ebeba3fe9b75b62dd5b259e708afb2ab21268f627696e5"
        ;;
    aarch64)
        oci_architecture="arm64"
        archive_name="alpine-minirootfs-${alpine_version}-aarch64.tar.gz"
        expected_sha256="36091efacd083c1cf5a8c837272530bff4fc72db1fbfdef559f52de0d890bca4"
        ;;
    *) fail "unsupported architecture: $architecture" ;;
esac

staging_root="$(mktemp -d "${TMPDIR:-/tmp}/runlab-e2e-fixture.XXXXXX")"
trap 'rm -rf "$staging_root"' EXIT HUP INT TERM

layer_file="$staging_root/$archive_name"
curl --proto '=https' --tlsv1.2 --fail --location --silent --show-error \
    --output "$layer_file" \
    "https://dl-cdn.alpinelinux.org/alpine/${alpine_branch}/releases/${architecture}/${archive_name}"

layer_sha256="$(sha256_file "$layer_file" | tr 'A-F' 'a-f')"
[[ "$layer_sha256" == "$expected_sha256" ]] || fail "Alpine minirootfs checksum mismatch"
layer_size="$(wc -c < "$layer_file" | tr -d '[:space:]')"
diff_id="$(gzip -dc "$layer_file" | sha256_stdin | tr 'A-F' 'a-f')"

mkdir -p "$output_directory/blobs/sha256"
cp "$layer_file" "$output_directory/blobs/sha256/$layer_sha256"

config_file="$staging_root/config.json"
printf '{"architecture":"%s","os":"linux","config":{"Env":["PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"],"Cmd":["/bin/sh"],"WorkingDir":"/"},"rootfs":{"type":"layers","diff_ids":["sha256:%s"]}}' \
    "$oci_architecture" "$diff_id" > "$config_file"
config_sha256="$(sha256_file "$config_file" | tr 'A-F' 'a-f')"
config_size="$(wc -c < "$config_file" | tr -d '[:space:]')"
cp "$config_file" "$output_directory/blobs/sha256/$config_sha256"

manifest_file="$staging_root/manifest.json"
printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[{"mediaType":"application/vnd.oci.image.layer.v1.tar+gzip","digest":"sha256:%s","size":%s}]}' \
    "$config_sha256" "$config_size" "$layer_sha256" "$layer_size" > "$manifest_file"
manifest_sha256="$(sha256_file "$manifest_file" | tr 'A-F' 'a-f')"
manifest_size="$(wc -c < "$manifest_file" | tr -d '[:space:]')"
cp "$manifest_file" "$output_directory/blobs/sha256/$manifest_sha256"

printf '{"imageLayoutVersion":"1.0.0"}\n' > "$output_directory/oci-layout"
printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.index.v1+json","manifests":[{"mediaType":"application/vnd.oci.image.manifest.v1+json","digest":"sha256:%s","size":%s}]}\n' \
    "$manifest_sha256" "$manifest_size" > "$output_directory/index.json"

printf '%s\n' "$output_directory"
