local version = ZOI.VERSION or "2026.12.2"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"4231e035ba941c96b6e061a9cc9a270bbbb0ae1fd5ad1a5e1e98949b462915f9d6cf7c8516bdb7af739cb528d08aa867da1d32e6c887bafcff02891a89976eca"

-- As Arch Linux's python-rpds-py and Rocky Linux's python3-rpds-py: a
-- wheel built from the sdist and installed with installer, the Rust
-- crates fetched in prepare() (from Cargo.lock) and the build offline.
-- test() runs upstream's tests against the staged extension (beyond Arch
-- Linux, which runs no tests; as Gentoo), then uses the module.

metadata({
	name = "rpds-py",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings to the Rust rpds crate: persistent data structures",
	website = "https://github.com/crate-py/rpds",
	git = "https://github.com/crate-py/rpds",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Julian Berman",
		website = "https://github.com/crate-py/rpds",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-rpds-py", pacman = "python-rpds-py", apt = "python3-rpds-py" },
	},
	tags = { "python", "library", "rust" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/rpds-py/rpds_py-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/maturin",
					-- the build backend (python -m build imports it)
					"zoi:@core/maturin:python",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/rust",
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
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "rpds_py-" .. version

function prepare()
	once.run("prepared", function()
		-- The crates Cargo.lock names, so the build runs offline.
		sh.run(
			[[
			cd "$SRC"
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

function test()
	-- Beyond Arch Linux (no check()): upstream's tests against the staged
	-- extension, as Gentoo runs them.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 -m pytest -p no:cacheprovider tests
	]],
		{ SRC = src }
	)
	python.test_import({ "rpds" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import rpds; m = rpds.HashTrieMap({'a': 1}).insert('b', 2); assert len(m) == 2" })
	return true
end
