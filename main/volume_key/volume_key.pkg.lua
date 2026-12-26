local version = ZOI.VERSION or "0.3.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (pagure.io). Upstream signs nothing; the hash
-- is the one in Arch Linux's PKGBUILD (sha512sums), the same as Fedora's
-- sources file.
local sha512 =
	"d056154c9b9d23e4eb661946dd59ed97e116903a3afcff9d9e29258408082f33dcbb69958724143f6bf191a3da488a03b6c02af287790990ed6459e29d66553c"

-- As Arch Linux builds it (cryptsetup, GPGME, NSS and the Python 3
-- bindings made with SWIG), with configure made anew. Split as Arch Linux
-- splits it, with the headers apart:
--   main:   libvolume_key.so.1 and the volume_key tool
--   dev:    its headers and libvolume_key.so
--   python: the Python bindings (Arch's python-volume_key)
-- libblockdev's crypto plugin uses it for key escrow.

metadata({
	name = "volume_key",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for storing storage volume encryption keys separately from volumes",
	website = "https://pagure.io/volume_key",
	git = "https://pagure.io/volume_key.git",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Miloslav Trmač and the volume_key contributors",
		website = "https://pagure.io/volume_key",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "volume_key" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libvolume_key.so" },
		dev = {},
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
			libs = { "libvolume_key.so.1" },
			hints = { dnf = "volume_key-libs", pacman = "volume_key", apt = "libvolume-key1" },
		},
	},
	tags = { "c", "library", "storage", "encryption" },
	sources = {
		{
			-- pagure.io no longer has the tarball; Fedora does.
			url = {
				"https://src.fedoraproject.org/repo/pkgs/rpms/volume_key/volume_key-"
					.. version
					.. ".tar.xz/sha512/"
					.. sha512
					.. "/volume_key-"
					.. version
					.. ".tar.xz",
				"https://releases.pagure.org/volume_key/volume_key-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/cryptsetup:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gpgme",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/swig",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cryptsetup:libs",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gpgme",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/util-linux:libs",
				},
				optional = {
					"zoi:@main/volume_key:python:for the Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/volume_key",
				},
			},
			python = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/nss",
					"zoi:@core/python",
					"zoi:@main/volume_key",
				},
			},
		},
	},
})

local src = "volume_key-" .. version
local dev_files = { "usr/include", "usr/lib/libvolume_key.so" }
local python_files = { "usr/lib/python*" }

function build()
	once.run("built", function()
		-- As Arch Linux: SWIG's wrapper needs Python's headers in CFLAGS.
		sh.run(
			[[
			cd "$SRC"
			# The shipped configure looks for gpgme-config, which GPGME 2 no
			# longer has, and then goes on without GPGME.
			autoreconf -fiv
			export CFLAGS="${CFLAGS:-} $(python3-config --includes)"
			./configure --prefix=/usr --disable-static --without-python --with-python3
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libvolume_key.so.1"
			"$ROOT/usr/bin/volume_key" --help | grep -q -- '--save'
			ls "$ROOT"/usr/share/man/man8/volume_key.8* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/volume_key/libvolume_key.h"
		]],
		-- The bindings import against the library of the build tree.
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/lib/.libs" PYTHONPATH="$site" python3 -c 'import volume_key; volume_key.Packet'
		]=],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
