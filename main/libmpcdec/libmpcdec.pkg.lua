local revision = "475"
local version = ZOI.VERSION or ("0.1+r" .. revision)
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's source snapshot (SVN r475); the hash matches Fedora's sources
-- file (Arch Linux lists the same file). Upstream publishes no signature.
local sha512 =
	"23aa16152b27ba99ff7f4672b8f91562ee9ad829bbe1ee066693eabf69844ee9f8e4b3eebf1bac78e6994119fbb53b034479a1b996576aeecbfba7d797f130b0"

-- The Musepack decoding library and tools, as Arch Linux builds its
-- musepack pkgbase (with Arch's patches, patches/: maintainer mode, libm and
-- link order, symbol visibility, a missing extern, subdir objects and
-- incompatible pointer fixes, and --enable-mpcchap) and splits it into
-- libmpcdec and musepack-tools. main has libmpcdec; dev the headers and .so
-- link; tools the command-line programs (mpcenc, mpcdec, mpcgain with
-- main/libreplaygain, mpcchap with main/libcue, mpccut, mpc2sv8, wavcmp).

metadata({
	name = "libmpcdec",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Musepack (MPC) audio decoding library",
	website = "https://musepack.net/",
	git = "https://svn.musepack.net/libmpc/trunk",
	license = "BSD-3-Clause AND LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Musepack Development Team",
		website = "https://musepack.net/",
	},
	-- main: libmpcdec.so.6
	-- dev: the headers and libmpcdec.so
	-- tools: the command-line programs (Arch Linux's musepack-tools)
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "mpc2sv8", "mpcchap", "mpccut", "mpcdec", "mpcenc", "mpcgain", "wavcmp" },
	},
	sub_provides = {
		main = { "libmpcdec.so" },
		dev = {},
		tools = {},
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
			libs = { "libmpcdec.so.6" },
			hints = { dnf = "libmpcdec", pacman = "libmpcdec", apt = "libmpcdec6" },
		},
		tools = {
			commands = { "mpcenc", "mpcdec", "mpcgain", "mpcchap" },
			hints = { pacman = "musepack-tools", apt = "musepack-tools" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
	},
	sources = {
		{
			url = "https://files.musepack.net/source/musepack_src_r" .. revision .. ".tar.gz",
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
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@main/libcue:dev",
					"zoi:@main/libreplaygain:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmpcdec",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/libcue",
					"zoi:@main/libmpcdec",
					"zoi:@main/libreplaygain",
				},
			},
		},
	},
})

local src = "musepack_src_r" .. revision
local patches = {
	"01_am-maintainer-mode.patch",
	"02_link-libm.patch",
	"03_mpcchap.patch",
	"04_link-order.patch",
	"05_visibility.patch",
	"1001_missing_extern_kw.patch",
	"add_subdir-objects.patch",
	"musepack-tools-495-incompatible-pointers.patch",
}
local dev_files = { "usr/include", "usr/lib/libmpcdec.so" }

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-mpcchap",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "tools" then
		-- As Arch Linux's musepack-tools: everything but the library and
		-- its headers.
		sh.run([[
			make -C "$SRC" DESTDIR="$ROOT" install
			make -C "$SRC/libmpcdec" DESTDIR="$ROOT" uninstall
			make -C "$SRC/include" DESTDIR="$ROOT" uninstall
		]], { SRC = src })
		files.keep({ "usr/bin" })
		zlicense(src .. "/libmpcdec/COPYING")
		return
	end
	-- As Arch Linux's libmpcdec: only the headers and the library.
	sh.run([[
		make -C "$SRC/include" DESTDIR="$ROOT" install
		make -C "$SRC/libmpcdec" DESTDIR="$ROOT" install
	]], { SRC = src })
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/libmpcdec/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- No upstream tests: the decoder built in the same tree (mpcdec) and the
	-- encoder round-trip a generated WAV file through the staged library.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libmpcdec.so.6"
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", int(9000 * math.sin(i / 7)), 0) for i in range(44100)))
EOF
			"$SRC/mpcenc/mpcenc" --silent t.wav t.mpc
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$SRC/mpcdec/mpcdec" t.mpc t.out.wav
			test -s t.out.wav
			rm t.wav t.mpc t.out.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/mpc/mpcdec.h"
		]],
		-- The staged tools: mpcchap links libcue and mpcgain
		-- libreplaygain, and the encoder round-trips a tone.
		tools = [[
			for b in mpc2sv8 mpcchap mpccut mpcdec mpcenc mpcgain wavcmp; do
				test -x "$ROOT/usr/bin/$b"
			done
			readelf -d "$ROOT/usr/bin/mpcchap" | grep -q 'NEEDED.*libcue'
			readelf -d "$ROOT/usr/bin/mpcgain" | grep -q 'NEEDED.*libreplaygain'
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", int(9000 * math.sin(i / 7)), 0) for i in range(44100)))
EOF
			# libmpcdec is in the main sub-package: the build tree's copy.
			export LD_LIBRARY_PATH="$PWD/$SRC/libmpcdec/.libs"
			"$ROOT/usr/bin/mpcenc" --silent t.wav t.mpc
			"$ROOT/usr/bin/mpcgain" t.mpc
			"$ROOT/usr/bin/mpcdec" t.mpc t.out.wav
			test -s t.out.wav
			rm t.wav t.mpc t.out.wav
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
