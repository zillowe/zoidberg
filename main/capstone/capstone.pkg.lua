local version = ZOI.VERSION or "5.0.9"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 5.0.9 tag; the hash matches Arch Linux's and
-- Alpine Linux's sha512sums. Upstream signs nothing.
local sha512 =
	"e4fe24002aed02cdbc0626dafee5211646e5da6a208c8ef99cd2d4f08beb0022999684af55cd80214aea4067fad427abb5ed5b1f5433b42a1f9047092481c039"

-- As Arch Linux's capstone pkgbase: the disassembly library (every
-- architecture), its headers, pkg-config file and cstool, built with
-- upstream's Makefile, and the Python bindings built into a wheel. Split
-- as Arch Linux:
--   main:   libcapstone, the headers and cstool [capstone]
--   python: the Python bindings (with the copy of the library they load)
--           [python-capstone]
-- perf (@core/linux-tools) and QEMU (@core/qemu) disassemble with it.

metadata({
	name = "capstone",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight multi-platform, multi-architecture disassembly framework",
	website = "https://www.capstone-engine.org/",
	git = "https://github.com/capstone-engine/capstone",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nguyen Anh Quynh and the Capstone contributors",
		website = "https://www.capstone-engine.org/",
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cstool" },
		python = {},
	},
	sub_provides = {
		main = { "libcapstone.so" },
		python = {},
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
			commands = { "cstool" },
			libs = { "libcapstone.so.5" },
			hints = { dnf = "capstone", pacman = "capstone", apt = "libcapstone5" },
		},
		python = {
			hints = { dnf = "python3-capstone", pacman = "python-capstone", apt = "python3-capstone" },
		},
	},
	tags = { "c", "library", "disassembler", "reverse-engineering" },
	sources = {
		{
			url = "https://github.com/capstone-engine/capstone/archive/" .. version .. "/capstone-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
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
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/capstone",
				},
			},
		},
	},
})

local src = "capstone-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="$CFLAGS $CPPFLAGS -ffat-lto-objects"
			make V=1 -j"$(nproc)"
			cd bindings/python
			python -m build --wheel --no-isolation
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run([[
			cd "$SRC"
			make PREFIX=/usr DESTDIR="$ROOT" install
			install -Dm644 docs/README -t "$ROOT/usr/share/doc/capstone/"
		]], { SRC = src })
	else
		sh.run([[cd "$SRC/bindings/python" && python -m installer --destdir="$ROOT" dist/*.whl]], { SRC = src })
	end
	zlicense(src .. "/LICENSE.TXT")
end

local pycheck = [==[
import capstone
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_64)
ins = list(md.disasm(b'\x55\x48\x89\xe5\xc3', 0x1000))
assert [i.mnemonic for i in ins] == ['push', 'mov', 'ret'], ins
# Not all of it: the bindings in 5.0.9 still say 5.0.7.
assert capstone.__version__.rsplit('.', 1)[0] == VER.rsplit('.', 1)[0], capstone.__version__]==]

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests (Arch Linux's check()); then the staged cstool
		-- disassembles x86-64 and AArch64 code.
		sh.run(
			[[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/cstool" x64 '55 48 89 e5 c3' | grep -q 'push.*rbp'
			"$ROOT/usr/bin/cstool" arm64 'c0 03 5f d6' | grep -q 'ret'
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists --print-errors capstone
		]],
			{ SRC = src, VER = version }
		)
	else
		sh.run(
			[=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c "VER = '$VER'
$CHECK"
		]=],
			{ VER = version, CHECK = pycheck }
		)
	end
	return true
end
