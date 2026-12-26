local version = ZOI.VERSION or "2.4.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"0ec5723da2461d263640317ae1dd924f68c3431d92e3837f2e8d8c453404c6bbd61e50e94245feeea84deb149dc673a57111ad3bbaa7f33d8c81e3235042e249"
-- GitHub's archive of the v2.4.0 tag (Arch Linux builds the same archive);
-- the hash matches Alpine Linux's APKBUILD (sha512). Upstream signs
-- nothing.

-- As Arch Linux's mypy: a pure-Python wheel (not compiled with mypyc, as
-- Arch builds it) built with setuptools and installed with installer, with
-- Arch's runtime dependencies except orjson (only a faster cache encoder
-- for mypy; not packaged). The build's pins (types-psutil,
-- types-setuptools) are only for mypyc, so their check is skipped, as in
-- Arch Linux.
--
-- Not run: upstream's test suite (Arch Linux's check()), which needs
-- filelock, pytest-cov and a virtualenv, not packaged. test() type-checks a
-- program with the staged mypy instead, and stubgen writes a stub.

metadata({
	name = "mypy",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Optional static typing for Python",
	website = "https://www.mypy-lang.org/",
	git = "https://github.com/python/mypy",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jukka Lehtosalo and contributors",
		website = "https://github.com/python/mypy",
	},
	bins = { "dmypy", "mypy", "mypyc", "stubgen", "stubtest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-mypy", pacman = "mypy", apt = "mypy" },
	},
	tags = { "python", "cli", "typing", "development" },
	sources = {
		{
			url = "https://github.com/python/mypy/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "mypy-" .. version .. ".tar.gz",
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
			"zoi:@core/python/ast-serialize",
			"zoi:@core/python/librt",
			"zoi:@core/python/mypy-extensions",
			"zoi:@core/python/pathspec",
			"zoi:@core/python/typing-extensions",
		},
	},
	-- The staged mypy runs with its dependencies.
	test = {
		required = {
			"zoi:@core/python/ast-serialize",
			"zoi:@core/python/librt",
			"zoi:@core/python/mypy-extensions",
			"zoi:@core/python/pathspec",
			"zoi:@core/python/typing-extensions",
		},
	},
})

local src = "mypy-" .. version

function prepare()
	-- As Arch Linux: mypyc's -Werror off (only used when compiling).
	sh.run([[sed -i -e '/Werror/d' "$SRC/mypyc/build.py"]], { SRC = src })
end

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged mypy finds a type error and passes a correct program (without
	-- a cache in the tree); stubgen writes a stub.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		w="$(mktemp -d)"
		printf 'def f(x: int) -> str:\n    return str(x)\n\nf(1)\n' > "$w/good.py"
		printf 'def f(x: int) -> str:\n    return x\n' > "$w/bad.py"
		"$ROOT/usr/bin/mypy" --version | grep -F "mypy $VER"
		"$ROOT/usr/bin/mypy" --no-incremental --cache-dir=/dev/null "$w/good.py"
		if "$ROOT/usr/bin/mypy" --no-incremental --cache-dir=/dev/null "$w/bad.py" > "$w/out"; then
			exit 1
		fi
		grep -F 'Incompatible return value type' "$w/out"
		"$ROOT/usr/bin/stubgen" -o "$w/stubs" "$w/good.py"
		grep -F 'def f(x: int) -> str' "$w/stubs/good.pyi"
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
