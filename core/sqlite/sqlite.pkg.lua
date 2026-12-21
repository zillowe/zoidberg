local version = ZOI.VERSION or "3.55.0"
local sha512 = "baa5202363cce1f38c90f9671487191c173e95e3dd0bcf2dacb5238cf1bc031d1846d9ad6a80f368dddbd06bf61ee7f409e284cd63fdc368d402a27145f50bf9"
-- SQLite does not sign releases. Hashed from a download whose SHA3-256
-- matches the one sqlite.org/download.html lists for it
-- (1f452f4ec87773effe57e6cb21a437383b90837d4ad68873de3cecca3c193f0f);
-- Gentoo, Alpine and Arch were still on 3.54.1.
-- sqlite.org groups source archives by release year
local release_year = "2026"

local function src_version(v)
	local major, minor, patch = string.match(v, "^(%d+)%.(%d+)%.(%d+)")
	return string.format("%d%02d%02d00", tonumber(major), tonumber(minor), tonumber(patch))
end
local srcver = src_version(version)

metadata({
	name = "sqlite",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A C library that implements an SQL database engine",
	website = "https://www.sqlite.org/",
	license = "blessing",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SQLite developers",
		website = "https://www.sqlite.org/",
	},
	bins = {
		"dbhash",
		"dbtotxt",
		"index_usage",
		"showdb",
		"showjournal",
		"showshm",
		"showstat4",
		"showwal",
		"sqldiff",
		"sqlite3",
		"sqlite3_expert",
		"sqlite3_rsync",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		tcl = { "sqltclsh" },
		analyzer = { "sqlite3_analyzer" },
		lemon = { "lemon" },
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
			libs = { "libsqlite3.so.0" },
			hints = { dnf = "sqlite-libs", pacman = "sqlite" },
		},
		tcl = {
			commands = { "sqltclsh" },
		},
		analyzer = {
			commands = { "sqlite3_analyzer" },
			hints = { dnf = "sqlite-analyzer" },
		},
		lemon = {
			commands = { "lemon" },
			hints = { dnf = "lemon" },
		},
	},
	provides = { "sqlite3" },
	-- tcl: the Tcl extension (TEA) and sqltclsh, Arch's sqlite-tcl.
	-- analyzer: sqlite3_analyzer, Arch's sqlite-analyzer.
	-- lemon: the lemon parser generator, Arch's lemon.
	sub_packages = { "main", "tcl", "analyzer", "lemon" },
	main_subs = { "main" },
	tags = { "c", "library", "cli", "database", "sql" },
	sources = {
		{
			url = {
				"https://www.sqlite.org/" .. release_year .. "/sqlite-src-" .. srcver .. ".zip",
				"https://www2.sqlite.org/" .. release_year .. "/sqlite-src-" .. srcver .. ".zip",
				"https://www3.sqlite.org/" .. release_year .. "/sqlite-src-" .. srcver .. ".zip",
			},
			sha512 = sha512,
			extract = false,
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
					"zoi:@core/patch",
					"zoi:@core/readline",
					"zoi:@core/tcl",
					"zoi:@core/unzip",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
			tcl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/sqlite",
					"zoi:@core/tcl",
					"zoi:@core/zlib",
				},
			},
			analyzer = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/sqlite",
					"zoi:@core/tcl",
				},
			},
			lemon = {
				required = {
					"zoi:@core/glibc",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRCVER = srcver, YEAR = release_year } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, unpack and patch only once.
	if UTILS.FS.exists(BUILD_DIR .. "/sqlite-src-" .. srcver .. "/.zoi-prepared") then
		return
	end
	cmd(
		[[
		unzip -q "sqlite-src-$SRCVER.zip"
		cd "sqlite-src-$SRCVER"
		# Support a system-wide template (/usr/share/lemon/lempar.c) in lemon.
		patch -Np1 -i "$PKGLUADIR/patches/sqlite-lemon-system-template.patch"
		touch .zoi-prepared
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything, the later ones have nothing to do.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	cmd(
		[[
		export CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed 's/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2/')"
		export CXXFLAGS="$(printf '%s' "${CXXFLAGS:-}" | sed 's/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2/')"
		export CPPFLAGS="${CPPFLAGS:-} \
			-DSQLITE_ENABLE_COLUMN_METADATA=1 \
			-DSQLITE_ENABLE_UNLOCK_NOTIFY \
			-DSQLITE_ENABLE_DBSTAT_VTAB=1 \
			-DSQLITE_ENABLE_FTS3_PARENTHESIS \
			-DSQLITE_SECURE_DELETE \
			-DSQLITE_ENABLE_STMTVTAB \
			-DSQLITE_ENABLE_STAT4 \
			-DSQLITE_MAX_VARIABLE_NUMBER=250000 \
			-DSQLITE_MAX_EXPR_DEPTH=10000 \
			-DSQLITE_ENABLE_MATH_FUNCTIONS"

		cd "sqlite-src-$SRCVER"
		./configure --prefix=/usr \
			--disable-static \
			--enable-session \
			--enable-fts3 \
			--fts4 \
			--fts5 \
			--rtree \
			--soname=legacy

		sed -i 's/$(B.cc) -o \$@ $(TOP)\/tool\/lemon.c/$(B.cc) $(LDFLAGS) -o $@ $(TOP)\/tool\/lemon.c/' main.mk
		sed -i -e 's/$(LDFLAGS.libsqlite3)/ -Wl,-O1,--as-needed \0/g' main.mk
		make -j"$(nproc)"
		make -j"$(nproc)" dbhash dbtotxt index_usage showdb showjournal showshm \
			showstat4 showwal sqldiff sqlite3_analyzer sqlite3_expert sqlite3_rsync sqltclsh
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Install once into a scratch tree, then split it between sub-packages.
	cmd(
		[[
		DEST="$(pwd)/sqlite-dest"
		if [ ! -d "$DEST" ]; then
			make -C "sqlite-src-$SRCVER" DESTDIR="$DEST" install
		fi
	]],
		opts
	)

	if sub == "tcl" then
		-- The extension directory (holding pkgIndex.tcl) is wherever the
		-- build host's Tcl wants packages, e.g. /usr/lib/tcl9.0/sqlite3.x.
		cmd(
			[[
			DEST="$(pwd)/sqlite-dest"
			ext="$(find "$DEST/usr/lib" -name pkgIndex.tcl -path '*sqlite*' -printf '%h\n')"
			[ -n "$ext" ] || { echo "sqlite Tcl extension was not built" >&2; exit 1; }
			rel="${ext#"$DEST"/}"
			mkdir -p "$ROOT/$(dirname "$rel")" "$ROOT/usr/bin"
			cp -a "$ext" "$ROOT/$rel"
			install -m755 "sqlite-src-$SRCVER/sqltclsh" "$ROOT/usr/bin/"
		]],
			opts
		)
	elseif sub == "analyzer" then
		cmd(
			[[
			install -Dm755 "sqlite-src-$SRCVER/sqlite3_analyzer" "$ROOT/usr/bin/sqlite3_analyzer"
		]],
			opts
		)
	elseif sub == "lemon" then
		-- Arch also ships lemon.html from the sqlite-doc archive, which this
		-- recipe does not download.
		cmd(
			[[
			cd "sqlite-src-$SRCVER"
			install -Dm755 lemon "$ROOT/usr/bin/lemon"
			install -Dm644 lempar.c "$ROOT/usr/share/lemon/lempar.c"
		]],
			opts
		)
	else
		cmd(
			[[
			DEST="$(pwd)/sqlite-dest"
			mkdir -p "$ROOT"
			cp -a "$DEST/." "$ROOT/"
			# The Tcl extension is the tcl sub-package
			find "$ROOT/usr/lib" -name pkgIndex.tcl -path '*sqlite*' -printf '%h\n' | while read -r ext; do
				rm -rf "$ext"
			done
			find "$ROOT/usr/lib" -mindepth 1 -type d -empty -delete
			cd "sqlite-src-$SRCVER"
			install -m755 dbhash dbtotxt index_usage showdb showjournal showshm \
				showstat4 showwal sqldiff sqlite3_expert sqlite3_rsync "$ROOT/usr/bin/"
			install -dm755 "$ROOT/usr/share/man/man1"
			install -m644 sqlite3.1 "$ROOT/usr/share/man/man1/"
		]],
			opts
		)
	end
	-- SQLite is public domain; the text is sqlite.org's copyright page
	-- (as Arch's license.txt).
	zlicense("${pkgluadir}/files/license.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "lemon" then
		cmd([[test -x "$ROOT/usr/bin/lemon" && test -f "$ROOT/usr/share/lemon/lempar.c"]], opts)
	elseif sub == "analyzer" then
		-- sqlite3_analyzer reports on a database made by the build tree's
		-- sqlite3.
		cmd([[
			test -x "$ROOT/usr/bin/sqlite3_analyzer"
			db="$(mktemp "$PWD/sqlite-analyze.XXXXXX")"
			rm -f "$db"
			echo "create table t(x); insert into t values (1), (2);" | "sqlite-src-$SRCVER/sqlite3" "$db"
			"$ROOT/usr/bin/sqlite3_analyzer" "$db" | grep -q 'Page size in bytes'
			rm -f "$db"
		]], opts)
	elseif sub == "tcl" then
		cmd([[
			test -x "$ROOT/usr/bin/sqltclsh"
			find "$ROOT/usr/lib" -name pkgIndex.tcl -path '*sqlite*' | grep -q .
		]], opts)
	else
		-- The staged sqlite3 and library: full-text search (FTS5), JSON,
		-- R-tree and math functions, a write-ahead-log database, and the
		-- compile options Arch Linux builds with.
		cmd([=[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			Q="$ROOT/usr/bin/sqlite3"
			test "$(echo "select 6 * 7;" | "$Q")" = 42
			w="$(mktemp -d "$PWD/sqlite-test.XXXXXX")"
			"$Q" "$w/t.db" <<'SQL' > "$w/out"
pragma journal_mode = wal;
create virtual table docs using fts5(body);
insert into docs values ('zoi installs packages'), ('berg is a ship');
select count(*) from docs where docs match 'packages';
select json_extract('{"zoi": {"version": "1.36"}}', '$.zoi.version');
create virtual table boxes using rtree(id, x0, x1);
insert into boxes values (1, 0, 10), (2, 20, 30);
select id from boxes where x0 <= 5 and x1 >= 5;
select cast(sqrt(1764) as integer);
SQL
			test "$(cat "$w/out")" = "$(printf 'wal\n1\n1.36\n1\n42')"
			echo "select group_concat(compile_options, ' ') from pragma_compile_options;" | "$Q" "$w/t.db" > "$w/opts"
			for o in ENABLE_COLUMN_METADATA ENABLE_FTS5 ENABLE_RTREE ENABLE_STAT4 SECURE_DELETE ENABLE_MATH_FUNCTIONS; do
				grep -qw "$o" "$w/opts" || { echo "missing $o" >&2; exit 1; }
			done
			rm -rf "$w"
		]=], opts)
	end
	return true
end
