local version = ZOI.VERSION or "1.44.0"
local sha512 = "ef3d227fb24a7395301d600f433ec459c90997d9976f00ff243d7d035752b27e21ef7a089da4a754f756ffe3d2d7b224436113137c48a233bfc2736dc518678c"
-- The signed list of every release file's SHA-512: SHA512SUMS (signed
-- SHA512SUMS.asc and SHA512SUMS.sig.pq) since 1.35.7, checksums.txt before.
local function sums_file(v)
	local major, minor, patch = string.match(v, "^(%d+)%.(%d+)%.(%d+)")
	major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
	if not major then
		return "SHA512SUMS"
	end
	if major ~= 1 then
		return major > 1 and "SHA512SUMS" or "checksums.txt"
	end
	if minor ~= 35 then
		return minor > 35 and "SHA512SUMS" or "checksums.txt"
	end
	return patch >= 7 and "SHA512SUMS" or "checksums.txt"
end
local sums = sums_file(version)
-- Its hash: it lists every asset's SHA-512 (the tarball's above among them)
-- and is the file releases sign (since 1.35.2; before, each asset had its
-- own signature).
local sums_sha512 = "657ba47c3503a3362d0d5802b667d2c90a3e3fa2a128a4601513ea2f5e2844a6a8481dd7c911bc472eee4a444d525960d903a5b906c9e9036706b8e8a0738dfa"
local release = "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-" .. version .. "/downloads"
-- Zillowe release signing key, as published at
-- https://zillowe.pages.dev/keys/zillowe-main.asc.
local signing_key = "B2DF6A70FAEBAF2F43D9D68B79590A44041642E9"
-- Its post-quantum counterpart (zillowe-main-pq, ML-DSA-87+Ed448), as
-- published at https://zillowe.pages.dev/keys/zillowe-main-pq.asc. Releases
-- sign their checksum list with both (.asc and .sig.pq).
local signing_key_pq = "5D76A82B994A5F0E10F60060849CE790105F6CD2B3BAF6CF38BACBBDB4ED0128"

-- env.toml sits next to the recipe while building. An installed archive
-- carries only this file, and its build values are no longer needed then.
local env_ok, env = pcall(IMPORT, "env.toml")
if not env_ok and not tostring(env):find("No such file", 1, true) then
	error(env)
end
local build_env = env_ok and env or {}

