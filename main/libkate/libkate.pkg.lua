local version = ZOI.VERSION or "0.4.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Xiph GitLab's archive of the release tag, as Arch Linux builds it; the
-- hash matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"3946bcf87d3f00bcf76d2ea7498274ee71c17ca0d78817fd1e41ee61dc6771b42279f6bbd1788bce6617b14f50517afa097a8b8556f55adc9312e8da52c0e371"

-- libkate, the Kate overlay codec (karaoke and text subtitles in Ogg), as
-- Arch Linux builds it: the libraries, the kateenc, katedec and katalyzer
-- tools and the KateDJ editor (which needs wxPython and liboggz, not
-- packaged: optional, as in Arch Linux), without the Doxygen API
-- reference. VLC's Kate decoder uses it (@main/vlc:plugin-kate).
-- Split into main (the libraries and tools) and dev (headers, .so links
-- and pkg-config files; Arch keeps them in the one package).

metadata({
	name = "libkate",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A karaoke and text codec for embedding in ogg",
	website = "https://wiki.xiph.org/OggKate",
	git = "https://gitlab.xiph.org/xiph/kate",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vincent Penquerc'h and the Xiph.Org Foundation",
		website = "https://wiki.xiph.org/OggKate",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "KateDJ", "katalyzer", "katedec", "kateenc" },
		dev = {},
	},
	sub_provides = {
		main = { "libkate.so", "liboggkate.so" },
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
			libs = { "libkate.so.1", "liboggkate.so.1" },
			hints = { dnf = "libkate", pacman = "libkate", apt = "libkate1" },
		},
	},
	tags = { "c", "library", "subtitles", "ogg", "cli" },
	sources = {
		{
			url = "https://gitlab.xiph.org/xiph/kate/-/archive/kate-" .. version .. "/kate-kate-" .. version .. ".tar.gz",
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
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libogg",
					"zoi:@core/libpng",
				},
				optional = {
					"zoi:@core/python:KateDJ (with wxPython and liboggz)",
				},
			},
			dev = {
				required = {
					"zoi:@core/libogg:dev",
					"zoi:@main/libkate",
				},
			},
		},
	},
})

local src = "kate-kate-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libkate.so",
	"usr/lib/liboggkate.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-doc" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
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
		-- Upstream's tests, then the staged tools encode an SRT subtitle into an
		-- Ogg Kate stream and decode it back.
		main = [==[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf '1\n00:00:01,000 --> 00:00:02,000\nZoi subtitle\n\n' > in.srt
			"$ROOT/usr/bin/kateenc" -t srt -c SUB -l en -o out.ogg in.srt
			"$ROOT/usr/bin/katedec" -t srt out.ogg | grep -q 'Zoi subtitle'
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/kate/kate.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion kate)" = "$VER"
			pkg-config --exists --with-path="$ROOT/usr/lib/pkgconfig" oggkate
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
