local version = ZOI.VERSION or "9.12.5"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball: the sha512 is Fedora's (ghc9.12 `sources`), the
-- sha256 upstream's SHA256SUMS (the same digest as GHCup's metadata).
-- Upstream signs each file (.sig) with a key its release manager made on
-- the release day (EEFB25950ACEF6E40EE0DD9EA5BC52C649E96828, Magnus
-- Viernickel) and has not published anywhere it could be checked
-- against (no download page, announcement or GHCup key list names it),
-- so the source is pinned by these digests only and no key is committed.
local sha512 =
	"876b491f1b5b85478adb754b0c952da780197c875bf00b6295d1a52500bf7566686797848230ad5c801e082955bec2898751d2d2871469f110804d231b55dc12"
local sha256 = "22862dae9706c1383a4a91a5c1e2e2b00deadea61faaeb84cd199b43177ecc5b"

-- The Glasgow Haskell Compiler, built with Hadrian as Arch Linux builds
-- it (the perf flavour, the system's libffi, LDFLAGS without
-- -z pack-relative-relocs, which GHC's linking of its RTS does not
-- survive) and installed with `hadrian install` under /usr, the
-- compiler in /usr/lib/ghc-<version>. The release is GHC 9.12, the
-- compiler of the Stackage snapshot @main/pandoc is built from (GHC 9.14
-- is out, but the Haskell library ecosystem that snapshot tests is on
-- 9.12). The users guide and the manual page are built with Sphinx
-- (upstream's vendored Read the Docs theme replaced with
-- @core/python/sphinx-rtd-theme, as Arch Linux does), the libraries'
-- reference with Haddock; the PDF users guide (TeX Live) is left off.
--
-- Bootstrap: GHC is written in Haskell and needs a GHC (9.8 or later for
-- 9.12) to build, and Hadrian, its build system, is itself a Haskell
-- program. As for @core/go and @main/jdk-openjdk, builds use the previous
-- build of this package (signed by the registry) as the bootstrap
-- compiler. For the first build only, when no Zoidberg GHC is installed,
-- upstream's official binary distribution of the same release is the
-- bootstrap compiler: its archive is a source of this recipe, pinned by
-- the sha256 upstream publishes in SHA256SUMS (the same digests as GHCup's
-- metadata), installed into its own directory under the build tree and
-- only used to run the build; nothing from it is shipped (GHC builds
-- itself in stages: the bootstrap compiler builds stage 1, which builds
-- the stage 2 compiler and every library installed here). The first
-- build goes without the registry's GHC dependency, so that it can resolve
-- without it: see first_build below.
--
-- Hadrian is built with upstream's hadrian/bootstrap/bootstrap.py, which
-- needs no cabal-install: it builds Hadrian's Hackage dependencies with
-- Setup.hs, from upstream's plan (hadrian/bootstrap/plan-bootstrap-*.json
-- in the tarball). Those packages are sources of this recipe, each pinned
-- by the sha256 the plan gives (which is Hackage's) and the sha512 Hackage's
-- index carries (all-cabal-hashes), with the Hackage revision of its
-- .cabal file the plan names, pinned by the plan's sha256.
--
-- Split as Fedora splits its ghc packages (Arch Linux's ghc-static
-- splits by static and shared libraries, as its Haskell packages link
-- dynamically; here programs are linked statically by default, as
-- upstream does, so the static libraries stay with the compiler):
--   main:  the compiler, its tools (ghci, ghc-pkg, haddock, hsc2hs, hpc,
--          runghc), the boot libraries (static, shared and interface
--          files) and the manual page
--   prof:  the profiling libraries (Fedora's ghc-*-prof), for
--          `ghc -prof`
--   docs:  the users guide and the libraries' Haddock reference (Fedora's
--          ghc-doc, Arch's part of ghc-static)
--
-- Left off: upstream's testsuite (a separate tarball, `hadrian test`,
-- which Arch Linux runs): hours of runtime on top of the build; test()
-- compiles and runs programs with the staged compiler instead. The LLVM
-- backend (-fllvm) works when @core/llvm is installed (optional), as in
-- Arch Linux.

-- First build: while true, the build goes without the registry's GHC (a
-- --pure build installs optional build dependencies too, so it is left
-- out, not optional) and build() uses upstream's binary distribution. The
-- dependencies only the full build has are wrapped in full_build_only(...),
-- last in their lists. Set false after the first publish (history rewrite
-- second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

-- The bootstrap compiler used when no Zoidberg GHC is installed (see
-- above): upstream's Debian 12 builds (glibc 2.36, libgmp.so.10,
-- libtinfo.so.6), the oldest that need nothing ZoiOS lacks.
local bootstrap = {
	version = "9.12.5",
	-- Upstream's SHA256SUMS for 9.12.5.
	sha256 = {
		amd64 = "27c5c60230e7328a569d5af72692a2563fd9a7e5b9073cb1c0e4e4cc339140ac",
		arm64 = "523430103b41ff55511e93bca61b1bb4089a3beb468731ef6ff1fd2574e1e0d9",
	},
}
-- GHC's names for the architectures.
local ghc_arch = { amd64 = "x86_64", arm64 = "aarch64" }

