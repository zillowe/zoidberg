local version = ZOI.VERSION or "2.1.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it,
-- pinned by the sha256 in Arch Linux's PKGBUILD (Fedora publishes a SHA-512
-- of the .tar.gz instead). Upstream signs nothing.
local sha256 = "3fa341cc03964046d2bf6b161d80c1b4b2e20609f38d860bcaa11cb70c1285e4"

-- The legacy PPD file support library of OpenPrinting (cups-filters'
-- PPD-based filters, cups-browsed, printer drivers), as Arch Linux builds it:
-- Ghostscript found for the PostScript checks, no MuPDF (--disable-mutool).
-- Split into:
--   main: libppd.so.2 and its data
--   dev:  its headers, .so link and pkg-config file

metadata({
	name = "libppd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OpenPrinting legacy support library for PPD files",
	website = "https://github.com/OpenPrinting/libppd",
	git = "https://github.com/OpenPrinting/libppd",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libppd.so" },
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
			libs = { "libppd.so.2" },
			hints = { dnf = "libppd", pacman = "libppd", apt = "libppd2" },
		},
	},
	tags = { "c", "library", "printing", "ppd" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/libppd/releases/download/" .. version .. "/libppd-" .. version .. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@core/zlib",
					"zoi:@main/cups:dev",
					"zoi:@main/ghostscript",
					"zoi:@main/libcupsfilters:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/cups:libs",
					"zoi:@main/libcupsfilters",
				},
			},
			dev = {
				required = {
					"zoi:@main/cups:dev",
					"zoi:@main/libcupsfilters:dev",
					"zoi:@main/libppd",
				},
			},
		},
	},
})

local src = "libppd-" .. version
local dev_files = { "usr/include", "usr/lib/libppd.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--sysconfdir=/etc",
			"--sbindir=/usr/bin",
			"--localstatedir=/var",
			"--disable-mutool",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete; rmdir "$ROOT/usr/bin" 2>/dev/null || true]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libppd.so.2"
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libppd]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
