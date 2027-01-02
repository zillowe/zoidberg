#!/bin/bash
# Builds opencode's web UI (packages/desktop/apps/web) into target/web, from
# packages/desktop, as Arch Linux's build-web.sh: what upstream's
# scripts/web.ps1 does, without PowerShell, and without splitting the
# module and shrinking it with Binaryen.
set -euo pipefail

unset RUSTFLAGS
wasm=wasm32-unknown-unknown
out=target/$wasm/release-thin
web=target/web

# build_module NAME TOOLS MEMORY: one of the helper modules, with the most
# memory it may use in MiB.
build_module() {
	RUSTFLAGS="-C link-arg=--max-memory=$(($3 * 1024 * 1024))" \
		cargo build --frozen --release --target "$wasm" --target-dir target \
		--manifest-path "$2/$1-wasm/Cargo.toml"
	cp "target/$wasm/release/${1}_wasm.wasm" "$web/$1.wasm"
}

cargo build --frozen --profile release-thin -p opencode-web --lib --target "$wasm" \
	--config 'profile.release-thin.opt-level="z"' \
	--config 'target.wasm32-unknown-unknown.rustflags=["-C","link-arg=-zstack-size=2097152"]'

rm -rf "$web"
wasm-bindgen --target web --out-dir "$web" --out-name app --no-typescript "$out/opencode_web.wasm"
bun scripts/web-warm.mjs "$web/app_bg.wasm" apps/web/warm.txt

build_module mermaid rune/tools 64
build_module spell rune/tools 256
build_module terminal tools 256

install -Dm644 -t "$web/plugins" "$out"/build/opencode-desktop/*/out/web-plugins/*.psbcpack
install -Dm644 -t "$web/assets" features/settings/assets/anomaly-brush.svg.body
install -Dm644 -t "$web/math" rune/crates/rune-kit-core/assets/math/*.deflate
cp rune/crates/rune-highlights/vendor/highlights.wasm LICENSE THIRD_PARTY_NOTICES.md "$web/"
cp -R apps/web/{fonts,spell,pwa/*} apps/desktop/assets/{sounds,themes.json} "$web/"
cp apps/desktop/assets/fonts/{*-LICENSE.txt,OpenMono-OFL.txt} "$web/fonts/"

bun scripts/web-i18n.mjs "$web/i18n"
bun scripts/web-icons.mjs rune/themes/opencode "$web/icons"
bun scripts/web-page.mjs "$web"
