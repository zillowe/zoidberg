local version = ZOI.VERSION or "1.7.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the vid.obe.1.6.0 tag; the hash matches Fedora's
-- sources file (sha512). Upstream signs nothing.
local sha512 =
	"da40611c60045fa6073d7844e2fbd65338703b3811da0c2ae9c1830302da69524b98e838abb8a82068aba502754ac7657f7b813441054a2b7ad8ce007e0d0bed"

-- Kernel Labs' VANC library: parsing and generating the vertical ancillary
-- data of SDI video (EIA-708 captions, SCTE-104 ad markers, AFD, SMPTE
-- 12-2 timecode, SMPTE 2038), as Fedora builds it (Arch Linux does not
-- package it): regenerated autotools, shared only, without upstream's
-- command-line samples (klvanc_util and the like, which Fedora does not
-- ship either). Not built: the Doxygen API reference. core/ffmpeg links it
-- (--enable-libklvanc), as Fedora's ffmpeg does. Split:
--   main: libklvanc.so.0
--   dev:  the headers and .so link (upstream installs no pkg-config file)

metadata({
	name = "libklvanc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for parsing and generating SDI vertical ancillary data (VANC)",
	website = "https://github.com/stoth68000/libklvanc",
	git = "https://github.com/stoth68000/libklvanc",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kernel Labs Inc. (Steven Toth, Devin Heitmueller)",
		website = "https://github.com/stoth68000/libklvanc",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libklvanc.so" },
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
			libs = { "libklvanc.so.0" },
			hints = { dnf = "libklvanc", apt = "libklvanc0" },
		},
	},
	tags = { "c", "library", "video", "broadcast", "sdi" },
	sources = {
		{
			url = "https://github.com/stoth68000/libklvanc/archive/vid.obe." .. version .. ".tar.gz",
			name = "libklvanc-vid.obe." .. version .. ".tar.gz",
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
					"zoi:@core/libklvanc",
				},
			},
		},
	},
})

local src = "libklvanc-vid.obe." .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives and no sample programs.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/bin" })
	if sub == "main" then
		files.keep({ "usr/lib/libklvanc.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libklvanc.so" })
	end

	zlicense(src .. "/lgpl-2.1.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks: the sample programs build and parse or generate
		-- each protocol, and one parses upstream's SMPTE 2038 sample stream.
		main = [[
			# It prints megabytes, more than a CI log holds.
			make -C "$SRC/tools" test > klvanc-test.log 2>&1 || {
				tail -n 60 klvanc-test.log >&2
				exit 1
			}
		]],
		dev = [[
			test -f "$ROOT/usr/include/libklvanc/vanc.h"
			test -L "$ROOT/usr/lib/libklvanc.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
