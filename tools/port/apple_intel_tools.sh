#!/bin/bash
# Reuse the hosted Intel runner's LLVM and install the matching release protoc.
set -euo pipefail

llvm_bin="$(brew --prefix llvm@20)/bin"
for tool in llvm-objcopy llvm-nm llvm-ar; do
    "$llvm_bin/$tool" --version
done

protoc_archive="$RUNNER_TEMP/protoc-37.0-osx-x86_64.zip"
protoc_dir="$RUNNER_TEMP/protoc-37.0"
curl --fail --silent --show-error --location --retry 3 \
    https://github.com/protocolbuffers/protobuf/releases/download/v37.0/protoc-37.0-osx-x86_64.zip \
    --output "$protoc_archive"
printf '%s  %s\n' 2ae4e1a0ca71e5739b744671869cce9fde774191d49da2fe88a945c2f8429cea "$protoc_archive" | shasum -a 256 -c
mkdir -p "$protoc_dir"
unzip -q "$protoc_archive" -d "$protoc_dir"
"$protoc_dir/bin/protoc" --version
printf '%s\n%s\n' "$llvm_bin" "$protoc_dir/bin" >> "$GITHUB_PATH"
