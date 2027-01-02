local version = ZOI.VERSION or "0.6.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's archive of the release tag, hashed from a download: no
-- distribution publishes a hash of it. Upstream signs neither the tag nor its
-- commit.
local sha256 = "605e9d40d0e94c6ab9873623eae5e1db8bf9ac3e5a9f1aff48ffc3f98d97eba0"

-- Bootvine draws the systemd jobs of a boot (and of a shutdown) as a live
-- tree on the console, asks for the disk's password there, and names what
-- failed. Built as Arch Linux builds it, with the release's stable Rust
-- instead of the nightly in rust-toolchain.toml, which only rustup reads. The
-- crates come from Cargo.lock: fetched in prepare(), so the build is offline.
--
-- Two sub-packages:
-- - main: only the program. It changes nothing about the boot.
-- - boot-screen: makes it the boot screen: its units, its dracut module, and
--   Plymouth kept away from the screen and out of the initramfs. Removing it
--   brings back what was there before. Zoi's kernel pipeline builds the
--   initramfs again in both cases.
-- `bootvine install` and `bootvine uninstall` do the same by hand, for
-- systems without a package: they are not to be used with this one.
--
-- patches/0001: Bootvine starts in the initramfs, before SELinux has a policy,
-- and would keep the kernel's label (kernel_t), with which systemd refuses to
-- talk to it after the switch to the real root. It leaves the screen to the
-- next viewer, which systemd starts at once with the label of a service.
-- Nothing changes without SELinux.
-- patches/0002: shorter timeouts, as the display manager waits for it to
-- start; bootvine.enable=0 on the kernel command line turns it off, and so
-- does a console= there (a serial port), which needs the boot's text.
-- Neither is upstream yet.
--
-- Left out: the units for running it inside kmscon (among the documentation),
-- as they stop systemd's own password prompt on the console, which is what
-- is left when Bootvine fails; the OpenRC and mkinitcpio files.

metadata({
	name = "bootvine",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Live tree of the systemd jobs on the boot console",
	website = "https://codeberg.org/wvhulle/bootvine",
	git = "https://codeberg.org/wvhulle/bootvine",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Willem Vanhulle",
		website = "https://codeberg.org/wvhulle",
	},
	sub_packages = { "main", "boot-screen" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bootvine" },
		["boot-screen"] = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "rust", "boot", "console", "systemd", "tui" },
	sources = {
		{
			url = "https://codeberg.org/wvhulle/bootvine/archive/v" .. version .. ".tar.gz",
			name = "bootvine-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/rust",
				},
			},
		},
	},
	-- systemd-analyze verify.
	test = {
		required = {
			"zoi:@core/systemd",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
			},
			["boot-screen"] = {
				required = {
					"zoi:@core/dracut",
					"zoi:@core/systemd",
					"zoi:@main/bootvine",
				},
			},
		},
	},
})

