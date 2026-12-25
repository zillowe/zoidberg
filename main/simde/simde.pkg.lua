local version = ZOI.VERSION or "0.8.2"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.8.2 tag; the hash matches Arch Linux's
-- PKGBUILD and Alpine Linux's APKBUILD (sha512). Upstream does not sign it.
local sha512 =
	"4e42d7140c0afae507773527c6c0c07e6f0cdad59a1d42ebcf4bd223fc9f71e91a2e3db7746aca3c0c5ad2a13333c2322ce1e384c7d699ddfe33bed6f107aec5"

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
