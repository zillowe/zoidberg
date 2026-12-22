local version = ZOI.VERSION or "0.2.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's APKBUILD and Fedora's sources file (sha512); the
-- release is also checked against its signature, made with the key Arch
-- Linux lists.
local sha512 =
	"3a4045c1e94e7de23b437393389397dd2448363458023b5aa8e43fa0553a160216f038e157374cefc1d09fa74711ad4899aac1fc353c482bd5fe970d9a97461f"
-- Albert Astals Cid (listed by Arch Linux).
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7",
}

-- Small library for rendering PostScript documents with Ghostscript's
-- libgs, as Arch Linux builds it (shared only). Document viewers (Papers,
-- Okular) use it.
-- Split into main (libspectre) and dev (headers, .so link and pkg-config
-- file).

metadata({
	name = "libspectre",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Small library for rendering PostScript documents",
	website = "https://www.freedesktop.org/wiki/Software/libspectre",
	git = "https://gitlab.freedesktop.org/libspectre/libspectre",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Albert Astals Cid, Carlos Garcia Campos and the libspectre contributors",
		website = "https://www.freedesktop.org/wiki/Software/libspectre",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libspectre.so" },
		dev = {},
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
			libs = { "libspectre.so.1" },
			hints = { dnf = "libspectre", pacman = "libspectre", apt = "libspectre1" },
		},
	},
	tags = { "c", "library", "postscript", "document" },
	sources = {
		{
			url = "https://libspectre.freedesktop.org/releases/libspectre-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/pkgconf",
					"zoi:@main/ghostscript:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/ghostscript",
				},
			},
			dev = {
				required = {
					"zoi:@main/libspectre",
				},
			},
		},
	},
})

local src = "libspectre-" .. version
local dev_files = { "usr/include", "usr/lib/libspectre.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No test suite: a small program loads a one-page PostScript
		-- document with the just-built library and renders it through
		-- libgs (the installed Ghostscript).
		main = [[
			test -e "$ROOT/usr/lib/libspectre.so.1"
			readelf -d "$ROOT/usr/lib/libspectre.so.1" | grep -q 'libgs'
			printf '%%!PS-Adobe-3.0\n%%%%Pages: 1\n%%%%BoundingBox: 0 0 100 100\n%%%%EndComments\n%%%%Page: 1 1\n0 0 1 setrgbcolor 10 10 80 80 rectfill showpage\n%%%%EOF\n' > spectre-test.ps
			cat > spectre-test.c <<'EOF'
#include <libspectre/spectre.h>
#include <stdlib.h>
int main(int argc, char **argv) {
	SpectreDocument *doc = spectre_document_new();
	spectre_document_load(doc, argv[1]);
	if (spectre_document_status(doc) != SPECTRE_STATUS_SUCCESS) return 1;
	if (spectre_document_get_n_pages(doc) != 1) return 2;
	unsigned char *data = NULL;
	int stride = 0;
	spectre_document_render(doc, &data, &stride);
	if (spectre_document_status(doc) != SPECTRE_STATUS_SUCCESS || data == NULL) return 3;
	free(data);
	spectre_document_free(doc);
	return 0;
}
EOF
			cc -o spectre-test spectre-test.c -I"$SRC" -L"$SRC/libspectre/.libs" -lspectre
			LD_LIBRARY_PATH="$PWD/$SRC/libspectre/.libs" ./spectre-test spectre-test.ps
		]],
		dev = [[
			test -f "$ROOT/usr/include/libspectre/spectre.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libspectre)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
