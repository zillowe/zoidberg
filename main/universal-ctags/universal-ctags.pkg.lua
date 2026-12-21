local version = ZOI.VERSION or "6.2.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its configure);
-- the hash matches Fedora's sources file and Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"70e1767a72ba804cf4bc5e5c2dfe13498694c67865d5c8ca412d14b7f7f4c01410c94f7d57daad62ce5885166c4e05128d1beb8184f39a11596045a3f4131007"

-- Universal Ctags, the maintained ctags: tag files of the definitions in
-- source code of 150+ languages, as Arch Linux builds it (its ctags
-- package): libxml2 (XML, HTML, Maven, ...), Jansson (JSON output and
-- the interactive mode), libyaml (YAML, Ansible, OpenAPI), PCRE2
-- (optlib regexes) and the seccomp sandbox for the interactive mode,
-- with readtags and the manual pages (docutils). Kate's CTags plugin
-- (@main/kde/kate) and Vim run it.

metadata({
	name = "universal-ctags",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Generates an index file of language objects found in source files",
	website = "https://ctags.io",
	git = "https://github.com/universal-ctags/ctags",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Darren Hiebert, Masatake Yamato and the Universal Ctags team",
		website = "https://ctags.io",
	},
	bins = { "ctags", "readtags", "optscript" },
	provides = { "ctags" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ctags", "readtags" },
		hints = { dnf = "ctags", pacman = "ctags", apt = "universal-ctags" },
	},
	tags = { "c", "cli", "development", "code-navigation" },
	sources = {
		{
			url = "https://github.com/universal-ctags/ctags/releases/download/v"
				.. version
				.. "/universal-ctags-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/jansson",
					"zoi:@core/libseccomp",
					"zoi:@core/libxml2",
					"zoi:@core/libyaml",
					"zoi:@core/make",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					-- the manual pages (rst2man)
					"zoi:@core/python/docutils",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/jansson",
			"zoi:@core/libseccomp",
			"zoi:@core/libxml2",
			"zoi:@core/libyaml",
			"zoi:@core/pcre2",
		},
	},
	test = {
		required = {
			-- upstream's test drivers
			"zoi:@core/python",
		},
	},
})

local src = "universal-ctags-" .. version

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--libexecdir=/usr/lib",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
	zdoc(src .. "/NEWS.rst")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then the staged
	-- ctags: its features, tags for a C file, and readtags looking one up.
	autotools.check(src)
	sh.run(
		[[
		C="$ROOT/usr/bin/ctags"
		v="$("$C" --version)"
		printf '%s\n' "$v"
		printf '%s\n' "$v" | grep -F "Universal Ctags $VER"
		for f in json interactive yaml xpath pcre2 sandbox; do
			printf '%s\n' "$v" | grep -qw -- "+$f" || { echo "missing feature $f" >&2; exit 1; }
		done
		w="$(mktemp -d "$PWD/ctags-test.XXXXXX")"
		printf 'struct zoi { int x; };\nint zoi_main(void) { return 0; }\n' > "$w/t.c"
		"$C" -f "$w/tags" "$w/t.c"
		"$ROOT/usr/bin/readtags" -t "$w/tags" zoi_main | grep -q 't\.c'
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/man1/ctags.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
