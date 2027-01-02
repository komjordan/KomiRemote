#!/usr/bin/env bash
# Intel macOS runtime for the Flutter build and the manual macOS workflow.
#
# Homebrew stopped publishing Intel bottles in September 2026 (Tier 3).
# A Homebrew LLVM install then compiles from source and can sit for hours.
# Apple libclang from Xcode or the Command Line Tools is enough for bindgen.
# create-dmg is installed from a pinned commit, outside Homebrew, so the
# script stays writable for the later sed edit. pkg-config is taken from the
# runner image, or from pkgconf, and is never compiled here.
#
# Apple silicon jobs do not call this script. They still use Homebrew bottles.

set -euo pipefail

CREATE_DMG_COMMIT=a2b71d0fda6d0df2a86dc7f67082d4d73e84c59f
CREATE_DMG_URL="https://github.com/create-dmg/create-dmg/archive/${CREATE_DMG_COMMIT}.tar.gz"
CREATE_DMG_SHA256=36577b966f16c12dd78d5bb5107c2ae3d069b044226b6ebbffa6a434ce142d0a

# Print the directory that contains libclang.dylib, or nothing when it is absent.
# Prefer the selected Xcode toolchain, then the selected Command Line Tools,
# then any other installed Xcode, then the Command Line Tools path.
find_libclang_dir() {
  local developer_dir="$1"
  local clt_dir="$2"
  local applications_dir="${3:-/Applications}"
  local candidate=""
  local app=""

  if [ -n "$developer_dir" ]; then
    candidate="${developer_dir}/Toolchains/XcodeDefault.xctoolchain/usr/lib"
    if [ -e "${candidate}/libclang.dylib" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
    if [ -e "${developer_dir}/usr/lib/libclang.dylib" ]; then
      printf '%s\n' "${developer_dir}/usr/lib"
      return 0
    fi
  fi

  for app in "${applications_dir}/Xcode"*.app; do
    if [ -d "$app" ]; then
      candidate="${app}/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib"
      if [ -e "${candidate}/libclang.dylib" ]; then
        printf '%s\n' "$candidate"
        return 0
      fi
    fi
  done

  if [ -e "${clt_dir}/libclang.dylib" ]; then
    printf '%s\n' "$clt_dir"
    return 0
  fi
  return 1
}

# Record LIBCLANG_PATH in GITHUB_ENV and refuse a library that is not Mach-O x86_64.
# clang-sys reads LIBCLANG_PATH as the directory that contains libclang.dylib.
publish_libclang() {
  local libdir="$1"
  local dylib="${libdir}/libclang.dylib"
  local resolved=""
  local kind=""
  local exported=""

  test -e "$dylib"
  resolved="$(readlink -f "$dylib")"
  test -e "$resolved"
  kind="$(/usr/bin/file -b "$resolved")"
  printf '%s\n' "$kind"
  case "$kind" in
    *Mach-O*) ;;
    *)
      echo "libclang is not a Mach-O library: $kind" >&2
      exit 1
      ;;
  esac
  case "$kind" in
    *x86_64*) ;;
    *)
      echo "libclang is not an x86_64 library: $kind" >&2
      exit 1
      ;;
  esac

  printf 'LIBCLANG_PATH=%s\n' "$libdir" >> "$GITHUB_ENV"
  exported="$(grep '^LIBCLANG_PATH=' "$GITHUB_ENV" | tail -n 1 | cut -d= -f2-)"
  test "$exported" = "$libdir"
  test -e "${exported}/libclang.dylib"
  printf 'LIBCLANG_PATH=%s\n' "$exported"
}

install_libclang() {
  local developer_dir=""
  local libdir=""

  if developer_dir="$(xcode-select -p 2>/dev/null)"; then
    :
  else
    developer_dir=""
  fi
  libdir="$(find_libclang_dir "$developer_dir" "/Library/Developer/CommandLineTools/usr/lib" || true)"
  if [ -z "$libdir" ]; then
    echo "Apple libclang.dylib was not found in Xcode or the Command Line Tools." >&2
    exit 1
  fi
  publish_libclang "$libdir"
}

