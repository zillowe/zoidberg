local version = ZOI.VERSION or "6.9.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball from upstream's download directory (Arch Linux builds
-- GitHub's archive of the tag). Upstream publishes no signature, so it is
-- pinned by hash, computed from the download; its sha256 matches Void
-- Linux's checksum for the same tarball.
local sha512 =
	"be1abb02274c937f56c94a211acdcccb3b870aa9cfa9282cca5e6859ae90ae075a9c65ea694c75a63ca81ae36ff0fa003fb38945f6dfed9786baab221247fdc7"

-- As Arch Linux's brltty: BrlAPI authorization through Polkit, LibLouis
-- contracted braille, Bluetooth displays, the speech-dispatcher speech
-- driver, X11 (xbrlapi and the XWindow braille driver), the Python and Tcl
-- bindings and the dracut module, split as Arch splits them:
--   main:         brltty, its tools, drivers, tables, BrlAPI and the Polkit
--                 policy and rules
--   udev-generic: the rules for generic USB serial adapters, which other
--                 devices use too (Arch's brltty-udev-generic)
--   x11:          xbrlapi, its X11 and GDM autostart files, the XWindow
--                 braille driver and the AT-SPI2 screen driver (reading
--                 the desktop through @main/at-spi2-core; it links the X
--                 libraries too). Arch ships these in brltty; split here
--                 so the console package needs no X or desktop libraries.
--   python:       the BrlAPI Python module (python-brltty, which Orca uses)
--   tcl:          the BrlAPI Tcl package (tcl-brltty)
--   dracut:       the dracut module (dracut-brltty)
-- Not built: the Java and OCaml bindings (no JDK or OCaml), and, as Arch,
-- the Emacs, Lisp
-- and Lua bindings. No eSpeak NG driver either: speech comes from espeakup
-- (speakup), which BRLTTY speaking through eSpeak NG at the same time would
-- talk over; the speech-dispatcher driver is only used when brltty.conf
-- names it (BRLTTY never picks a speech driver by itself).
-- Patches (patches/): Arch's locking the brltty user and putting xbrlapi's
-- autostart script in xinitrc.d, and leaving brltty out of pulse-access.
-- Rocky Linux's brltty (6.6) patches its bindings for older toolchains.
-- Upstream has no test suite.
metadata({
	name = "brltty",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Braille display driver for Linux/Unix",
	website = "https://brltty.app/",
	git = "https://github.com/brltty/brltty",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Mielke and the BRLTTY developers",
		website = "https://brltty.app/",
	},
	bins = {
		"brltty",
		"brltty-atb",
		"brltty-cldr",
		"brltty-clip",
		"brltty-cmdref",
		"brltty-ctb",
		"brltty-genkey",
		"brltty-hid",
		"brltty-ktb",
		"brltty-lsinc",
		"brltty-mkuser",
		"brltty-morse",
		"brltty-setcaps",
		"brltty-term",
		"brltty-tmux",
		"brltty-trtxt",
		"brltty-ttb",
		"brltty-ttysize",
		"brltty-tune",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		["udev-generic"] = {},
		x11 = { "xbrlapi" },
		python = {},
		tcl = {},
		dracut = {},
	},
	provides = { "libbrlapi.so" },
	sub_backup = {
		main = { "${usrroot}/etc/brltty.conf" },
		x11 = { "${usrroot}/etc/X11/xinit/xinitrc.d/90xbrlapi" },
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
			commands = { "brltty" },
			libs = { "libbrlapi.so.0.8" },
			hints = { dnf = "brltty", pacman = "brltty" },
		},
	},
	sub_packages = { "main", "udev-generic", "x11", "python", "tcl", "dracut" },
	main_subs = { "main" },
	tags = { "c", "daemon", "accessibility", "braille", "console" },
	sources = {
		{
			url = "https://brltty.app/archive/brltty-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					-- Bluetooth: libbluetooth, and libdbus for BlueZ's
					-- device discovery.
					"zoi:@core/bluez:dev",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					-- msgfmt, for the translations.
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/gpm",
					"zoi:@core/icu",
					"zoi:@core/libcap",
					"zoi:@core/liblouis",
					"zoi:@core/linux/api-headers",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/cython",
					"zoi:@core/python/setuptools",
					-- The speech-dispatcher driver.
					"zoi:@core/speech-dispatcher:libs",
					-- libsystemd, and systemd.pc (in the main package) for the
					-- unit, sysusers and tmpfiles directories.
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					-- tclsh runs Tools/updusbdevs, which writes the USB udev
					-- rules (make install-udev), as on Arch Linux; tcl.h and
					-- tclConfig.sh, the Tcl bindings.
					"zoi:@core/tcl",
					-- xbrlapi and the XWindow braille driver.
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxaw:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/libxtst:dev",
					-- The AT-SPI2 screen driver (atspi-2.pc).
					"zoi:@main/at-spi2-core:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/bash",
			"zoi:@core/expat",
			"zoi:@core/glibc",
			"zoi:@core/gpm",
			"zoi:@core/icu",
			"zoi:@core/libcap",
			"zoi:@core/ncurses",
			"zoi:@core/pcre2",
			"zoi:@core/systemd:libs",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/bash",
					"zoi:@core/bluez:libs",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					-- libglib, libgobject, through libpolkit-gobject
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gpm",
					"zoi:@core/icu",
					"zoi:@core/libcap",
					"zoi:@core/liblouis",
					"zoi:@core/ncurses",
					"zoi:@core/pcre2",
					"zoi:@core/polkit",
					-- The speech-dispatcher driver (libbrlttyssd.so).
					"zoi:@core/speech-dispatcher:libs",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@core/brltty:dracut: BRLTTY in the initramfs (dracut)",
					"zoi:@core/brltty:python: the BrlAPI Python module (Orca)",
					"zoi:@core/brltty:tcl: the BrlAPI Tcl package",
					"zoi:@core/brltty:udev-generic: starting BRLTTY for generic USB serial adapters",
					"zoi:@core/brltty:x11: xbrlapi (X11 keyboard and clipboard), the XWindow braille driver and the AT-SPI2 screen driver",
					"zoi:@core/speech-dispatcher: speech through the speech-dispatcher driver",
				},
			},
			x11 = {
				required = {
					"zoi:@core/brltty",
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxaw",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxt",
					"zoi:@core/xorg/libxtst",
					"zoi:@main/at-spi2-core",
				},
			},
			python = {
				required = {
					"zoi:@core/brltty",
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
			tcl = {
				required = {
					"zoi:@core/brltty",
					"zoi:@core/glibc",
					"zoi:@core/tcl",
				},
			},
			dracut = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/brltty",
					"zoi:@core/dracut",
				},
			},
			-- Rules that start BRLTTY for generic USB serial adapters, which
			-- other devices use too, so they are not installed by default.
			["udev-generic"] = {
				required = {
					"zoi:@core/brltty",
				},
			},
		},
	},
})

