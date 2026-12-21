local version = ZOI.VERSION or "3.0.28"
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's PKGBUILD
-- (sha256). Upstream signs nothing. 3.0.28 is also the version ONNX
-- Runtime (@main/onnxruntime) pins.
local sha256 = "d6b164bcea92a746e4d44132e505c7ab1816d1089ba99ebc674ccd4b70262ed5"

-- SafeInt, the header-only C++ class library that detects integer
-- overflow, as Arch Linux packages it: SafeInt.hpp and the C helpers
-- safe_math.h and safe_math_impl.h in /usr/include. Upstream's CMake build
-- only builds its tests, so nothing is built; test() compiles programs
-- against the staged headers. ONNX Runtime (@main/onnxruntime) finds
-- SafeInt.hpp here instead of downloading it.

metadata({
	name = "safeint",
	repo = "main",
	version = version,
	revision = "1",
	description = "Class library for C++ that manages integer overflows",
	website = "https://github.com/dcleblanc/SafeInt",
	git = "https://github.com/dcleblanc/SafeInt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David LeBlanc",
		website = "https://github.com/dcleblanc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "safeint-devel", pacman = "safeint", apt = "libsafeint-dev" },
	},
	tags = { "c++", "library", "header-only", "security" },
	sources = {
		{
			url = "https://github.com/dcleblanc/SafeInt/archive/refs/tags/" .. version .. ".tar.gz",
			name = "SafeInt-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
				},
			},
		},
	},
})

local src = "SafeInt-" .. version

function package()
	sh.run(
		[[
		for h in SafeInt.hpp safe_math.h safe_math_impl.h; do
			install -Dm644 "$SRC/$h" "$ROOT/usr/include/$h"
		done
	]],
		{ SRC = src }
	)
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A multiplication that overflows throws through a custom exception
	-- handler (as ONNX Runtime uses SafeInt) and one that fits does not;
	-- the C helpers' checks report an overflowing addition.
	sh.run([=[
		test -f "$ROOT/usr/include/safe_math_impl.h"
		t="$(mktemp -d)"
		cat > "$t/t.cpp" <<'CPP'
#include <cstdint>
#include <stdexcept>
struct Overflow : std::runtime_error {
	Overflow() : std::runtime_error("overflow") {}
};
class Handler {
public:
	static void SafeIntOnOverflow() { throw Overflow(); }
	static void SafeIntOnDivZero() { throw Overflow(); }
};
#define SAFEINT_EXCEPTION_HANDLER_CPP 1
#define SafeIntDefaultExceptionHandler Handler
#include <SafeInt.hpp>
int main()
{
	SafeInt<int32_t> a(1 << 20);
	if (static_cast<int32_t>(a * 1024) != (1 << 30))
		return 1;
	try {
		SafeInt<int32_t> b = a * 4096;
		(void)b;
		return 2;
	} catch (const Overflow &) {
	}
	return 0;
}
CPP
		cat > "$t/c.cpp" <<'C'
#include <cstdint>
#include <cstdlib>
#define SAFE_MATH_FAIL_DEFINED
inline void safe_math_fail(const char *) { std::abort(); }
#include <safe_math.h>
int main()
{
	uint32_t r;
	if (!check_add_uint32_uint32(1u, 2u, &r) || r != 3u)
		return 1;
	if (check_add_uint32_uint32(UINT32_MAX, 1u, &r))
		return 2;
	return 0;
}
C
		g++ -std=c++17 -I"$ROOT/usr/include" "$t/t.cpp" -o "$t/t"
		"$t/t"
		g++ -std=c++17 -I"$ROOT/usr/include" "$t/c.cpp" -o "$t/c"
		"$t/c"
		rm -r "$t"
	]=])
	return true
end