local function bootstrap_source(arch)
	local file = "ghc-" .. bootstrap.version .. "-" .. ghc_arch[arch] .. "-deb12-linux.tar.xz"
	return {
		url = "https://downloads.haskell.org/ghc/" .. bootstrap.version .. "/" .. file,
		name = file,
		sha256 = bootstrap.sha256[arch],
		-- Unpacked apart from the sources; used only by build().
		extract = "bootstrap-ghc",
		platforms = { "linux-" .. arch },
	}
end

-- Hadrian's Hackage dependencies, from upstream's
-- hadrian/bootstrap/plan-bootstrap-9_12_4.json (the plan for a 9.12
-- bootstrap compiler; the 9.12.5 tarball has no newer one): name,
-- version, the Hackage revision of the .cabal file, the tarball's sha512
-- (all-cabal-hashes; its sha256 is the plan's), and the revised .cabal
-- file's sha256 (the plan's).
local hadrian_plan = "plan-bootstrap-9_12_4.json"
local hadrian_deps = {
	{ "base16-bytestring", "1.0.2.0", 1, "61e483c08f3cd81c0ffa891bd6f4aa5ff222d8184880deb5aeeae8184bd6efdbb373ca6bece2cd597490492107c91a2f4fd6ca9c71c712e298bce7418b9f7135", "a694e88f9ec9fc79f0b03f233d3fea592b68f70a34aac2ddb5bcaecb6562e2fd" },
	{ "clock", "0.8.4", 0, "0bfe1d966d0514852644c4475138f1468e2438d6703ea0e8f5a0d0a8e86c18dea83c2cda5b4e452a3bcf3797c3cdcf75930a19c0f94328108a73cfcf984d7f85", "b938655b00cf204ce69abfff946021bed111d2609a9f7a9c22e28a1a202e9115" },
	{ "cryptohash-sha256", "0.11.102.1", 6, "fb4432050ab1236fc913ba50949ee52a117b0d74509b58868e8ade69bfc6e89e1379dfea48afc76d8527d4fdbaee9dd1d2dcea4530ba95a42441491df005e78c", "0e9de2ccce261e7a5b027e842f6f47f50eb0e6059a0de98a5479f75aa8164107" },
	{ "extra", "1.8", 0, "131329f3da0dd8b2b7fd6922509439ff62f07d499584132c1eb4d2deeae743c775ef7abed0a684192814daefb690502718733ef5526c6eb3b65bb3b523f93330", "57d9200fbea2e88e05e0be35925511764827b1c86d3214106b0b610f331fc40c" },
	{ "filepattern", "0.1.3", 0, "55abde992eeae3047e14ec66629bba807cff5554969e51c052c047761851d7d8afb8722fa733d673b67ab07aa014cdea3e4f2ff396e464a4f316cc2639904a44", "372c1733d83b90045eb29da9f010fed79bfef8771ce65eb126a1d83ecc54a9a2" },
	{ "hashable", "1.5.0.0", 1, "ba8df8455cb86cd3d91b8024dfcfb2caa1f2d1b3bfb89fd187f998775a03f43155601e101a695ff9c022a2a2d521613d70358ada188dbcf3e8d8bbf59e75264d", "2f23146cbe0325029927b221647695a4c7d6e97548ff731110979e34361f58ef" },
	{ "heaps", "0.4.1", 0, "4fb9dea585faf15aa9c8a76a388930dd9a10dc8fb9480ec587d6eeb33d56f7167421d7b83f36c63bbe0ac1d289a2319e579b8981b0770eabd8108ddc9bbaa244", "74ce60a23b8ef247b8bca71eeb38289e82b3b5e83b2383600b2c838a68218068" },
	{ "js-dgtable", "0.5.2", 0, "5854b5083af33ae533fb90c12f88e1b7b777a9a02fc9f38551033f1b31e580b2839453f137bb71e7c7a54ab7ccf652c7eddb60d3f5d30a0ac71bfb668ebe4337", "f75cb4fa53c88c65794becdd48eb0d3b2b8abd89a3d5c19e87af91f5225c15e4" },
	{ "js-flot", "0.8.3", 0, "5732938b37e9036156528c0d34cd99b45405db81d1e70b6651b056075ea8d9b616da1ae709c2de1f2f5be044236a3b81fc358d973769fca26993500ff9d0dabf", "4c1c447a9a2fba0adba6d30678302a30c32b9dfde9e7aa9e9156483e1545096d" },
	{ "js-jquery", "3.3.1", 0, "3222259a4342bc5156d5360385a478e235def04db0381cc48f342baac5018e91350dce760adb9b9ada796bc6341d5629f807672f629ee127faefe521801d62bb", "59ab6c79159549ef94b584abce8e6d3b336014c2cce1337b59a8f637e2856df5" },
	{ "primitive", "0.9.0.0", 2, "18ce3185ff30761f35486573906362319175eab89daaf4399bfd09019430a57db108e7cca21061bed84f51944ab533a294273b333629dd3babcead7d1c6b4b39", "de20bf4eff1f972088854c8efda6eaca2d3147aff62232c3707f059152638759" },
	{ "splitmix", "0.1.1", 0, "b351e1333976e764ee371e5b4d5b657db43f70601511fcd3c14122a5e7c3b3dce70f0a3a589875cb89f0e36af3018a7d5ce6b5aed660f90f7f0a12f70fbe4ac6", "8f92088f1c51c8d4569279a07565f8aa6b534a6735615b2295d2961dec8f1783" },
	{ "random", "1.3.0", 0, "f6ee1fb9803ca3d4cfa630f552f8c7eeb9a8e438b7540e6bd1a52df5180718e5b525c8dd26b87893456a4ec90c46c36ea42fbc44b2aaf54bb4b52654c413fd04", "e5b7016e43a8f4822ebcf8cacaaa737beb62d370b988b5c69e95105d9f0fd582" },
	{ "unordered-containers", "0.2.20", 4, "836077c204dc5a8f12abd6bfe3de1b6334bcf35c43e0a81025bc154a5450d2c5e70c3ce1f1c8967d3601c1b972be1a4c1d573c92052bf13eae28ee76211a7a19", "233cbcdda6c2698932bb391ce0935fb44f80c115621ee815a21ed33ac8ede422" },
	{ "utf8-string", "1.0.2", 0, "b20b61e942a77848d12f9105f88790b3f02e3e2835b87e0ce1900b5ea1e97c4b055003603e435415e7fbbc9586f9c6ca2402f86cf5d2b7b6ced2ddcae3968d24", "79416292186feeaf1f60e49ac5a1ffae9bf1b120e040a74bf0e81ca7f1d31d3f" },
	{ "shake", "0.19.8", 0, "0570155f03a02cacfcd1c30d16e3a7c4a2d44bc74d4d37f21d36883a88fe51289aa01b1a6f8f961e79cf0143edbec6c50158f0a5aace87bb6b6010f00c9d02b9", "03c8f06de478e07ad6fde95984c9206920106d0d8432ecb7ab825ef108d45382" },
}

