local version = ZOI.VERSION or "5.0.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v5.0.1 tag; the hash matches Fedora's sources
-- file for guidelines-support-library (SHA512; Arch Linux's PKGBUILD lists
-- the same archive's sha256). Upstream signs nothing.
local sha512 =
	"fd05d8d04cd281e0d19f491e5dcf570caa2acfa739df3fa0eb83967da2073d1b97eae060da5c93cb051a4e5b1e9258652de5c4daa8611a18fdc63ac8de13c5b9"

-- Microsoft's implementation of the C++ Core Guidelines Support Library
-- (gsl::span, gsl::narrow, gsl::not_null, Expects/Ensures), header-only,
-- as Arch Linux's microsoft-gsl: the headers in /usr/include/gsl and the
-- Microsoft.GSL CMake package. Upstream's tests are built against
-- @core/gtest (found through pkg-config, so nothing is downloaded) and run,
-- as Arch Linux runs them. ONNX Runtime (@main/onnxruntime) uses it.
-- Not to be confused with the GNU Scientific Library (@main/gsl).

metadata({
	name = "microsoft-gsl",
	repo = "main",
	version = version,
	revision = "1",
	description = "C++ Core Guidelines Support Library",
	website = "https://github.com/microsoft/GSL",
	git = "https://github.com/microsoft/GSL",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Microsoft Corporation",
		website = "https://github.com/microsoft/GSL",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "guidelines-support-library-devel", pacman = "microsoft-gsl", apt = "libmsgsl-dev" },
	},
	tags = { "c++", "library", "header-only" },
	sources = {
		{
			url = "https://github.com/microsoft/GSL/archive/v" .. version .. "/GSL-" .. version .. ".tar.gz",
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
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
})

local src = "GSL-" .. version

function build()
	once.run("built", function()
		-- GoogleTest 1.17 needs C++17 (upstream's tests ask for C++14); and
		-- a new compiler's warnings are no errors.
		sh.run([[sed -i '/^ *-Werror$/d' "$SRC/tests/CMakeLists.txt"]], { SRC = src })
		cmake.configure(src, "build", { "-DGSL_TEST=ON", "-DGSL_CXX_STANDARD=17" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()); then a program built through
	-- the staged CMake package narrows a value and walks a span.
	cmake.test("build")
	sh.run([=[
		test -f "$ROOT/usr/include/gsl/gsl"
		t="$(mktemp -d)"
		cat > "$t/t.cpp" <<'CPP'
#include <gsl/gsl>
#include <array>
int main()
{
	std::array<int, 4> a{ 1, 2, 3, 4 };
	gsl::span<int> s(a);
	int sum = 0;
	for (int v : s.subspan(1))
		sum += v;
	try {
		(void)gsl::narrow<unsigned char>(300);
		return 1;
	} catch (const gsl::narrowing_error &) {
	}
	return sum == 9 ? 0 : 2;
}
CPP
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(zoiprobe LANGUAGES CXX)
find_package(Microsoft.GSL 5 CONFIG REQUIRED)
add_executable(t t.cpp)
target_link_libraries(t PRIVATE Microsoft.GSL::GSL)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/t"
		rm -r "$t"
	]=])
	return true
end