-- As Arch Linux: the BrlAPI authorization key, readable by the brlapi
-- group (systemd-tmpfiles sets its owner and mode). Without the key brltty
-- still drives displays (only BrlAPI clients need it), so a key that cannot
-- be made yet (installing into another root, such as an image, before its
-- brlapi group exists) does not fail the installation.
local genkey = "[ ! -x /usr/bin/brltty-genkey ] || [ -e /etc/brlapi.key ] || /usr/bin/brltty-genkey "
	.. "|| echo 'brltty: /etc/brlapi.key could not be made now; run brltty-genkey as root later'"

hooks({
	post_install = { genkey },
	post_upgrade = { genkey },
})

local src = "brltty-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-lock-brltty-user.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0002-drop-pulse-access-group.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0003-xbrlapi-xinitrc.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Paths follow Arch Linux's PKGBUILD, and so do the features: what Arch
	-- gets by autodetection is named here, so a missing dependency fails
	-- the build instead of dropping the feature (Bluetooth and the
	-- speech-dispatcher driver have no switch: test() checks them). Its
	-- -ffat-lto-objects (for the static libbrlapi.a) is only added when the
	-- build flags turn LTO on. Stripping is left to Zoi.
	once.run("built", function()
		sh.run(
			[[
			case " ${CFLAGS:-} " in
				*" -flto"*) export CFLAGS="$CFLAGS -ffat-lto-objects" ;;
			esac
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--sysconfdir=/etc \
				--libexecdir=/usr/lib \
				--localstatedir=/var \
				--mandir=/usr/share/man \
				--with-scripts-directory=/usr/lib/brltty \
				--with-tables-directory=/usr/share/brltty \
				--with-writable-directory=/run/brltty \
				--enable-gpm \
				--enable-x \
				--enable-polkit \
				--enable-liblouis \
				--enable-python-bindings \
				--enable-tcl-bindings \
				--disable-emacs-bindings \
				--disable-java-bindings \
				--disable-lisp-bindings \
				--disable-lua-bindings \
				--disable-ocaml-bindings \
				--without-espeak \
				--without-espeak_ng \
				--without-flite \
				--without-mikropuhe \
				--without-swift \
				--without-theta \
				--disable-stripping
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

-- The x11, python and dracut sub-packages' files (relative to the staged
-- root); the tcl sub-package's directory is found by name (see package()).
local parts = {
	x11 = {
		"etc/X11",
		"usr/bin/xbrlapi",
		"usr/lib/brltty/libbrlttybxw.so",
		"usr/lib/brltty/libbrlttyxa2.so",
		"usr/share/gdm",
		"usr/share/man/man1/xbrlapi.1",
	},
	-- As Arch Linux, the LaTeX contraction table (latex-access) goes with
	-- the Python module.
	python = { "usr/lib/python3*", "usr/share/brltty/Contraction/latex-access.ctb" },
	dracut = { "usr/lib/dracut" },
}

-- The BrlAPI Tcl package's directory (brlapi-<release>, under Tcl's
-- package path, which configure reads from tclConfig.sh), relative to the
-- staged root.
local tcl_dir = [[tcl_dir="$(cd "$ROOT" && find usr/lib -name 'libbrlapi_tcl.so*' -printf '%h\n' | sort -u)"
		test -n "$tcl_dir"
		test "$(printf '%s\n' "$tcl_dir" | wc -l)" -eq 1]]

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux, installing serially (the install rules race with many
	-- jobs): the program, the systemd units, sysusers and tmpfiles files,
	-- the udev rules, the Polkit policy and rules and the dracut module.
	-- Then each sub-package keeps its files.
	sh.run(
		[[
		cd "$SRC"
		# Tcl loads the bindings, and with them libbrlapi, to write their index.
		LD_LIBRARY_PATH="$PWD/Programs" make -j1 INSTALL_ROOT="$ROOT" install
		make -j1 INSTALL_ROOT="$ROOT" install-systemd
		make -j1 INSTALL_ROOT="$ROOT" install-udev
		make -j1 INSTALL_ROOT="$ROOT" install-dracut
		make -j1 INSTALL_ROOT="$ROOT" install-polkit
		install -vDm644 Documents/brltty.conf -t "$ROOT/etc/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		-- The generic USB rules are the udev-generic sub-package, and the
		-- Tcl prologue goes with the Tcl bindings.
		files.remove({ "usr/lib/udev/rules.d/90-brltty-usb-generic.rules", "usr/bin/brltty-prologue.tcl" })
		files.remove(parts.x11)
		files.remove(parts.python)
		files.remove(parts.dracut)
		sh.run(tcl_dir .. [[

		rm -r -- "$ROOT/$tcl_dir"
		]])
		zdoc(src .. "/README")
		zdoc(src .. "/Documents/ChangeLog")
	elseif sub == "udev-generic" then
		files.keep({ "usr/lib/udev/rules.d/90-brltty-usb-generic.rules" })
	elseif sub == "tcl" then
		sh.run(tcl_dir .. [[

		keep="$(mktemp -d)"
		mkdir -p "$keep/usr/bin" "$keep/$(dirname "$tcl_dir")"
		mv "$ROOT/usr/bin/brltty-prologue.tcl" "$keep/usr/bin/"
		mv "$ROOT/$tcl_dir" "$keep/$tcl_dir"
		find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +
		cp -a "$keep"/. "$ROOT"/ && rm -r "$keep"
		]])
	else
		files.keep(parts[sub])
	end

	zlicense(src .. "/LICENSE-LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The bindings load libbrlapi from the build tree (it is in main).
	local api = [[export LD_LIBRARY_PATH="$PWD/$SRC/Programs"]]
	if sub == "udev-generic" then
		sh.run([[test -f "$ROOT/usr/lib/udev/rules.d/90-brltty-usb-generic.rules"]])
		return true
	elseif sub == "x11" then
		-- xbrlapi links libX11, the XWindow driver Xaw, the AT-SPI2
		-- screen driver libatspi (configure picks it up when atspi-2.pc
		-- is there, so this is the check), and the autostart script is
		-- executable in xinitrc.d (patches/0003).
		sh.run([[
			readelf -d "$ROOT/usr/bin/xbrlapi" | grep -F 'libX11.so'
			readelf -d "$ROOT/usr/lib/brltty/libbrlttybxw.so" | grep -F 'libXaw'
			readelf -d "$ROOT/usr/lib/brltty/libbrlttyxa2.so" | grep -F 'libatspi.so'
			test -x "$ROOT/etc/X11/xinit/xinitrc.d/90xbrlapi"
			test -f "$ROOT/usr/share/gdm/greeter/autostart/xbrlapi.desktop"
			test -f "$ROOT/usr/share/man/man1/xbrlapi.1"
		]])
		return true
	elseif sub == "python" then
		sh.run(
			api
				.. [[

			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import brlapi; print(brlapi.Connection)'
			test -f "$ROOT/usr/share/brltty/Contraction/latex-access.ctb"
		]],
			{ SRC = src }
		)
		return true
	elseif sub == "tcl" then
		sh.run(
			api
				.. "\n"
				.. tcl_dir
				.. [[

			printf 'lappend auto_path {%s}\nputs [package require Brlapi]\n' \
				"$ROOT/$(dirname "$tcl_dir")" | tclsh | grep -q '^[0-9]'
			test -f "$ROOT/usr/bin/brltty-prologue.tcl"
		]],
			{ SRC = src }
		)
		return true
	elseif sub == "dracut" then
		sh.run([[
			m="$ROOT/usr/lib/dracut/modules.d/99brltty"
			test -x "$m/module-setup.sh"
			test -x "$m/brltty-start.sh"
		]])
		return true
	end
	-- The staged brltty reports its version, links Polkit, LibLouis and
	-- libbluetooth, the speech-dispatcher driver is built, and the units,
	-- user, tmpfiles and udev rules and the Polkit policy are in place,
	-- with Arch Linux's patches applied; the other sub-packages' files are
	-- not.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		# --version starts brltty far enough to report its environment
		# (missing kernel modules in a build sandbox), and its exit status
		# says nothing about the version: only the output is checked.
		version="$("$ROOT/usr/bin/brltty" --version 2>&1 || true)"
		printf '%s\n' "$version" | grep -qF "$VER"
		needed="$(readelf -d "$ROOT/usr/bin/brltty")"
		for lib in libpolkit-gobject-1.so liblouis.so libbluetooth.so; do
			printf '%s\n' "$needed" | grep -qF "$lib" || { echo "brltty does not link $lib" >&2; exit 1; }
		done
		readelf -d "$ROOT/usr/lib/brltty/libbrlttyssd.so" | grep -F 'libspeechd.so'
		test -f "$ROOT/usr/share/polkit-1/actions/org.a11y.brlapi.policy"
		test -f "$ROOT/usr/share/polkit-1/rules.d/org.a11y.brlapi.rules"
		test -e "$ROOT/usr/lib/libbrlapi.so"
		test -f "$ROOT/usr/lib/systemd/system/brltty@.service"
		test -f "$ROOT/usr/lib/systemd/system/brltty.path"
		test -f "$ROOT/usr/lib/sysusers.d/brltty.conf"
		test -f "$ROOT/usr/lib/tmpfiles.d/brltty.conf"
		test -f "$ROOT/usr/lib/udev/rules.d/90-brltty-usb-customized.rules"
		test ! -e "$ROOT/usr/lib/udev/rules.d/90-brltty-usb-generic.rules"
		test ! -e "$ROOT/usr/bin/xbrlapi"
		test ! -e "$ROOT/usr/lib/brltty/libbrlttyxa2.so"
		test ! -e "$ROOT/usr/lib/dracut"
		if find "$ROOT/usr/lib" -name 'libbrlapi_tcl.so*' -o -name 'python3*' | grep -q .; then
			echo "test failed: the bindings are in main" >&2
			exit 1
		fi
		grep -q '^u! brltty' "$ROOT/usr/lib/sysusers.d/brltty.conf"
		if grep -q '^SupplementaryGroups=pulse-access' "$ROOT/usr/lib/systemd/system/brltty@.service"; then
			echo "test failed: brltty@.service still asks for pulse-access" >&2
			exit 1
		fi
	]],
		{ VER = version }
	)
	return true
end
