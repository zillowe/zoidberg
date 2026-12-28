local version = ZOI.VERSION or "0.3.50"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.3.50 tag; the hash matches Fedora's sources
-- file (SHA512). Upstream signs nothing.
local sha512 =
	"cc627fefd87336a7507444ffa201d1ef0b325fdc79659e6dc0f616671d82226977d567decda414b4a1b17986a9755e400c135d9637069dc96a067240a69484fa"
-- Kaldi, from Alpha Cephei's fork (the vosk branch) that Vosk is built
-- on: GitHub's archive of the commit Fedora's vosk-api pins, with the hash
-- of Fedora's sources file (SHA512). Kaldi has no releases.
local kaldi_commit = "93ef0019b847272a239fbb485ef97f29feb1d587"
local kaldi_sha512 =
	"8ee5c146befcf9ba7f9e0bc5daf373cb9470a783d6fa9f8aa3d0f49b37a3d6e5ca5817bed0ae2b0e00db32002568fd601f2597cc7ae19e8e6cdc963c8ac9dde3"

-- Vosk, Alpha Cephei's offline speech recognition toolkit: the C library
-- (libvosk) and its Python module, as Arch Linux's vosk-api pkgbase splits
-- them. Kaldi, the speech recognition engine underneath, has no install
-- rules and no other users: as in Arch Linux and Fedora it is built inside
-- this package (its online2, lm and rnnlm libraries, linked statically into
-- libvosk) and not installed. Built as Fedora builds it, against the
-- system's OpenFst (@main/openfst) and OpenBLAS (@main/openblas, whose
-- LAPACK replaces the f2c'd CLAPACK and the old OpenBLAS Arch Linux
-- bundles), with Fedora's five patches (patches/, unchanged). Kaldi's
-- -O1 is raised to -O3, as Arch Linux does. The Java bindings (Gradle) are
-- left off, as Fedora. Speech models are not packaged: programs download
-- the ones they need (alphacephei.com/vosk/models) at run time.
-- Upstream's tests (Arch Linux's check()) need a model; test() checks the
-- library and the module without one.
--   main:   libvosk.so and vosk_api.h
--   python: the vosk Python module and vosk-transcriber, on the system's
--           libvosk (Arch Linux's python-vosk)

metadata({
	name = "vosk-api",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Offline speech recognition toolkit",
	website = "https://alphacephei.com/vosk/",
	git = "https://github.com/alphacep/vosk-api",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alpha Cephei Inc and the Kaldi authors",
		website = "https://alphacephei.com/vosk/",
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		python = { "vosk-transcriber" },
	},
	sub_provides = {
		-- It has no soname, so Zoi before 1.42.0 does not record it.
		main = { "libvosk.so", "so:libvosk.so" },
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Kaldi
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "vosk-api-devel", pacman = "vosk-api" },
		},
		python = {
			hints = { pacman = "python-vosk" },
		},
	},
	tags = { "speech", "speech-recognition", "library", "python", "kaldi" },
	sources = {
		{
			url = "https://github.com/alphacep/vosk-api/archive/v" .. version .. "/vosk-api-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/alphacep/kaldi/archive/" .. kaldi_commit .. ".tar.gz",
			name = "kaldi-" .. kaldi_commit .. ".tar.gz",
			sha512 = kaldi_sha512,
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/requests",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/openblas",
					"zoi:@main/openfst:dev",
					"zoi:@main/python/srt",
					"zoi:@main/python/tqdm",
					"zoi:@main/python/websockets",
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
					"zoi:@main/openblas",
					"zoi:@main/openfst",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/cffi",
					"zoi:@core/python/requests",
					"zoi:@main/python/srt",
					"zoi:@main/python/tqdm",
					"zoi:@main/python/websockets",
					"zoi:@main/vosk-api",
				},
			},
		},
	},
})

local src = "vosk-api-" .. version
local patches = {
	"0001-kaldi-fst.patch",
	"0002-kaldi-lapack.patch",
	"0003-kaldi-openblas.patch",
	"0004-vosk-lapack.patch",
	"0005-vosk-lib_fst.patch",
}

