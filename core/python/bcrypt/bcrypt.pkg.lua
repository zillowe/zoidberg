local version = ZOI.VERSION or "5.1.0"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"ff8694ff17f15fcef9afe5db1c7c9746cf8916149a0aa87ae86a957b97567bb003b52dd3ac81496220bf5288e781fbd1967796c75aac188407412d03ce00c819"
-- GitHub's archive of the 5.1.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing. Arch Linux builds the same tag
-- from git.

-- As Arch Linux's python-bcrypt (passlib's bcrypt backend): the Rust
-- extension built with setuptools-rust and installed with installer, the
-- crates fetched in prepare() (from src/_bcrypt/Cargo.lock) and the build
-- offline, and upstream's tests.

metadata({
	name = "bcrypt",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Modern password hashing for your software and your servers",
	website = "https://github.com/pyca/bcrypt",
	git = "https://github.com/pyca/bcrypt",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Python Cryptographic Authority developers",
		website = "https://github.com/pyca",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-bcrypt", pacman = "python-bcrypt", apt = "python3-bcrypt" },
	},
	tags = { "python", "library", "crypto", "password", "rust" },
	sources = {
		{
			url = "https://github.com/pyca/bcrypt/archive/" .. version .. ".tar.gz",
			name = "bcrypt-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-rust",
					"zoi:@core/python/wheel",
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
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "bcrypt-" .. version

function prepare()
	once.run("prepared", function()
		-- The crates Cargo.lock names, so the build runs offline.
		sh.run(
			[[
			cd "$SRC/src/_bcrypt"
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
			export CARGO_HOME="$PWD/src/_bcrypt/cargo-home" CARGO_NET_OFFLINE=true
			python -m build --wheel --no-isolation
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
import bcrypt
h = bcrypt.hashpw(b'secret', bcrypt.gensalt(rounds=4))
assert h.startswith(b'$2b$04$') and bcrypt.checkpw(b'secret', h) and not bcrypt.checkpw(b'other', h)
assert version('bcrypt') == VER, version('bcrypt')]==]

function test()
	-- Upstream's tests against the staged extension (its sources are under
	-- src/); then a password hashes and verifies.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider tests
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
