local version = ZOI.VERSION or "3.1.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The release tarball (it carries its VERSION file and a generated
-- configure, so nothing has to be bootstrapped as Arch Linux does for
-- GitHub's tag archive); the hash matches Fedora's sources file (sha512),
-- and the release is checked against its signature.
local sha512 =
	"ca6aca385566a27653ac2007dfc1df7de6a1a5eaf2985bae49ff7e0c05a4c2824dd78ba3426dce1c3b986168a74e1347d9af3fad1d05fb8cfc65d90fdedb9a68"
-- Philip Tricca, who signed and published 3.1.0 (with his signing subkey
-- 3BDADE45DDE44AFD4120298032F77E75C2E1D3BA; taken from keys.openpgp.org).
local signing_key = "42007E876F248E04A3F2FE25AE4548D043DEC7C3"

-- As Arch Linux builds it: the access broker and resource manager daemon
-- (tpm2-abrmd, on the system bus as the tss user that @core/tpm2-tss
-- creates), its TCTI library (libtss2-tcti-tabrmd) with headers and
-- pkg-config file, the D-Bus policy and service, and the systemd unit
-- without its preset. Upstream's unit and integration tests run, as Arch's
-- check() (the integration tests drive swtpm). tpm2-tools and libsecret
-- run their test suites against it.

metadata({
	name = "tpm2-abrmd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "TPM 2.0 access broker and resource management daemon",
	website = "https://github.com/tpm2-software/tpm2-abrmd",
	git = "https://github.com/tpm2-software/tpm2-abrmd",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The tpm2-software contributors",
		website = "https://tpm2-software.github.io",
	},
	bins = { "tpm2-abrmd" },
	provides = { "libtss2-tcti-tabrmd.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "tpm2-abrmd" },
		libs = { "libtss2-tcti-tabrmd.so.0" },
		hints = { dnf = "tpm2-abrmd", pacman = "tpm2-abrmd", apt = "tpm2-abrmd" },
	},
	tags = { "c", "daemon", "tpm", "security", "dbus" },
	sources = {
		{
			url = "https://github.com/tpm2-software/tpm2-abrmd/releases/download/"
				.. version
				.. "/tpm2-abrmd-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the unit tests (--enable-unit)
					"zoi:@core/cmocka",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- the integration tests' port checks (ss) and TPM
					-- simulator, which configure looks for with
					-- --enable-integration
					"zoi:@core/iproute2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/swtpm",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/tpm2-tss",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/tpm2-tss",
		},
	},
})

local src = "tpm2-abrmd-" .. version

function build()
	autotools.configure(src, {
		"--sbindir=/usr/bin",
		"--with-dbuspolicydir=/usr/share/dbus-1/system.d",
		"--enable-unit",
		"--enable-integration",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -r "$ROOT/usr/lib/systemd/system-preset"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit and integration tests (Arch Linux's check()); then
	-- the staged daemon, TCTI and D-Bus files.
	sh.run(
		[[
		make -C "$SRC" check || { cat "$SRC"/test-suite.log; exit 1; }
		"$ROOT/usr/bin/tpm2-abrmd" --version | grep -q "$VER"
		test -e "$ROOT/usr/lib/libtss2-tcti-tabrmd.so.0"
		test -f "$ROOT/usr/share/dbus-1/system.d/tpm2-abrmd.conf"
		test -f "$ROOT/usr/lib/systemd/system/tpm2-abrmd.service"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tss2-tcti-tabrmd)" = "$VER"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
