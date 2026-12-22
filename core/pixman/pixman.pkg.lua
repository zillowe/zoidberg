local version = ZOI.VERSION or "0.46.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The X.Org release tarball; the hash matches Arch Linux's PKGBUILD and
-- Alpine Linux's APKBUILD (sha512). Pixman releases are not signed.
local sha512 =
	"83b133e7969ba34f883f4e08dcc5d388c4397f43ce836c191c05945fe77c16ff501d531600780c12678a0d08105828a6bdeff2156b63f9c1a84087bc7f40ae9f"

-- The pixel-manipulation library of X servers, cairo and QEMU's display
-- code, as Arch Linux builds it (the SIMD paths of the build architecture
-- only; no GTK demos), split into main and dev.

metadata({
	name = "pixman",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The pixel-manipulation library for X, cairo and QEMU",
	website = "https://pixman.org/",
	git = "https://gitlab.freedesktop.org/pixman/pixman",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pixman contributors",
		website = "https://gitlab.freedesktop.org/pixman/pixman",
	},
	-- main: libpixman-1.so.0
	-- dev: its headers, libpixman-1.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpixman-1.so" },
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
			libs = { "libpixman-1.so.0" },
			hints = { dnf = "pixman", pacman = "pixman", apt = "libpixman-1-0" },
		},
	},
	tags = { "c", "library", "graphics", "x11" },
	sources = {
		{
			url = {
				"https://www.x.org/releases/individual/lib/pixman-" .. version .. ".tar.xz",
				"https://xorg.freedesktop.org/releases/individual/lib/pixman-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
					"zoi:@core/pixman",
				},
			},
		},
	},
})

local src = "pixman-" .. version

function build()
	once.run("built", function()
		-- Arch Linux's options: only the build architecture's SIMD paths
		-- (x86_64: MMX, SSE2 and SSSE3; aarch64: A64 NEON). libpng is a
		-- build dependency only, as in Arch: it lets the test programs
		-- write images; the library does not link it.
		local flags = {
			"-Dloongson-mmi=disabled",
			"-Dvmx=disabled",
			"-Darm-simd=disabled",
			"-Dneon=disabled",
			"-Dmips-dspr2=disabled",
			"-Drvv=disabled",
			"-Dgtk=disabled",
			"-Ddemos=disabled",
			"-Dlibpng=enabled",
		}
		if SYSTEM.ARCH == "arm64" then
			table.insert(flags, "-Dmmx=disabled")
			table.insert(flags, "-Dsse2=disabled")
			table.insert(flags, "-Dssse3=disabled")
		else
			table.insert(flags, "-Da64-neon=disabled")
		end
		meson.setup(src, "build", flags)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libpixman-1.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libpixman-1.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests (each fast path against the reference
		-- implementation), as Arch Linux runs them.
		meson.test("build", { "--timeout-multiplier", "10" })
		sh.run([[
			test -e "$ROOT/usr/lib/libpixman-1.so.0"
			# libpng is for the test programs only.
			if readelf -d "$ROOT"/usr/lib/libpixman-1.so.0 | grep -q 'NEEDED.*libpng'; then
				exit 1
			fi
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/pixman-1/pixman.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" pixman-1
		]])
	end
	return true
end
