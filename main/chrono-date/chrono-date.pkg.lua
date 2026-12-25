local version = ZOI.VERSION or "3.0.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.0.6 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512sums). Upstream signs nothing.
local sha512 =
	"c57728e85ebb39247bad18a5311e5e750ec3a18133ea95627c2cb326d57657e03926fd34c810fe881892d7ceaf5676a314d8302cba4db3e88777af5a71600262"

-- Howard Hinnant's date library (the basis of C++20's calendars and time
-- zones in <chrono>), as Arch Linux's chrono-date builds it: the
-- header-only date.h with its calendar headers, and the compiled time zone
-- library libdate-tz on the system's zoneinfo database (USE_SYSTEM_TZ_DB).
-- Arch Linux's pkg-config patch is upstream since 3.0.6. Upstream's tests
-- are known to fail with libstdc++'s std::time_get (upstream issues 334,
-- 455 and 496), so neither Arch nor Alpine Linux runs them, and they are
-- not built here; test() builds a program against the staged package.
-- ONNX Runtime (@main/onnxruntime) uses it.
-- Split into main (libdate-tz.so.3) and dev (headers, .so link, CMake and
-- pkg-config files).

metadata({
	name = "chrono-date",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A date and time library based on the C++11/14/17 <chrono> header",
	website = "https://howardhinnant.github.io/date/date.html",
	git = "https://github.com/HowardHinnant/date",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Howard Hinnant",
		website = "https://howardhinnant.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_provides = {
		main = { "libdate-tz.so" },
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
			libs = { "libdate-tz.so.3" },
			hints = { dnf = "date", pacman = "chrono-date", apt = "libhowardhinnant-date-dev" },
		},
	},
	tags = { "c++", "library", "date", "time", "timezone" },
	sources = {
		{
			url = "https://github.com/HowardHinnant/date/archive/v" .. version .. "/date-v" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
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
					"zoi:@core/tzdata",
				},
			},
			dev = {
				required = {
					"zoi:@main/chrono-date",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
			"zoi:@core/tzdata",
		},
	},
})

local src = "date-" .. version
local dev_files = { "usr/include", "usr/lib/libdate-tz.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TZ_LIB=ON",
			"-DUSE_SYSTEM_TZ_DB=ON",
			"-DENABLE_DATE_TESTING=OFF",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		zdoc(src .. "/README.md")
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub ~= "main" then
		sh.run([[
			test -f "$ROOT/usr/include/date/date.h" && test -f "$ROOT/usr/include/date/tz.h"
			test -f "$ROOT/usr/lib/cmake/date/dateConfig.cmake"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists date
		]])
		return true
	end
	-- Calendar arithmetic with the header-only part, and a time zone from
	-- the system's zoneinfo through the staged libdate-tz (the headers are
	-- dev's, so the source tree's; USE_OS_TZDB=1 as the CMake package
	-- defines it).
	sh.run(
		[=[
		t="$(mktemp -d)"
		cat > "$t/t.cpp" <<'CPP'
#include <date/date.h>
#include <date/tz.h>
#include <chrono>
#include <string>
int main()
{
	using namespace date;
	sys_days d = year{2026} / December / 19;
	if (weekday{d} != Saturday)
		return 1;
	if (format("%F", d + days{13}) != "2027-01-01")
		return 2;
	auto z = locate_zone("Asia/Tokyo");
	auto local = make_zoned(z, sys_days{year{2026} / January / 1});
	if (format("%H %Z", local) != "09 JST")
		return 3;
	return 0;
}
CPP
		g++ -std=c++17 -DUSE_OS_TZDB=1 -I"$SRC/include" "$t/t.cpp" -o "$t/t" "$ROOT"/usr/lib/libdate-tz.so.3
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$t/t"
		rm -r "$t"
	]=],
		{ SRC = src }
	)
	return true
end
