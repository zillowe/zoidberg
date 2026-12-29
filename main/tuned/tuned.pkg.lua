local version = ZOI.VERSION or "2.29.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.29.0 tag, as Arch Linux downloads it; the hash
-- matches Arch Linux's PKGBUILD, Alpine Linux's APKBUILD and Fedora's
-- sources file (sha512). Upstream signs nothing.
local sha512 =
	"a1a270eed5b79129be3b73c7971b574e5032ef3c772b10807e43a5311b3f876abc92c40bc4731e1df6fb7506c50e644db088b1f45a8e2d919bf0799d2bcd2a53"

-- TuneD, the daemon that tunes the system (CPU governors and energy
-- preferences, disks, network, USB autosuspend, kernel parameters) with
-- profiles, built and split as Arch Linux's tuned packages:
--   main: tuned, tuned-adm, the profiles, the unit, D-Bus and polkit files
--   ppd:  tuned-ppd, which serves power-profiles-daemon's D-Bus API
--         (org.freedesktop.UPower.PowerProfiles) on top of TuneD, so
--         GNOME's and KDE's power profile switches drive TuneD
--   gui:  tuned-gui, the GTK 3 interface (in Arch Linux's tuned, which
--         lists no GTK dependency; split out as Fedora's tuned-gtk, so
--         the daemon does not pull GTK in)
-- tuned-ppd and power-profiles-daemon both own that D-Bus name and
-- powerprofilesctl's service; as in Fedora, they conflict.
-- power-profiles-daemon stays Zoidberg's default provider of the API (what
-- Arch Linux, GNOME and KDE expect); install tuned:ppd instead of it to
-- let TuneD answer the desktop's power profile switch, as Fedora
-- Workstation does since Fedora 41.
-- PyGObject runs the daemon's D-Bus main loop; perf's Python module comes
-- from core/linux/tools.

metadata({
	name = "tuned",
	repo = "main",
	version = version,
	revision = "2",
	description = "Daemon that monitors and adaptively tunes system devices",
	title = "TuneD",
	long_description = [[
TuneD adapts the settings of the system to what it is used for, with profiles.

- Ready-made profiles, for example for saving power, throughput and low latency
- Can recommend a profile for the computer
- Profiles of one's own, based on others

The graphical program shows, chooses and edits the profiles. `tuned-adm` chooses them on the command line.
]],
	categories = { "system" },
	website = "https://tuned-project.org/",
	git = "https://github.com/redhat-performance/tuned",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat and the TuneD contributors",
		website = "https://tuned-project.org/",
	},
	sub_packages = { "main", "ppd", "gui" },
	main_subs = { "main" },
	sub_bins = {
		main = { "tuned", "tuned-adm" },
		ppd = { "tuned-ppd" },
		gui = { "tuned-gui" },
	},
	sub_provides = {
		main = {},
		ppd = {},
		gui = {},
	},
	-- As Fedora: tuned-ppd replaces power-profiles-daemon's D-Bus service.
	sub_conflicts = {
		ppd = { "power-profiles-daemon" },
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/tuned/active_profile",
			"${usrroot}/etc/tuned/bootcmdline",
			"${usrroot}/etc/tuned/cpu-partitioning-powersave-variables.conf",
			"${usrroot}/etc/tuned/cpu-partitioning-variables.conf",
			"${usrroot}/etc/tuned/post_loaded_profile",
			"${usrroot}/etc/tuned/profile_mode",
			"${usrroot}/etc/tuned/realtime-variables.conf",
			"${usrroot}/etc/tuned/realtime-virtual-guest-variables.conf",
			"${usrroot}/etc/tuned/realtime-virtual-host-variables.conf",
			"${usrroot}/etc/tuned/tuned-main.conf",
		},
		ppd = { "${usrroot}/etc/tuned/ppd.conf" },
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
			commands = { "tuned-adm" },
			hints = { dnf = "tuned", pacman = "tuned", apt = "tuned" },
		},
		ppd = {
			hints = { dnf = "tuned-ppd", pacman = "tuned-ppd" },
		},
	},
	tags = { "python", "daemon", "power", "performance", "tuning" },
	sources = {
		{
			url = "https://github.com/redhat-performance/tuned/archive/v" .. version .. "/tuned-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- The unit and tmpfiles directories (pkg-config).
					"zoi:@core/systemd",
					"zoi:@main/desktop-file-utils",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ethtool",
					"zoi:@core/gawk",
					"zoi:@core/hdparm",
					"zoi:@core/linux/tools:perf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/python/configobj",
					"zoi:@core/systemd",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/linux-procfs",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/pyudev",
				},
				optional = {
					"zoi:@main/tuned:ppd:to serve the power-profiles-daemon API",
				},
			},
			ppd = {
				required = {
					"zoi:@main/python/pyinotify",
					"zoi:@main/tuned",
				},
			},
			gui = {
				required = {
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/python/pygobject",
					"zoi:@main/tuned",
				},
			},
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/configobj",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/linux-procfs",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/pyinotify",
			"zoi:@main/python/pyudev",
		},
	},
})

