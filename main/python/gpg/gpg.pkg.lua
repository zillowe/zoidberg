local version = ZOI.VERSION or "2.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GnuPG's release tarball; the hash matches Gentoo's Manifest. It is signed
-- with 3556C3224D616EAB1221C2B2DF4475BB0CEDF389, which is not among GnuPG's
-- published release keys (gnupg.org/signature_key.asc): pinned by hash.
local sha512 =
	"c7f7a0f6961cd6c4338a01df08f15afafa6dbc83e5ee9ca1694dc1f7eb11e7a4e3c37b05ec2fff0d69297aa2de678c66deb41ab5877e6bf5c2373bd6954afae6"

-- The Python bindings of GPGME (the gpg module), split out of gpgme 2 into
-- their own project, as Arch Linux's python-gpgme. Tor Browser Launcher
-- (@extra/torbrowser-launcher) checks its downloads with them.

metadata({
	name = "gpg",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for GPGME",
	website = "https://gnupg.org/software/gpgme/",
	git = "https://dev.gnupg.org/source/gpgmepy.git",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://gnupg.org/software/gpgme/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-gpg", pacman = "python-gpgme", apt = "python3-gpg" },
	},
	tags = { "python", "library", "gnupg", "crypto" },
	sources = {
		{
			url = "https://gnupg.org/ftp/gcrypt/gpgmepy/gpgmepy-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gpgme",
					"zoi:@core/libgpg-error",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/swig",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/gnupg",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gpgme",
			"zoi:@core/python",
		},
	},
})

local src = "gpgmepy-" .. version

function build()
	-- As Arch Linux: configure writes the version into setup.py, and swig
	-- comes from the system, not from PyPI. Fedora's patch: SWIG 4.5 no
	-- longer has the Python 2 macros gpgme.i uses.
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-Drop-Python-2-compatibility.patch"
		sed -i 's/, "swig"//' pyproject.toml
		./configure --prefix=/usr
		mv src gpg
		python -m build --wheel --no-isolation
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- A key made in its own keyring signs a message, which verifies, and
	-- does not once it is changed.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/gpg-test.XXXXXX")"
		chmod 700 "$w"
		GNUPGHOME="$w" PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
import gpg
assert gpg.version.versionstr == sys.argv[1], gpg.version.versionstr
with gpg.Context() as c:
    key = c.create_key("zoi@example.org", algorithm="ed25519", sign=True, passphrase=None)
    signed, _ = c.sign(b"zoi", mode=gpg.constants.sig.mode.NORMAL)
    data, result = c.verify(signed)
    assert data == b"zoi" and result.signatures[0].fpr == key.fpr
    sig, _ = c.sign(b"zoi", mode=gpg.constants.sig.mode.DETACH)
    try:
        c.verify(b"not zoi", sig)
    except gpg.errors.BadSignatures:
        pass
    else:
        sys.exit("a bad signature verified")
PY
		GNUPGHOME="$w" gpgconf --kill all
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
