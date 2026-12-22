local version = ZOI.VERSION or "1.0.25.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"29283ee11b2640ff295ae7451119b51db7d86a427c9964e395b5ff53d1c48e23cf939e3c78d51b1904f0b05c9e9045cd71cbd051e6564c9878b2363a40dbf3e1"
-- PyPI sdists are not PGP-signed (the old signing key is revoked, as Arch
-- Linux notes). The hash matches Arch Linux's PKGBUILD (sha512).

-- As Arch Linux's python-pysmbc (libsmbclient bindings;
-- system-config-printer browses SMB printer shares with it): the C
-- extension built with setuptools and installed with installer. Upstream's
-- tests need a Samba server (Arch Linux runs none); test() creates a client
-- context with the staged module.

metadata({
	name = "pysmbc",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for libsmbclient",
	website = "https://github.com/hamano/pysmbc",
	git = "https://github.com/hamano/pysmbc",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tsukasa Hamano and Tim Waugh",
		website = "https://github.com/hamano/pysmbc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-smbc", pacman = "python-pysmbc", apt = "python3-smbc" },
	},
	tags = { "python", "library", "smb", "bindings" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pysmbc/pysmbc-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@main/samba",
					"zoi:@main/samba:smbclient",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/samba:smbclient",
		},
	},
})

local src = "pysmbc-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

local check = [==[
from importlib.metadata import version
import smbc
ctx = smbc.Context()
ctx.optionNoAutoAnonymousLogin = True
assert callable(ctx.opendir) and smbc.SERVER == 4
assert version('pysmbc') == VER, version('pysmbc')]==]

function test()
	-- The staged extension loads libsmbclient and creates a client context
	-- (without a server to talk to).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