local src = "tuned-" .. version
local ppd_files = {
	"usr/bin/tuned-ppd",
	"usr/lib/systemd/system/tuned-ppd.service",
	"usr/share/dbus-1/system-services/*PowerProfiles.service",
	"usr/share/dbus-1/system.d/*PowerProfiles.conf",
	"usr/share/polkit-1/actions/*PowerProfiles.policy",
	"etc/tuned/ppd.conf",
}
local gui_files = {
	"usr/bin/tuned-gui",
	"usr/share/applications/tuned-gui.desktop",
	"usr/share/icons/hicolor/scalable/apps/tuned.svg",
	"usr/share/man/man8/tuned-gui.8*",
	"usr/share/tuned/ui",
}

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the programs live in /usr/bin.
		sh.run(
			[[
			cd "$SRC"
			sed -i 's|/sbin/|/bin/|g' tuned.service tuned-gui.py tuned-gui.desktop tuned/ppd/tuned-ppd.service
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		cd "$SRC"
		make DESTDIR="$ROOT" SBINDIR=/usr/bin LIBEXECDIR=/usr/lib install
		make DESTDIR="$ROOT" SBINDIR=/usr/bin LIBEXECDIR=/usr/lib install-ppd
		rm -rf "$ROOT/run" "$ROOT/var"
		python -m compileall -q -d /usr/lib "$ROOT/usr/lib"
		python -O -m compileall -q -d /usr/lib "$ROOT/usr/lib"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(ppd_files)
		files.remove(gui_files)
		sh.run([[find "$ROOT/usr/share" -type d -empty -delete]])
	elseif sub == "ppd" then
		files.keep(ppd_files)
	elseif sub == "gui" then
		files.keep(gui_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import tuned.consts as c; assert c.ACTIVE_PROFILE_FILE'
			grep -q 'ExecStart=/usr/bin/tuned' "$ROOT/usr/lib/systemd/system/tuned.service"
			test -f "$ROOT/usr/lib/tuned/profiles/balanced/tuned.conf"
			test -f "$ROOT/etc/tuned/tuned-main.conf"
			test ! -e "$ROOT/usr/bin/tuned-ppd"
			test ! -e "$ROOT/usr/bin/tuned-gui"
		]],
		ppd = [[
			test -x "$ROOT/usr/bin/tuned-ppd"
			grep -q 'ExecStart=/usr/bin/tuned-ppd' "$ROOT/usr/lib/systemd/system/tuned-ppd.service"
			test -f "$ROOT/etc/tuned/ppd.conf"
			test -f "$ROOT/usr/share/dbus-1/system-services/org.freedesktop.UPower.PowerProfiles.service"
		]],
		gui = [[
			test -x "$ROOT/usr/bin/tuned-gui"
			grep -q '^Exec=/usr/bin/tuned-gui' "$ROOT/usr/share/applications/tuned-gui.desktop"
			desktop-file-validate "$ROOT/usr/share/applications/tuned-gui.desktop"
			test -f "$ROOT/usr/share/tuned/ui/tuned-gui.glade"
		]],
	}
	sh.run(checks[sub])
	return true
end