metadata({
	name = "zoi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Advanced Package Manager & Environment Orchestrator",
	website = "https://zillowe.qzz.io/zds/zoi",
	git = "https://gitlab.com/zillowe/zillwen/zusty/zoi.git",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	bins = { "zoi" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		zoid = { "zoid" },
		installer = { "zoios-installer", "parlex-installer", "zoiosinstall", "parlexinstall" },
		["installer-gui"] = { "zoios-installer-gui", "zoios-installer-gui-launch" },
		["software-center"] = { "zoi-software-center" },
		["distro-check"] = { "distro-check" },
		["media-writer"] = { "zoios-media-writer" },
		["distro-check"] = { "distro-check" },
	},
	types = { "source" },
	-- installer: zoios-installer, the guided installer the live image runs;
	-- installer-gui: the graphical one of the desktop live images;
	-- software-center: Zoi's graphical software center;
	-- media-writer: writes Parlex Linux and ISO files to USB drives;
	-- distro-check: a script that checks a distribution against
	-- freedesktop.org, FHS 3.0, POSIX.1-2024 and common practice.
	sub_packages = { "main", "zoid", "installer", "installer-gui", "software-center", "media-writer", "distro-check" },
	main_subs = { "main" },
	-- These were packages of their own.
	sub_replaces = {
		["installer-gui"] = { "@main/zoios-installer-gui<=1.38.0" },
		["distro-check"] = { "@zillowe/distro-check<=1.38.0" },
	},
	scope = "system",
	scopes = { "system" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "zoi" },
		},
		zoid = {
			commands = { "zoid" },
		},
	},
	platforms = { "linux-amd64" },
	-- Only software-center's helper for Flatpak links these. It is a program
	-- of its own so that the rest works without them, and Flatpak is optional.
	requires_exclude = {
		"libflatpak.so.*",
		"libgio-2.0.so.*",
		"libglib-2.0.so.*",
		"libgobject-2.0.so.*",
		"libostree-1.so.*",
	},
	ci = {
		-- A release Rust build, GPUI included.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	tags = { "zillowe", "package-manager", "cli" },
	sources = {
		{
			url = release .. "/zoi-" .. version .. ".tar.gz",
			sha512 = sha512,
			-- Kept, to check it against the signed checksums in prepare().
			keep = true,
		},
		{
			url = release .. "/" .. sums,
			sha512 = sums_sha512,
			sig = { ".asc", ".sig.pq" },
			keys = { signing_key, signing_key_pq },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/just",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					-- GPUI's windowing, keyboard and font libraries, for the
					-- graphical programs.
					"zoi:@core/wayland",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					-- The Software Center's helper for Flatpak links its
					-- library (flatpak.pc, since 1.42.0).
					"zoi:@main/flatpak:dev",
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
					"zoi:@core/git",
					"zoi:@core/glibc",
					-- liblzma (the xz2 crate) and libz (the built-in libgit2's
					-- zlib); libgit2, OpenSSL, SQLite and zstd are built
					-- into Zoi.
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
				optional = {
					"zoi:@core/bubblewrap:for building pure packages and running isolated apps",
					"zoi:@main/fwupd:for updating the devices' firmware (zoi system firmware)",
				},
			},
			zoid = {
				required = {
					"zoi:@core/zoi:main",
				},
			},
			-- What the installer runs: zoi (and bubblewrap, for zoi system
			-- distro chroot), the partitioning, encryption and mkfs tools of
			-- the filesystems it offers, loadkeys and udevadm.
			installer = {
				required = {
					"zoi:@core/zoi:main",
					-- What it installs: Parlex Linux
					-- (/usr/share/zoios-installer/distro.yaml), for the
					-- graphical installer too, which requires this one.
					"zoi:@core/parlex/installer",
					"zoi:@core/bubblewrap",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/util-linux",
					"zoi:@core/cryptsetup",
					"zoi:@core/dosfstools",
					"zoi:@core/e2fsprogs",
					"zoi:@core/btrfs-progs",
					"zoi:@core/xfsprogs",
					"zoi:@core/f2fs-tools",
					"zoi:@core/kbd",
					"zoi:@core/systemd",
					"zoi:@core/curl",
				},
			},
			["installer-gui"] = {
				required = {
					-- It installs through zoios-installer's library, which
					-- runs zoi and the tools that sub-package pulls in.
					"zoi:@core/zoi:installer",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					-- GPUI draws with Vulkan, loading the driver at run time.
					"zoi:@core/vulkan-icd-loader",
					-- cfdisk, for partitioning by hand.
					"zoi:@core/util-linux",
				},
				optional = {
					"zoi:@main/mesa:Vulkan drivers (lavapipe in virtual machines)",
					"zoi:@main/fonts/zeno:the interface's typeface",
					"zoi:@core/sudo:starting it as root without a prompt (live systems)",
					"zoi:@core/polkit:starting it as root through the desktop's polkit agent",
				},
			},
			["software-center"] = {
				required = {
					-- Every change is made by the zoi command, through pkexec
					-- for the system.
					"zoi:@core/zoi:main",
					"zoi:@core/polkit",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					-- GPUI draws with Vulkan, loading the driver at run time.
					"zoi:@core/vulkan-icd-loader",
				},
				optional = {
					"zoi:@main/flatpak:applications from Flathub and other Flatpak remotes",
					"zoi:@main/mesa:Vulkan drivers (lavapipe in virtual machines)",
					"zoi:@main/fonts/zeno:the interface's typeface",
				},
			},
			-- A POSIX shell and the utilities the script itself runs; every
			-- other tool it looks for is what it checks, not what it needs.
			["distro-check"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/gawk",
					"zoi:@core/glibc",
					"zoi:@core/grep",
					"zoi:@core/sed",
				},
				optional = {
					"zoi:@core/gcc:main:for the C library and header checks (cc)",
					"zoi:@core/curl:main:for the HTTPS check (--network)",
					"zoi:@core/binutils:for the library and program checks (--deep)",
				},
			},
			-- It works without zoi. udisks2 lists, opens, ejects and formats
			-- the drives, and asks polkit.
			["media-writer"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					-- GPUI draws with Vulkan, loading the driver at run time.
					"zoi:@core/vulkan-icd-loader",
					"zoi:@main/udisks2",
				},
				optional = {
					"zoi:@main/mesa:Vulkan drivers (lavapipe in virtual machines)",
					"zoi:@main/fonts/zeno:the interface's typeface",
					"zoi:@main/xdg-desktop-portal:choosing an ISO file (with the desktop's own portal)",
				},
			},
			-- A POSIX shell and the utilities the script itself runs; every
			-- other tool it looks for is what it checks, not what it needs.
			["distro-check"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/gawk",
					"zoi:@core/glibc",
					"zoi:@core/grep",
					"zoi:@core/sed",
				},
				optional = {
					"zoi:@core/gcc:main:for the C library and header checks (cc)",
					"zoi:@core/curl:main:for the HTTPS check (--network)",
					"zoi:@core/binutils:for the library and program checks (--deep)",
				},
			},
		},
	},
})