local sources = {
	{
		url = "https://downloads.haskell.org/ghc/" .. version .. "/ghc-" .. version .. "-src.tar.xz",
		sha512 = sha512,
		sha256 = sha256,
	},
	bootstrap_source("amd64"),
	bootstrap_source("arm64"),
}
for _, d in ipairs(hadrian_deps) do
	local id = d[1] .. "-" .. d[2]
	table.insert(sources, {
		url = "https://hackage.haskell.org/package/" .. id .. "/" .. id .. ".tar.gz",
		sha512 = d[4],
		extract = false,
	})
	table.insert(sources, {
		url = "https://hackage.haskell.org/package/" .. id .. "/revision/" .. d[3] .. ".cabal",
		name = d[1] .. ".cabal",
		sha256 = d[5],
	})
end

local src = "ghc-" .. version
local libdir = "/usr/lib/ghc-" .. version

-- The files of each sub-package but main, which keeps the rest (find
-- -path patterns under $ROOT).
local split = {
	prof = { "*.p_hi", "*_p.a", "*.p_o" },
	docs = { "*/usr/share/doc/*" },
}

metadata({
	name = "ghc",
	repo = "main",
	version = version,
	revision = "2",
	description = "The Glasgow Haskell Compiler",
	website = "https://www.haskell.org/ghc/",
	git = "https://gitlab.haskell.org/ghc/ghc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GHC Team",
		website = "https://www.haskell.org/ghc/",
	},
	sub_packages = { "main", "prof", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"ghc",
			"ghci",
			"ghc-pkg",
			"haddock",
			"hp2ps",
			"hpc",
			"hsc2hs",
			"runghc",
			"runhaskell",
		},
		prof = {},
		docs = {},
	},
	sub_provides = {
		main = { "haskell-compiler" },
		prof = { "ghc-prof" },
		docs = { "ghc-doc" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	ci = {
		-- Hadrian, the stage 1 and stage 2 compilers and every boot library
		-- in their vanilla, dynamic and profiled ways, and their Haddock
		-- reference.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	debug = { sub_package = true },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "ghc" },
			hints = { dnf = "ghc", pacman = "ghc", apt = "ghc" },
		},
		prof = {
			hints = { dnf = "ghc-prof", pacman = "ghc-static", apt = "ghc-prof" },
		},
		docs = {
			hints = { dnf = "ghc-doc", pacman = "ghc-static", apt = "ghc-doc" },
		},
	},
	tags = { "haskell", "ghc", "compiler", "toolchain" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/libffi",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/numactl",
					"zoi:@core/python",
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/xz",
					-- The bootstrap compiler: the previous build of this
					-- package (see the bootstrap note above; the first build
					-- uses upstream's binary distribution instead).
					full_build_only("zoi:@main/ghc"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				-- GHC compiles C and links with GCC, and links programs with
				-- GMP, libffi, libnuma (the RTS) and libtinfo (terminfo).
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/libffi",
					"zoi:@core/ncurses",
					"zoi:@core/numactl",
				},
				optional = {
					"zoi:@core/llvm: the LLVM code generator (-fllvm)",
				},
			},
			prof = {
				required = {
					"zoi:@main/ghc",
				},
			},
			docs = {},
		},
	},
})

