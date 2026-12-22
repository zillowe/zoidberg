local version = ZOI.VERSION or "1.9.2"
local sh = REQUIRE("sh")
-- kernel.org's snapshot of the v1.9.2 tag. Upstream (James Bottomley,
-- D5606E73C8B46271BEAD9ADF814AE47C214854D6) signs only the git tag, which
-- Arch Linux builds; the hash matches Gentoo's Manifest (app-crypt/efitools),
-- which builds the same snapshot.
local sha512 =
	"77e0ad7e865814ed388ff6daabe0f4b49ba51672bf2cbb98b7905e209cbd28f9ede2f73213ce45af8a978c1e67dba24ec88a1188661317cc22317b47e575cde8"

-- As Arch Linux builds it, with Arch's five patches (patches/0001-0005,
-- checked against Arch's sha512sums): a typo, the distribution's flags for
-- the Linux tools, a make rule fix (Debian's), Ubuntu's build fixes and
-- OpenSSL's ENGINE options dropped (OpenSSL 4 has no ENGINE API).
-- Ubuntu's build fixes (patches/0004) stop building the EFI programs
-- (KeyTool.efi, HashTool.efi, LockDown.efi, PreLoader.efi, ...), which no
-- longer build with current gnu-efi and compilers: as in Arch, Debian and
-- Ubuntu, this package has the Linux tools only (EFI signature lists and
-- authenticated variables: cert-to-efi-sig-list, sign-efi-sig-list,
-- efi-readvar, efi-updatevar, ...). Upstream has no tests.

metadata({
	name = "efitools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools for manipulating UEFI Secure Boot platforms",
	website = "https://git.kernel.org/pub/scm/linux/kernel/git/jejb/efitools.git/about/",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/jejb/efitools.git",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "James Bottomley",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/jejb/efitools.git/about/",
	},
	bins = {
		"cert-to-efi-hash-list",
		"cert-to-efi-sig-list",
		"efi-readvar",
		"efi-updatevar",
		"efitool-mkusb",
		"flash-var",
		"hash-to-efi-sig-list",
		"sig-list-to-certs",
		"sign-efi-sig-list",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "efi-readvar", "sign-efi-sig-list" },
		hints = { dnf = "efitools", pacman = "efitools", apt = "efitools" },
	},
	tags = { "c", "cli", "efi", "secure-boot", "boot" },
	sources = {
		{
			url = {
				"https://git.kernel.org/pub/scm/linux/kernel/git/jejb/efitools.git/snapshot/efitools-"
					.. version
					.. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/f5/efitools-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					-- The EFI headers the tools use for their types.
					"zoi:@core/gnu-efi",
					-- The manual pages, made from the tools' --help.
					"zoi:@core/help2man",
					"zoi:@core/make",
					-- The build makes test keys and signed variables.
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/perl",
					-- xxdi.pl
					"zoi:@core/perl/file-slurp",
					-- As Arch Linux lists it.
					"zoi:@core/sbsigntools",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- efitool-mkusb
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@core/glibc",
			"zoi:@core/mtools",
			"zoi:@core/openssl",
			"zoi:@core/parted",
			"zoi:@core/util-linux",
		},
		optional = {
			"zoi:@core/sbsigntools:for signing EFI binaries and drivers",
		},
	},
})

local src = "efitools-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-console_warning_typo.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-makefile-enable-harden-local-files.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0003-fix-make-rule-deps.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0004-fix-ftbfs.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0005-drop-engine-options.patch"
	]],
		{ SRC = src }
	)
end

function build()
	-- ARCH as Arch Linux sets it; one job, as the Makefile's rules race.
	sh.run([[ARCH=x86_64 make -j1 -C "$SRC"]], { SRC = src })
end

function package()
	sh.run(
		[[
		ARCH=x86_64 make -C "$SRC" DESTDIR="$ROOT" install
		# README and COPYING: zdoc() and zlicense() put them.
		rm -rf "$ROOT/usr/share/efitools"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
end

function test()
	-- A certificate made into an EFI signature list and back (the same
	-- DER), the list signed into an authenticated variable update, and the
	-- manual pages.
	sh.run([[
		B="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/efitools-test.XXXXXX")"
		cd "$w"
		openssl req -new -x509 -newkey rsa:2048 -nodes -days 1 \
			-subj "/CN=Zoi test/" -keyout db.key -out db.crt 2>/dev/null
		"$B/cert-to-efi-sig-list" -g 11111111-2222-3333-4444-123456789abc db.crt db.esl
		test -s db.esl
		"$B/sig-list-to-certs" db.esl back
		openssl x509 -in db.crt -outform DER -out db.der
		cmp db.der back-0.der
		"$B/sign-efi-sig-list" -k db.key -c db.crt db db.esl db.auth
		test "$(stat -c %s db.auth)" -gt "$(stat -c %s db.esl)"
		cd - >/dev/null
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/man1/sign-efi-sig-list.1* >/dev/null
		test -x "$B/efitool-mkusb"
	]])
	return true
end
