local version = ZOI.VERSION or "4.9"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (sha512), and the tarball is checked against
-- upstream's detached signature with the key Arch Linux lists (Miroslav
-- Lichvar, chrony's maintainer).
local sha512 =
	"9eeee9738727e86562d75e4aee60916957e0626b767d9fea325918d3973e02b3f252c32fd1c4b4cf8461406acccbc8196d6f7d2e9d2d3ce205bc3245b83924b5"
local signing_key = "8F375C7E8D0EE125A3D3BD51537E2B76F7680DAC"

-- chrony, the NTP client and server (chronyd, chronyc), as Arch Linux
-- builds it: NTS through GnuTLS, Nettle for the keys, the seccomp filter
-- (-F), the MS-SNTP signing socket for Samba, PPS reference clocks
-- (pps-tools), the editline prompt in chronyc, privilege drop to the
-- chrony user (files/chrony.sysusers, files/chrony.tmpfiles), the
-- RTC file in /etc/adjtime. The configuration is Parlex's own
-- (files/chrony.conf): NTS servers only, so the time is authenticated,
-- with the leap second list, makestep and rtcsync as Arch enables them in
-- upstream's example3, and /etc/chrony.d for local additions. With
-- Arch's backport of upstream commit fee12ec (patches/): building with
-- Nettle 4.0. chronyd.service conflicts with systemd-timesyncd, so
-- enabling it replaces timesyncd; ntp-units.d lists it for timedatectl.

metadata({
	name = "chrony",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight NTP client and server",
	website = "https://chrony-project.org",
	git = "https://gitlab.com/chrony/chrony",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Curnow, Miroslav Lichvar and the chrony contributors",
		website = "https://chrony-project.org",
	},
	bins = { "chronyc", "chronyd" },
	backup = { "${usrroot}/etc/chrony.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "chronyc", "chronyd" },
		hints = { dnf = "chrony", pacman = "chrony", apt = "chrony" },
	},
	tags = { "c", "daemon", "ntp", "time", "networking" },
	sources = {
		{
			url = "https://chrony-project.org/releases/chrony-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = "https://chrony-project.org/releases/chrony-" .. version .. "-tar-gz-asc.txt",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the HTML documentation (install-docs)
					"zoi:@core/asciidoctor",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libcap",
					"zoi:@core/libedit",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@main/pps-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libcap",
			"zoi:@core/libedit",
			"zoi:@core/libseccomp",
			"zoi:@core/nettle",
			"zoi:@core/systemd",
		},
	},
})

local src = "chrony-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Fix-build-with-nettle-4.0.patch"
			cd "$SRC"
			sed 's|/usr/sbin|/usr/bin|g' -i examples/*.service
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--enable-scfilter",
		"--enable-ntp-signd",
		"--with-user=chrony",
		"--with-sendmail=/usr/bin/sendmail",
		"--with-hwclockfile=/etc/adjtime",
		"--sbindir=/usr/bin",
		"--with-pidfile=/run/chrony/chronyd.pid",
	})
	autotools.make(src)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		make DESTDIR="$ROOT" install install-docs

		install -Dm644 "$PKGLUADIR/files/chrony.sysusers" "$ROOT/usr/lib/sysusers.d/chrony.conf"
		install -Dm644 "$PKGLUADIR/files/chrony.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/chrony.conf"
		install -Dm644 examples/chronyd.service examples/chrony-wait.service -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 examples/chrony.logrotate "$ROOT/etc/logrotate.d/chrony"
		install -Dm644 examples/* -t "$ROOT/usr/share/doc/chrony/examples"
		install -d "$ROOT/usr/lib/systemd/ntp-units.d"
		echo "chronyd.service" > "$ROOT/usr/lib/systemd/ntp-units.d/50-chrony.list"

		install -Dm644 "$PKGLUADIR/files/chrony.conf" "$ROOT/etc/chrony.conf"
		install -d "$ROOT/etc/chrony.d"
		# The state directory comes from tmpfiles.d (owned by chrony).
		rmdir "$ROOT/var/lib/chrony" "$ROOT/var/lib" 2>/dev/null || true
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Upstream's unit tests (as Arch Linux's check(); the simulation tests
	-- need clknetsim and are skipped by upstream when it is missing), then
	-- the staged daemon: its features, a configuration check of the
	-- shipped chrony.conf, and the unit and user.
	autotools.check(src)
	sh.run(
		[[
		B="$ROOT/usr/bin"
		v="$("$B/chronyd" -v)"
		printf '%s\n' "$v"
		printf '%s\n' "$v" | grep -F "$VER"
		for f in +CMDMON +NTP +REFCLOCK +RTC +PRIVDROP +SCFILTER +SIGND +NTS +SECHASH; do
			printf '%s\n' "$v" | grep -qF -- "$f" || { echo "missing $f" >&2; exit 1; }
		done
		"$B/chronyc" -v | grep -F "$VER"
		grep -q '^server .* nts$' "$ROOT/etc/chrony.conf"
		if grep -E '^(pool|server) ' "$ROOT/etc/chrony.conf" | grep -qv ' nts$'; then
			echo "chrony.conf lists a source without NTS" >&2
			exit 1
		fi
		"$B/chronyd" -p -f "$ROOT/etc/chrony.conf" >/dev/null
		grep -q '^rtcsync' "$ROOT/etc/chrony.conf"
		grep -q '^ExecStart=/usr/bin/chronyd' "$ROOT/usr/lib/systemd/system/chronyd.service"
		grep -q '^u! chrony' "$ROOT/usr/lib/sysusers.d/chrony.conf"
		test "$(cat "$ROOT/usr/lib/systemd/ntp-units.d/50-chrony.list")" = chronyd.service
	]],
		{ VER = version }
	)
	return true
end
