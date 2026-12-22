local version = ZOI.VERSION or "4.4.1"
local sha512 = "591e9fab2f807bfda908f3376fdbf304c3377a6b15d13f3029456722972e361d205b692855de8ddbce64ff3f404873cbfb65f4097ca4a3b81029dc83bafcc67c"
-- Release signing key (Paul D. Smith), listed in the GNU keyring.
local signing_key = "6D4EEB02AD834703510B117680CB727A20C79BB2"

metadata({
	name = "make",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "GNU make utility to maintain groups of programs",
	website = "https://www.gnu.org/software/make",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "make" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "make" },
		hints = { dnf = "make", pacman = "make" },
	},
	tags = { "c", "build-tool", "make" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/make/make-" .. version .. ".tar.lz",
				"https://mirrors.kernel.org/gnu/make/make-" .. version .. ".tar.lz",
				"https://ftp.gnu.org/gnu/make/make-" .. version .. ".tar.lz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/guile",
					"zoi:@core/lzip",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/guile",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd([[tar -xf "make-$VER.tar.lz"]], opts)
end

function build()
	-- As Arch Linux: with GNU Guile as make's extension language (the
	-- $(guile ...) function). guile itself build-depends on make, which
	-- the published make package already provides.
	cmd(
		[[
		cd "make-$VER"
		./configure \
			--prefix=/usr \
			--with-guile
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "make-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("make-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it. It is
	-- written in Perl, which cannot be a build dependency (Perl's build
	-- needs make), so it runs where the build machine has Perl. Then the
	-- staged make runs a makefile with a pattern rule, a function and two
	-- parallel jobs.
	--
	-- Two adjustments for the build machine: the tests of an unwritable
	-- TMPDIR use /proc, because the build's root can write to a directory
	-- with mode 0500; and Guile gets a fresh copy of its compiled modules,
	-- which it ignores when they are older than their sources (it would
	-- recompile itself for minutes, and the tests time out).
	cmd(
		[[
		cp -r /usr/lib/guile/3.0/ccache guile-ccache
		export GUILE_LOAD_COMPILED_PATH="$PWD/guile-ccache"
		if command -v perl >/dev/null; then
			sed -i "s|'test_tmp_dir'|'/proc'|" \
				"make-$VER/tests/scripts/features/output-sync" \
				"make-$VER/tests/scripts/features/temp_stdin"
			sed -i "s|'LD_LIBRARY_PATH'|'GUILE_LOAD_COMPILED_PATH', &|" \
				"make-$VER/tests/test_driver.pl"
			grep -q 'GUILE_LOAD_COMPILED_PATH' "make-$VER/tests/test_driver.pl"
			make -C "make-$VER" check
		else
			echo "make: no perl on the build machine, test suite not run" >&2
		fi
		M="$ROOT/usr/bin/make"
		"$M" --version | grep -qF "GNU Make $VER"
		w="$(mktemp -d "$PWD/make-test.XXXXXX")"
		printf 'all: a.out b.out\n\t@echo $(sort $^)\n%%.out:\n\t@echo $* > $@\n' > "$w/Makefile"
		test "$("$M" -s -j2 -C "$w")" = "a.out b.out"
		test "$(cat "$w/b.out")" = b
		# The Guile extension: $(guile ...) evaluates Scheme.
		printf 'all:\n\t@echo $(guile (+ 1 2))\n' > "$w/Makefile"
		test "$("$M" -s -C "$w")" = 3
		rm -rf "$w"
	]],
		opts
	)
	return true
end
