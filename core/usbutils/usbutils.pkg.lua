local version = ZOI.VERSION or "020"
local sha512 = "61234ddd4f45dca4b33eb9d0babf09d82a3ddb3f02e7eec2709487a126951de626ca82af20809e75410e7f06875a6a83ad42ee65959686c58e9a9d73d11c14af"
-- Release signing key (Greg Kroah-Hartman), as listed by Arch Linux. The
-- hash matches Arch's PKGBUILD (sha512). kernel.org signs the uncompressed
-- tarball.
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"

metadata({
	name = "usbutils",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A collection of USB tools to query connected USB devices",
	website = "https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/usbutils.git/",
	license = "GPL-2.0-only AND GPL-2.0-or-later AND (GPL-2.0-only OR GPL-3.0-only) AND LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Greg Kroah-Hartman and the usbutils contributors",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/usbutils.git/",
	},
	bins = { "lsusb", "lsusb.py", "usb-devices", "usbhid-dump", "usbreset" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lsusb" },
		hints = { dnf = "usbutils", pacman = "usbutils" },
	},
	tags = { "c", "cli", "usb", "hardware" },
	sources = {
		{
			url = {
				"https://cdn.kernel.org/pub/linux/utils/usb/usbutils/usbutils-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/utils/usb/usbutils/usbutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/utils/usb/usbutils/usbutils-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/utils/usb/usbutils/usbutils-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/utils/usb/usbutils/usbutils-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/linux/utils/usb/usbutils/usbutils-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libusb",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/hwdata",
			"zoi:@core/libusb",
			-- libudev
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@core/python: for lsusb.py usage",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD (its arch-meson defaults).
	cmd(
		[[
		rm -rf build
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--auto-features enabled \
			--wrap-mode nodownload \
			-D b_pie=true \
			"usbutils-$VER" build
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		# As Arch Linux: usbreset, which upstream builds but does not install.
		install -vDm755 build/usbreset -t "$ROOT/usr/bin"
		install -vDm644 "usbutils-$VER/NEWS" "usbutils-$VER/README.md" -t "$ROOT/usr/share/doc/usbutils/"
	]],
		opts
	)

	local src = "usbutils-" .. version .. "/LICENSES/"
	for _, f in ipairs({
		"GPL-2.0-only.txt",
		"GPL-2.0-or-later.txt",
		"GPL-3.0-only.txt",
		"LGPL-2.1-or-later.txt",
		"MIT.txt",
	}) do
		zlicense(src .. f)
	end
end

function test()
	-- Listing USB devices needs them (a build container may have none, or
	-- no /sys/bus/usb). The staged tools are checked: lsusb's version,
	-- usbreset (as Arch Linux installs it), and the usb-devices script.
	cmd(
		[[
		B="$ROOT/usr/bin"
		"$B/lsusb" --version | grep -qF "$VER"
		test -x "$B/usbreset"
		sh -n "$B/usb-devices"
	]],
		opts
	)
	return true
end
