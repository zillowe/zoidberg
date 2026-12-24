local version = ZOI.VERSION or "4.5.1"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest.
local sha512 = "bf89652ddcfac38e42a52224ff79c5717e973779d174b822a03ad48866303779cadf9d5181bbceed4d5dd4a0ff5ed5dea4a0c7cf10c5bc4a59310cdba64f47dd"

metadata({
	name = "swig",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Generate scripting interfaces to C/C++ code",
	website = "https://www.swig.org/",
	license = "GPL-3.0-or-later AND LicenseRef-BSD-Arizona AND LicenseRef-BSD-Chicago AND LicenseRef-BSD-Utah-California",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SWIG developers",
		website = "https://www.swig.org/",
	},
	bins = { "swig", "ccache-swig" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "swig" },
		hints = { dnf = "swig", pacman = "swig" },
	},
	tags = { "cpp", "build-tool", "ffi", "bindings" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/swig/swig/swig-" .. version .. "/swig-" .. version .. ".tar.gz",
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
					"zoi:@core/pcre2",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/pcre2",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "swig-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "swig-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("swig-" .. version .. "/LICENSE")
	zlicense("swig-" .. version .. "/LICENSE-GPL")
	zlicense("swig-" .. version .. "/LICENSE-UNIVERSITIES")
end

function test()
	-- Arch Linux runs make check, which builds and runs the examples of
	-- every target language installed (too long for the CI job). The
	-- staged swig, with its staged library, generates the Python and Lua
	-- wrappers for an interface of its own (no compiler needed).
	cmd(
		[[
		S="$ROOT/usr/bin/swig"
		"$S" -version | grep -qF "$VER"
		export SWIG_LIB="$ROOT/usr/share/swig/$VER"
		test -f "$SWIG_LIB/swig.swg"
		w="$(mktemp -d "$PWD/swig-test.XXXXXX")"
		cat > "$w/zoi.i" <<'I'
%module zoi
%{
int revision(int base) { return base + 1; }
%}
int revision(int base);
I
		"$S" -python -o "$w/zoi_wrap.c" "$w/zoi.i"
		grep -q '_wrap_revision' "$w/zoi_wrap.c"
		grep -q 'def revision' "$w/zoi.py"
		"$S" -lua -o "$w/zoi_lua.c" "$w/zoi.i"
		grep -q 'luaopen_zoi' "$w/zoi_lua.c"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
