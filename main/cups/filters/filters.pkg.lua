local version = ZOI.VERSION or "2.0.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it,
-- pinned by the sha256 in Arch Linux's PKGBUILD (Fedora publishes a SHA-512
-- of the .tar.gz instead). Upstream signs nothing.
local sha256 = "39e71de3ce06762b342749f1dc7cba6817738f7bf4d322c1bb9ab10b8569ab80"

-- The CUPS filters and backends of OpenPrinting (the filter functions live
-- in libcupsfilters and libppd since 2.0), as Arch Linux builds them, with
-- Arch's GCC 15 fix (patches/): one CUPS filter per conversion
-- (--enable-individual-cups-filters), no universal filter, Avahi for the
-- driverless printer discovery (driverless; the implicitclass
-- backend is part of @main/cups/browsed now).
-- It is a single package, like Arch's: the filters, backends, driverless
-- tools, their manual pages and the MIME rules.
-- The MuPDF filter (mupdftopwg and its MIME rules) runs mutool
-- (main/mupdf:tools, found at build time and optional at run time, as in
-- Arch Linux); Ghostscript (preferred) and Poppler also render for non-PDF
-- printers.

metadata({
	name = "filters",
	repo = "main/cups",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "OpenPrinting CUPS filters and backends",
	website = "https://wiki.linuxfoundation.org/openprinting/cups-filters",
	git = "https://github.com/OpenPrinting/cups-filters",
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
	bins = { "driverless", "driverless-fax", "foomatic-rip" },
	replaces = { "@main/cups-filters<=2.0.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "driverless" },
		hints = { dnf = "cups-filters", pacman = "cups-filters", apt = "cups-filters" },
	},
	tags = { "c", "printing", "cups", "filters" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/cups-filters/releases/download/" .. version .. "/cups-filters-" .. version .. ".tar.xz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/avahi:dev",
					"zoi:@main/cups",
					"zoi:@main/cups:dev",
					"zoi:@main/ghostscript",
					"zoi:@main/libcupsfilters:dev",
					"zoi:@main/libppd:dev",
					"zoi:@main/mupdf:tools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@main/cups:libs",
			"zoi:@main/libcupsfilters",
			"zoi:@main/libppd",
		},
		optional = {
			"zoi:@main/ghostscript:to render for non-PDF printers (preferred)",
			"zoi:@main/mupdf:tools:to render for non-PDF printers (mutool)",
			"zoi:@main/poppler:to render for non-PDF printers",
		},
	},
})

local src = "cups-filters-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Fix-build-failure-with-GCC-15-and-std-c23.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--sbindir=/usr/bin",
			"--localstatedir=/var",
			"--enable-individual-cups-filters",
			"--disable-universal-cups-filter",
			"--enable-avahi",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/NOTICE")
end

function test()
	-- Upstream's tests (as Arch Linux runs them), then the staged files.
	autotools.check(src)
	sh.run([[
		test -x "$ROOT/usr/lib/cups/filter/foomatic-rip"
		test -x "$ROOT/usr/bin/driverless"
		ls "$ROOT"/usr/share/cups/mime/*.convs >/dev/null
		test -x "$ROOT/usr/lib/cups/filter/mupdftopwg"
		grep -q 'mupdftopwg' "$ROOT/usr/share/cups/mime/cupsfilters-mupdf.convs"
	]])
	return true
end
