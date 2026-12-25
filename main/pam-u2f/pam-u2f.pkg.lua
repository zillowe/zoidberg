local version = ZOI.VERSION or "1.4.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- The release tarball from developers.yubico.com. The hash matches Fedora's
-- sources and Alpine Linux's APKBUILD (sha512). Its signature is good, by
-- Giovanni Simoni (F475928225229F58460640EAD91777C175533EE5, one of the keys
-- Arch Linux lists), but that key has expired since, so the tarball is
-- pinned by hash.
local sha512 =
	"6ee4c5538a3b290748fae3b8c285b20a784fe2c0fdeff3a0bf250ec9b03659c6ddda4ea2d668c93d606f810e4f68cf3fc4130584a8532db9c9833a684d78f51f"

-- pam_u2f, logging in and confirming sudo or polkit with a FIDO2/U2F
-- security key, as Arch Linux builds it, with pamu2fcfg, which registers a
-- key. Installing it changes no login: a line with pam_u2f.so has to be
-- added in /etc/pam.d, and with `required` a lost key locks the user out, so
-- register two keys and keep a root shell open while trying it. As Arch
-- Linux, polkit's sandboxed helper may use the keys (files/).

metadata({
	name = "pam-u2f",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "PAM module for authentication with U2F and FIDO2 security keys",
	website = "https://developers.yubico.com/pam-u2f/",
	git = "https://github.com/Yubico/pam-u2f",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yubico AB",
		website = "https://developers.yubico.com/pam-u2f/",
	},
	bins = { "pamu2fcfg" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "pamu2fcfg" },
		hints = { dnf = "pam-u2f", pacman = "pam-u2f", apt = "libpam-u2f" },
	},
	tags = { "c", "pam", "fido2", "security", "authentication" },
	sources = {
		{
			url = "https://developers.yubico.com/pam-u2f/Releases/pam_u2f-" .. version .. ".tar.gz",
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
					"zoi:@core/cmake",
					-- a2x validates the manual pages against the DTD
					"zoi:@core/docbook/xml",
					"zoi:@core/gcc",
					"zoi:@core/libfido2",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libfido2",
			"zoi:@core/openssl",
			"zoi:@core/pam",
		},
	},
})

local src = "pam_u2f-" .. version

function build()
	cmake.configure(src, "build", { "-Wno-dev", "-DPAM_DIR=/usr/lib/security" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[
		install -Dm644 "$PKGLUADIR/files/polkit-agent-helper.conf" \
			"$ROOT/usr/lib/systemd/system/polkit-agent-helper@.service.d/pam-u2f.conf"
	]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
end

function test()
	-- Upstream's tests (parsing key files, no key needed), as Arch's
	-- check(); then the staged module and tool.
	cmake.test("build")
	sh.run([[
		nm -D "$ROOT/usr/lib/security/pam_u2f.so" | grep -q ' T pam_sm_authenticate'
		"$ROOT/usr/bin/pamu2fcfg" --version 2>&1 | grep -qF "$VER"
		test -s "$ROOT/usr/share/man/man8/pam_u2f.8"
	]], { VER = version })
	return true
end
