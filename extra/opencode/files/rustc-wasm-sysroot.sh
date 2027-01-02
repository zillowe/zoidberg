#!/bin/sh
# A RUSTC_WRAPPER for @extra/opencode's web UI, as @extra/fluxer's: cargo
# runs it as `rustc-wasm-sysroot.sh rustc <args>`. Compilations for
# wasm32-unknown-unknown get the sysroot holding Rust's standard library
# for that target (ZOI_WASM_SYSROOT, built by the recipe); everything else
# runs on the system sysroot unchanged.
rustc="$1"
shift
for arg in "$@"; do
	case "$arg" in
	wasm32-unknown-unknown | --target=wasm32-unknown-unknown)
		exec "$rustc" --sysroot "$ZOI_WASM_SYSROOT" "$@"
		;;
	esac
done
exec "$rustc" "$@"
