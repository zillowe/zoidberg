local version = ZOI.VERSION or "3.4.13"
local once = REQUIRE("once")
-- Ruby releases are not signed. The hash matches Arch Linux's PKGBUILD and
-- Gentoo's Manifest.
local sha512 = "6a2df57f072ea341ce219d2d2c6a719dda976ad53d51f1c344d623bd64a4449642b49a9c81311daf367c19d42a11e2d92ac8bb343ff8bf0697247cc09b4b6eae"

metadata({
	name = "ruby",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "An object-oriented language for quick and easy programming",
	website = "https://www.ruby-lang.org/en/",
	git = "https://github.com/ruby/ruby",
	license = "BSD-2-Clause OR Ruby",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yukihiro Matsumoto and the Ruby core team",
		website = "https://www.ruby-lang.org/en/",
	},
	-- Ruby with its default and bundled gems and tools (RubyGems, Bundler,
	-- IRB, RDoc, Rake...), all from the release tarball. Arch Linux builds
	-- them as separate packages from gem sources instead.
	bins = {
		"bundle",
		"bundler",
		"erb",
		"gem",
		"irb",
		"racc",
		"rake",
		"rbs",
		"rdbg",
		"rdoc",
		"ri",
		"ruby",
		"typeprof",
	},
	sub_bins = { docs = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libruby.so.3.4" },
			hints = { pacman = "ruby" },
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	provides = { "libruby.so" },
	tags = { "c", "runtime", "interpreter", "ruby" },
	sources = {
		{
			url = "https://cache.ruby-lang.org/pub/ruby/" .. (version:gsub("%.[^.]*$", "")) .. "/ruby-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the C API documentation (Arch Linux's make capi)
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/gdbm",
					"zoi:@core/gmp",
					"zoi:@core/libffi",
					"zoi:@core/libxcrypt",
					"zoi:@core/libyaml",
					"zoi:@core/make",
					"zoi:@core/openssl",
					-- ps, for upstream's tests (Arch Linux's checkdepends)
					"zoi:@core/procps-ng",
					"zoi:@core/readline",
					"zoi:@core/rust",
					"zoi:@core/zlib",
					"zoi:@main/graphviz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gdbm",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/libffi",
					"zoi:@core/libxcrypt",
					"zoi:@core/libyaml",
					"zoi:@core/openssl",
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

-- As Arch Linux: Ruby uses malloc_usable_size, which _FORTIFY_SOURCE=3 (in
-- the default flags) breaks, so level 2 is used. Exported for the build and
-- for upstream's tests, which compile extensions.
local fortify2 = [[
	export CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed 's/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2/')"
	export CXXFLAGS="$(printf '%s' "${CXXFLAGS:-}" | sed 's/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2/')"
]]

function build()
	-- As Arch Linux, with YJIT (built with Rust). The RDoc/ri documentation
	-- and the C API documentation (Doxygen, with Graphviz's graphs) go in
	-- the docs sub-package. Built once, for both sub-packages' runs.
	once.run("built", function()
		cmd(
			fortify2 .. [[
			cd "ruby-$VER"
			./configure \
				--prefix=/usr \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--sharedstatedir=/var/lib \
				--libexecdir=/usr/lib/ruby \
				--enable-shared \
				--disable-rpath \
				--enable-yjit \
				--with-dbm-type=gdbm_compat
			make
			make rdoc capi
		]],
			opts
		)
	end)
end

function package(args)
	cmd(
		[[
		cd "ruby-$VER"
		if [ "$SUB" = docs ]; then
			make DESTDIR="$ROOT" install-doc install-capi
		else
			make DESTDIR="$ROOT" install-nodoc
			install -D -m644 -t "$ROOT/usr/share/doc/ruby" ./*.md
			# The downloaded .gem files, already unpacked and installed.
			rm -rf "$ROOT/usr/lib/ruby/gems/${VER%.*}.0/cache"
		fi
	]],
		{ check = true, env = { VER = version, SUB = args.sub or "" } }
	)
	zlicense("ruby-" .. version .. "/BSDL")
	zlicense("ruby-" .. version .. "/COPYING")
end

function test(args)
	if args.sub == "docs" then
		cmd(
			[[
			test -s "$ROOT/usr/share/doc/ruby/capi/html/index.html"
			ls -d "$ROOT"/usr/share/ri/*/system >/dev/null
		]],
			opts
		)
		return true
	end
	-- Upstream's test suite, as Arch Linux's check() runs it (with the
	-- same fortification level as the build). Then the staged Ruby, with
	-- its own library directories: YJIT and the extensions that need
	-- external libraries must have been built (Ruby skips an extension
	-- whose library is missing). As root (Zoidberg's CI), three tests are
	-- left out: they expect files without permissions to be out of reach. Each
	-- has its own -n: make hands TESTS on through shells that would split
	-- a quoted one at its bars.
	cmd(
		fortify2 .. [[
		if [ "$(id -u)" = 0 ]; then
			make -C "ruby-$VER" check TESTS="-n !/test_class_for_forbidden/ -n !/test_world_writable/ -n !/test_rm_r_no_permissions/"
		else
			make -C "ruby-$VER" check
		fi
		lib="$ROOT/usr/lib/ruby/${VER%.*}.0"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ruby" --disable-gems \
			-I "$lib" -I "$lib/x86_64-linux" -e '
			exit 1 unless defined?(RubyVM::YJIT)
			%w[rbconfig openssl psych zlib readline fiddle etc digest ripper].each { |e| require e }
			puts RUBY_VERSION
		' | grep -Fx "$VER"
		test -f "$ROOT/usr/lib/ruby/${VER%.*}.0/rubygems.rb"
	]],
		opts
	)
	return true
end