# Install create-dmg at CREATE_DMG_COMMIT into RUNNER_TEMP and prepend it to PATH.
# Layout matches an installed copy: bin/create-dmg and share/create-dmg/support.
# The repo sentinel is not copied, so the script does not look for support/ beside itself.
install_create_dmg() {
  local archive="${RUNNER_TEMP}/create-dmg-${CREATE_DMG_COMMIT}.tar.gz"
  local src="${RUNNER_TEMP}/create-dmg-${CREATE_DMG_COMMIT}"
  local prefix="${RUNNER_TEMP}/create-dmg"
  local resolved=""

  curl -fsSL -o "$archive" "$CREATE_DMG_URL"
  echo "${CREATE_DMG_SHA256}  ${archive}" | shasum -a 256 -c -
  rm -rf "$src" "$prefix"
  tar -xzf "$archive" -C "$RUNNER_TEMP"
  test -f "${src}/create-dmg"
  test -d "${src}/support"
  mkdir -p "${prefix}/bin" "${prefix}/share/create-dmg"
  cp "${src}/create-dmg" "${prefix}/bin/create-dmg"
  chmod u+w,a+x "${prefix}/bin/create-dmg"
  rm -f "${prefix}/bin/.this-is-the-create-dmg-repo"
  cp -R "${src}/support" "${prefix}/share/create-dmg/support"
  test -f "${prefix}/share/create-dmg/support/template.applescript"
  test -f "${prefix}/share/create-dmg/support/eula-resources-template.xml"
  grep -q "CDMG_VERSION='1.3.0'" "${prefix}/bin/create-dmg"
  resolved="$(readlink -f "${prefix}/bin/create-dmg")"
  test -w "$resolved"
  test -x "$resolved"
  test -w "$(dirname "$resolved")"
  if [ -e "${prefix}/bin/.this-is-the-create-dmg-repo" ]; then
    echo "create-dmg sentinel must not sit beside the installed script." >&2
    exit 1
  fi
  echo "${prefix}/bin" >> "$GITHUB_PATH"
  printf 'create-dmg installed at %s\n' "$resolved"
}

# Use an existing pkg-config. If the image only has pkgconf, expose it under that name.
# Never ask Homebrew to build pkg-config from source.
install_pkg_config() {
  local pkgconf_bin=""
  local bindir=""

  if command -v pkg-config >/dev/null 2>&1; then
    printf 'pkg-config is already installed: %s\n' "$(command -v pkg-config)"
    pkg-config --version
    return 0
  fi
  if command -v pkgconf >/dev/null 2>&1; then
    pkgconf_bin="$(command -v pkgconf)"
    bindir="${RUNNER_TEMP}/pkg-config-bin"
    mkdir -p "$bindir"
    ln -sfn "$pkgconf_bin" "${bindir}/pkg-config"
    test -x "${bindir}/pkg-config"
    "${bindir}/pkg-config" --version
    echo "$bindir" >> "$GITHUB_PATH"
    echo "pkg-config provided by pkgconf without a Homebrew install."
    return 0
  fi
  echo "pkg-config is missing. Refusing to compile it with Homebrew on Intel." >&2
  exit 1
}

verify_libclang() {
  local resolved=""
  local kind=""

  test -n "${LIBCLANG_PATH:-}"
  test -e "${LIBCLANG_PATH}/libclang.dylib"
  resolved="$(readlink -f "${LIBCLANG_PATH}/libclang.dylib")"
  test -e "$resolved"
  kind="$(/usr/bin/file -b "$resolved")"
  printf '%s\n' "$kind"
  case "$kind" in
    *Mach-O*) ;;
    *)
      echo "libclang is not a Mach-O library: $kind" >&2
      exit 1
      ;;
  esac
  case "$kind" in
    *x86_64*) ;;
    *)
      echo "libclang is not an x86_64 library: $kind" >&2
      exit 1
      ;;
  esac
}

# The dmg steps resolve create-dmg with readlink -f and edit that file with sed.
verify_create_dmg() {
  local create_dmg=""

  command -v create-dmg >/dev/null
  create_dmg="$(readlink -f "$(command -v create-dmg)")"
  test -w "$create_dmg"
  test -x "$create_dmg"
  test -w "$(dirname "$create_dmg")"
  sed -i -e 's/MAXIMUM_UNMOUNTING_ATTEMPTS=3/MAXIMUM_UNMOUNTING_ATTEMPTS=7/' "$create_dmg"
}

verify_pkg_config() {
  command -v pkg-config >/dev/null
  pkg-config --version
}

verify_runtime() {
  verify_libclang
  verify_create_dmg
  verify_pkg_config
}

require_runner_files() {
  if [ -z "${RUNNER_TEMP:-}" ] || [ -z "${GITHUB_ENV:-}" ] || [ -z "${GITHUB_PATH:-}" ]; then
    echo "RUNNER_TEMP, GITHUB_ENV, and GITHUB_PATH must be set." >&2
    exit 1
  fi
}

main() {
  if [ "$(uname -s)" != "Darwin" ]; then
    echo "This runtime installer is for macOS. Current system: $(uname -s)." >&2
    exit 1
  fi
  if [ "$(uname -m)" != "x86_64" ]; then
    echo "This runtime installer is for Intel macOS (x86_64). Current machine: $(uname -m)." >&2
    exit 1
  fi
  if [ "${1:-}" = "--verify" ]; then
    verify_runtime
    return 0
  fi
  if [ -n "${1:-}" ]; then
    echo "Unknown argument: $1" >&2
    exit 1
  fi
  require_runner_files
  install_libclang
  install_create_dmg
  install_pkg_config
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi
