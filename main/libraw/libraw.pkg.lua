local version = ZOI.VERSION or "0.22.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512) for upstream's release tarball.
-- Upstream publishes no signature (Arch Linux builds the unsigned git tag).
local sha512 =
	"69d463ffc896b7226807a9e926308dba1c0579e4e9bc759ceabba39eb5bdfe98091a4a7402b992b754fdc7a232bdfc2d4b1bae863fe7a689da8d019e5ae2e4f0"

-- As Arch Linux builds it (configure's defaults: Little CMS, JPEG, zlib and
-- OpenMP), from the release tarball, whose configure is already generated.
-- Split as Fedora splits it: main (libraw and libraw_r), dev (headers, .so
-- links and pkg-config files) and tools (raw-identify, dcraw_emu and the
-- other sample programs, in one package in Arch Linux).

metadata({
	name = "libraw",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading RAW files from digital cameras (CRW/CR2, NEF, RAF, DNG and others)",
	website = "https://www.libraw.org/",
	git = "https://github.com/LibRaw/LibRaw",
	license = "CDDL-1.0 OR LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "LibRaw LLC",
		website = "https://www.libraw.org/",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = {
			"4channels",
			"dcraw_emu",
			"dcraw_half",
			"half_mt",
			"mem_image",
			"multirender_test",
			"postprocessing_benchmark",
			"raw-identify",
			"rawtextdump",
			"simple_dcraw",
			"unprocessed_raw",
		},
	},
	sub_provides = {
		main = { "libraw.so", "libraw_r.so" },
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
			libs = { "libraw.so.25", "libraw_r.so.25" },
			hints = { dnf = "LibRaw", pacman = "libraw" },
		},
		tools = {
			commands = { "raw-identify", "dcraw_emu" },
			hints = { dnf = "LibRaw-samples", pacman = "libraw" },
		},
	},
	tags = { "c++", "library", "image", "raw", "photography" },
	sources = {
		{
			url = "https://www.libraw.org/data/LibRaw-" .. version .. ".tar.gz",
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
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					-- libraw.pc requires lcms2.pc
					"zoi:@core/lcms2:dev",
					"zoi:@main/libraw",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/libraw",
				},
			},
		},
	},
})

local src = "LibRaw-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libraw.so",
	"usr/lib/libraw_r.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/bin" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/LICENSE.CDDL")
	zlicense(src .. "/LICENSE.LGPL")
	zlicense(src .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream has no test suite (Arch Linux runs none); these check the
	-- staged libraries and run the sample programs.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libraw.so.25"
			test -e "$ROOT/usr/lib/libraw_r.so.25"
			readelf -d "$ROOT/usr/lib/libraw_r.so.25" | grep -q 'liblcms2'
			readelf -d "$ROOT/usr/lib/libraw_r.so.25" | grep -q 'libjpeg'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libraw/libraw.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libraw)" = "$VER"
		]],
		-- raw-identify reports a file that is no camera RAW as unsupported.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/$SRC/lib/.libs"
			printf 'not a raw file' > libraw-test.raw
			"$ROOT/usr/bin/raw-identify" libraw-test.raw 2>&1 | grep -qi 'unsupported\|cannot'
			"$ROOT/usr/bin/dcraw_emu" 2>&1 | grep -q 'dcraw emulator'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
