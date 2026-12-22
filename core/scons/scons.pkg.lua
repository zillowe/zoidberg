local version = ZOI.VERSION or "4.11.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release archive on SourceForge (the Python source
-- distribution, with the manual pages built); the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream publishes no signature.
local sha512 =
	"44ec5a45e6adc39de167c42e8e85c2e506f922af82d6d8459caf91b301e5a789c038ce41818df20e311127def35da2f860fb62bcb6ff6cae344134f6c767a537"

-- The Python-based build tool FFADO builds with, as Arch Linux packages it:
-- the wheel built and installed with the system's Python, the manual pages
-- and without SCons' bundled DocBook tool (as Arch Linux). Arch builds the
-- wheel from the git tag and takes only the manual pages from this archive;
-- the archive's own sources are used here.

metadata({
	name = "scons",
	repo = "core",
	version = version,
	revision = "1",
	description = "Extensible Python-based build utility",
	website = "https://scons.org/",
	git = "https://github.com/SCons/scons",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SCons Foundation",
		website = "https://scons.org/",
	},
	bins = { "scons", "scons-configure-cache", "sconsign" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "scons" },
		hints = { dnf = "python3-scons", pacman = "scons", apt = "scons" },
	},
	tags = { "python", "build-system", "devel" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/scons/scons/" .. version .. "/SCons-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the test's C program
					"zoi:@core/gcc",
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
		},
		optional = {
			"zoi:@core/python/psutil:to wait for processes to exit",
		},
	},
})

local src = "scons-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	sh.run(
		[[
		install -Dm644 "$SRC"/*.1 -t "$ROOT/usr/share/man/man1/"
		# As Arch Linux: not the bundled DocBook tool (its stylesheets).
		find "$ROOT" -name docbook -type d -prune -exec rm -r {} +
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged scons builds and runs a C program.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		"$ROOT/usr/bin/scons" --version | grep -F "$VER"
		ls "$ROOT"/usr/share/man/man1/scons.1* >/dev/null
		w="$(mktemp -d "$PWD/scons-test.XXXXXX")"
		cd "$w"
		printf 'int main(void) { return 0; }\n' > hello.c
		printf "Program('hello', ['hello.c'])\n" > SConstruct
		"$ROOT/usr/bin/scons" -Q
		./hello
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
