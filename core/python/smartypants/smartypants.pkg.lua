local version = ZOI.VERSION or "2.0.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"39d64ce1d7cc6964b698297bdf391bc12c3251b7f608e6e55d857cd7c5f800c6"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Arch Linux builds the tag archive).

-- As Arch Linux's python-smartypants: a wheel built from the sdist and
-- installed with installer. test() checks the module and its program.

metadata({
	name = "smartypants",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Translate plain ASCII punctuation characters into smart typographic punctuation HTML entities",
	website = "https://github.com/justinmayer/smartypants.py",
	git = "https://github.com/justinmayer/smartypants.py",
	license = "BSD-3-Clause AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yu-Jie Lin, Justin Mayer and John Gruber",
		website = "https://github.com/justinmayer/smartypants.py",
	},
	bins = { "smartypants" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-smartypants", pacman = "python-smartypants", apt = "python3-smartypants" },
	},
	tags = { "python", "library", "typography", "text" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/smartypants/smartypants-" .. version .. ".tar.gz",
			sha256 = sha256,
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
		},
	},
})

local src = "smartypants-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

local check = [==[
import smartypants
out = smartypants.smartypants('"Hi" -- there')
assert out == '&#8220;Hi&#8221; &#8212; there', out]==]

function test()
	-- The module makes curly quotes and dashes, and the staged program
	-- runs.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
		echo '"Zoi" -- Parlex' | PYTHONPATH="$site" "$ROOT/usr/bin/smartypants" | grep -qF '&#8220;Zoi&#8221;'
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
