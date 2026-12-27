local version = ZOI.VERSION or "1.5.5"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball. The sha512 is Arch Linux's PKGBUILD's, the
-- sha256 the digest GitHub publishes for the release asset; both are
-- checked. Its signature is made by Cisco Talos' key
-- (5BADCA2665EF59DCF8A23D8B707F0DB480836771), but over SHA-1, as is the
-- key's own, which Zoi does not accept.
local sha512 =
	"5c9d2d83ca9615fa2f7bbc1347d7fc65dd044dc567a3e9b5058dae6bad8cdc06d8f1c643b42e0eb98eb9f59e8529c4845a91bfe62a370b03c2b996f6113fba1f"
local sha256 = "90284644e5568732c15fc4f4312fd0f09ac14c14e5b29fba3909d4da4e281b1e"

-- ClamAV, the free virus scanner, as Arch Linux builds it: with the system
-- libmspack, and its bytecode signatures interpreted (its JIT needs an old
-- LLVM). Without its RAR unpacker, as Fedora: UnRAR's license is not free,
-- so its code is deleted and files inside RAR archives are not scanned.
-- No signatures come with it: freshclam downloads them (110 MB at first).
-- Loaded, they take more than 1 GB of memory, in each clamscan and all the
-- time in clamd.
--   main:         clamscan, freshclam and the other tools, the library,
--                 and clamav-freshclam.service, which updates the
--                 signatures several times a day
--   daemon:       clamd, which keeps the signatures loaded, its clients
--                 clamdscan and clamdtop, and clamonacc, which scans files
--                 as they are opened. As packaged it only reports:
--                 upstream's unit moves what it finds away.
--   milter:       the mail filter for Postfix and sendmail, over clamd
--   desktop-scan: a scan of the users' files every day, for desktops
--                 (clamav-desktop-scan.timer). It only reports, with a
--                 notification to the user whose file it is, and nothing
--                 stays in memory between the scans. The files it reads
--                 can come from anyone, so clamscan runs as a user of its
--                 own that can read, but not write, and has no network.
--                 Settings: /etc/clamav/desktop-scan.conf
--   dev:          headers, .so links, the Rust part's static library
-- All services are off until they are enabled.

metadata({
	name = "clamav",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Anti-virus toolkit",
	website = "https://www.clamav.net/",
	git = "https://github.com/Cisco-Talos/clamav",
	-- As Fedora: ClamAV is GPL-2.0-only; the crates linked in add the rest.
	license = "GPL-2.0-only AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cisco Systems, Inc. and the ClamAV contributors",
		website = "https://www.clamav.net/",
	},
	sub_packages = { "main", "daemon", "milter", "desktop-scan", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "clamscan", "freshclam", "sigtool", "clambc", "clamconf", "clamsubmit" },
		daemon = { "clamd", "clamdscan", "clamdtop", "clamonacc" },
		milter = { "clamav-milter" },
		["desktop-scan"] = {},
		dev = { "clamav-config" },
	},
	sub_provides = {
		main = { "libclamav.so", "libfreshclam.so" },
		daemon = {},
		milter = {},
		["desktop-scan"] = {},
		dev = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/clamav/freshclam.conf",
			"${usrroot}/etc/logrotate.d/clamav",
		},
		daemon = { "${usrroot}/etc/clamav/clamd.conf" },
		milter = { "${usrroot}/etc/clamav/clamav-milter.conf" },
		["desktop-scan"] = { "${usrroot}/etc/clamav/desktop-scan.conf" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "clamscan", "freshclam" },
			hints = { dnf = "clamav", pacman = "clamav", apt = "clamav" },
		},
		daemon = {
			commands = { "clamd", "clamdscan" },
			hints = { dnf = "clamd", pacman = "clamav", apt = "clamav-daemon" },
		},
		milter = {
			commands = { "clamav-milter" },
			hints = { dnf = "clamav-milter", pacman = "clamav", apt = "clamav-milter" },
		},
	},
	tags = { "c", "rust", "security", "antivirus", "cli", "daemon" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = {
				"https://github.com/Cisco-Talos/clamav/releases/download/clamav-"
					.. version
					.. "/clamav-"
					.. version
					.. ".tar.gz",
				"https://www.clamav.net/downloads/production/clamav-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					-- upstream's unit tests
					"zoi:@core/check",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/libmspack",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/pytest",
					"zoi:@core/rust",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
					"zoi:@main/libmilter:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/libmspack",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
				},
				optional = {
					"zoi:@core/logrotate: keeps the logs small",
					"zoi:@main/clamav:daemon: scanning without loading the signatures each time",
					"zoi:@main/clamav:desktop-scan: scanning the users' files every day",
				},
			},
			daemon = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
					"zoi:@core/openssl",
					"zoi:@core/systemd:libs",
					"zoi:@main/clamav",
				},
			},
			milter = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@main/clamav:daemon",
					"zoi:@main/libmilter",
				},
			},
			["desktop-scan"] = {
				required = {
					-- a report that only its user can read (setfacl)
					"zoi:@core/acl",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/clamav",
					"zoi:@main/libnotify",
				},
			},
			dev = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/openssl",
					"zoi:@main/clamav",
				},
			},
		},
	},
})