-- zoid may be running the very upgrade a restart would end: the
-- zoid-restart hook restarts it once that is done.
service({
	units = {
		systemd = { "zoid.service" },
	},
	restart = false,
})

-- zoid is the ZoiOS system daemon (`zoi system`, PackageKit), so it starts at
-- boot once installed. Hooks are shared by all sub-packages; the unit file
-- exists only when the zoid sub-package is installed.
hooks({
	post_install = {
		[[
		if [ -f /usr/lib/systemd/system/zoid.service ] && [ -x /usr/bin/systemctl ]; then
			systemctl enable zoid.service
		fi
		]],
	},
})

function prepare()
	-- The pinned tarball is also the one the signed checksums list.
	cmd(
		[[
		grep -E "^[0-9a-f]{128}  (\./)?zoi-$VER\.tar\.gz$" "$SUMS" \
			| sed "s|  \./|  |" | sha512sum --check -
		rm "zoi-$VER.tar.gz"
	]],
		{ check = true, env = { VER = version, SUMS = sums } }
	)
end

function build()
	local env = { VER = version }
	for name, value in pairs(build_env) do
		env[name] = value
	end
	cmd(
		[[
		cd "zoi-$VER"
		./configure --prefix=/usr --with-bin=all
		just build
		just man
		just completions

		# The graphical programs, in a second build so that GPUI does not
		# change what the command line programs are linked with.
		./configure --prefix=/usr --with-bin=zoios-installer-gui,zoi-software-center,zoios-media-writer
		just build
		# The installer's desktop entry, named after the distribution, with
		# the installer's own icon.
		sed -e 's/@DISTRO_NAME@/Parlex Linux/' -e 's/@ICON@/org.zillowe.ZoiosInstaller/' \
			crates/installer-gui/data/org.zillowe.ZoiosInstaller.desktop.in \
			>org.zillowe.ZoiosInstaller.desktop
	]],
		{ check = true, env = env }
	)
end

