local version = ZOI.VERSION or "12.4.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it;
-- the hash matches Alpine Linux's APKBUILD (sha512). The signature is not
-- checked: the signing key Arch Linux lists (Jay Berkenbilt,
-- C2C96B10011FE009E6D1DF828A75D10998012C7E) is bound with SHA-1
-- self-signatures, which Zoi's policy rejects.
local sha512 =
	"1e647857effb990ca0ead41930bbe56ee50cbe21796df2a1cbbe428dbe853b9b74e610c8d1dcb43d89012cb1c8e30ce12cb3819ee03bc3376abd1062a1e2102c"

-- Content-preserving PDF transformations (libcupsfilters and cups-filters
-- use libqpdf for their PDF filters), as Arch Linux builds it: GnuTLS for
-- encryption (and OpenSSL, which qpdf also finds), libjpeg-turbo, zlib, the
-- QTC coverage markers, no static library, with the bash and zsh
-- completions, and the HTML manual (Sphinx with the Read the Docs theme).
-- Split into:
--   main: libqpdf.so.30 and the qpdf, fix-qdf and zlib-flate tools
--   dev:  the headers, .so link, pkg-config file and CMake package files
--   docs: the single-page HTML manual (Arch Linux's qpdf-docs)
-- Difference from Arch Linux: no PDF manual (it needs TeX Live) and no
-- installed examples.

metadata({
	name = "qpdf",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Content-preserving PDF transformation system",
	website = "https://qpdf.sourceforge.io/",
	git = "https://github.com/qpdf/qpdf",
	license = "Apache-2.0 OR Artistic-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jay Berkenbilt and the qpdf contributors",
		website = "https://qpdf.sourceforge.io/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "qpdf", "fix-qdf", "zlib-flate" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libqpdf.so" },
		dev = {},
		docs = {},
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
			libs = { "libqpdf.so.30" },
			commands = { "qpdf" },
			hints = { dnf = "qpdf", pacman = "qpdf", apt = "qpdf" },
		},
	},
	tags = { "c++", "cli", "library", "pdf" },
	sources = {
		{
			url = "https://github.com/qpdf/qpdf/releases/download/v" .. version .. "/qpdf-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					-- upstream's test driver (qtest)
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					-- the HTML manual
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/qpdf",
				},
			},
			docs = {},
		},
	},
})

local src = "qpdf-" .. version
local dev_files = { "usr/include", "usr/lib/libqpdf.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function prepare()
	once.run("prepared", function()
		-- The completion test waits for bash's "$ " prompt, which is "# "
		-- for root, as whom the build runs.
		sh.run(
			[[
			sed -i 's/prompt = "\$ ";/prompt = geteuid() == 0 ? "# " : "$ ";/' "$SRC/qpdf/test_completion.cc"
			grep -q 'geteuid() == 0' "$SRC/qpdf/test_completion.cc"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_STATIC_LIBS=OFF",
			"-DREQUIRE_CRYPTO_GNUTLS=ON",
			"-DREQUIRE_CRYPTO_OPENSSL=OFF",
			"-DENABLE_QTC=ON",
			"-DBUILD_DOC=ON",
			"-DBUILD_DOC_HTML=ON",
			"-DBUILD_DOC_PDF=OFF",
			"-DINSTALL_EXAMPLES=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run(
		[[
		install -Dm644 "$SRC/completions/bash/qpdf" "$ROOT/usr/share/bash-completion/completions/qpdf"
		install -Dm644 "$SRC/completions/zsh/_qpdf" "$ROOT/usr/share/zsh/site-functions/_qpdf"
		rm -rf "$ROOT/usr/share/doc"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		-- As Arch Linux's qpdf-docs: the single-page manual.
		sh.run([[
			install -dm755 "$ROOT/usr/share/doc/qpdf/singlehtml"
			cp -a build/manual/singlehtml/. "$ROOT/usr/share/doc/qpdf/singlehtml/"
			rm -rf "$ROOT/usr/share/doc/qpdf/singlehtml/.doctrees"
		]])
		files.keep({ "usr/share/doc/qpdf" })
	end

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/Artistic-2.0")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged tool.
		main = [[
			ctest --test-dir build --output-on-failure
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/qpdf" --version | grep -F "$VER"
			"$ROOT/usr/bin/qpdf" --show-crypto | grep -q 'gnutls'
			ls "$ROOT"/usr/lib/libqpdf.so.* >/dev/null
			ls "$ROOT"/usr/share/man/man1/qpdf.1* >/dev/null
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libqpdf]],
		docs = [[grep -q 'qpdf' "$ROOT/usr/share/doc/qpdf/singlehtml/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
