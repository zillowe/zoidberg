local version = ZOI.VERSION or "0.9.82.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball. Pinned by hash only: its signature is good, but
-- the key that made it (F951164995F5C4006A73411E2CCB36ADFC5849A7) is bound
-- with SHA-1 self-signatures, which Zoi's policy does not accept.
local sha512 =
	"558638856b353cdefbdd9dcef91f02a34a5d72aa45ba7751a6758d2cbfc2133fe7a46cb5c4ad674a5574a611f55930bba54667841ead7463f9c676b8a3960ab0"

-- Runs programs in a sandbox (namespaces, seccomp, capabilities, Landlock)
-- with a profile for each of more than a thousand of them, as Arch Linux
-- builds it: with AppArmor. The firejail program has to be setuid root, so
-- only members of the firejail group (files/firejail.sysusers) can run it,
-- as upstream recommends: a hole in it is then of no use to other accounts.
-- @main/parlex/hardening:sandbox makes programs start in their sandbox.

metadata({
	name = "firejail",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Sandbox for programs, with profiles for many of them",
	website = "https://firejail.wordpress.com",
	git = "https://github.com/netblue30/firejail",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Firejail authors",
		website = "https://github.com/netblue30/firejail",
	},
	bins = { "firejail", "firecfg", "firemon", "jailcheck" },
	backup = {
		"${usrroot}/etc/apparmor.d/local/firejail-default",
		"${usrroot}/etc/firejail/firecfg.config",
		"${usrroot}/etc/firejail/firejail.config",
		"${usrroot}/etc/firejail/login.users",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "cli", "security", "sandbox" },
	sources = {
		{
			url = "https://github.com/netblue30/firejail/releases/download/"
				.. version
				.. "/firejail-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/apparmor:dev",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/apparmor:libs",
			"zoi:@core/glibc",
			-- profiles filter D-Bus with it
			"zoi:@main/xdg-dbus-proxy",
		},
		optional = {
			"zoi:@core/python:for the helper scripts in /usr/lib/firejail",
		},
	},
})

local src = "firejail-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--libdir=/usr/lib",
			"--enable-apparmor",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		chmod 4750 "$ROOT/usr/bin/firejail"
		install -Dm644 "$PKGLUADIR/files/firejail.sysusers" "$ROOT/usr/lib/sysusers.d/firejail.conf"
	]])
	zchown("${usrroot}/usr/bin/firejail", "root", "firejail")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests need a root terminal and a desktop. The staged
	-- programs start, AppArmor is built in, and the profiles are there.
	-- firejail runs only under its own name, and in the build's sandbox it
	-- just starts the program it is given, even for --version: the version
	-- and the AppArmor support are read from the binary.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/firecfg" --version | grep -F "$VER"
		"$B/jailcheck" --version | grep -F "$VER"
		test "$(stat -c %a "$B/firejail")" = 4750
		grep -qaF "$VER" "$B/firejail"
		grep -qaF 'AppArmor support is enabled' "$B/firejail"
		mkdir firejail-test
		cp "$B/firejail" firejail-test/firejail
		chmod 755 firejail-test/firejail
		test "$(./firejail-test/firejail sh -c 'echo started')" = started
		rm -r firejail-test
		test -s "$ROOT/etc/firejail/firefox.profile"
		test -s "$ROOT/etc/apparmor.d/firejail-default"
		test -x "$ROOT/usr/lib/firejail/fseccomp"
	]],
		{ VER = version }
	)
	return true
end
