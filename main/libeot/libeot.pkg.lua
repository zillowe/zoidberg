local version = ZOI.VERSION or "0.01"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The tarball LibreOffice mirrors (and Fedora builds), pinned by Arch
-- Linux's libreoffice-fresh PKGBUILD's sha256sums (Arch's LibreOffice
-- bundles it; Fedora's sources file has only an MD5). Upstream publishes
-- no signature.
local sha256 = "cf5091fa8e7dcdbe667335eb90a2cfdd0a3fe8f8c7c8d1ece44d9d055736a06a"

-- Embedded OpenType (EOT) font parsing and conversion to TrueType, which
-- LibreOffice uses for fonts embedded in PowerPoint files (--enable-eot,
-- off in Arch Linux's LibreOffice, on in Fedora's and here). Arch has no
-- package; built as Fedora builds it (configure, no static library).
-- Upstream has no test suite: the staged eot2ttf runs instead.
--
-- main: libeot.so.0 and eot2ttf
-- dev:  the headers, .so link and pkg-config file

metadata({
	name = "libeot",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for parsing Embedded OpenType font files",
	website = "https://github.com/umanwizard/libeot",
	git = "https://github.com/umanwizard/libeot",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Brennan Vincent",
		website = "https://github.com/umanwizard/libeot",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "eot2ttf" },
		dev = {},
	},
	sub_provides = {
		main = { "libeot.so" },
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
			libs = { "libeot.so.0" },
			hints = { dnf = "libeot", apt = "libeot0" },
		},
	},
	tags = { "c", "library", "font", "eot" },
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libeot-" .. version .. ".tar.bz2",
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
					"zoi:@main/libeot",
				},
			},
		},
	},
})

local src = "libeot-" .. version
local dev_files = { "usr/include", "usr/lib/libeot.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-silent-rules" })
		autotools.as_needed(src)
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged converter refusing a file that is not EOT (it must
		-- load the library and parse the header to do so).
		main = [[
			test -e "$ROOT/usr/lib/libeot.so.0"
			head -c 512 /dev/zero > eot-test.eot
			rc=0
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/eot2ttf" eot-test.eot eot-test.ttf || rc=$?
			# Rejected (non-zero), but ran (not 126/127 or a signal).
			test "$rc" -gt 0 && test "$rc" -lt 126
			rm -f eot-test.eot eot-test.ttf
		]],
		dev = [[
			test -d "$ROOT/usr/include/libeot"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libeot
		]],
	}
	sh.run(checks[sub])
	return true
end
