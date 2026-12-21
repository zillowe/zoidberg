local version = ZOI.VERSION or "1.13.2"
-- Upstream publishes no release tarball and does not sign releases: this is
-- the GitHub archive of the v<version> tag. Its BLAKE2b checksum matches
-- Arch Linux's PKGBUILD.
local sha512 = "c0b401b4db91a2eea01a474ee979b2c6f1daa97b4c8d1f856871ce5f6d567c4b26d6246bc57e2a5f914329302abcd9c00ab0d4394a25f2ad502b6b00a07903d2"

metadata({
	name = "ninja",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Small build system with a focus on speed",
	website = "https://ninja-build.org/",
	git = "https://github.com/ninja-build/ninja",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Ninja authors",
		website = "https://ninja-build.org/",
	},
	bins = { "ninja" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ninja" },
		hints = { dnf = "ninja-build", pacman = "ninja" },
	},
	tags = { "cpp", "build-tool", "ninja" },
	sources = {
		{
			url = "https://github.com/ninja-build/ninja/archive/v" .. version .. "/ninja-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Ninja's own bootstrap needs only Python and a C++ compiler, where Arch
	-- Linux's CMake build needs CMake, which itself builds with Ninja. The
	-- lexers are shipped pre-generated, so re2c is not needed either.
	cmd(
		[[
		cd "ninja-$VER"
		python configure.py --bootstrap --verbose
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "ninja-$VER"
		install -Dm755 ninja "$ROOT/usr/bin/ninja"
		install -Dm644 -t "$ROOT/usr/share/doc/ninja" doc/manual.asciidoc
		install -Dm644 -t "$ROOT/usr/share/vim/vimfiles/syntax" misc/ninja.vim
		pyver="$(python -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
		install -Dm644 -t "$ROOT/usr/lib/python$pyver/site-packages" misc/ninja_syntax.py
		install -Dm644 misc/bash-completion "$ROOT/usr/share/bash-completion/completions/ninja"
		install -Dm644 misc/zsh-completion "$ROOT/usr/share/zsh/site-functions/_ninja"
	]],
		opts
	)
	zlicense("ninja-" .. version .. "/COPYING")
end

function test()
	-- Arch Linux runs ninja's unit tests, which need GoogleTest (Zoidberg
	-- has none). Here the staged ninja runs a build that only copies and
	-- joins files: outputs in dependency order, nothing to do on a second
	-- run, and only the affected output rebuilt after an input changes.
	cmd(
		[[
		N="$ROOT/usr/bin/ninja"
		test "$("$N" --version)" = "$VER"
		w="$(mktemp -d "$PWD/ninja-test.XXXXXX")"
		cd "$w"
		echo a > a.in
		echo b > b.in
		cat > build.ninja <<'EOF'
rule copy
  command = cp $in $out
rule join
  command = cat $in > $out
build a.out: copy a.in
build b.out: copy b.in
build all.txt: join a.out b.out
default all.txt
EOF
		"$N" -j2 >/dev/null
		test "$(cat all.txt)" = "$(printf 'a\nb')"
		"$N" | grep -qF 'no work to do'
		sleep 1
		echo c > b.in
		"$N" -v > log
		grep -qF 'cp b.in b.out' log
		if grep -qF 'cp a.in a.out' log; then
			echo "ninja rebuilt an up-to-date output" >&2
			exit 1
		fi
		test "$(cat all.txt)" = "$(printf 'a\nc')"
		"$N" -t targets all | grep -q '^all.txt: join'
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end
