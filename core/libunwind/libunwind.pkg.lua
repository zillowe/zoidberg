local version = ZOI.VERSION or "1.10.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"bcf79e2029ce6704da97ddd3720b35775c2913d500b84e41ba63446930b19a8f9dd63e04e2d9a2e6dc4bf86fd5f09f2fb338525351ad91ab52ce53658a252afb"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.

-- Upstream signs releases (Stephen M. Webb, a libunwind maintainer, key
-- 42FA3D4C00D0AA116C3F45DAA4CCF616E0FF69D2; listed as a valid key by Arch
-- Linux), but the key is bound only with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects. The pinned hash, checked as
-- above, is the trust anchor.

-- As Arch Linux builds it, with its GCC 15 fix and upstream's test suite.

metadata({
	name = "libunwind",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable and efficient C programming interface (API) to determine the call-chain of a program",
	website = "https://www.nongnu.org/libunwind/",
	git = "https://github.com/libunwind/libunwind",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libunwind developers",
		website = "https://github.com/libunwind/libunwind",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libunwind-coredump.so.0",
			"libunwind-ptrace.so.0",
			"libunwind-setjmp.so.0",
			"libunwind-x86_64.so.8",
			"libunwind.so.8",
		},
		hints = { dnf = "libunwind", pacman = "libunwind" },
	},
	provides = { "libunwind.so", "libunwind-coredump.so", "libunwind-ptrace.so", "libunwind-setjmp.so", "libunwind-x86_64.so" },
	tags = { "c", "library", "debug", "unwind" },
	sources = {
		{
			url = "https://github.com/libunwind/libunwind/releases/download/v" .. version .. "/libunwind-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					-- The man pages are written in LaTeX and converted by it.
					"zoi:@core/latex2man",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xz",
			"zoi:@core/zlib",
		},
	},
})

local src = "libunwind-" .. version

function prepare()
	-- Arch Linux's patch (upstream commit b67d508a): builds with GCC 15.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-gcc-15.patch"
			autoreconf -fvi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options, with the man pages (made with latex2man).
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-static",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: no installed test programs.
	sh.run([[
		rm -rf "$ROOT/usr/libexec"
		rm -f "$ROOT"/usr/lib/*.la
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (local and remote unwinding, signal frames,
	-- ptrace), as Arch Linux runs it; then a program built against the
	-- staged library unwinds its own stack through two named frames.
	autotools.check(src)
	sh.run([[
		ls "$ROOT"/usr/share/man/man3/libunwind.3* >/dev/null
		w="$(mktemp -d "$PWD/libunwind-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#define UNW_LOCAL_ONLY
#include <string.h>
#include <libunwind.h>
static int seen;
__attribute__((noinline)) static void inner(void)
{
	unw_context_t ctx;
	unw_cursor_t c;
	char name[64];
	unw_word_t off;
	unw_getcontext(&ctx);
	unw_init_local(&c, &ctx);
	while (unw_step(&c) > 0)
		if (!unw_get_proc_name(&c, name, sizeof(name), &off) && !strcmp(name, "outer"))
			seen = 1;
}
__attribute__((noinline)) void outer(void) { inner(); }
int main(void) { outer(); return seen ? 0 : 1; }
C
		gcc -O0 -g -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lunwind
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
