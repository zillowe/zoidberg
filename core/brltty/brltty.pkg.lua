local version = ZOI.VERSION or "6.9.1"
-- The release tarball from upstream's download directory (Arch Linux builds
-- GitHub's archive of the tag). Upstream publishes no signature, so it is
-- pinned by hash, computed from the download; its sha256 matches Void
-- Linux's checksum for the same tarball.
local sha512 =
	"be1abb02274c937f56c94a211acdcccb3b870aa9cfa9282cca5e6859ae90ae075a9c65ea694c75a63ca81ae36ff0fa003fb38945f6dfed9786baab221247fdc7"

-- As Arch Linux's brltty, trimmed to the console: no X11 (xbrlapi), no
-- AT-SPI2 screen reader driver, no Java, OCaml, Tcl, Lisp, Emacs, Lua or
-- Python bindings, no Polkit, LibLouis, Bluetooth or speech-dispatcher
-- (not in Zoidberg), and no dracut module. No software speech drivers
-- either: speech comes from espeakup (speakup), which BRLTTY speaking
-- through eSpeak NG at the same time would talk over. The generic USB serial
-- adapter rules are split off, as in Arch Linux's brltty-udev-generic.
metadata({
	name = "brltty",
	repo = "core",
	version = version,
	revision = "2",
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
	},
	provides = { "libbrlapi.so" },
	sub_backup = {
		main = { "${usrroot}/etc/brltty.conf" },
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
	sub_packages = { "main", "udev-generic" },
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
					"zoi:@core/alsa-lib",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					-- msgfmt, for the translations.
					"zoi:@core/gettext",
					"zoi:@core/gpm",
					"zoi:@core/icu",
					"zoi:@core/libcap",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					-- libsystemd, and systemd.pc (in the main package) for the
					-- unit, sysusers and tmpfiles directories.
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					-- tclsh runs Tools/updusbdevs, which writes the USB udev
					-- rules (make install-udev), as on Arch Linux.
					"zoi:@core/tcl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa-lib",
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
					"zoi:@core/alsa-lib",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "brltty-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-lock-brltty-user.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-drop-pulse-access-group.patch"
	]],
		opts
	)
end

function build()
	-- Paths follow Arch Linux's PKGBUILD. Its -ffat-lto-objects (for the
	-- static libbrlapi.a) is only added when the build flags turn LTO on.
	-- Stripping is left to Zoi.
	cmd(
		[[
		case " ${CFLAGS:-} " in
			*" -flto"*) export CFLAGS="$CFLAGS -ffat-lto-objects" ;;
		esac
		cd "brltty-$VER"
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
			--disable-x \
			--disable-polkit \
			--disable-liblouis \
			--disable-emacs-bindings \
			--disable-java-bindings \
			--disable-lisp-bindings \
			--disable-lua-bindings \
			--disable-ocaml-bindings \
			--disable-python-bindings \
			--disable-tcl-bindings \
			--without-espeak \
			--without-espeak_ng \
			--without-flite \
			--without-mikropuhe \
			--without-speechd \
			--without-swift \
			--without-theta \
			--disable-stripping
		make -j"$(nproc)"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local src = "brltty-" .. version

	if sub == "main" or sub == "" then
		-- As Arch Linux, installing serially (the install rules race with
		-- many jobs): the program, the systemd units, sysusers and tmpfiles
		-- files, and the udev rules.
		cmd(
			[[
			cd "brltty-$VER"
			make -j1 INSTALL_ROOT="$ROOT" install
			make -j1 INSTALL_ROOT="$ROOT" install-systemd
			make -j1 INSTALL_ROOT="$ROOT" install-udev
			install -vDm644 Documents/brltty.conf -t "$ROOT/etc/"

			# The generic USB rules go to the udev-generic sub-package, and
			# the Tcl prologue is only for the Tcl bindings.
			rm -v "$ROOT/usr/lib/udev/rules.d/90-brltty-usb-generic.rules"
			rm -v "$ROOT/usr/bin/brltty-prologue.tcl"
		]],
			opts
		)
		zdoc(src .. "/README")
		zdoc(src .. "/Documents/ChangeLog")
	elseif sub == "udev-generic" then
		cmd(
			[[
			cd "brltty-$VER"
			TMP_DIR="$(mktemp -d)"
			make -j1 INSTALL_ROOT="$TMP_DIR" install-udev
			install -vDm644 "$TMP_DIR/usr/lib/udev/rules.d/90-brltty-usb-generic.rules" \
				-t "$ROOT/usr/lib/udev/rules.d/"
			rm -rf "$TMP_DIR"
		]],
			opts
		)
	end

	zlicense(src .. "/LICENSE-LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "udev-generic" then
		cmd([[test -f "$ROOT/usr/lib/udev/rules.d/90-brltty-usb-generic.rules"]], opts)
		return true
	end
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		check() { "$@" || { echo "test failed: $*" >&2; exit 1; }; }
		# --version starts brltty far enough to report its environment
		# (missing kernel modules in a build sandbox), and its exit status
		# says nothing about the version: only the output is checked.
		version="$("$ROOT/usr/bin/brltty" --version 2>&1 || true)"
		check grep -qF "$VER" <<<"$version"
		check test -e "$ROOT/usr/lib/libbrlapi.so"
		check test -f "$ROOT/usr/lib/systemd/system/brltty@.service"
		check test -f "$ROOT/usr/lib/systemd/system/brltty.path"
		check test -f "$ROOT/usr/lib/sysusers.d/brltty.conf"
		check test -f "$ROOT/usr/lib/tmpfiles.d/brltty.conf"
		check test -f "$ROOT/usr/lib/udev/rules.d/90-brltty-usb-customized.rules"
		check grep -q '^u! brltty' "$ROOT/usr/lib/sysusers.d/brltty.conf"
		if grep -q '^SupplementaryGroups=pulse-access' "$ROOT/usr/lib/systemd/system/brltty@.service"; then
			echo "test failed: brltty@.service still asks for pulse-access" >&2
			exit 1
		fi
	]],
		opts
	)
	return true
end
