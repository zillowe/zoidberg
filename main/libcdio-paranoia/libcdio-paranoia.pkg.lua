local version = ZOI.VERSION or "10.2+2.0.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GNU); the hash matches Gentoo's Manifest. Its
-- signature is made with Rocky Bernstein's DSA key, whose self-signatures
-- use SHA-1, which Zoi's verifier refuses, so the tarball is pinned by hash
-- only. Arch Linux builds the git tag.
local sha512 =
	"ad199c14e77a097e3e9adda222eb42bea880fdf5d08fa3ae08df27e4685508a85d54d8b0c1a35fb043d550bf735890322efb4e0502b3507d6f9563151e3a36c0"

-- As Arch Linux builds it: cd-paranoia, libcdio_cdda and libcdio_paranoia
-- (CD audio extraction with libcdio), upstream's tests. main has the
-- libraries, cd-paranoia and its manual pages; dev the headers, .so links
-- and pkg-config files.

metadata({
	name = "libcdio-paranoia",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "CD audio extraction tool and libraries using libcdio (cdparanoia's code)",
	website = "https://www.gnu.org/software/libcdio/",
	git = "https://github.com/rocky/libcdio-paranoia",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rocky Bernstein, Monty and the libcdio developers",
		website = "https://www.gnu.org/software/libcdio/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cd-paranoia" },
		dev = {},
	},
	sub_provides = {
		main = { "libcdio_cdda.so", "libcdio_paranoia.so" },
		dev = {},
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
			libs = { "libcdio_cdda.so.2", "libcdio_paranoia.so.2" },
			hints = { dnf = "libcdio-paranoia", pacman = "libcdio-paranoia", apt = "libcdio-paranoia2t64" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"audio",
		"cd",
	},
	sources = {
		{
			url = "https://ftp.gnu.org/gnu/libcdio/libcdio-paranoia-" .. version .. ".tar.bz2",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/libcdio:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/libcdio",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcdio:dev",
					"zoi:@main/libcdio-paranoia",
				},
			},
		},
	},
})

local src = "libcdio-paranoia-" .. version
local dev_files = { "usr/include", "usr/lib/libcdio_*.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- program.
		main = [[
			# Four cue files name a BOING.BIN the tarball does not have;
			# libcdio 2.3 and later open the file named there (upstream's
			# later fix ships it): name the image beside each.
			for c in cdda cdda2 cdda-be cdda-le; do
				sed -i "s/BOING\\.BIN/$c.bin/" "$SRC/test/data/$c.cue"
			done
			# endian.sh copies cdda.cue beside the image it makes, cdda-be.bin.
			sed -i 's/^cat "${orig_le_cue_file}" >/sed "s,cdda\.bin,cdda-be.bin," "${orig_le_cue_file}" >/' \
				"$SRC/test/endian.sh.in" "$SRC/test/endian.sh"
			grep -q '^sed .*cdda-be.bin' "$SRC/test/endian.sh"
			# As upstream's later commit: skipped, for what may be a bug in
			# libcdio with a first track other than 1.
			sed -i 's/^set -e$/&\nexit 77/' "$SRC/test/check_start_track_not_one.sh.in" \
				"$SRC/test/check_start_track_not_one.sh"
			grep -qx 'exit 77' "$SRC/test/check_start_track_not_one.sh"
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libcdio_paranoia.so.2"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cd-paranoia" --version 2>&1 | grep -q 'libcdio'
		]],
		dev = [[
			test -f "$ROOT/usr/include/cdio/paranoia/paranoia.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libcdio_paranoia
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
