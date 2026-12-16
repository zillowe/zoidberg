local version = ZOI.VERSION or "1.9.8"
local sha512 = "126f117ba5d360654cb8128e8c56ef3c2157b1731d7ca5f5ff077dbb0543446741fb8879c8c3c65a71f6669d6ea8b845de3c9d8c446681d0adf054bf3502b9a6"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v1.9.8 tag, as Arch Linux uses it, pinned by hash. The hash
-- matches Arch Linux's PKGBUILD (sha512).

metadata({
	name = "libgit2",
	repo = "core",
	version = version,
	-- As in Arch Linux, whose earlier libgit2 versions had a larger number.
	epoch = 1,
	revision = "1",
	debug = { sub_package = true },
	description = "A linkable library for Git",
	website = "https://libgit2.org/",
	git = "https://github.com/libgit2/libgit2",
	-- GPLv2 with libgit2's linking exception, whose wording is that of the
	-- GCC runtime library exception 2.0 (Arch Linux names it
	-- LicenseRef-GPL-2.0-only-with-linking-exception).
	license = "GPL-2.0-only WITH GCC-exception-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libgit2 contributors",
		website = "https://github.com/libgit2/libgit2",
	},
	-- libgit2's example command line client, which Arch Linux ships too.
	bins = { "git2" },
	provides = { "libgit2.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgit2.so.1.9" },
		hints = { dnf = "libgit2_1.9", pacman = "libgit2" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "git" },
	sources = {
		{
			url = "https://github.com/libgit2/libgit2/archive/v" .. version .. "/libgit2-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libssh2",
					"zoi:@core/llhttp",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libssh2",
			"zoi:@core/llhttp",
			"zoi:@core/openssl",
			"zoi:@core/pcre2",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD: system PCRE2 for regular
	-- expressions, system llhttp for HTTP and libssh2 for SSH; OpenSSL is
	-- the default HTTPS and SHA backend.
	cmd(
		[[
		cmake -B build -S "libgit2-$VER" \
			-D CMAKE_BUILD_TYPE=None \
			-D CMAKE_INSTALL_PREFIX=/usr \
			-D CMAKE_INSTALL_LIBDIR=lib \
			-D REGEX_BACKEND=pcre2 \
			-D USE_HTTP_PARSER=llhttp \
			-D USE_SSH=ON \
			-W no-dev
		cmake --build build --verbose
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)

	local src = "libgit2-" .. version
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged library, not one the build host may have installed.
	cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/git2" --version]], opts)
	return true
end
