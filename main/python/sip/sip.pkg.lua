local version = ZOI.VERSION or "6.17.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the same release from the git tag. Upstream
-- does not sign releases.
local sha512 =
	"5cdc551193ba87da2180aacc883d84909e18138e78e5a4460c4fb7124f7a72b3b0d2a9a379d65ffc1a09d1610cebc548ffc927b7fb0448858a8f53fb761a3cf3"

-- SIP, the bindings generator PyQt is built with (sip-build,
-- sip-install, sip-module and the sipbuild package), built as Arch
-- Linux's sip. Upstream's tests build extension modules with a project
-- layout not in the source distribution; test() generates and builds a
-- small binding with the staged tools instead.

metadata({
	name = "sip",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A tool that makes it easy to create Python bindings for C and C++ libraries",
	website = "https://www.riverbankcomputing.com/software/sip/",
	git = "https://github.com/Python-SIP/sip",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Riverbank Computing",
		website = "https://www.riverbankcomputing.com/",
	},
	bins = { "sip-build", "sip-distinfo", "sip-install", "sip-module", "sip-sdist", "sip-wheel" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sip-build" },
		hints = { dnf = "python3-sip6", pacman = "sip", apt = "sip-tools" },
	},
	tags = { "python", "c++", "bindings", "build-tool" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sip/sip-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/setuptools",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
		},
	},
})

local src = "sip-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version; then sip-module writes a sip module's source
	-- distribution and the staged sip-build generates the C++ code of a
	-- one-function binding (without compiling it).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PATH="$ROOT/usr/bin:$PATH"
		python3 -c 'import sys; from importlib.metadata import version; assert version("sip") == sys.argv[1]' "$VER"
		sip-build -V | grep -qxF "$VER"
		w="$(mktemp -d "$PWD/sip-test.XXXXXX")"
		(
			cd "$w"
			sip-module --sdist zoi.sip
			ls zoi_sip-*.tar.gz >/dev/null
			cat > pyproject.toml <<'TOML'
[build-system]
requires = ["sip"]
build-backend = "sipbuild.api"

[project]
name = "zoitest"
version = "1.0"
TOML
			cat > zoitest.sip <<'SIP'
%Module(name=zoitest)
%ModuleHeaderCode
static inline int zoi_add(int a, int b) { return a + b; }
%End
int zoi_add(int a, int b);
SIP
			sip-build --no-compile --build-dir build
			grep -rq 'zoi_add' build/zoitest
		)
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
