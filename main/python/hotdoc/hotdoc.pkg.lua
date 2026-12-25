local version = ZOI.VERSION or "0.18.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API); Arch Linux builds the git tag and its
-- submodules, publishing only a b2sum of the checkout. The sdist is made
-- with `meson dist`, which carries the git submodules: hotdoc's cmark fork
-- (with the extensions its parser links), Prism and the bootstrap theme's
-- sources (not its compiled CSS, nor the npm packages it is built from).
local sha256 = "5c752cc34f88838038a20efda781ea30b1d6ee80ef0cabab8b1e666ed519f784"

-- As Arch Linux's hotdoc: the documentation micro-framework GStreamer and
-- orc write their API documentation with, a wheel built with meson-python,
-- with its C modules (the cmark parser, linked statically against the
-- bundled cmark fork as upstream does, the search index and the C comment
-- scanner) and its default theme. The theme's Sass is compiled with the
-- npm packages pinned by files/package-lock.json: upstream's theme has no
-- lockfile (open version ranges), so the lock was resolved once from its
-- package.json, every entry from the npm registry with its integrity hash.
-- Two changes to that package.json: the build-only karma/jasmine
-- devDependencies are dropped, and bootstrap-toc, which upstream takes
-- from the gh-pages branch of hotdoc's fork (not on npm), is files/
-- bootstrap-toc instead: its JavaScript and CSS sources (MIT) at the fork's
-- commit a628061e3f911d8ab5e5d201066542324a7e1ad4, put where the theme
-- looks for them. Upstream's Meson wraps (git master of cmark and the
-- theme) are removed: the submodules in the sdist are used, as Arch Linux
-- does, and Meson may not download. The C extension (C API documentation,
-- used by orc) needs libclang and llvm-config at run time: optional, as
-- Arch. test() runs upstream's unit tests from the staged tree, as Arch's
-- check().

metadata({
	name = "hotdoc",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The tastiest API documentation system",
	website = "https://hotdoc.github.io/",
	git = "https://github.com/hotdoc/hotdoc",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mathieu Duponchelle",
		website = "https://github.com/MathieuDuponchelle",
	},
	bins = { "hotdoc", "hotdoc_dep_printer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hotdoc" },
		hints = {
			dnf = "hotdoc",
			pacman = "hotdoc",
			apt = "hotdoc",
		},
	},
	tags = { "python", "documentation", "cli", "gstreamer" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/hotdoc/hotdoc-" .. version .. ".tar.gz",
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
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/nodejs",
					"zoi:@core/nodejs:npm",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/meson-python",
					-- upstream's tests (test()) import the runtime modules
					"zoi:@core/python/lxml",
					"zoi:@core/python/pyyaml",
					"zoi:@main/python/appdirs",
					"zoi:@main/python/dbus-deviation",
					"zoi:@main/python/feedgen",
					"zoi:@main/python/networkx",
					"zoi:@main/python/pkgconfig",
					"zoi:@main/python/schema",
					"zoi:@main/python/toposort",
					"zoi:@main/python/wheezy.template",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/json-glib",
			"zoi:@core/libxml2",
			"zoi:@core/python",
			"zoi:@core/python/lxml",
			"zoi:@core/python/pyyaml",
			"zoi:@main/python/appdirs",
			"zoi:@main/python/dbus-deviation",
			"zoi:@main/python/feedgen",
			"zoi:@main/python/networkx",
			"zoi:@main/python/pkgconfig",
			"zoi:@main/python/schema",
			"zoi:@main/python/toposort",
			"zoi:@main/python/wheezy.template",
		},
		optional = {
			"zoi:@core/llvm: llvm-config, for the C extension",
			"zoi:@core/llvm:clang: the C extension",
			"zoi:@core/llvm:clang-libs: libclang, for the C extension",
		},
	},
})

local src = "hotdoc-" .. version

function prepare()
	-- The submodules become the Meson subprojects (as Arch Linux's
	-- prepare()); the wraps, which would clone git master, go. Then the
	-- theme's npm packages, exactly as files/package-lock.json pins them
	-- (each with its integrity hash), without install scripts and without
	-- the optional @parcel/watcher (prebuilt native code Sass only uses for
	-- --watch), and bootstrap-toc from files/ under the names the theme's
	-- build copies (gulp-template fills in its version, as its build does).
	-- The build then runs offline (the theme's offline option).
	sh.run(
		[[
		cd "$SRC"
		test -d hotdoc/extensions/syntax_highlighting/prism/components
		rm -f subprojects/cmark.wrap subprojects/hotdoc_bootstrap_theme.wrap
		[ -d subprojects/cmark ] || cp -a cmark subprojects/cmark
		[ -d subprojects/hotdoc_bootstrap_theme ] ||
			cp -a hotdoc/hotdoc_bootstrap_theme subprojects/hotdoc_bootstrap_theme
		test -f subprojects/cmark/CMakeLists.txt
		test -f subprojects/hotdoc_bootstrap_theme/meson.build
		cd subprojects/hotdoc_bootstrap_theme
		cp "$PKGLUADIR/files/package.json" "$PKGLUADIR/files/package-lock.json" .
		npm ci --ignore-scripts --omit=optional --omit=dev --no-audit --no-fund \
			--cache "$CACHE"
		toc=node_modules/bootstrap-toc
		mkdir -p "$toc/dist"
		for f in js css; do
			sed 's/<%= version %>/0.4.1/' "$PKGLUADIR/files/bootstrap-toc/bootstrap-toc.$f" \
				> "$toc/dist/bootstrap-toc.min.$f"
		done
		cp "$PKGLUADIR/files/bootstrap-toc/LICENSE.md" "$toc/"
		test -x node_modules/.bin/sass
	]],
		{ SRC = src, CACHE = BUILD_DIR .. "/npm-cache" }
	)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		python -m build --wheel --no-isolation \
			-Csetup-args=--wrap-mode=nodownload \
			-Csetup-args=-Dhotdoc_bootstrap_theme:offline=true
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit tests from the staged tree (as Arch Linux's check()),
	-- the theme's compiled CSS, and a small project built with it.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		# From there: a test compares paths made relative to the working
		# directory without normalizing them.
		(cd "$site" && python3 -m unittest discover "$site")
		theme="$site/hotdoc/hotdoc_bootstrap_theme/dist"
		test -s "$theme/css/light-frontend.css"
		test -s "$theme/js/bootstrap-toc.min.js"
		test -s "$theme/fonts/glyphicons-halflings-regular.woff2"
		"$ROOT/usr/bin/hotdoc" --version | grep -qx "$VER"
		t="$(mktemp -d)"
		printf '# Probe\n\nHello from hotdoc.\n' > "$t/index.md"
		printf 'index.md\n' > "$t/sitemap.txt"
		(cd "$t" && "$ROOT/usr/bin/hotdoc" run --project-name probe \
			--project-version 1.0 --index index.md --sitemap sitemap.txt \
			--output out)
		grep -rq 'Hello from hotdoc' "$t/out/html"
		rm -r "$t"
	]=],
		{ VER = version }
	)
	return true
end