-- Each sub-package manages those of its own; none is on by itself.
service({
	units = {
		systemd = {
			"clamav-freshclam.service",
			"clamav-daemon.socket",
			"clamav-daemon.service",
			"clamav-milter.service",
			"clamav-desktop-scan.timer",
		},
	},
})

local src = "clamav-" .. version
local units = "usr/lib/systemd/system/"
local cargo_env = [[
	export CARGO_HOME="$PWD/cargo-home"
]]

-- The files upstream installs, by sub-package; main has the rest.
local parts = {
	daemon = {
		"etc/clamav/clamd.conf",
		"usr/bin/clamd",
		"usr/bin/clamdscan",
		"usr/bin/clamdtop",
		"usr/bin/clamonacc",
		units .. "clamav-clamonacc.service",
		units .. "clamav-daemon.service",
		units .. "clamav-daemon.socket",
		"usr/share/man/man1/clamdscan.1",
		"usr/share/man/man1/clamdtop.1",
		"usr/share/man/man5/clamd.conf.5",
		"usr/share/man/man8/clamd.8",
		"usr/share/man/man8/clamonacc.8",
	},
	milter = {
		"etc/clamav/clamav-milter.conf",
		"usr/bin/clamav-milter",
		"usr/share/man/man5/clamav-milter.conf.5",
		"usr/share/man/man8/clamav-milter.8",
	},
	dev = {
		"usr/bin/clamav-config",
		"usr/include",
		"usr/lib/libclamav.so",
		"usr/lib/libclamav_rust.a",
		"usr/lib/libfreshclam.so",
		"usr/lib/pkgconfig",
	},
}

-- Turns the example configuration into one that works, as Arch Linux.
local configure = [[
	cd "$SRC/etc"
	sed -E -i \
		-e 's|^Example$|#Example|' \
		-e 's|^#User .+|User clamav|' \
		-e 's|^#LogTime .+|LogTime yes|' \
		clamd.conf.sample freshclam.conf.sample clamav-milter.conf.sample
	# The daemon and the milter use a socket the user clamav can reach.
	sed -E -i \
		-e 's|^#LogFile .+|LogFile /var/log/clamav/clamd.log|' \
		-e 's|^#TemporaryDirectory .+|TemporaryDirectory /tmp|' \
		-e 's|^#LocalSocket /run/.+|LocalSocket /run/clamav/clamd.ctl|' \
		clamd.conf.sample
	sed -E -i \
		-e 's|^#LogFile .+|LogFile /var/log/clamav/clamav-milter.log|' \
		-e 's|^#TemporaryDirectory .+|TemporaryDirectory /tmp|' \
		-e 's|^#MilterSocket /run/.+|MilterSocket /run/clamav/clamav-milter.sock|' \
		-e 's|^#MilterSocketMode .+|MilterSocketMode 660|' \
		-e 's|^#ClamdSocket unix:.+|ClamdSocket unix:/run/clamav/clamd.ctl|' \
		clamav-milter.conf.sample
	# clamd looks for new signatures itself every ten minutes (SelfCheck).
	sed -E -i \
		-e 's|^#UpdateLogFile .+|UpdateLogFile /var/log/clamav/freshclam.log|' \
		-e 's|^#DatabaseOwner .+|DatabaseOwner clamav|' \
		freshclam.conf.sample
	grep -qx 'LocalSocket /run/clamav/clamd.ctl' clamd.conf.sample
	grep -qx 'ClamdSocket unix:/run/clamav/clamd.ctl' clamav-milter.conf.sample
	grep -qx 'UpdateLogFile /var/log/clamav/freshclam.log' freshclam.conf.sample
]]

