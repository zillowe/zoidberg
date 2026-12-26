local version = ZOI.VERSION or "1.1.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). Pinned by hash only: its signature is made with Attila Lakatos'
-- key (42363D1C30A574A4EE5D9C87E650CBBFEF3AAC4B, listed by Arch Linux),
-- which expired in 2021, so it does not verify under Zoi's policy.
local sha512 = "d4f588ff97cb9529d9f8c7664998fbfc55fc6e5ddeaad8da3a7e4703e5de0c1b74871763d46ef558458258bbda71bbb47ebc9b4daf67bd9a3d1da015ea48fe61"

-- A USB device authorization framework, as Arch Linux builds it: the
-- usbguard-daemon (enforcing allow/block/reject rules on the kernel's USB
-- authorization), the usbguard CLI, libusbguard (the rule language parsed
-- with PEGTL, IPC over libqb, protobuf messages, libsodium for device
-- hashes), Linux audit logging, a seccomp filter and capability dropping
-- (libcap-ng), and the usbguard-dbus bridge with its polkit policy (GNOME
-- Settings Daemon's USB protection plugin talks to it), with the systemd
-- units, tmpfiles entry, bash and zsh completions and manual pages
-- (asciidoc). As Arch, the configuration and an empty rule set are
-- installed private (0600) under /etc/usbguard.
-- Upstream's unit tests run with the system Catch2 (Arch Linux's check());
-- test() also checks the staged tools, parsing a rule with the staged CLI.
--   main: the daemon, tools, D-Bus bridge, library, units and data
--   dev:  headers, .so link and pkg-config file

metadata({
	name = "usbguard",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Software framework for implementing USB device authorization policies",
	website = "https://usbguard.github.io/",
	git = "https://github.com/USBGuard/usbguard",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Kopeček, Radovan Sroka and the USBGuard contributors",
		website = "https://github.com/USBGuard/usbguard",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "usbguard", "usbguard-daemon", "usbguard-dbus" },
		dev = {},
	},
	sub_provides = {
		main = { "libusbguard.so" },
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
			commands = { "usbguard" },
			libs = { "libusbguard.so.1" },
			hints = { dnf = "usbguard", pacman = "usbguard", apt = "usbguard" },
		},
	},
	tags = { "c++", "daemon", "security", "usb", "dbus" },
	sources = {
		{
			url = "https://github.com/USBGuard/usbguard/releases/download/usbguard-"
				.. version
				.. "/usbguard-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/audit:dev",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libcap-ng",
					"zoi:@core/libseccomp",
					"zoi:@core/libsodium",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/abseil-cpp:dev",
					-- upstream's unit tests
					"zoi:@main/catch2",
					"zoi:@main/libqb:dev",
					"zoi:@main/pegtl",
					"zoi:@main/protobuf:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libseccomp",
					"zoi:@core/libsodium",
					"zoi:@core/polkit",
					"zoi:@main/abseil-cpp",
					"zoi:@main/libqb",
					"zoi:@main/protobuf",
				},
			},
			dev = {
				required = {
					"zoi:@main/usbguard",
					-- Its .pc files require these.
					"zoi:@main/libqb:dev",
				},
			},
		},
	},
})

local src = "usbguard-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libusbguard.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--sbindir=/usr/bin",
			"--libdir=/usr/lib",
			"--disable-static",
			"--enable-systemd",
			"--without-bundled-catch",
			"--without-bundled-pegtl",
			"--with-dbus",
			"--with-polkit",
			"--with-crypto-library=sodium",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src, { "INSTALL=install -p" })
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		-- As Arch Linux: private configuration, an empty rule set and
		-- its drop-in directory; the completions.
		sh.run([[
			chmod 750 "$ROOT/etc/usbguard"
			install -Dpm600 "$SRC/usbguard-daemon.conf" "$ROOT/etc/usbguard/usbguard-daemon.conf"
			install -Dm600 /dev/null "$ROOT/etc/usbguard/rules.conf"
			install -dm700 "$ROOT/etc/usbguard/rules.d"
			install -Dpm644 "$SRC/scripts/bash_completion/usbguard" \
				"$ROOT/usr/share/bash-completion/completions/usbguard"
			install -Dpm644 "$SRC/scripts/usbguard-zsh-completion" \
				"$ROOT/usr/share/zsh/site-functions/_usbguard"
		]], { SRC = src })
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (Arch Linux's check()); then the staged
		-- tools, units, D-Bus bridge and policy; the CLI parses a rule
		-- (libusbguard's PEGTL grammar).
		main = [[
			make -C "$SRC" check || { cat "$SRC"/test-suite.log; exit 1; }
			test -x "$ROOT/usr/bin/usbguard-daemon"
			test -x "$ROOT/usr/bin/usbguard-dbus"
			test -e "$ROOT/usr/lib/libusbguard.so.1"
			test -f "$ROOT/usr/lib/systemd/system/usbguard.service"
			test -f "$ROOT/usr/lib/systemd/system/usbguard-dbus.service"
			test -f "$ROOT/usr/share/dbus-1/system-services/org.usbguard1.service"
			ls "$ROOT"/usr/share/polkit-1/actions/org.usbguard1.policy >/dev/null
			test "$(stat -c %a "$ROOT/etc/usbguard/rules.conf")" = 600
			ls "$ROOT"/usr/share/man/man8/usbguard-daemon.8* >/dev/null
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/usbguard" --version 2>&1 | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/usbguard/Rule.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libusbguard)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
