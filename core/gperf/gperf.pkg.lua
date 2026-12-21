local version = ZOI.VERSION or "3.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 =
	"246b75b8ce7d77d6a8725cd15f1cf2e68da404812573af1d5bf32dbe6ad4228f48757baefc77bcb1f5597c2397043c04d31d8a04ab507bfa7a80f85e1ab6045f"
-- Release signing key (Bruno Haible), which signed 3.3; listed as a valid
-- key by Arch Linux. Arch also lists Marcel Schaible's key
-- (EDEB87A500CC0A211677FBFD93C08C88471097CD), which is bound only with SHA-1
-- self-signatures that Zoi's verifier rejects.
local signing_key = "E0FFBD975397F77A32AB76ECB6301D9E1BBEAC08"

-- As Arch Linux builds it, with upstream's tests.

metadata({
	name = "gperf",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Perfect hash function generator",
	website = "https://www.gnu.org/software/gperf/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.gnu.org/software/gperf/",
	},
	bins = { "gperf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gperf" },
		hints = { dnf = "gperf", pacman = "gperf" },
	},
	tags = { "cpp", "build-tool", "hash" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gperf/gperf-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/gperf/gperf-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/gperf/gperf-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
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
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "gperf-" .. version

function build()
	autotools.configure(src, { "--docdir=/usr/share/gperf/doc" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged gperf
	-- generates a perfect hash for a keyword set, which is compiled and
	-- recognises exactly those words.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/gperf-test.XXXXXX")"
		cd "$w"
		printf '%%%%\nif\nelse\nwhile\nreturn\n%%%%\n' > kw.gperf
		"$ROOT/usr/bin/gperf" --version | grep -qF "$VER"
		{ echo '#include <string.h>'; "$ROOT/usr/bin/gperf" -L ANSI-C kw.gperf; } > kw.c
		cat >> kw.c <<'C'
#include <stdio.h>
int main(int argc, char **argv)
{
	for (int i = 1; i < argc; i++)
		printf("%d", in_word_set(argv[i], strlen(argv[i])) != 0);
	printf("\n");
	return 0;
}
C
		gcc kw.c -o kw
		test "$(./kw if while return for els)" = 11100
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
