#!/usr/bin/env bash
# The incremental-11 release is source only. Bootstrap it with the previous
# Alpha bottle and use that bottle's standard library for the -10 check.
set -euo pipefail
work=${1:?supply a fresh scratch directory}
[[ ${OVERLAY_RUNNER:-} == github-hosted ]] || { echo "Use a fresh GitHub-hosted runner" >&2; exit 1; }
mkdir "$work"
cd "$work"

fetch() {
  curl -fsSL --retry 3 "$1" -o "$2"
  echo "$3  $2" | shasum -a 256 -c -
}

version=1.22.3-incremental-11
archive=crystal-alpha-$version.tar.gz
fetch "https://github.com/crimson-knight/crystal/releases/download/v$version/$archive" "$archive" \
  d407825c860b4df605c75407257ba46421a47e73346e33c499997da677270637
mkdir 11
tar -xzf "$archive" --strip-components=1 -C 11

# Native floor, and both sides of the wasm32 Asyncify.run_finalizer change.
while read -r number commit sha; do
  fetch "https://codeload.github.com/crimson-knight/crystal/tar.gz/$commit" "$number.tar.gz" "$sha"
  mkdir "$number"
  tar -xzf "$number.tar.gz" --strip-components=1 -C "$number" "crystal-$commit/src"
done <<'SOURCES'
1 8ccce497524ef3e35fdc48c487854ab0743b0541 e154c2b07a9dcd62af4ff18cb2649ffd77a62921261a017a5160a4da39929e47
8 a7c844b412c039460665d0d6e41ab57b162cf8c3 10b2a6dfdf1055c590906f3e1b374eedd2568401e2d6b91c7fddbd0ca287ae13
9 63ec60fcf7c4601169dc83d28faae346edf14e3d e65880e00483808a4066df1da52f5756baffbde11500c6bf26d0eec4ffd5250e
SOURCES

# Use the immutable GHCR blobs so a formula update cannot select a newer LLVM.
case "$(uname -sm)" in
  "Darwin arm64")
    tag=arm64_tahoe
    bottle_sha=d5684f9c8784a02c3272aa88c5536c5d0711f0e3b4d34865b003f771536a68ee
    ;;
  "Linux x86_64")
    tag=x86_64_linux
    bottle_sha=07df945fd39a777dd93dfd3a1c514ea2f206ebd33d27cdfd3fe9d8367f57fb9e
    ;;
  *) echo "Unsupported overlay runner" >&2; exit 1 ;;
esac
# Homebrew can read standard input during installation. Keep the pins on a separate descriptor.
while read -r platform formula revision digest <&3; do
  [[ $platform == "$tag" ]] || continue
  bottle="$formula--$revision.$tag.bottle.tar.gz"
  curl -fsSL --retry 3 -H 'Authorization: Bearer QQ==' -o "$bottle" \
    "https://ghcr.io/v2/homebrew/core/${formula//@//}/blobs/sha256:$digest"
  echo "$digest  $bottle" | shasum -a 256 -c -
  if brew list --versions "$formula" >/dev/null 2>&1; then
    brew uninstall --force --ignore-dependencies "$formula"
  fi
  brew install --ignore-dependencies "$work/$bottle"
  test "$(brew list --versions "$formula")" = "$formula $revision"
done 3<<'BOTTLES'
arm64_tahoe lz4 1.11.1 9ab0175d769ca830f573defafb22b020f3e9b4e0862ee6ee9f47e0b46a29468d
arm64_tahoe xz 5.8.5 58830f1135725271937d2a70246d6dfc63dc87212a55d0722709798f9a12686a
arm64_tahoe zstd 1.6.0 406c93bb4ed7d09e857ba4d00e30fb72c2f6e7d610bd5e888a498b9269c957c4
arm64_tahoe llvm@21 21.1.8_1 aef68da81e94be677a2260d4901f156b54e70fbde69a92c0b47d28573eca0f8e
arm64_tahoe pkgconf 3.0.11 84d9b76f2382bca438590bb86a0e1d464147ec70d0bc9a20c25b665c29535aa3
x86_64_linux lz4 1.11.1 f89740f8da822dda3870cefc3993db46d721944f4c8eb10755aee79ec5b0706e
x86_64_linux xz 5.8.5 60fa9e09e59eef224c09287035db7e09c36820b8bf876cf4d6ac8657541de4e3
x86_64_linux zlib-ng-compat 2.3.3_1 b8d7e8802092be9ecc516a0a43f35da61f3a83c73ba2e65b55419195a7ce7718
x86_64_linux zstd 1.6.0 f9fb6295ab9b8cbaef315f84ed29b42b86e4d54848d67153b2373b9d9a5dab47
x86_64_linux ncurses 6.6 12c037b176c3300398cc53f0f278ba14195ae525cb6188dc085fd07236e5db48
x86_64_linux libedit 20260512-3.1 4d9a605075987c2f832b9caa24b1a5b56dee88ae662cb6a4efee375fce1d8dcf
x86_64_linux libffi 3.8.3 9d07d36474c86dff6294f97117eca1af4d8bc97cdf4e9480a7f8f0e8cca6a39c
x86_64_linux llvm@21 21.1.8_1 b133e6bc26a1c352f3280ed27510617986881da02ed5593354b48e9bb9050956
x86_64_linux pkgconf 3.0.11 4657c8c704d846d6b2a0b7e3a7d44513c7f9fe22721debe1a6292b02226f7c62
BOTTLES

# Bottle hashes from crimson-knight/homebrew-agent-crystal at
# 0f9253ae5b38c046ae06eebb09461812cb59d69a.
bootstrap=agent-crystal-1.22.3-incremental-10
file=$bootstrap.$tag.bottle.1.tar.gz
fetch "https://github.com/crimson-knight/homebrew-agent-crystal/releases/download/$bootstrap/$file" "$file" "$bottle_sha"
mkdir bootstrap
tar -xzf "$file" --strip-components=2 -C bootstrap
ln -s "$work/bootstrap/share/agent-crystal" 10
if [[ $tag == arm64_tahoe ]]; then
  install_name_tool -change '@@HOMEBREW_PREFIX@@/opt/llvm@21/lib/libLLVM.dylib' \
    "$(brew --prefix llvm@21)/lib/libLLVM.dylib" bootstrap/libexec/agent-crystal-bin
  codesign -fs - bootstrap/libexec/agent-crystal-bin
else
  # The unpoured Linux bottle has @@HOMEBREW_PREFIX@@/lib/ld.so as its
  # interpreter. Relocate it to the x86-64 runner's loader and pinned LLVM.
  fetch https://github.com/NixOS/patchelf/releases/download/0.18.0/patchelf-0.18.0-x86_64.tar.gz \
    patchelf.tar.gz ce84f2447fb7a8679e58bc54a20dc2b01b37b5802e12c57eece772a6f14bf3f0
  tar -xzf patchelf.tar.gz ./bin/patchelf
  bin/patchelf --set-interpreter /lib64/ld-linux-x86-64.so.2 \
    --set-rpath "$(brew --prefix llvm@21)/lib" bootstrap/libexec/agent-crystal-bin
fi
