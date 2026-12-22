local version = ZOI.VERSION or "1.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"fa657faf5685dae7121a9b0293d3308a3910a72b90943a7a493b88cf88e95f29c5758e1573320169fe9beac6f101ef76f4165a279a7f3294155d7a773e2fa09f"
-- Release signing key (Bruno Haible), from the GNU keyring.
local signing_key = "E0FFBD975397F77A32AB76ECB6301D9E1BBEAC08"

-- As Arch Linux builds it, with the system libunistring, --as-needed
-- linking and upstream's test suite. Not built: C# support (Arch's
-- --enable-csharp needs Mono) and the Emacs PO mode (Arch's emacs
-- makedepend). Rocky Linux ships 0.22, with patches for it.

metadata({
	name = "gettext",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "GNU internationalization and localization system",
	website = "https://www.gnu.org/software/gettext/",
	license = "GPL-3.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"autopoint",
		"envsubst",
		"gettext",
		"gettext.sh",
		"gettextize",
		"msgattrib",
		"msgcat",
		"msgcmp",
		"msgcomm",
		"msgconv",
		"msgen",
		"msgexec",
		"msgfilter",
		"msgfmt",
		"msggrep",
		"msginit",
		"msgmerge",
		"msgunfmt",
		"msguniq",
		"ngettext",
		"recode-sr-latin",
		"xgettext",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libasprintf.so.0", "libgettextpo.so.0", "libtextstyle.so.0" },
		hints = { dnf = "gettext-libs libtextstyle", pacman = "gettext" },
	},
	tags = { "c", "library", "cli", "i18n" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gettext/gettext-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/gettext/gettext-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/gettext/gettext-" .. version .. ".tar.xz",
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
					"zoi:@core/acl:dev",
					"zoi:@core/attr:dev",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/libunistring",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/attr:libs",
			"zoi:@core/bash",
			"zoi:@core/curl",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/gnulib-l10n",
			"zoi:@core/json-c",
			"zoi:@core/libunistring",
			"zoi:@core/libxml2",
			"zoi:@core/ncurses",
		},
	},
})

local src = "gettext-" .. version

function build()
	-- Keeps make from regenerating the build system (the tarball's
	-- timestamps can make it look out of date after unpacking).
	sh.run([[cd "$SRC" && touch -c aclocal.m4 configure Makefile.in]], { SRC = src })
	autotools.configure(src, {
		"--libexecdir=/usr/lib",
		"--enable-nls",
		"--enable-silent-rules",
		"--with-xz",
		"--without-included-gettext",
		"--without-included-libunistring",
	})
	for _, dir in ipairs({ "gettext-tools", "gettext-runtime", "gettext-runtime/libasprintf" }) do
		autotools.as_needed(src .. "/" .. dir)
	end
	-- Quiet (V=0): the full command lines run past the 4 MiB CI job log,
	-- hiding any error.
	autotools.make(src, { "V=0" })
end

function package()
	autotools.install(src)
	sh.run(
		[[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
		# Licenses of the tree-sitter parsers built into xgettext, gathered
		# under distinct names.
		rm -rf licenses-tree-sitter
		mkdir licenses-tree-sitter
		for d in "$SRC"/gettext-tools/tree-sitter-*/; do
			name="$(basename "$d")"
			install -m644 "$d/LICENSE" "licenses-tree-sitter/LICENSE.$name"
		done
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/gettext-runtime/intl/COPYING.LIB")
	zlicense("licenses-tree-sitter")
end

function test()
	-- Upstream's test suite, as Arch Linux and Rocky Linux run it; then
	-- the staged tools end to end: xgettext extracts a message from C,
	-- msgfmt compiles a translation and msgunfmt reads it back, ngettext
	-- picks plural forms, envsubst substitutes.
	sh.run(
		[[
		# gettext's own tests: gnulib's (gnulib-tests/), of its portability
		# layer, hang on CI runners.
		run_tests() {
			for d in $(find "$SRC" -type d \( -name tests -o -name system-tests \)); do
				if [ -f "$d/Makefile" ]; then
					echo "== $d"
					timeout 45m make -C "$d" -j"$(nproc)" check V=0 || return 1
				fi
			done
		}
		run_tests > check.log 2>&1 || {
			tail -n 30 check.log | LC_ALL=C tr -cd '\11\12\40-\176'
			grep -aE '^(FAIL|ERROR|make.*Error)|error:' check.log | head -n 60 | LC_ALL=C tr -cd '\11\12\40-\176'
			find "$SRC" -name test-suite.log -exec grep -l '^FAIL' {} + | xargs -r tail -n 100 | LC_ALL=C tr -cd '\11\12\40-\176'
			exit 1
		}
	]],
		{ SRC = src }
	)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib" PATH="$ROOT/usr/bin:$PATH"
		w="$(mktemp -d "$PWD/gettext-test.XXXXXX")"
		cd "$w"
		printf '#include <libintl.h>\nconst char *s(void) { return gettext("Hello"); }\n' > t.c
		xgettext -k_ -kgettext -o t.pot t.c
		grep -qx 'msgid "Hello"' t.pot
		cat > de.po <<'PO'
msgid ""
msgstr ""
"Content-Type: text/plain; charset=UTF-8\n"
"Plural-Forms: nplurals=2; plural=(n != 1);\n"

msgid "Hello"
msgstr "Hallo"

msgid "file"
msgid_plural "files"
msgstr[0] "Datei"
msgstr[1] "Dateien"
PO
		mkdir -p loc/de/LC_MESSAGES
		msgfmt --check-format -o loc/de/LC_MESSAGES/t.mo de.po
		msgunfmt loc/de/LC_MESSAGES/t.mo > back.po
		grep -qx 'msgstr "Hallo"' back.po
		grep -qx 'msgstr\[1\] "Dateien"' back.po
		# Untranslated lookups (the build root has no German locale for a
		# translated one): the plural form follows n.
		test "$(ngettext -d t file files 3)" = files
		test "$(ngettext -d t file files 1)" = file
		test "$(echo 'hi $NAME' | NAME=Zoi envsubst)" = 'hi Zoi'
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
