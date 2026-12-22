local version = ZOI.VERSION or "1.3.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"c39f70ec8020bd7a2b3e125cbd146b49ddb57910a042bd212da02722617ed5681f32dab60acc26ab89ac658997c6f604911d7be3be391d6278267481f3bcf2f1"
-- The release (2002) is not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512); its sha256 Arch Linux's PKGBUILD.

-- As Arch Linux builds it (Fedora's patches for linking against the shared
-- libosp and for current Perl, current config.guess and config.sub, no
-- -flifetime-dse, the HTML, MIF and HTTP backends, its DSSSL files under
-- /usr/share/sgml/openjade-<version>), with the jade, libgrove, libspgrove
-- and libstyle names as links. Arch's install script registers its catalog
-- in /etc/sgml; that is not done (see sgml-common: docbook-utils' jw finds
-- the catalogs under /usr/share/sgml). Upstream has no test suite.

metadata({
	name = "openjade",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of the DSSSL language",
	website = "https://openjade.sourceforge.net/",
	license = "LicenseRef-openjade",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "James Clark and the OpenJade team",
		website = "https://openjade.sourceforge.net/",
	},
	bins = { "jade", "openjade" },
	provides = { "libogrove.so", "libospgrove.so", "libostyle.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "openjade" },
		hints = { dnf = "openjade", pacman = "openjade", apt = "openjade" },
	},
	tags = { "c++", "cli", "sgml", "dsssl", "documentation" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/openjade/openjade/"
				.. version
				.. "/openjade-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- config.guess and config.sub for current systems
					-- (aarch64 included).
					"zoi:@core/autoconf",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/opensp",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/opensp",
			"zoi:@core/sgml-common",
		},
	},
})

local src = "openjade-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-link-shared-libosp.patch 0002-getopt-std.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
		done
		cp -v /usr/share/autoconf/build-aux/config.guess /usr/share/autoconf/build-aux/config.sub "$SRC/config/"
	]],
		{ SRC = src }
	)
end

function build()
	-- GCC's lifetime dead store elimination breaks OpenJade's allocator
	-- (Arch Linux's -fno-lifetime-dse).
	sh.run(
		[[
		cd "$SRC"
		export CXXFLAGS="${CXXFLAGS:-} -fno-lifetime-dse"
		LINKFLAGS="${LDFLAGS:-}" ./configure --prefix=/usr \
			--mandir=/usr/share/man \
			--enable-default-catalog=/etc/sgml/catalog \
			--datadir="/usr/share/sgml/openjade-$VER" \
			--enable-html \
			--enable-http \
			--enable-mif
	]],
		{ SRC = src, VER = version }
	)
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	-- Upstream's install leaves out the manual page and the DSSSL files.
	autotools.install(src, { "install-man" })
	sh.run(
		[[
		find "$ROOT/usr/lib" -name '*.la' -delete
		d="$ROOT/usr/share/sgml/openjade-$VER"
		install -dm755 "$d"
		install -m644 "$SRC"/dsssl/builtins.dsl "$SRC"/dsssl/dsssl.dtd \
			"$SRC"/dsssl/style-sheet.dtd "$SRC"/dsssl/fot.dtd \
			"$SRC"/dsssl/catalog "$d"
		ln -s "openjade-$VER" "$ROOT/usr/share/sgml/openjade"
		ln -s openjade "$ROOT/usr/bin/jade"
		ln -s libogrove.so "$ROOT/usr/lib/libgrove.so"
		ln -s libospgrove.so "$ROOT/usr/lib/libspgrove.so"
		ln -s libostyle.so "$ROOT/usr/lib/libstyle.so"
		ln -s openjade.1 "$ROOT/usr/share/man/man1/jade.1"
	]],
		{ SRC = src, VER = version }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged openjade transforms a document with a DSSSL style sheet
	-- (its SGML backend, the DSSSL DTDs found through its own catalog). The
	-- installed path of builtins.dsl is compiled in, so a copy of the
	-- library reads it from the test's folder.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		export SGML_CATALOG_FILES="$ROOT/usr/share/sgml/openjade-$VER/catalog"
		w="$(mktemp -d "$PWD/openjade-test.XXXXXX")"
		cd "$w"
		cp "$ROOT/usr/share/sgml/openjade-$VER/builtins.dsl" .
		for lib in "$ROOT"/usr/lib/libostyle.so.*; do
			perl -0pe 's{/usr/share/sgml/openjade-\Q$ENV{VER}\E/(?=builtins\.dsl)}{("./" x int(length($&) / 2)) . ("/" x (length($&) % 2))}ge' "$lib" > "$(basename "$lib")"
		done
		export LD_LIBRARY_PATH="$w:$LD_LIBRARY_PATH"
		cat > doc.sgml <<'SGML'
<!DOCTYPE doc [
<!ELEMENT doc - - (#PCDATA)>
]>
<doc>Parlex</doc>
SGML
		cat > style.dsl <<'DSL'
<!DOCTYPE style-sheet PUBLIC "-//James Clark//DTD DSSSL Style Sheet//EN">
(declare-flow-object-class element
  "UNREGISTERED::James Clark//Flow Object Class::element")
(element doc (make element gi: "zoi" (process-children)))
DSL
		"$ROOT/usr/bin/openjade" -t sgml -d style.dsl doc.sgml > out.sgml
		cat out.sgml
		# It breaks lines inside tags: "<zoi", then ">".
		tr -d '\n' < out.sgml | grep -qF '<zoi>Parlex</zoi>'
		test "$(readlink "$ROOT/usr/bin/jade")" = openjade
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
