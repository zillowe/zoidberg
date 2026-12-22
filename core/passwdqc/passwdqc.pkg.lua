local version = ZOI.VERSION or "2.1.0"
local sh = REQUIRE("sh")
-- Upstream's release tarball. Openwall signs it, but with a SHA-1 data
-- signature, which Sequoia's standard policy rejects, so it is pinned by
-- hash only. Neither Arch Linux nor Alpine Linux package passwdqc; the hash
-- matches Gentoo's Manifest (whose build verifies that signature).
local sha512 =
	"4bcc7d1db761a681fd72123984926d6f877a4338cfec0763583f08b4e2165e869fe61a54395fe3a14ba4574869d36a07ecc531eb13665a15508a9ac588458500"

-- Built as Gentoo and Fedora build it: the library, the pam_passwdqc module
-- and the pwqcheck, pwqgen and pwqfilter tools, with upstream's
-- /etc/passwdqc.conf (the file systemd's passwdqc support reads). Without
-- the translations of pam_passwdqc's messages, which Gentoo leaves out too.

metadata({
	name = "passwdqc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Password and passphrase strength checking and policy enforcement toolset",
	website = "https://www.openwall.com/passwdqc/",
	git = "https://github.com/openwall/passwdqc",
	-- As Fedora: most files are under Openwall's "heavily cut-down BSD
	-- license", two manual pages under the 3-clause BSD license, and a few
	-- files are public domain (optionally under the package's license).
	-- See LICENSE.
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Solar Designer and Dmitry V. Levin",
		website = "https://www.openwall.com/passwdqc/",
	},
	bins = { "pwqcheck", "pwqfilter", "pwqgen" },
	provides = { "libpasswdqc.so" },
	backup = { "${usrroot}/etc/passwdqc.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpasswdqc.so.1" },
		hints = { dnf = "passwdqc-lib", apt = "libpasswdqc1" },
	},
	tags = { "c", "library", "password", "security", "pam" },
	sources = {
		{
			url = "https://www.openwall.com/passwdqc/passwdqc-" .. version .. ".tar.gz",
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
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/pam",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- pam_passwdqc links libpam and libcrypt.
			"zoi:@core/libxcrypt",
			"zoi:@core/pam",
		},
	},
})

local src = "passwdqc-" .. version

-- Upstream's Makefile has no configure step: the directories (libraries
-- in /usr/lib, the module in /usr/lib/security) are make variables, and
-- the registry's compiler and linker flags are passed through.
local make_vars = [[
	SHARED_LIBDIR=/usr/lib \
	DEVEL_LIBDIR=/usr/lib \
	SECUREDIR=/usr/lib/security \
	CONFDIR=/etc \
	CFLAGS="-Wall -W ${CFLAGS:--O2} ${CPPFLAGS:-}" \
	LDFLAGS="${LDFLAGS:-}"]]

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)" ]] .. make_vars .. [[ all]], { SRC = src })
end

function package()
	sh.run(
		[[make -C "$SRC" DESTDIR="$ROOT" ]] .. make_vars .. [[ install_lib install_pam install_utils]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README")
	zdoc(src .. "/INTERNALS")
end

function test()
	-- Upstream's checks, then the staged tools: a generated passphrase
	-- passes pwqcheck and a dictionary word does not.
	sh.run(
		[[
		make -C "$SRC" ]] .. make_vars .. [[ check
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -f "$ROOT/usr/lib/security/pam_passwdqc.so"
		test -f "$ROOT/etc/passwdqc.conf"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" passwdqc
		pw="$("$ROOT/usr/bin/pwqgen")"
		echo "$pw" | "$ROOT/usr/bin/pwqcheck" -1
		if echo password | "$ROOT/usr/bin/pwqcheck" -1; then
			echo "pwqcheck accepted a dictionary word" >&2
			exit 1
		fi
	]],
		{ SRC = src }
	)
	return true
end
