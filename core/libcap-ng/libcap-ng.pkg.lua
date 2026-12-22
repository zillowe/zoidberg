local version = ZOI.VERSION or "1.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball or signature, so the GitHub archive
-- of the release tag is used. This hash matches Arch Linux's sha512sums for
-- the same archive.
local sha512 =
	"01c2a5dd1058af9d44663b0058d9f118f48b16a64edaad2327682a4140ef3927cf6e84ad53108ae5ce39052583de8880346264c8a3e09f8c15f872d4bbedc474"

-- As Arch Linux builds it (libcap-ng and python-capng), with upstream's
-- tests.
metadata({
	name = "libcap-ng",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A library for Linux that makes using posix capabilities easy",
	website = "https://people.redhat.com/sgrubb/libcap-ng/",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Grubb",
		website = "https://people.redhat.com/sgrubb/libcap-ng/",
	},
	bins = { "filecap", "netcap", "pscap" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcap-ng.so.0", "libdrop_ambient.so.0" },
			hints = { dnf = "libcap-ng", pacman = "libcap-ng" },
		},
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	tags = { "c", "library", "cli", "capabilities", "security" },
	sources = {
		{
			url = "https://github.com/stevegrubb/libcap-ng/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libcap-ng-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Arch packaging assumes the base-devel group
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			-- Python bindings (capng), split like Arch Linux's python-capng.
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "libcap-ng-" .. version

function prepare()
	-- The tag archive ships no configure script; automake requires NEWS.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			touch NEWS
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options.
	once.run("built", function()
		autotools.configure(src, {
			"--enable-static=no",
			"--sysconfdir=/etc",
			"--with-python3",
			"--without-python",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- Each sub-package installs everything and keeps its own files.
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "python" then
		files.keep({ "usr/lib/python3*" })
	else
		files.remove({ "usr/lib/python3*" })
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "python" then
		-- The bindings load with the build's library and read this
		-- process's capabilities.
		sh.run(
			[[
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp" LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" python3 -c '
import capng
capng.capng_get_caps_process()
r = capng.capng_have_capabilities(capng.CAPNG_SELECT_CAPS)
assert r in (capng.CAPNG_NONE, capng.CAPNG_PARTIAL, capng.CAPNG_FULL), r
'
		]],
			{ SRC = src }
		)
		return true
	end
	-- Upstream's tests, as Arch Linux runs them; then the staged tools:
	-- filecap reads a file's capabilities, and netcap and pscap read the
	-- processes' and sockets'.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		test -e "$ROOT/usr/lib/libcap-ng.so.0"
		test -e "$ROOT/usr/lib/libdrop_ambient.so.0"
		f="$(mktemp "$PWD/capng-test.XXXXXX")"
		"$B/filecap" "$f" >/dev/null
		rm -f "$f"
		"$B/pscap" >/dev/null
		"$B/netcap" >/dev/null
	]])
	return true
end
