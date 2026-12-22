local version = ZOI.VERSION or "0.10.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the signed git tag (Stefan Berger,
-- B818B9CADF9089C2D5CEC66B75AD65802A0B4211), which needs a checkout.
local sha512 =
	"412034286eab4245127cf063ec637e3ca8cabcd8b58692d55b4eab49f4e9519da3107c104b771d2a097a09ffacd78aa825d0882558eff3128d7f4d2af7871574"

-- The libtpms-based software TPM (socket, character device and CUSE
-- interfaces), with swtpm_setup and the local CA, as Arch Linux builds it:
-- CUSE, GnuTLS and seccomp, Arch's sysusers.d and tmpfiles.d files (files/,
-- the tss user owning /var/lib/swtpm-localca). QEMU's TPM emulator backend
-- and libvirt start it. Upstream's test suite runs as in Arch Linux (Arch's
-- cherry-picked test fix, upstream commit 4da66c66, is already in the
-- v0.10.2 tag's archive). The CUSE, chroot and vTPM proxy tests skip
-- themselves (exit 77) without root, /dev/cuse or /dev/vtpmx, and the
-- PKCS#11 one without SoftHSM (Arch's checkdepends; not packaged).

metadata({
	name = "swtpm",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Libtpms-based TPM emulator with socket, character device and CUSE interfaces",
	website = "https://github.com/stefanberger/swtpm",
	git = "https://github.com/stefanberger/swtpm",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefan Berger, IBM and the swtpm contributors",
		website = "https://github.com/stefanberger/swtpm",
	},
	bins = {
		"swtpm",
		"swtpm_bios",
		"swtpm_cert",
		"swtpm_ioctl",
		"swtpm_localca",
		"swtpm_setup",
	},
	backup = {
		"${usrroot}/etc/swtpm-localca.conf",
		"${usrroot}/etc/swtpm-localca.options",
		"${usrroot}/etc/swtpm_setup.conf",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "swtpm" },
		hints = { dnf = "swtpm", pacman = "swtpm", apt = "swtpm" },
	},
	tags = { "c", "tpm", "security", "emulator", "virtualization" },
	sources = {
		{
			url = "https://github.com/stefanberger/swtpm/archive/v" .. version .. ".tar.gz",
			name = "swtpm-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					-- the test suite
					"zoi:@core/expect",
					"zoi:@core/fuse2",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gmp",
					-- certtool, which configure looks for (swtpm_localca
					-- runs it)
					"zoi:@core/gnutls",
					"zoi:@core/iproute2",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libseccomp",
					"zoi:@core/libtasn1",
					"zoi:@core/libtool",
					"zoi:@core/libtpms:dev",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- the test suite
					"zoi:@main/socat",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse2",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/gnutls",
			"zoi:@core/json-glib",
			"zoi:@core/libseccomp",
			"zoi:@core/libtasn1",
			"zoi:@core/libtpms",
			"zoi:@core/openssl",
		},
	},
})

local src = "swtpm-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the sample scripts call their tools by path, not
		-- through /usr/bin/env (PATH manipulation). The tag's archive has
		-- no generated build files.
		sh.run(
			[[
			cd "$SRC"
			sed -i 's/env //' samples/swtpm-create-tpmca samples/swtpm-create-user-config-files.in
			autoreconf --install --force
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Options follow Arch Linux's PKGBUILD.
		autotools.configure(src, {
			"--libexecdir=/usr/lib",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--with-cuse",
			"--with-gnutls",
			"--with-seccomp",
			"--disable-static",
		})
		autotools.as_needed(src)
		-- pod2man is in Perl's script directory, which only login shells have
		-- on PATH.
		sh.run([[
			export PATH="$PATH:/usr/bin/core_perl"
			make -C "$SRC" -j"$(nproc)"
		]], { SRC = src })
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		# The private library's libtool archive.
		rm -f "$ROOT"/usr/lib/swtpm/*.la
		chmod 750 "$ROOT/var/lib/swtpm-localca"
		install -Dm644 "$PKGLUADIR/files/swtpm.sysusers" "$ROOT/usr/lib/sysusers.d/swtpm.conf"
		install -Dm644 "$PKGLUADIR/files/swtpm.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/swtpm.conf"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite (Arch Linux's check()), then the staged swtpm
	-- as a TPM 2.0 on a socket, talked to with swtpm_ioctl, and a TPM state
	-- directory set up with swtpm_setup (no certificates: the local CA
	-- needs the tss user).
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/swtpm"
		"$ROOT/usr/bin/swtpm" --version | grep -F "$VER"
		"$ROOT/usr/bin/swtpm" socket --print-capabilities | grep -q '"tpm-2.0"'
		w="$(mktemp -d "$PWD/swtpm-test.XXXXXX")"
		"$ROOT/usr/bin/swtpm" socket --tpm2 --tpmstate dir="$w" \
			--ctrl type=unixio,path="$w/ctrl" --server type=unixio,path="$w/srv" \
			--flags not-need-init --daemon --pid file="$w/pid"
		for _ in 1 2 3 4 5 6 7 8 9 10; do
			[ -S "$w/ctrl" ] && break
			sleep 1
		done
		"$ROOT/usr/bin/swtpm_ioctl" --unix "$w/ctrl" -c | grep -q 'ptm capability is'
		"$ROOT/usr/bin/swtpm_ioctl" --unix "$w/ctrl" -s
		mkdir "$w/state"
		"$ROOT/usr/bin/swtpm_setup" --tpm2 --tpmstate "$w/state" \
			--config /dev/null --tpm "$ROOT/usr/bin/swtpm socket" --overwrite
		ls "$w/state" | grep -q tpm2
		rm -rf "$w"
		test -f "$ROOT/usr/lib/sysusers.d/swtpm.conf"
	]],
		{ VER = version }
	)
	return true
end
