local version = ZOI.VERSION or "1.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The hash matches Arch Linux's sha512sums
-- and Fedora's sources file, for GitHub's archive of the tag.
local sha512 =
	"f21704f7f4714e51c9b7b1d98f71db041426e01039f4d85439ee0623b77575293f3efd6fdb7b6609f67e0a868863b15169f91cef3a3c16542182ecf9409eb524"

-- As Arch Linux's python-feedgen: Atom and RSS feed generation (hotdoc's
-- blog feeds), a wheel built with setuptools. Arch's text and man page
-- documentation (Sphinx) is not built. test() runs upstream's tests.

metadata({
	name = "feedgen",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Feed Generator (ATOM, RSS, Podcasts)",
	website = "https://lkiesow.github.io/python-feedgen/",
	git = "https://github.com/lkiesow/python-feedgen",
	license = "BSD-2-Clause OR LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lars Kiesow",
		website = "https://github.com/lkiesow",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-feedgen",
			pacman = "python-feedgen",
			apt = "python3-feedgen",
		},
	},
	tags = { "python", "library", "rss", "atom" },
	sources = {
		{
			url = "https://github.com/lkiesow/python-feedgen/archive/v" .. version .. "/python-feedgen-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/lxml",
			"zoi:@main/python/python-dateutil",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/lxml",
			"zoi:@main/python/python-dateutil",
		},
	},
})

local src = "python-feedgen-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/license.bsd")
	zlicense(src .. "/license.lgpl")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m unittest discover -s tests
	]=],
		{ SRC = src }
	)
	return true
end
