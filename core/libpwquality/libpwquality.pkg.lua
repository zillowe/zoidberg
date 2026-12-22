local version = ZOI.VERSION or "1.4.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Arch Linux builds the git tag). Upstream signs
-- nothing; the hash matches Alpine Linux's APKBUILD.
local sha512 =
	"91a6febbf40047e553b6051df727857df7932c816638f15118a46b8286527a80446ca4f6a050d2b1f4e33335bf4b75290751ce358fa477cb9d06fe89a450d647"

-- Built as Arch Linux builds it (the library, pwmake and pwscore, the
-- pam_pwquality module and the Python bindings), with two differences:
-- - Arch backports upstream's switch of the Python bindings from distutils
--   to setuptools; the release tarball's setup.py still imports distutils,
--   which setuptools provides on Python 3.12 and later, so the tarball
--   builds as it is (as Alpine Linux builds it).
-- - The Python bindings are their own sub-package (Arch keeps them in
--   libpwquality and lists Python as optional; Alpine splits them too).
--   main:   libpwquality, pwmake, pwscore, pam_pwquality and pwquality.conf
--   python: the pwquality module

metadata({
	name = "libpwquality",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for password quality checking and generating random passwords",
	website = "https://github.com/libpwquality/libpwquality",
	git = "https://github.com/libpwquality/libpwquality",
	license = "BSD-3-Clause OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tomáš Mráz and the libpwquality contributors",
		website = "https://github.com/libpwquality/libpwquality",
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "pwmake", "pwscore" },
		python = {},
	},
	sub_provides = {
		main = { "libpwquality.so" },
		python = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/security/pwquality.conf" },
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libpwquality.so.1" },
			hints = { dnf = "libpwquality", pacman = "libpwquality", apt = "libpwquality1" },
		},
		python = {
			hints = { dnf = "python3-pwquality", pacman = "libpwquality", apt = "python3-pwquality" },
		},
	},
	tags = { "c", "library", "password", "security", "pam" },
	sources = {
		{
			url = "https://github.com/libpwquality/libpwquality/releases/download/libpwquality-" .. version .. "/libpwquality-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cracklib",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cracklib",
					"zoi:@core/glibc",
					"zoi:@core/pam",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libpwquality",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "libpwquality-" .. version

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-static",
		"--enable-pam",
		"--enable-python-bindings",
		"--with-python-binary=python3",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package(args)
	local sub = (args and args.sub) or "main"
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "python" then
		files.keep({ "usr/lib/python3*" })
	else
		files.remove({ "usr/lib/python3*" })
		-- As Arch Linux: the drop-in directory for pwquality.conf.
		sh.run([[install -dm755 "$ROOT/etc/security/pwquality.conf.d"]])
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream has no test suite. The staged pwscore rates a weak and a
	-- strong password against cracklib's dictionary, pwmake makes one
	-- that scores, and the PAM module is in place.
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -f "$ROOT/usr/lib/security/pam_pwquality.so"
			test -f "$ROOT/etc/security/pwquality.conf"
			if echo password | "$ROOT/usr/bin/pwscore"; then
				echo "pwscore accepted a dictionary word" >&2
				exit 1
			fi
			pw="$("$ROOT/usr/bin/pwmake" 80)"
			echo "$pw" | "$ROOT/usr/bin/pwscore"
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/src/.libs" PYTHONPATH="$site" python3 -c '
import pwquality
s = pwquality.PWQSettings()
pw = s.generate(80)
assert s.check(pw) > 0, pw
'
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
