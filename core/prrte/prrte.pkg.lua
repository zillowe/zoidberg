local version = ZOI.VERSION or "3.0.14"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"61d4b643f507062eadd040669c3217c3abd920531849699f922b5533215b07bdef63b013ffbfb961f648c286957a9946fd46ad7c5e1043ba4373baff9735b019"

-- PMIx Reference RunTime Environment, which launches Open MPI's jobs (mpirun):
-- as Rocky Linux's prrte, prrte-libs and prrte-devel, with Arch Linux's
-- configuration directory and files: pterm is renamed prrte-pterm (PuTTY's
-- terminal has the name), and prrte-ssh (files/) runs ssh, which prrte needs
-- configured even where jobs stay on one machine, so OpenSSH stays optional.
-- Without Rocky's Torque and Grid Engine support.

metadata({
	name = "prrte",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "PMIx Reference RunTime Environment: launches and manages parallel jobs",
	website = "https://github.com/openpmix/prrte",
	git = "https://github.com/openpmix/prrte",
	-- As Rocky Linux.
	license = "BSD-3-Clause-Open-MPI AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenPMIx project",
		website = "https://github.com/openpmix/prrte",
	},
	-- main: prterun, prte, prted, prun, pterm (prrte-pterm) and the other
	-- tools, configuration and help texts
	-- libs: libprrte
	-- dev: its headers and libprrte.so
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_provides = {
		main = {},
		libs = { "libprrte.so" },
		dev = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/prrte/prte-default-hostfile",
			"${usrroot}/etc/prrte/prte-mca-params.conf",
			"${usrroot}/etc/prrte/prte.conf",
		},
		libs = {},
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
			commands = { "prterun" },
			hints = { dnf = "prrte", pacman = "prrte" },
		},
	},
	tags = { "c", "library", "cli", "hpc" },
	sources = {
		{
			url = "https://github.com/openpmix/prrte/releases/download/v" .. version .. "/prrte-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/hwloc:dev",
					"zoi:@core/libevent",
					"zoi:@core/make",
					"zoi:@core/openpmix:dev",
					"zoi:@core/perl",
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
					"zoi:@core/prrte:libs",
				},
				optional = {
					"zoi:@core/openssh: jobs on other machines",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/hwloc:libs",
					"zoi:@core/libevent",
					"zoi:@core/openpmix:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/prrte:libs",
				},
			},
		},
	},
})

local src = "prrte-" .. version

function build()
	once.run("built", function()
		sh.run([[printf 'export HOSTNAME=buildhost USER=builduser\n' > .build-env]])
		-- As Arch Linux: prrte-ssh is the default ssh agent.
		sh.run([[cat "$PKGLUADIR/files/prte-mca-params.conf" >> "$SRC/src/etc/prte-mca-params.conf"]], { SRC = src })
		sh.run(
			[[
			. ./.build-env
			cd "$SRC"
			./configure --prefix=/usr --sysconfdir=/etc/prrte --disable-static
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "libs" then
		files.keep({ "usr/lib/libprrte.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libprrte.so" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libprrte.so.*", "usr/include", "usr/lib/libprrte.so" })
		sh.run([[
			mv "$ROOT/usr/bin/pterm" "$ROOT/usr/bin/prrte-pterm"
			mv "$ROOT/usr/share/man/man1/pterm.1" "$ROOT/usr/share/man/man1/prrte-pterm.1"
			install -Dm755 "$PKGLUADIR/files/prrte-ssh" "$ROOT/usr/bin/prrte-ssh"
		]])
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's tests (as Arch Linux's check), once.
	if sub == "libs" then
		sh.run([[. ./.build-env && make -k -C "$SRC" check]], { SRC = src })
	end
	local checks = {
		-- (--version is a message read from /usr/share/prte.)
		main = [[
			PRTE_PKGDATADIR="$ROOT/usr/share/prte" LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" \
				"$ROOT/usr/bin/prte_info" | grep -F "$VER"
			test -x "$ROOT/usr/bin/prrte-pterm"
		]],
		dev = [[
			test -f "$ROOT/usr/include/prte.h"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
