local version = ZOI.VERSION or "0.8.4"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Arch Linux's
-- PKGBUILD and Alpine Linux's APKBUILD (sha512). Upstream does not sign it.
local sha512 =
	"8e2021cc33058e086523799230d0cd6d51d48d08c89c972d51d8726cda0d916c8dca2581ca6e8a9219925197c797b55a3419099f06368816178848604fb030ae"

-- SIMDe, portable implementations of SIMD intrinsics (SSE, AVX, NEON, ...)
-- in headers (kitty builds its SIMD code on them, so it also builds on
-- other architectures), installed as Arch Linux does with Meson, with
-- upstream's tests in test(). Header-only: one package, no dev split.

metadata({
	name = "simde",
	repo = "main",
	version = version,
	revision = "1",
	description = "Implementations of SIMD instruction sets for systems which don't natively support them",
	website = "https://simd-everywhere.github.io/blog/",
	git = "https://github.com/simd-everywhere/simde",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Evan Nemerson and the SIMDe contributors",
		website = "https://github.com/simd-everywhere/simde",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "simde-devel", pacman = "simde", apt = "libsimde-dev" },
	},
	tags = { "c", "headers", "simd", "library" },
	sources = {
		{
			url = "https://github.com/simd-everywhere/simde/archive/v" .. version .. "/simde-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
})

local src = "simde-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[install -Dm644 -t "$ROOT/usr/share/doc/simde" "$SRC/README.md"]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch's check()), then a program using SSE2
	-- intrinsics through the staged headers, built for whatever the host
	-- is.
	meson.test("build", {})
	sh.run(
		[=[
		T="$(mktemp -d "$PWD/simde-test.XXXXXX")"
		cat > "$T/t.c" <<'EOF'
#define SIMDE_ENABLE_NATIVE_ALIASES
#include <simde/x86/sse2.h>
#include <stdio.h>
int main(void) {
	__m128i a = _mm_set1_epi32(40), b = _mm_set1_epi32(2);
	int out[4];
	_mm_storeu_si128((__m128i *)out, _mm_add_epi32(a, b));
	printf("%d\n", out[3]);
	return 0;
}
EOF
		cc -I"$ROOT/usr/include" "$T/t.c" -o "$T/t"
		test "$("$T/t")" = 42
		rm -rf "$T"
	]=],
		{}
	)
	return true
end