function prepare()
	once.run("prepared", function()
		-- Code that is not free, and a copy of libmspack.
		sh.run([[rm -r "$SRC/libclamunrar" "$SRC/libclammspack"]], { SRC = src })
		sh.run(configure, { SRC = src })
		-- Upstream's units name /usr/sbin, and clamonacc's moves files to
		-- /root/quarantine.
		sh.run([[
			sed -i 's|@prefix@/sbin/|@prefix@/bin/|' "$SRC"/*/*.service.in
			sed -i 's| --move=/root/quarantine||' "$SRC/clamonacc/clamav-clamonacc.service.in"
			! grep -rq -e '--move' -e '/sbin/' "$SRC"/*/*.service.in
		]], { SRC = src })
		-- Pinned by Cargo.lock; nothing to fetch if the tarball has them.
		sh.run(cargo_env .. [[
			cd "$SRC"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(cargo_env .. [[
			export CARGO_NET_OFFLINE=true
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_INSTALL_SBINDIR=bin \
				-DAPP_CONFIG_DIRECTORY=/etc/clamav \
				-DDATABASE_DIRECTORY=/var/lib/clamav \
				-DSYSTEMD_UNIT_DIR=/usr/lib/systemd/system \
				-DBYTECODE_RUNTIME=interpreter \
				-DDO_NOT_SET_RPATH=ON \
				-DENABLE_EXTERNAL_MSPACK=ON \
				-DENABLE_MILTER=ON \
				-DENABLE_CLAMONACC=ON \
				-DENABLE_STATIC_LIB=OFF \
				-DENABLE_SYSTEMD=ON \
				-DENABLE_TESTS=ON \
				-DENABLE_UNRAR=OFF \
				-DCMAKE_DISABLE_FIND_PACKAGE_Valgrind=ON \
				-Wno-dev
			cmake --build build -j"$(nproc)"
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "desktop-scan" then
		sh.run([[
			f="$PKGLUADIR/files"
			install -Dm755 "$f/desktop-scan" "$ROOT/usr/lib/clamav/desktop-scan"
			install -Dm644 "$f/desktop-scan.conf" "$ROOT/etc/clamav/desktop-scan.conf"
			install -Dm644 -t "$ROOT/usr/lib/systemd/system" \
				"$f/clamav-desktop-scan.service" \
				"$f/clamav-desktop-scan.timer" \
				"$f/clamav-desktop-update.service"
			install -Dm644 -t "$ROOT/usr/lib/systemd/user" \
				"$f/clamav-desktop-notify.service" \
				"$f/clamav-desktop-notify.path"
			install -Dm644 "$f/clamav-desktop-scan.sysusers" "$ROOT/usr/lib/sysusers.d/clamav-desktop-scan.conf"
			# In every desktop session: at login, and when a scan is through.
			w="$ROOT/usr/lib/systemd/user/graphical-session.target.wants"
			install -d "$w"
			ln -s ../clamav-desktop-notify.service ../clamav-desktop-notify.path "$w/"
		]])
		zlicense(src .. "/COPYING.txt")
		return
	end

	cmake.install("build")
	sh.run([[
		for c in clamd freshclam clamav-milter; do
			mv "$ROOT/etc/clamav/$c.conf.sample" "$ROOT/etc/clamav/$c.conf"
		done
		rm -rf "$ROOT/usr/share/doc"
	]])
	if sub == "main" then
		for _, part in pairs(parts) do
			files.remove(part)
		end
		sh.run([[
			f="$PKGLUADIR/files"
			install -Dm644 "$f/clamav.sysusers" "$ROOT/usr/lib/sysusers.d/clamav.conf"
			install -Dm644 "$f/clamav.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/clamav.conf"
			install -Dm644 "$f/clamav.logrotate" "$ROOT/etc/logrotate.d/clamav"
			install -Dm644 "$f/clamav-freshclam.hardening.conf" \
				"$ROOT/usr/lib/systemd/system/clamav-freshclam.service.d/10-hardening.conf"
			chmod 640 "$ROOT/etc/clamav/freshclam.conf"
		]])
		zchown("${usrroot}/etc/clamav/freshclam.conf", "root", "clamav")
	else
		files.keep(parts[sub])
	end
	if sub == "daemon" then
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/clamav-daemon.hardening.conf" \
				"$ROOT/usr/lib/systemd/system/clamav-daemon.service.d/10-hardening.conf"
		]])
	elseif sub == "milter" then
		sh.run([[
			install -Dm644 -t "$ROOT/usr/lib/systemd/system" "$PKGLUADIR/files/clamav-milter.service"
		]])
	end

	zlicense(src .. "/COPYING.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (freshclam's against a server of their own on
		-- localhost); then the staged clamscan finds a file by a signature
		-- made here, and has no RAR unpacker.
		main = cargo_env .. [[
			export CARGO_NET_OFFLINE=true
			ctest --test-dir build --output-on-failure
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -f "$ROOT/etc/clamav/certs/clamav.crt"
			test ! -e "$ROOT/usr/lib/libclamunrar.so.12"
			grep -q 'ExecStart=/usr/bin/freshclam' "$ROOT/usr/lib/systemd/system/clamav-freshclam.service"
			w="$(mktemp -d "$PWD/clam-test.XXXXXX")"
			mkdir "$w/db" "$w/in"
			echo 'a harmless file with the word zoi-needle in it' > "$w/in/bad"
			echo 'another file' > "$w/in/good"
			"$ROOT/usr/bin/sigtool" --cvdcertsdir="$ROOT/etc/clamav/certs" --sha256 "$w/in/bad" |
				sed 's/:[^:]*$/:Zoi.Test/' > "$w/db/zoi.hsb"
			grep -qE '^[0-9a-f]{64}:[0-9]+:Zoi\.Test$' "$w/db/zoi.hsb"
			"$ROOT/usr/bin/clamscan" --cvdcertsdir="$ROOT/etc/clamav/certs" -d "$w/db" "$w/in/good"
			rc=0
			"$ROOT/usr/bin/clamscan" --cvdcertsdir="$ROOT/etc/clamav/certs" -d "$w/db" -r "$w/in" > "$w/out" || rc=$?
			test "$rc" = 1
			grep -q 'bad: Zoi.Test.* FOUND' "$w/out"
			rm -rf "$w"
		]],
		daemon = [[
			test -x "$ROOT/usr/bin/clamd"
			export LD_LIBRARY_PATH="$PWD/build/libclamav:$PWD/build/libfreshclam"
			"$ROOT/usr/bin/clamd" --config-file="$ROOT/etc/clamav/clamd.conf" --version | grep -qF "ClamAV $VER"
			grep -q 'ExecStart=/usr/bin/clamd ' "$ROOT/usr/lib/systemd/system/clamav-daemon.service"
			if grep -q -e '--move' "$ROOT/usr/lib/systemd/system/clamav-clamonacc.service"; then exit 1; fi
			grep -qx 'User clamav' "$ROOT/etc/clamav/clamd.conf"
		]],
		milter = [[
			export LD_LIBRARY_PATH="$PWD/build/libclamav:$PWD/build/libfreshclam"
			"$ROOT/usr/bin/clamav-milter" --config-file="$ROOT/etc/clamav/clamav-milter.conf" --version | grep -qF "$VER"
			readelf -d "$ROOT/usr/bin/clamav-milter" | grep -qF '[libmilter.so.1]'
		]],
		-- A home directory with files to find, to leave out and with odd
		-- names, scanned by the clamscan just built; the second scan only
		-- looks at what is new.
		["desktop-scan"] = [[
			w="$(mktemp -d "$PWD/desktop-scan-test.XXXXXX")"
			LD_LIBRARY_PATH="$PWD/build/libclamav" python3 -I "$PKGLUADIR/files/desktop-scan-test" \
				"$ROOT/usr/lib/clamav/desktop-scan" "$ROOT/etc/clamav/desktop-scan.conf" \
				"$PWD/build/clamscan/clamscan" "$PWD/$SRC/certs" "$w"
			rm -rf "$w"
			grep -qx 'CapabilityBoundingSet=CAP_DAC_READ_SEARCH' "$ROOT/usr/lib/systemd/system/clamav-desktop-scan.service"
		]],
		dev = [[
			test -f "$ROOT/usr/include/clamav.h"
			test -L "$ROOT/usr/lib/libclamav.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libclamav)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