-- Every Hadrian invocation: the same flavour and documentation for the
-- build and the install, so that the install rebuilds nothing.
local hadrian_flags = "-j --flavour=perf --docs=no-sphinx-pdfs"

function prepare()
	-- As Arch Linux: Sphinx's packaged Read the Docs theme instead of the
	-- copy vendored in the users guide.
	once.run("prepared", function()
		sh.run(
			[[
			rm -r "$SRC/docs/users_guide/rtd-theme"
			sed -i "s/html_theme = 'rtd-theme'/html_theme = 'sphinx_rtd_theme'/" "$SRC/docs/users_guide/conf.py"
			grep -q "html_theme = 'sphinx_rtd_theme'" "$SRC/docs/users_guide/conf.py"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export LC_ALL=C.UTF-8
			top="$PWD"
			# The bootstrap compiler: this package's previous build when
			# installed, else upstream's binary distribution from the sources
			# (first build only), installed into the build tree.
			if [ -x /usr/bin/ghc ] && /usr/bin/ghc --numeric-version >/dev/null 2>&1; then
				boot=/usr/bin/ghc
				echo "bootstrap GHC: Zoidberg's ghc ($(/usr/bin/ghc --numeric-version))"
			else
				bindist="$(ls -d "$top"/bootstrap-ghc/ghc-*-linux | head -n1)"
				test -x "$bindist/configure"
				(cd "$bindist" && ./configure --prefix="$top/bootstrap-ghc-root" && make install)
				boot="$top/bootstrap-ghc-root/bin/ghc"
				echo "bootstrap GHC: upstream's binary distribution, first build only ($boot)"
			fi
			"$boot" --version

			# Hadrian, with upstream's bootstrap script and plan: its sources
			# archive holds the plan (as plan-bootstrap.json) and the Hackage
			# tarballs and .cabal files named as the script expects. The plan's
			# list of boot libraries is the 9.12.4 compiler's: emptied, as the
			# script only checks that those exact versions are installed, and the
			# bootstrap compiler's are this release's (or a later one's).
			mkdir -p "$top/hadrian-sources"
			for d in $HADRIAN_DEPS; do
				mv "$top/$d.tar.gz" "$top/hadrian-sources/"
				mv "$top/${d%-*}.cabal" "$top/hadrian-sources/"
			done
			python3 -I -c '
import json, sys
plan = json.load(open(sys.argv[1]))
plan["builtin"] = []
json.dump(plan, open(sys.argv[2], "w"))
' "$top/$SRC/hadrian/bootstrap/$PLAN" "$top/hadrian-sources/plan-bootstrap.json"
			tar -czf "$top/hadrian-sources.tar.gz" -C "$top/hadrian-sources" .
			mkdir -p "$top/hadrian-bootstrap"
			(
				cd "$top/hadrian-bootstrap"
				python3 "$top/$SRC/hadrian/bootstrap/bootstrap.py" -w "$boot" \
					-s "$top/hadrian-sources.tar.gz" --no-archive
			)
			test -x "$top/hadrian-bootstrap/_build/bin/hadrian"

			# As Arch Linux.
			(
				cd "$top/$SRC"
				export LDFLAGS="${LDFLAGS/-Wl,-z,pack-relative-relocs/}"
				GHC="$boot" ./configure \
					--prefix=/usr \
					--docdir=/usr/share/doc/ghc \
					--with-system-libffi
				"$top/hadrian-bootstrap/_build/bin/hadrian" $HADRIAN_FLAGS
			)
		]],
			{
				SRC = src,
				PLAN = hadrian_plan,
				HADRIAN_DEPS = (function()
					local ids = {}
					for _, d in ipairs(hadrian_deps) do
						table.insert(ids, d[1] .. "-" .. d[2])
					end
					return table.concat(ids, " ")
				end)(),
				HADRIAN_FLAGS = hadrian_flags,
			}
		)
	end)