local src = "bootvine"
local env = {
	SRC = src,
	VER = version,
	CARGO_PROFILE_RELEASE_DEBUG = "2",
	CARGO_PROFILE_RELEASE_STRIP = "false",
}
-- All but the OpenRC part and upstream's demos.
local crates = "-p bootvine -p bootvine-console -p bootvine-screen -p bootvine-service-manager -p bootvine-systemd"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			export CARGO_HOME="$PWD/../cargo-home"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		]],
			env
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CARGO_HOME="$PWD/../cargo-home"
			cargo build --frozen --release -p bootvine
		]],
			env
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run(
			[[
			install -Dm755 "$SRC/target/release/bootvine" "$ROOT/usr/bin/bootvine"
			# How to run it inside kmscon, as examples.
			for unit in bootvine bootvine-shutdown; do
				install -Dm644 "$SRC/bootvine-systemd/system-files/systemd/kmscon/$unit.service.d/kmscon.conf" \
					"$ROOT/usr/share/doc/bootvine/kmscon/$unit.service.d/kmscon.conf"
			done
		]],
			env
		)
		zdoc(src .. "/README.md")
		zdoc(src .. "/docs/configuration.md")
		zdoc(src .. "/docs/guide.md")
		zdoc(src .. "/docs/kmscon.md")
	else
		sh.run(
			[[
			files="$SRC/bootvine-systemd/system-files"
			units="$ROOT/usr/lib/systemd/system"
			install -Dm644 -t "$units" "$files/systemd/bootvine.service" "$files/systemd/bootvine-shutdown.service"
			install -Dm644 -t "$units/systemd-hibernate-resume.service.d" \
				"$files/systemd/systemd-hibernate-resume.service.d/bootvine.conf"
			# On as long as the package is there.
			install -d "$units/sysinit.target.wants" "$units/shutdown.target.wants"
			ln -s ../bootvine.service "$units/sysinit.target.wants/bootvine.service"
			ln -s ../bootvine-shutdown.service "$units/shutdown.target.wants/bootvine-shutdown.service"
			for unit in start poweroff reboot halt kexec; do
				install -Dm644 "$PKGLUADIR/files/plymouth.conf" "$units/plymouth-$unit.service.d/50-bootvine.conf"
			done
			# What asks questions on the console at a first boot: systemd, and
			# the units zoios-installer and Parlex's VM images write.
			for unit in systemd-firstboot zoios-first-boot parlex-firstboot; do
				install -Dm644 "$PKGLUADIR/files/console-setup.conf" "$units/$unit.service.d/50-bootvine.conf"
			done
			install -Dm755 -t "$ROOT/usr/lib/dracut/modules.d/90bootvine" "$files/dracut/90bootvine/module-setup.sh"
			install -Dm644 "$PKGLUADIR/files/dracut.conf" "$ROOT/usr/lib/dracut/dracut.conf.d/50-bootvine.conf"
		]],
			env
		)
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run(
			[[
			b="$ROOT/usr/bin/bootvine"
			"$b" --version | grep -qF "$VER"
			"$b" defaults > defaults.toml
			"$b" check "$PWD/defaults.toml"
			# Nothing that changes a boot.
			test ! -e "$ROOT/usr/lib/systemd"
			test ! -e "$ROOT/usr/lib/dracut"
			cd "$SRC"
			export CARGO_HOME="$PWD/../cargo-home"
			cargo test --frozen ]] .. crates .. "\n",
			env
		)
	else
		sh.run(
			[[
			units="$ROOT/usr/lib/systemd/system"
			for unit in bootvine bootvine-shutdown; do
				test -f "$units/$unit.service"
				# The ways out: a boot is never held up, and it can be turned off.
				grep -qx 'ConditionKernelCommandLine=!bootvine.enable=0' "$units/$unit.service"
				grep -qx 'ConditionKernelCommandLine=!console' "$units/$unit.service"
				grep -Eqx 'TimeoutStartSec=(5|10)' "$units/$unit.service"
			done
			grep -qx 'RestartForceExitStatus=75' "$units/bootvine.service"
			test "$(readlink "$units/sysinit.target.wants/bootvine.service")" = ../bootvine.service
			test "$(readlink "$units/shutdown.target.wants/bootvine-shutdown.service")" = ../bootvine-shutdown.service
			for unit in start poweroff reboot halt kexec; do
				grep -qx 'ConditionKernelCommandLine=bootvine.enable=0' "$units/plymouth-$unit.service.d/50-bootvine.conf"
			done
			# systemd reads them without a complaint (their program is in
			# another sub-package).
			mkdir -p verify/usr/bin verify/usr/lib/systemd
			cp -r "$units" verify/usr/lib/systemd/system
			cp /usr/lib/systemd/system/*.target verify/usr/lib/systemd/system/
			for program in bootvine systemctl; do
				install -m755 /bin/true "verify/usr/bin/$program"
			done
			systemd-analyze verify --root="$PWD/verify" --man=no --recursive-errors=no \
				bootvine.service bootvine-shutdown.service
			m="$ROOT/usr/lib/dracut/modules.d/90bootvine/module-setup.sh"
			test -x "$m"
			bash -n "$m"
			bash -n "$ROOT/usr/lib/dracut/dracut.conf.d/50-bootvine.conf"
		]],
			env
		)
	end
	return true
end
