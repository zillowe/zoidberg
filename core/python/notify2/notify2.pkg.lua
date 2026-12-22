local version = ZOI.VERSION or "0.3.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"0b69a64e0a7e4955ee767c975db92c5c60d28c0e54f77498cfb98390771a8f536631fc34e42b5c46c138dfa1054b5516a0809b8e3b0cb9237a39825ddb827109"
-- PyPI sdists are not PGP-signed. The hash matches Arch Linux's PKGBUILD
-- and Alpine Linux's APKBUILD (sha512).

-- As Arch Linux's python-notify2 (desktop notifications over D-Bus;
-- AppArmor's aa-notify uses it): a wheel built with setuptools and
-- installed with installer. Alpine Linux's check() needs a notification
-- daemon under Xvfb; test() checks the staged module instead.

metadata({
	name = "notify2",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python interface to DBus notifications",
	website = "https://pypi.org/project/notify2/",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Kluyver",
		website = "https://github.com/takluyver",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-notify2", pacman = "python-notify2", apt = "python3-notify2" },
	},
	tags = { "python", "library", "notifications", "dbus" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/n/notify2/notify2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/dbus-python",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/dbus-python",
		},
	},
})

local src = "notify2-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import notify2
n = notify2.Notification('Summary', 'Body', 'dialog-information')
n.set_urgency(notify2.URGENCY_CRITICAL)
n.set_hint('x', 1)
assert n.summary == 'Summary' and n.hints['urgency'] == notify2.URGENCY_CRITICAL
assert version('notify2') == VER, version('notify2')]==]

function test()
	-- A notification is built with the staged module (sending one needs a
	-- session bus and a daemon).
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