end

--- Deletes, under $ROOT, the files matching the find -path patterns in
--- `patterns` (`keep` false), or every regular file and link but them
--- (`keep` true); then empty directories.
local function select(patterns, keep)
	local expr = {}
	for _, p in ipairs(patterns) do
		table.insert(expr, "-path " .. sh.quote(p))
	end
	local match = "\\( " .. table.concat(expr, " -o ") .. " \\)"
	local negate = keep and "! " or ""
	sh.run([[
		find "$ROOT" \( -type f -o -type l \) ]] .. negate .. match .. [[ -delete
		find "$ROOT" -mindepth 1 -type d -empty -delete
	]])
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(
		[[
		# Hadrian reads the manuals' logs, which are UTF-8.
		export LC_ALL=C.UTF-8
		hadrian="$PWD/hadrian-bootstrap/_build/bin/hadrian"
		(
			cd "$SRC"
			export LDFLAGS="${LDFLAGS/-Wl,-z,pack-relative-relocs/}"
			DESTDIR="$ROOT" "$hadrian" install $HADRIAN_FLAGS --prefix=/usr
		)
		# As Arch Linux: the .copy files hadrian install leaves next to the
		# package registrations.
		rm -f "$ROOT$LIBDIR"/lib/package.conf.d/*.copy
	]],
		{ SRC = src, LIBDIR = libdir, HADRIAN_FLAGS = hadrian_flags }
	)
	if sub == "main" then
		local others = {}
		for _, paths in pairs(split) do
			for _, p in ipairs(paths) do
				table.insert(others, p)
			end
		end
		select(others, false)
		sh.run([[
			install -Dm644 "$SRC/utils/completion/ghc.bash" \
				"$ROOT/usr/share/bash-completion/completions/ghc"
		]], { SRC = src })
	else
		select(split[sub], true)
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local env = { LIBDIR = libdir, VER = version }
	if sub == "main" then
		-- The staged compiler, run from where it is staged (-B points it at
		-- its library directory there): its version, the package database,
		-- a program compiled statically and dynamically (Text, Map, IORef,
		-- a C call through the FFI, threads on the threaded RTS) and run,
		-- runghc, and GHCi evaluating an expression.
		sh.run(
			[[
			d="$ROOT$LIBDIR"
			ghc="$d/bin/ghc-$VER"
			test -x "$ghc"
			"$ghc" -B"$d/lib" --numeric-version | grep -qx "$VER"
			"$d/bin/ghc-pkg-$VER" --global-package-db="$d/lib/package.conf.d" check
			"$d/bin/ghc-pkg-$VER" --global-package-db="$d/lib/package.conf.d" list --simple-output \
				| grep -q 'containers-'
			w="$(mktemp -d "$PWD/ghc-test.XXXXXX")"
			cat > "$w/Main.hs" <<'HS'
{-# LANGUAGE ForeignFunctionInterface #-}
import Control.Concurrent
import Data.IORef
import qualified Data.Map.Strict as M
import qualified Data.Text as T
import Foreign.C.Types

foreign import ccall unsafe "math.h cbrt" c_cbrt :: CDouble -> CDouble

main :: IO ()
main = do
  r <- newIORef (0 :: Int)
  done <- newEmptyMVar
  _ <- forkIO $ modifyIORef' r (+ 41) >> putMVar done ()
  takeMVar done
  n <- readIORef r
  let m = M.fromList [(T.pack "answer", n + 1)]
  print (M.lookup (T.pack "answer") m, round (c_cbrt 27) :: Int)
HS
			"$ghc" -B"$d/lib" -O -threaded -outputdir "$w/o" "$w/Main.hs" -o "$w/static"
			test "$("$w/static")" = "(Just 42,3)"
			"$ghc" -B"$d/lib" -dynamic -outputdir "$w/od" "$w/Main.hs" -o "$w/dynamic"
			readelf -d "$w/dynamic" | grep -q 'libHSbase'
			base_so="$(find "$d" -name 'libHSbase-*.so' -print -quit)"
			test -n "$base_so"
			LD_LIBRARY_PATH="$(dirname "$base_so")" "$w/dynamic" | grep -qx '(Just 42,3)'
			"$ghc" -B"$d/lib" -e 'putStrLn (reverse "olleh")' | grep -qx hello
			test -f "$ROOT/usr/share/man/man1/ghc.1"
			test -f "$ROOT/usr/share/bash-completion/completions/ghc"
			# The profiling libraries and the documentation are in prof and docs.
			test -z "$(find "$d" -name '*.p_hi' -print -quit)"
			test ! -d "$ROOT/usr/share/doc"
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "prof" then
		sh.run(
			[[
			test -n "$(find "$ROOT$LIBDIR" -name 'Prelude.p_hi' -print -quit)"
			test -n "$(find "$ROOT$LIBDIR" -name 'libHSbase-*_p.a' -print -quit)"
		]],
			env
		)
	elseif sub == "docs" then
		sh.run([[
			test -f "$(find "$ROOT/usr/share/doc" -path '*users_guide/index.html' -print -quit)"
			test -n "$(find "$ROOT/usr/share/doc" -path '*libraries/base-*/Prelude.html' -print -quit)"
		]])
	end
	return true
end
