local version = ZOI.VERSION or "2.15.4"
local sha512 = "e162ed16ad6fb6c6ef1c40c6bed66a5f76db177fc24410cc261c9ddc6b19e9b003315db67f67cbcadaf08e546f0672de87bf6f297014af50fe544a781647f584"
-- GNOME publishes release tarballs with SHA-256 checksums but no
-- signatures; the hash below was checked against it.

metadata({
	name = "libxml2",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "XML C parser and toolkit",
	website = "https://gitlab.gnome.org/GNOME/libxml2",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/libxml2",
	},
	bins = { "xmllint", "xmlcatalog" },
	sub_bins = { python = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libxml2.so.16" },
			hints = { dnf = "libxml2", pacman = "libxml2" },
		},
	},
	-- The Python bindings are their own sub-package, so libxml2 does not
	-- need Python (Arch Linux ships them in libxml2 itself).
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	tags = { "c", "library", "cli", "xml", "parser" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					-- As Arch Linux: the Python bindings are generated from
					-- doxygen's XML output; docbook-xsl makes the man pages.
					"zoi:@core/docbook-xsl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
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
					"zoi:@core/icu",
					"zoi:@core/zlib",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2:main",
					"zoi:@core/python",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libxml2-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.gnome.org/sources/libxml2/2.15"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libxml2-$VER.tar.xz"
		echo "$SHA512  libxml2-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "libxml2-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		cd "libxml2-$VER"
		meson setup _build \
			--prefix=/usr \
			--buildtype=plain \
			-Ddefault_library=shared \
			-Dicu=enabled \
			-Dhistory=disabled \
			-Dreadline=disabled \
			-Dpython=enabled \
			-Dlegacy=enabled \
			-Dzlib=enabled
		meson compile -C _build
	]],
		opts
	)
end

function package(args)
	cmd(
		[[
		cd "libxml2-$VER"
		meson install -C _build --destdir "$ROOT"
		if [ "$SUB" = python ]; then
			find "$ROOT" -mindepth 1 -maxdepth 1 ! -name usr -exec rm -rf {} +
			find "$ROOT/usr" -mindepth 1 -maxdepth 1 ! -name lib -exec rm -rf {} +
			find "$ROOT/usr/lib" -mindepth 1 -maxdepth 1 ! -name "python3*" -exec rm -rf {} +
		else
			rm -rf "$ROOT"/usr/lib/python3*
		fi
	]],
		{ check = true, env = { VER = version, SUB = args.sub or "" } }
	)
	zlicense("libxml2-" .. version .. "/Copyright")
end

function test(args)
	if args.sub == "python" then
		cmd(
			[[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			ls "$site"/libxml2.py "$site"/libxml2mod*.so
		]],
			{ check = true }
		)
		return true
	end
	cmd(
		[[
		test -x "$ROOT/usr/bin/xmllint"
		if ls -d "$ROOT"/usr/lib/python3* >/dev/null 2>&1; then
			echo "Python bindings left in the main package" >&2
			exit 1
		fi
	]],
		{ check = true }
	)
	return true
end
