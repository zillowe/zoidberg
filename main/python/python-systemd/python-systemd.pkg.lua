local version = ZOI.VERSION or "236"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v236 tag; the hash matches Fedora's sources file
-- (sha512) and Gentoo's Manifest. Arch Linux builds the git tag signed by
-- Zbigniew Jędrzejewski-Szmek, which needs a checkout.
local sha512 =
	"bff08fb47d49c1141f9e6b0ca116f272a2d2990258846355453b58ddf21e6deacbded1d351587c69f1a9d095f59bfc5c1b8b71cb0d96b1b6364df7a9aae3382f"

-- Python bindings for libsystemd (the journal reader and writer, sd_notify
-- and socket activation in systemd.daemon, sd-id128 and sd-login), built
-- with Meson as Arch Linux builds them, with the Sphinx manual. wsdd
-- (@main/wsdd) uses systemd.daemon for socket activation.
-- Split as Arch Linux:
--   main: the systemd package (Arch's python-systemd)
--   docs: the HTML manual (Arch's python-systemd-docs)

metadata({
	name = "python-systemd",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for systemd",
	website = "https://github.com/systemd/python-systemd",
	git = "https://github.com/systemd/python-systemd",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The systemd contributors",
		website = "https://systemd.io/",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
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
			python = { "systemd" },
			hints = { dnf = "python3-systemd", pacman = "python-systemd", apt = "python3-systemd" },
		},
	},
	tags = { "python", "library", "systemd", "journal" },
	sources = {
		{
			url = "https://github.com/systemd/python-systemd/archive/v" .. version .. ".tar.gz",
			name = "python-systemd-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/sphinx",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
				},
			},
			docs = {},
		},
	},
})

local src = "python-systemd-" .. version
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
		-- As Arch Linux: not Sphinx's build bookkeeping.
		sh.run([[rm -r "$ROOT"/usr/share/doc/python-systemd/html/.buildinfo "$ROOT"/usr/share/doc/python-systemd/html/.doctrees]])
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged modules: the extension modules load and link
		-- libsystemd.
		main = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c '
from systemd import daemon, id128, journal, login
daemon.booted()
print(id128.randomize())
'
			readelf -d "$site"/systemd/_daemon.*.so | grep -q 'libsystemd'
		]],
		docs = [[test -f "$ROOT/usr/share/doc/python-systemd/html/index.html"]],
	}
	sh.run(checks[sub])
	return true
end
