local version = ZOI.VERSION or "1.10.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"bcf79e2029ce6704da97ddd3720b35775c2913d500b84e41ba63446930b19a8f9dd63e04e2d9a2e6dc4bf86fd5f09f2fb338525351ad91ab52ce53658a252afb"
-- Release signing key (Stephen M. Webb, a libunwind maintainer), one of the
-- two in Arch Linux's validpgpkeys.
local signing_key = "F86EB09F72717426F20D36470A0FF845B7DB3427"

-- As Arch Linux builds it, with upstream's test suite.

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
			"libunwind-x86_64.so.11",
			"libunwind.so.11",
		},
		hints = { dnf = "libunwind", pacman = "libunwind" },
	},
	provides = { "libunwind.so", "libunwind-coredump.so", "libunwind-ptrace.so", "libunwind-setjmp.so", "libunwind-x86_64.so" },
	tags = { "c", "library", "debug", "unwind" },
	sources = {
		{
			url = "https://github.com/libunwind/libunwind/releases/download/v" .. version .. "/libunwind-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- The man pages are written in LaTeX and converted by it.
					"zoi:@core/latex2man",
					"zoi:@core/make",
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
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite (local and remote unwinding, signal frames,
	-- ptrace), as Arch Linux runs it; then a program built against the
	-- staged library unwinds its own stack through two named frames.
	-- NM: check-namespace.sh looks at the exported symbols only. Link-time
	-- optimization with -g leaves a hidden label of the debug information
	-- (dl_iterate_phdr.c.HASH), which it would report.
	autotools.check(src, { "NM=nm -D" })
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
