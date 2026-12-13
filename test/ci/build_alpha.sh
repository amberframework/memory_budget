#!/usr/bin/env bash
set -euo pipefail
work=${1:?supply the overlay scratch directory}
cd "$work/11"
commit=4dfa742dbdb623b89a1d8f8cd7da0c5df4be90ae
export CRYSTAL="$work/bootstrap/libexec/agent-crystal-bin"
export CRYSTAL_LIBRARY_PATH="$work/bootstrap/libexec/gc/lib"
export CRYSTAL_CACHE_DIR="$work/build-cache"
export LLVM_CONFIG
LLVM_CONFIG="$(brew --prefix llvm@21)/bin/llvm-config"
test "$("$LLVM_CONFIG" --version)" = 21.1.8
case "$(uname -s)" in
  Darwin) timing=(-l) ;;
  Linux)
    timing=(-v)
    export LD_LIBRARY_PATH
    LD_LIBRARY_PATH="$("$LLVM_CONFIG" --libdir)"
    echo "LD_LIBRARY_PATH=$LD_LIBRARY_PATH" >> "$GITHUB_ENV"
    ;;
esac
"$CRYSTAL" --version
# Keep the installed source tree pristine. make writes llvm_ext.o under src.
mkdir -p "$work/bin"
cp -R src "$work/stdlib"
/usr/bin/time "${timing[@]}" make crystal threads=1 FLAGS=--no-debug \
  CRYSTAL_CONFIG_BUILD_COMMIT="$commit" CRYSTAL_CONFIG_PATH="$work/stdlib" \
  CRYSTAL_CONFIG_LIBRARY_PATH="$CRYSTAL_LIBRARY_PATH"
install -m 755 .build/crystal "$work/bin/crystal-alpha"
"$work/bin/crystal-alpha" --version | tee "$work/version"
grep -F "Crystal 1.22.3 [$commit]" "$work/version"
shasum -a 256 "$work/bin/crystal-alpha"
