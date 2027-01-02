local version = ZOI.VERSION or "4.10.0"
-- Upstream's release tarball. The sha512 is Gentoo's Manifest's for it; the
-- sha256 is the digest GitHub publishes for the release asset. Both are
-- checked.
local sha512 = "9f7b29eed06f9f03acd281796b2fa69d3ff13b86299b8d2cc05e950005014af974518c4cd09b55188ff365e6e169d5faa359097ba05861d81b0cf66e08fa5edc"
local sha256 = "bb9e3147840f6160f0e45c495981ae78409e699df1f99df81f93f0b408482e98"
-- Not signature-checked: fish-4.9.3.tar.xz.asc is made by
-- 7580377F08ADABFB3A9B1D6B7A6ED2326511A2ED, but the key the release notes
-- point to (github.com/krobelus.gpg) is now another one,
-- CC1E1BB8CF008BBFF34DA8E9EA68846AE9EBC122, created 2026-12-18, and no
-- keyserver has the signing key; Arch Linux has its validpgpkeys commented
-- out. Pinned by the two published digests instead. Check `sig`/`keys` again
-- with the next release.

-- fish 4 (Rust, driven by CMake), built as Arch Linux builds it: the system
-- PCRE2, the man pages and HTML documentation (Sphinx), message translations
-- (gettext), and upstream's tests in test(). /etc/fish/config.fish is kept
-- on upgrade, and as Arch's fish.install fish is listed in /etc/shells while
-- installed. The crates are fetched (pinned by Cargo.lock) in prepare(), so
-- build() is offline.

metadata({
	name = "fish",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Smart and user friendly shell intended mostly for interactive use",
	website = "https://fishshell.com/",
	git = "https://github.com/fish-shell/fish-shell",
	license = "GPL-2.0-only AND BSD-3-Clause AND ISC AND MIT AND PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The fish-shell contributors",
		website = "https://github.com/fish-shell/fish-shell",
	},
	bins = { "fish", "fish_indent", "fish_key_reader" },
	scope = "system",
	-- System scope only: fish finds its functions, completions and
	-- configuration under the /usr and /etc it was configured with, which
	-- the package store is not. The host provides glibc, libgcc and PCRE2
	-- (their compat tables).
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "fish" },
		hints = { dnf = "fish", pacman = "fish", apt = "fish" },
	},
	backup = {
		"${usrroot}/etc/fish/config.fish",
	},
	tags = { "rust", "shell", "fish" },
	sources = {
		{
			url = "https://github.com/fish-shell/fish-shell/releases/download/"
				.. version
				.. "/fish-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/sphinx",
					"zoi:@core/rust",
					"zoi:@main/jq",
					-- upstream's tests
					"zoi:@core/expect",
					"zoi:@core/procps-ng",
					"zoi:@core/python/pexpect",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/pcre2",
		},
		optional = {
			"zoi:@core/python: man page completion parser and web configuration tool",
			"zoi:@core/groff: --help for built-in commands",
			"zoi:@core/mandoc: --help for built-in commands (alternative)",
		},
	},
})

-- As Arch Linux's fish.install: fish is listed in /etc/shells while
-- installed.
hooks({
	post_install = {
		"[ -f /etc/shells ] && grep -qe '^/bin/fish$' /etc/shells || echo '/bin/fish' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/fish$' /etc/shells || echo '/usr/bin/fish' >> /etc/shells",
	},
	post_upgrade = {
		"[ -f /etc/shells ] && grep -qe '^/bin/fish$' /etc/shells || echo '/bin/fish' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/fish$' /etc/shells || echo '/usr/bin/fish' >> /etc/shells",
	},
	pre_remove = {
		"[ ! -f /etc/shells ] || sed -i -r '/^(\\/usr)?\\/bin\\/fish$/d' /etc/shells",
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The crates Cargo.lock pins, into the build directory, so the build
	-- below needs no network.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "fish-$VER"
		# CMake 4.5 refuses SCRIPT without a file name before CODE.
		sed -i 's/install(SCRIPT CODE "/install(CODE "/' cmake/Install.cmake
		# These need file modes, limits or a prompt that root does not have.
		if [ "$(id -u)" = 0 ]; then
			for t in cd fish_config init-unreadable-config-paths init-unreadable-cwd indent path ulimit; do
				sed -i '1a # REQUIRES: test "$(id -u)" != 0' "tests/checks/$t.fish"
			done
			sed -i 's/^\( *\)fn test_redirections() {/\1#[ignore = "needs file modes, which root passes by"]\n&/' \
				src/highlight/file_tester.rs
			grep -q 'ignore = "needs file modes' src/highlight/file_tester.rs
		fi
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- Arch Linux's options. CMake's Release type selects Cargo's release
	-- profile; the distribution's flags still apply through RUSTFLAGS and
	-- CFLAGS.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		export CARGO_NET_OFFLINE=true
		export CXXFLAGS="${CXXFLAGS:-} ${CPPFLAGS:-}"
		cmake -S "fish-$VER" -B build -G Ninja \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_SYSCONFDIR=/etc \
			-DCMAKE_BUILD_TYPE=Release \
			-DWITH_DOCS=ON \
			-DFISH_USE_SYSTEM_PCRE2=ON \
			-DWITH_MESSAGE_LOCALIZATION=ON \
			-Wno-dev
		cmake --build build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)

	zlicense("fish-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite (as Arch's check()), then the staged shell: its
	-- version, a function and git's completion it ships, and the man pages
	-- Sphinx built.
	cmd(
		[=[
		export CARGO_HOME="$PWD/cargo-home"
		export CARGO_NET_OFFLINE=true
		export HOME="$(mktemp -d "$PWD/fish-home.XXXXXX")"
		export CI=1
		cmake --build build --target fish_run_tests

		F="$ROOT/usr/bin/fish"
		"$F" --version | grep -qF "fish, version $VER"
		test "$("$F" --no-config -c 'math 40 + 2')" = 42
		test "$("$F" --no-config -c 'string upper zoidberg')" = ZOIDBERG
		printf 'if true\necho hi\nend\n' | "$ROOT/usr/bin/fish_indent" | grep -q '^    echo hi$'
		"$F" --no-config -c 'functions -q fish_prompt'
		"$F" --no-config -c 'complete -C "git chec"' | grep -q '^checkout'
		test -f "$ROOT/etc/fish/config.fish"
		find "$ROOT/usr/share" -name 'fish.1*' | grep -q .
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
