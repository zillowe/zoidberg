local version = ZOI.VERSION or "1.8.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (SHA512). Upstream signs nothing.
local sha512 =
	"0db618a394b321e8bd51e991559b880582fc9ecf19bd3b56e828bbdc99990722c0bfc8c294c016bee1676ce096d18eb5f1b543d047643adf05c8717fe0ef1fa3"

-- OpenFst, Google's weighted finite-state transducer library, which Kaldi
-- (and through it Vosk, @main/vosk-api) decodes speech with. Arch Linux does
-- not package it (its vosk-api bundles a copy); built as Fedora's openfst:
-- the compact, compressed, const, linear, lookahead, n-gram and special FST
-- types, the FAR, PDT and MPDT extensions (--enable-grm) and the command-line
-- tools, with manual pages made by help2man as Fedora does; without the
-- Python extension (it needs Cython) and the static libraries. Upstream's
-- build has no subdirectory dependencies, so make runs on one CPU, as in
-- Fedora and Alpine Linux. Upstream's tests run in test().
--   main:  libfst*.so.* and the FST type plugins in /usr/lib/fst
--   dev:   the headers and .so links
--   tools: the fst*, far*, pdt* and mpdt* programs and their manual pages

metadata({
	name = "openfst",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for constructing, combining, optimizing and searching weighted finite-state transducers",
	website = "https://www.openfst.org/",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the OpenFst authors",
		website = "https://www.openfst.org/",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "fstcompile", "fstprint", "fstinfo", "fstcompose", "fstdeterminize", "fstminimize", "farcompilestrings" },
	},
	sub_provides = {
		main = { "libfst.so" },
		dev = {},
		tools = {},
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
			hints = { dnf = "openfst" },
		},
		dev = {
			hints = { dnf = "openfst-devel", apt = "libfst-dev" },
		},
		tools = {
			commands = { "fstcompile" },
			hints = { dnf = "openfst-tools", apt = "libfst-tools" },
		},
	},
	tags = { "c++", "library", "fst", "speech", "nlp" },
	sources = {
		{
			url = "https://www.openfst.org/twiki/pub/FST/FstDownload/openfst-" .. version .. ".tar.gz",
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
					"zoi:@core/help2man",
					"zoi:@core/make",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/openfst",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/openfst",
				},
			},
		},
	},
})

local src = "openfst-" .. version
local dev_files = { "usr/include", "usr/lib/libfst*.so" }
local tools_files = { "usr/bin", "usr/share/man" }

function prepare()
	once.run("prepared", function()
		-- The tests' random FST may have no states, and its state
		-- distribution then the range 0 to -1, which libstdc++'s
		-- assertions abort on (it returns before using it).
		sh.run(
			[[
			sed -i 's/ns_dist(0, ns - 1);/ns_dist(0, ns > 0 ? ns - 1 : 0);/' "$SRC/src/include/fst/test/rand-fst.h"
			grep -q 'ns > 0' "$SRC/src/include/fst/test/rand-fst.h"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As Fedora.
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -fno-strict-aliasing"
			export CXXFLAGS="${CXXFLAGS:-} -fno-strict-aliasing"
			./configure --prefix=/usr --disable-static \
				--enable-compact-fsts --enable-compress --enable-const-fsts \
				--enable-linear-fsts --enable-lookahead-fsts --enable-ngram-fsts \
				--disable-python --enable-special --enable-bin --enable-grm
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		sh.run([[make -C "$SRC"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/fst/*.la" })
	-- Manual pages for the tools, as Fedora makes them.
	sh.run(
		[[
		mkdir -p "$ROOT/usr/share/man/man1"
		export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/fst"
		for f in "$ROOT"/usr/bin/*; do
			help2man -N --version-string="$VER" "$f" -o "$ROOT/usr/share/man/man1/$(basename "$f").1"
		done
	]],
		{ VER = version }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(tools_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	else
		files.keep(tools_files)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Alpine Linux's check()), then the staged
		-- libraries and the plugins Kaldi loads.
		main = [[
			make -C "$SRC" check || { tail -n 150 "$SRC/src/test/test-suite.log" >&2; exit 1; }
			ls "$ROOT"/usr/lib/libfst.so.* "$ROOT"/usr/lib/libfstngram.so.* >/dev/null
			ls "$ROOT"/usr/lib/libfstfar.so.* "$ROOT"/usr/lib/libfstpdtscript.so.* >/dev/null
			ls "$ROOT"/usr/lib/fst/*.so >/dev/null
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/fst/fstlib.h"
			test -f "$ROOT/usr/include/fst/extensions/ngram/ngram-fst.h"
			test -L "$ROOT/usr/lib/libfst.so"
		]],
		-- A two-arc acceptor compiled, minimised and printed again with the
		-- staged tools.
		tools = [[
			# The libraries (main) from the build tree.
			LD_LIBRARY_PATH="$(find "$PWD/$SRC/src" -type d -name .libs | tr '\n' ':')"
			export LD_LIBRARY_PATH
			printf '0 1 1\n1 2 2\n2\n' > t.txt
			"$ROOT/usr/bin/fstcompile" --acceptor t.txt t.fst
			"$ROOT/usr/bin/fstminimize" t.fst t.min.fst
			test "$("$ROOT/usr/bin/fstinfo" t.min.fst | awk '/^# of states/ { print $NF }')" = 3
			test "$("$ROOT/usr/bin/fstinfo" t.min.fst | awk '/^# of arcs/ { print $NF }')" = 2
			test "$("$ROOT/usr/bin/fstprint" --acceptor t.min.fst | wc -l)" = 3
			test -f "$ROOT/usr/share/man/man1/fstcompile.1"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
