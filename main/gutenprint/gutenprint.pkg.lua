local version = ZOI.VERSION or "5.3.5"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge), as Arch Linux downloads it; the
-- hash matches Alpine Linux's APKBUILD and Fedora's sources file (sha512).
-- Upstream signs nothing.
local sha512 =
	"18ac06e77fef012650515db0fa551f68c93941250e5f254d71381f20822d7682eae148142ad1bb650440c6b790f90daf9801b742f20dd081a05076d81275ba7c"

-- The Gutenprint printer drivers (Epson, Canon, HP and many photo and dye
-- sublimation printers) for CUPS, built and split as Arch Linux builds
-- them: the CUPS driver and backend in /usr/bin, sample files, simplified
-- PPDs generated at build time, translated and globalized, without the GTK
-- user interface library (libgutenprintui2) and without the GIMP plug-in:
--   main: libgutenprint.so.9, the CUPS filter, driver and gutenprint53usb
--         backend, escputil and cups-genppd
--   ppds: the prebuilt simplified PPDs (Arch's foomatic-db-gutenprint-ppds;
--         CUPS can also generate them through the driver)
-- The reference manuals (TeX Live, texi2html) are not built.

metadata({
	name = "gutenprint",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Top quality printer drivers for POSIX systems",
	website = "https://gimp-print.sourceforge.io/",
	git = "https://sourceforge.net/p/gimp-print/source/",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT AND GPL-3.0-or-later WITH Bison-exception-2.2",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robert Krawitz and the Gutenprint contributors",
		website = "https://gimp-print.sourceforge.io/",
	},
	sub_packages = { "main", "ppds" },
	main_subs = { "main" },
	sub_bins = {
		main = { "escputil", "cups-calibrate", "cups-genppd.5.3", "cups-genppdupdate" },
		ppds = {},
	},
	sub_provides = {
		main = { "libgutenprint.so" },
		ppds = {},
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
			commands = { "escputil" },
			hints = { dnf = "gutenprint-cups", pacman = "gutenprint", apt = "printer-driver-gutenprint" },
		},
	},
	tags = { "c", "printing", "cups", "driver" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/gimp-print/gutenprint-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/gutenprint/gutenprint-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/gutenprint-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/cups",
					"zoi:@main/cups:dev",
					"zoi:@main/ghostscript",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/cups",
					"zoi:@main/cups:libs",
					"zoi:@main/cups/filters",
				},
				optional = {
					"zoi:@core/libusb:for the drivers using the gutenprint53usb backend",
					"zoi:@core/perl:to run cups-genppdupdate",
					"zoi:@main/gutenprint:ppds:for the prebuilt PPDs",
				},
			},
			ppds = {},
		},
	},
})

local src = "gutenprint-" .. version
local ppd_files = { "usr/share/cups/model" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# As Arch Linux: the CUPS programs in /usr/bin, no build paths in
			# the makefiles.
			sed -i 's:cups_sbindir="${cups_exec_prefix}/sbin":cups_sbindir="${cups_exec_prefix}/bin":' m4local/stp_cups.m4
			find . -name Makefile.in -exec sed -i 's/$(CURDIR)/BUILDPATH/g' {} +
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr \
				--sbindir=/usr/bin \
				--disable-rpath \
				--enable-samples \
				--disable-static \
				--disable-static-genppd \
				--enable-cups-ppds \
				--enable-simplified-cups-ppds=only \
				--enable-translated-cups-ppds \
				--enable-globalized-cups-ppds \
				--disable-libgutenprintui2 \
				--without-gimp2
			# As Arch Linux: no build host details in the configuration summary.
			sed -i -e 's,Generated at.*,Generated at REDACTED,g' \
				-e 's,uname -a output:.*,uname -a output: REDACTED,g' config.summary
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
		# As Arch Linux: no foomatic data and no /etc.
		rm -rf "$ROOT/usr/share/foomatic" "$ROOT/etc"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(ppd_files)
	elseif sub == "ppds" then
		files.keep(ppd_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libgutenprint.so.9"
			test -x "$ROOT/usr/lib/cups/filter/rastertogutenprint.5.3"
			test -x "$ROOT/usr/lib/cups/driver/gutenprint.5.3"
			# The paths of its data and modules are compiled in.
			export STP_DATA_PATH="$ROOT/usr/share/gutenprint/5.3/xml"
			export STP_MODULE_PATH="$ROOT/usr/lib/gutenprint/5.3/modules"
			"$ROOT/usr/lib/cups/driver/gutenprint.5.3" list | grep -q 'gutenprint.5.3://escp2-'
			"$ROOT/usr/bin/escputil" --help 2>&1 | grep -qi 'usage'
		]],
		ppds = [[
			ls "$ROOT"/usr/share/cups/model/gutenprint/5.3/*/stp-escp2-*.ppd* >/dev/null 2>&1 \
				|| find "$ROOT/usr/share/cups/model" -name 'stp-*.ppd*' | grep -q .
		]],
	}
	sh.run(checks[sub])
	return true
end