function prepare()
	once.run("prepared", function()
		-- Kaldi inside Vosk's tree, where Fedora's patches expect it.
		sh.run([[mv "kaldi-$COMMIT" "$SRC/kaldi"]], { SRC = src, COMMIT = kaldi_commit })
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		-- Keep libvosk's symbols for the debug sub-package.
		sh.run([[sed -i 's/--shared -s /--shared /' "$SRC/src/Makefile"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- Kaldi looks for OpenBLAS and OpenFst in tools/, as Fedora links
		-- them there; OpenBLAS's single library carries LAPACK too.
		sh.run(
			[=[
			cd "$SRC/kaldi/tools"
			mkdir -p OpenBLAS/install/lib openfst/include openfst/lib
			ln -s /usr/include/openblas OpenBLAS/install/include
			ln -s /usr/lib/libopenblas.so OpenBLAS/install/lib/libopenblas.so
			ln -s /usr/include/fst openfst/include/fst
			for lib in /usr/lib/libfst*.so; do
				ln -s "$lib" openfst/lib/
			done
			cd ../src
			./configure --mathlib=OPENBLAS_NO_F2C --shared --use-cuda=no
			sed -i 's|^OPENBLASLIBS = .*|OPENBLASLIBS = -L/usr/lib -lopenblas|' kaldi.mk
			sed -i 's/[[:space:]]-O1[[:space:]]/ -O3 /g' kaldi.mk
			make -j"$(nproc)" online2 lm rnnlm
		]=],
			{ SRC = src }
		)
		-- libvosk, with Kaldi's static libraries, OpenFst and OpenBLAS.
		sh.run(
			[[
			make -C "$SRC/src" -j"$(nproc)" KALDI_ROOT=../kaldi \
				HAVE_OPENBLAS_CLAPACK=0 HAVE_OPENBLAS_NO_F2C=0 \
				EXTRA_CFLAGS="${CXXFLAGS:-} -I../kaldi/tools/OpenBLAS/install/include" \
				EXTRA_LDFLAGS="${LDFLAGS:-} -lopenblas"
		]],
			{ SRC = src }
		)
		-- The Python module's cffi bindings, from vosk_api.h, and its wheel.
		sh.run([[cd "$SRC/python" && python ./vosk_builder.py]], { SRC = src })
		python.build(src .. "/python")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run(
			[[
			install -Dm644 "$SRC/src/vosk_api.h" -t "$ROOT/usr/include"
			install -Dm755 "$SRC/src/libvosk.so" -t "$ROOT/usr/lib"
		]],
			{ SRC = src }
		)
		zlicense(src .. "/kaldi/COPYING")
	else
		-- As Arch Linux: the module loads the system's libvosk.
		python.install(src .. "/python")
		sh.run([[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			rm "$site/vosk/libvosk.so"
			ln -s ../../../libvosk.so "$site/vosk/libvosk.so"
		]])
	end
	zlicense(src .. "/COPYING")
end

local probe = [==[
#include <vosk_api.h>
#include <stdio.h>
int main(void) {
	vosk_set_log_level(-1);
	/* No model: loading fails cleanly. */
	if (vosk_model_new("/nonexistent") != NULL) return 1;
	if (vosk_spk_model_new("/nonexistent") != NULL) return 2;
	puts("ok");
	return 0;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The library links the system's OpenBLAS and OpenFst (not Kaldi's
		-- bundled copies); a program built against it starts and fails to
		-- load a missing model cleanly.
		main = [[
			test -f "$ROOT/usr/include/vosk_api.h"
			readelf -d "$ROOT/usr/lib/libvosk.so" | grep -q 'libopenblas\.so'
			readelf -d "$ROOT/usr/lib/libvosk.so" | grep -q 'libfst\.so'
			printf '%s\n' "$PROBE" > probe.c
			cc probe.c -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lvosk -o probe
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./probe
		]],
		-- The module imports with the library built here, and reports a
		-- missing model as an error.
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			test "$(readlink "$site/vosk/libvosk.so")" = ../../../libvosk.so
			test -x "$ROOT/usr/bin/vosk-transcriber"
			w="$(mktemp -d "$PWD/vosk-test.XXXXXX")"
			cp -r "$site/vosk" "$w/vosk"
			rm "$w/vosk/libvosk.so"
			cp "$SRC/src/libvosk.so" "$w/vosk/libvosk.so"
			PYTHONPATH="$w" python3 -P - <<'PY'
import vosk
vosk.SetLogLevel(-1)
assert hasattr(vosk, "KaldiRecognizer")
try:
    vosk.Model("/nonexistent")
except Exception:
    pass
else:
    raise SystemExit("a missing model loaded")
PY
			rm -rf "$w"
		]],
	}
	sh.run(checks[sub], { SRC = src, PROBE = probe })
	return true
end
