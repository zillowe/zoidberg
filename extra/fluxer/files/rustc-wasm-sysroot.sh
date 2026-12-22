#!/bin/sh
# A RUSTC_WRAPPER for @extra/fluxer's build: cargo runs it as
# `rustc-wasm-sysroot.sh rustc <args>`. Compilations for
# wasm32-unknown-unknown get the sysroot holding Rust's standard library
# for that target (ZOI_WASM_SYSROOT, which @core/rust does not ship);
# everything else runs on the system sysroot unchanged. A wrapper, not
# RUSTFLAGS, so the per-target flags Fluxer's build sets itself
# (CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_RUSTFLAGS) still apply.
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
