local version = ZOI.VERSION or "0.13.1"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"af1c3713e8cb6474e0752f03173c2dafc220b64570f1ed5f89bace8b33545baf0bb9b71c8ccadfe265b6d31f9bc79d3ee75b258ddb9aae7c6fd23721277e2d1f"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512).

-- As Arch Linux's python-ast-serialize (mypy's native parser, in Rust): a
-- wheel built with maturin from the sdist and installed with installer, the
-- Rust crates fetched in prepare() (from Cargo.lock) and the build offline.
-- Upstream ships no tests (Alpine Linux runs none); test() imports the
-- staged extension.

metadata({
	name = "ast-serialize",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for mypy AST serialization",
	website = "https://github.com/mypyc/ast_serialize",
	git = "https://github.com/mypyc/ast_serialize",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mypy developers",
		website = "https://github.com/mypyc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-ast-serialize" },
	},
	tags = { "python", "library", "mypy", "rust" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/ast_serialize/ast_serialize-" .. version .. ".tar.gz",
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
					"zoi:@core/maturin",
					"zoi:@core/maturin:python",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/rust",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "ast_serialize-" .. version

function prepare()
	once.run("prepared", function()
		-- The crates Cargo.lock names, so the build runs offline.
		sh.run(
			[[
			cd "$SRC/."
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CARGO_HOME="$PWD/cargo-home"
			MATURIN_SETUP_ARGS="--frozen" python -m build --wheel --no-isolation
		]],
			{ SRC = src }
		)
	end)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import ast_serialize
assert version('ast-serialize') == VER, version('ast-serialize')]==]

function test()
	-- The staged extension imports, at the packaged version.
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
