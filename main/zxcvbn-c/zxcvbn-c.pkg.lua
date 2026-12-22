local version = ZOI.VERSION or "2.7"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag, pinned by Fedora's sources file (sha512).
-- Upstream publishes no signature.
local sha512 =
	"b2a7a7f1409952f070b04e0882239559cd783a5a671c61459aba30ecc270dac765cfef23c76dd32ea4cfb4e9549fbf916faa568cdd3b4c283d5016991b59562a"

-- The C port of Dropbox's zxcvbn password strength estimator, which
-- LibreOffice uses for its password dialogs. Arch Linux has no package
-- (its LibreOffice bundles 2.6); built as Fedora builds it: upstream's
-- Makefile (the dictionary compiled into the library), the headers in
-- /usr/include/zxcvbn, dictgen and the word list, upstream's tests (make
-- test). LibreOffice builds against this one (--with-system-zxcvbn).
--
-- main: libzxcvbn.so.0, dictgen and the dictionary file
-- dev:  the headers and the .so link

metadata({
	name = "zxcvbn-c",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C/C++ implementation of the zxcvbn password strength estimator",
	website = "https://github.com/tsyrogit/zxcvbn-c",
	git = "https://github.com/tsyrogit/zxcvbn-c",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tony Evans",
		website = "https://github.com/tsyrogit/zxcvbn-c",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dictgen" },
		dev = {},
	},
	sub_provides = {
		main = { "libzxcvbn.so" },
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
			libs = { "libzxcvbn.so.0" },
			hints = { dnf = "zxcvbn-c", apt = "libzxcvbn0" },
		},
	},
	tags = { "c", "library", "security", "password" },
	sources = {
		{
			url = "https://github.com/tsyrogit/zxcvbn-c/archive/v" .. version .. "/zxcvbn-c-" .. version .. ".tar.gz",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/zxcvbn-c",
				},
			},
		},
	},
})

local src = "zxcvbn-c-" .. version
local dev_files = { "usr/include", "usr/lib/libzxcvbn.so" }

function build()
	once.run("built", function()
		sh.run(
			[[make -C "$SRC" -j"$(nproc)" CFLAGS="${CFLAGS:--O2}" CXXFLAGS="${CXXFLAGS:--O2}"]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Fedora's install steps (upstream's Makefile has no install target).
	sh.run(
		[[
		cd "$SRC"
		install -d "$ROOT/usr/lib" "$ROOT/usr/bin" "$ROOT/usr/include/zxcvbn" "$ROOT/usr/share/zxcvbn"
		install -p -m644 *.h "$ROOT/usr/include/zxcvbn/"
		cp -a libzxcvbn.so* "$ROOT/usr/lib/"
		install -p -m755 dictgen "$ROOT/usr/bin/"
		install -p -m644 zxcvbn.dict "$ROOT/usr/share/zxcvbn/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make test, as Fedora's %check), then a program
		-- rating a weak and a strong password with the staged library.
		main = [[
			make -C "$SRC" test
			cat > zxcvbn-test.c <<'C'
#include <stdio.h>
#include <zxcvbn.h>
int main(void)
{
	double weak = ZxcvbnMatch("password", NULL, NULL);
	double strong = ZxcvbnMatch("cB7#q!zT4m@Lw9", NULL, NULL);
	printf("%f %f\n", weak, strong);
	return weak < strong ? 0 : 1;
}
C
			gcc -I"$SRC" zxcvbn-test.c -o zxcvbn-test -L"$ROOT/usr/lib" -l:libzxcvbn.so.0 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./zxcvbn-test
			rm -f zxcvbn-test zxcvbn-test.c
			test -s "$ROOT/usr/share/zxcvbn/zxcvbn.dict"
		]],
		dev = [[
			test -f "$ROOT/usr/include/zxcvbn/zxcvbn.h"
			test -L "$ROOT/usr/lib/libzxcvbn.so"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