function package(args)
	local src = "zoi-" .. version
	if args.sub == "zoid" then
		zcp(src .. "/target/release/zoid", "${usrroot}/usr/bin/zoid")
		zcp(src .. "/crates/daemon/zoid.service", "${usrroot}/usr/lib/systemd/system/zoid.service")
		-- Lets zoid own org.freedesktop.PackageKit on the system bus
		zcp(
			src .. "/crates/daemon/org.freedesktop.PackageKit.conf",
			"${usrroot}/usr/share/dbus-1/system.d/org.freedesktop.PackageKit.conf"
		)
		-- The polkit actions zoid checks for its PackageKit interface (since
		-- 1.38): without them every desktop request from a user is refused.
		local policy = src .. "/crates/daemon/org.freedesktop.packagekit.policy"
		if UTILS.FS.exists(policy) then
			zcp(policy, "${usrroot}/usr/share/polkit-1/actions/org.freedesktop.packagekit.policy")
		end
		-- PackageKit offline updates (since 1.38): installs a prepared
		-- update at the next boot, in system-update.target.
		local offline = src .. "/crates/daemon/zoi-offline-update.service"
		if UTILS.FS.exists(offline) then
			zcp(offline, "${usrroot}/usr/lib/systemd/system/zoi-offline-update.service")
			zln(
				"../zoi-offline-update.service",
				"${usrroot}/usr/lib/systemd/system/system-update.target.wants/zoi-offline-update.service"
			)
		end
		-- Tell that the system runs from a snapshot (since 1.44). The first
		-- also shows Zoi that a snapshot can start below a throw-away layer.
		for dir, target in pairs({ system = "multi-user.target", user = "graphical-session.target" }) do
			local notice = src .. "/crates/daemon/" .. (dir == "user" and "user/" or "") .. "zoi-snapshot-notice.service"
			if UTILS.FS.exists(notice) then
				local units = "${usrroot}/usr/lib/systemd/" .. dir .. "/"
				zcp(notice, units .. "zoi-snapshot-notice.service")
				zln("../zoi-snapshot-notice.service", units .. target .. ".wants/zoi-snapshot-notice.service")
			end
		end
		-- Restarts a running zoid after an update so the new daemon is loaded
		zcp("${pkgluadir}/hooks/zoid-restart.hook.yaml", "${pkgstore}/hooks/zoid-restart.hook.yaml")
		zman(src .. "/dist/man/zoid.8")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "installer" then
		zcp(src .. "/target/release/zoios-installer", "${usrroot}/usr/bin/zoios-installer")
		-- The names people look for on Parlex, and archinstall-style ones.
		for _, name in ipairs({ "parlex-installer", "zoiosinstall", "parlexinstall" }) do
			zln("zoios-installer", "${usrroot}/usr/bin/" .. name)
		end
		zman(src .. "/dist/man/zoios-installer.8")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "installer-gui" then
		local data = src .. "/crates/installer-gui/data/"
		zcp(src .. "/target/release/zoios-installer-gui", "${usrroot}/usr/bin/zoios-installer-gui")
		zcp(data .. "zoios-installer-gui-launch", "${usrroot}/usr/bin/zoios-installer-gui-launch")
		zcp(
			src .. "/org.zillowe.ZoiosInstaller.desktop",
			"${usrroot}/usr/share/applications/org.zillowe.ZoiosInstaller.desktop"
		)
		zcp(
			data .. "org.zillowe.ZoiosInstaller.metainfo.xml",
			"${usrroot}/usr/share/metainfo/org.zillowe.ZoiosInstaller.metainfo.xml"
		)
		-- Newer than the release's (this one and the Software Center's): the
		-- next release has them in its data directories.
		zcp(
			"${pkgluadir}/files/icons/org.zillowe.ZoiosInstaller.svg",
			"${usrroot}/usr/share/icons/hicolor/scalable/apps/org.zillowe.ZoiosInstaller.svg"
		)
		zman(src .. "/dist/man/zoios-installer-gui.8")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "software-center" then
		local data = src .. "/crates/software-center/data/"
		zcp(src .. "/target/release/zoi-software-center", "${usrroot}/usr/bin/zoi-software-center")
		-- Only the Software Center starts it, as the user, from where `just`
		-- had it built for (never PATH).
		zcp(
			src .. "/target/release/zoi-software-center-flatpak",
			"${usrroot}/usr/libexec/zoi-software-center-flatpak"
		)
		zcp(
			data .. "org.zillowe.SoftwareCenter.desktop",
			"${usrroot}/usr/share/applications/org.zillowe.SoftwareCenter.desktop"
		)
		zcp(
			data .. "org.zillowe.SoftwareCenter.metainfo.xml",
			"${usrroot}/usr/share/metainfo/org.zillowe.SoftwareCenter.metainfo.xml"
		)
		zcp(
			"${pkgluadir}/files/icons/org.zillowe.SoftwareCenter.svg",
			"${usrroot}/usr/share/icons/hicolor/scalable/apps/org.zillowe.SoftwareCenter.svg"
		)
		-- The type of .zpa files, which it opens (since 1.43.0);
		-- shared-mime-info's hook updates the database.
		if UTILS.FS.exists(data .. "org.zillowe.SoftwareCenter.mime.xml") then
			zcp(
				data .. "org.zillowe.SoftwareCenter.mime.xml",
				"${usrroot}/usr/share/mime/packages/org.zillowe.SoftwareCenter.xml"
			)
		end
		-- Its daily update notification. Not switched on (upstream's
		-- timers.target.d drop-in is left out): @main/parlex/desktop does it
		-- for the desktops.
		for _, unit in ipairs({ "zoi-software-center-notify.service", "zoi-software-center-notify.timer" }) do
			zcp(data .. "systemd/" .. unit, "${usrroot}/usr/lib/systemd/user/" .. unit)
		end
		zcp(data .. "config.example.yaml", "${usrroot}/usr/share/doc/zoi-software-center/config.example.yaml")
		zman(src .. "/dist/man/zoi-software-center.1")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "distro-check" then
		-- The script compiles its C helper from syscheck.c in its own
		-- directory (inside the checked root with --root), so both stay
		-- together and /usr/bin gets a small wrapper.
		local scripts = src .. "/scripts/distro-check/"
		zcp(scripts .. "distro-check.sh", "${usrroot}/usr/lib/distro-check/distro-check.sh")
		zcp(scripts .. "syscheck.c", "${usrroot}/usr/lib/distro-check/syscheck.c")
		zcp("${pkgluadir}/files/distro-check", "${usrroot}/usr/bin/distro-check")
		zchmod("${usrroot}/usr/lib/distro-check/distro-check.sh", "0755")
		zchmod("${usrroot}/usr/lib/distro-check/syscheck.c", "0644")
		zchmod("${usrroot}/usr/bin/distro-check", "0755")
		zman(src .. "/dist/man/distro-check.1")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "media-writer" then
		local data = src .. "/crates/media-writer/data/"
		zcp(src .. "/target/release/zoios-media-writer", "${usrroot}/usr/bin/zoios-media-writer")
		zcp(
			data .. "org.zillowe.MediaWriter.desktop",
			"${usrroot}/usr/share/applications/org.zillowe.MediaWriter.desktop"
		)
		zcp(
			data .. "org.zillowe.MediaWriter.metainfo.xml",
			"${usrroot}/usr/share/metainfo/org.zillowe.MediaWriter.metainfo.xml"
		)
		zcp(
			data .. "org.zillowe.MediaWriter.svg",
			"${usrroot}/usr/share/icons/hicolor/scalable/apps/org.zillowe.MediaWriter.svg"
		)
		zman(src .. "/dist/man/zoios-media-writer.1")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "distro-check" then
		-- The script compiles its C helper from syscheck.c in its own
		-- directory (inside the checked root with --root), so both stay
		-- together and /usr/bin gets a small wrapper.
		local scripts = src .. "/scripts/distro-check/"
		zcp(scripts .. "distro-check.sh", "${usrroot}/usr/lib/distro-check/distro-check.sh")
		zcp(scripts .. "syscheck.c", "${usrroot}/usr/lib/distro-check/syscheck.c")
		zcp("${pkgluadir}/files/distro-check", "${usrroot}/usr/bin/distro-check")
		zchmod("${usrroot}/usr/lib/distro-check/distro-check.sh", "0755")
		zchmod("${usrroot}/usr/lib/distro-check/syscheck.c", "0644")
		zchmod("${usrroot}/usr/bin/distro-check", "0755")
		zman(src .. "/dist/man/distro-check.1")
		zlicense(src .. "/LICENSE")
		return
	end

	local bin = src .. "/target/release/zoi"
	zcp(bin, "${usrroot}/usr/bin/zoi")

	local completions = src .. "/dist/completions/"
	zshell(completions .. "zoi.bash", "bash")
	zshell(completions .. "_zoi", "zsh")
	zshell(completions .. "zoi.fish", "fish")
	zshell(completions .. "zoi.elv", "elvish")

	-- The command-not-found hooks (since 1.35.9): Parlex's bash.bashrc and
	-- zsh's zshrc load them; fish loads its own.
	local hooks = src .. "/crates/cli/shell/"
	if UTILS.FS.exists(hooks .. "command-not-found.bash") then
		for _, shell in ipairs({ "bash", "zsh", "ps1" }) do
			zcp(hooks .. "command-not-found." .. shell, "${usrroot}/usr/share/zoi/command-not-found." .. shell)
		end
		zcp(
			hooks .. "command-not-found.fish",
			"${usrroot}/usr/share/fish/vendor_functions.d/fish_command_not_found.fish"
		)
		zcp(hooks .. "command-not-found.elv", "${usrroot}/usr/share/elvish/lib/zoi-command-not-found.elv")
	end

	-- The daily look for updates, told at login (since 1.40); off until
	-- zoi-update-notice.timer is enabled, as the installer does.
	local units = src .. "/crates/cli/systemd/"
	for _, unit in ipairs({ "zoi-update-notice.service", "zoi-update-notice.timer" }) do
		if UTILS.FS.exists(units .. unit) then
			zcp(units .. unit, "${usrroot}/usr/lib/systemd/system/" .. unit)
		end
	end

	zman(src .. "/dist/man/zoi.1")
	zman(src .. "/dist/man/zoi-rs.3")
	zman(src .. "/dist/man/zoi-lua.5")
	zlicense(src .. "/LICENSE")
