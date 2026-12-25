local version = ZOI.VERSION or "1.8.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"dc1ae0bdec79a02de81adfbf280c26126dc5c8cdae22eb80b28d1ca65445f945cd71ce9bfdbf03d5aef8f36af13862c57ce5d1f159d0177889f403b871744118"

-- frozenlist, a list that can be made immutable (aiohttp's signal
-- lists), as Arch Linux's python-frozenlist: its C extension is generated
-- with Cython by upstream's in-tree build backend (which needs
-- expandvars). Upstream's tests run in test() as Arch Linux runs them.

metadata({
	name = "frozenlist",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A list-like structure which can be made immutable",
	website = "https://github.com/aio-libs/frozenlist",
	git = "https://github.com/aio-libs/frozenlist",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The aio-libs contributors",
		website = "https://github.com/aio-libs/frozenlist",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-frozenlist", pacman = "python-frozenlist", apt = "python3-frozenlist" },
	},
	tags = { "python", "library", "asyncio" },
	sources = {
		{
			url = "https://github.com/aio-libs/frozenlist/archive/v" .. version .. "/frozenlist-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/python/expandvars",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "frozenlist-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged
	-- package, which must have its C extension.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/frozenlist/_frozenlist*.so >/dev/null
		# Python 3.14 gives classes with annotations these attributes; the
		# test compares the attributes of the C and Python classes.
		for a in __annotations_cache__ __annotate_func__; do
			grep -q "$a" "$SRC/tests/test_frozenlist.py" ||
				sed -i 's/^\( *\)SKIP_METHODS = {/&\n\1    "'"$a"'",/' "$SRC/tests/test_frozenlist.py"
			grep -q "$a" "$SRC/tests/test_frozenlist.py"
		done
		(cd "$SRC/tests" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=")
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('frozenlist') == sys.argv[1], version('frozenlist')
from frozenlist import FrozenList
assert FrozenList.__module__ == 'frozenlist._frozenlist', FrozenList.__module__
fl = FrozenList([1, 2])
fl.append(3)
fl.freeze()
try:
    fl.append(4)
except RuntimeError:
    pass
else:
    raise AssertionError('a frozen list must not change')
assert list(fl) == [1, 2, 3] and hash(fl)
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
