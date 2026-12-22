local version = ZOI.VERSION or "1.5.8"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"0ae94df4bd508f0e664fa5430687d64904c60d69d9565c18cacb70251f8653cb7c571325d1406c859fdd149048adce8c4b3bf028573064496d7da3436e27b9b0"
-- Release signing key (Colin Watson), from upstream's published keys.
local signing_key = "AC0A4FF12611B6FCCF01C111393587D97D86500B"

-- As Arch Linux builds it, with upstream's tests (Check, found through
-- pkg-config; without it configure quietly skips them).

metadata({
	name = "libpipeline",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A C library for manipulating pipelines of subprocesses",
	website = "https://libpipeline.nongnu.org/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Colin Watson",
		website = "https://libpipeline.nongnu.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpipeline.so.1" },
		hints = { dnf = "libpipeline", pacman = "libpipeline" },
	},
	tags = { "c", "library", "process" },
	sources = {
		{
			url = {
				"https://download.savannah.nongnu.org/releases/libpipeline/libpipeline-" .. version .. ".tar.gz",
				"https://download-mirror.savannah.gnu.org/releases/libpipeline/libpipeline-" .. version .. ".tar.gz",
			},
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
					-- the test suite
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libpipeline-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them (they must have run: a
	-- missing Check would skip them silently); then a program built
	-- against the staged library runs a two-command pipeline.
	autotools.check(src)
	sh.run(
		[[
		ls "$SRC"/tests/*.log >/dev/null
		w="$(mktemp -d "$PWD/libpipeline-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <pipeline.h>
int main(void)
{
	pipeline *p = pipeline_new_commands(
		pipecmd_new_args("printf", "b\na\n", NULL),
		pipecmd_new_args("sort", NULL), NULL);
	pipeline_want_out(p, -1);
	pipeline_start(p);
	size_t len = 4;
	const char *out = pipeline_read(p, &len);
	int ok = out && len == 4 && strncmp(out, "a\nb\n", 4) == 0;
	return pipeline_wait(p) == 0 && ok ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lpipeline
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