end

function test(args)
	if args.sub == "distro-check" then
		-- A script with a version of its own, not Zoi's.
		cmd(
			[[
			test -x "$ROOT/usr/bin/distro-check"
			test -f "$ROOT/usr/lib/distro-check/syscheck.c"
			sh "$ROOT/usr/lib/distro-check/distro-check.sh" --help | grep -q "POSIX.1-2024"
			sh "$ROOT/usr/lib/distro-check/distro-check.sh" --version
		]],
			{ check = true }
		)
		return true
	end

	-- Each sub-package ships its own binary.
	local bin = ({
		zoid = "zoid",
		installer = "zoios-installer",
		["installer-gui"] = "zoios-installer-gui",
		["software-center"] = "zoi-software-center",
		["media-writer"] = "zoios-media-writer",
	})[args.sub] or "zoi"
	cmd([["$ROOT/usr/bin/$BIN" --version | grep -qF "$VER"]], { check = true, env = { BIN = bin, VER = version } })
	if args.sub == "installer" then
		-- The symlinked names run it too.
		cmd([["$ROOT/usr/bin/parlexinstall" --help >/dev/null]], { check = true })
	elseif args.sub == "installer-gui" then
		cmd(
			[[
			test -x "$ROOT/usr/bin/zoios-installer-gui-launch"
			d="$ROOT/usr/share/applications/org.zillowe.ZoiosInstaller.desktop"
			grep -qx 'Name=Install Parlex Linux' "$d"
			grep -qx 'Icon=org.zillowe.ZoiosInstaller' "$d"
			test -s "$ROOT/usr/share/icons/hicolor/scalable/apps/org.zillowe.ZoiosInstaller.svg"
			! grep -q '@' "$d"
		]],
			{ check = true }
		)
	elseif args.sub == "software-center" then
		cmd(
			[[
			grep -qx 'Exec=zoi-software-center %u' \
				"$ROOT/usr/share/applications/org.zillowe.SoftwareCenter.desktop"
			# Its helper for Flatpak starts and greets, and is not setuid.
			helper="$ROOT/usr/libexec/zoi-software-center-flatpak"
			test -x "$helper"
			test ! -u "$helper"
			greeting="$("$helper" </dev/null 2>/dev/null || true)"
			case "$greeting" in
			'{"hello":'*) ;;
			*) echo "the helper for Flatpak does not greet: $greeting" >&2; exit 1 ;;
			esac
		]],
			{ check = true }
		)
	elseif args.sub == "media-writer" then
		cmd(
			[[
			grep -qx 'Exec=zoios-media-writer %f' \
				"$ROOT/usr/share/applications/org.zillowe.MediaWriter.desktop"
			test -s "$ROOT/usr/share/icons/hicolor/scalable/apps/org.zillowe.MediaWriter.svg"
		]],
			{ check = true }
		)
	end
	return true
end
