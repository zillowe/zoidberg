local version = ZOI.VERSION or "1.0.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Fedora's sources file).
-- Upstream publishes no signature.
local sha512 =
	"0a490f0c79cd4a8ba54f37358f8917cef961dab9e61417c84ae0959c61bc860e5b83f4fb7f27169fb3d08eef1d84131bddde23d60876922310205c901b1273aa"

-- OpenGL Mathematics, the header-only C++ library of GLSL's types and
-- functions (LibreOffice's OpenGL slide transitions and libetonyek use
-- it), as Arch Linux builds it: CMake, the CMake package in
-- /usr/lib/cmake, the manual and API reference in /usr/share/doc/glm.
-- Arch also installs libglm.a, the optional compiled form of the headers;
-- Zoidberg ships no static libraries, so it is not built
-- (GLM_BUILD_LIBRARY off, as Alpine Linux); upstream's tests are built
-- and run instead (as Alpine).
--
-- main: the headers and the CMake package
-- docs: the manual and the API reference

metadata({
	name = "glm",
	repo = "main",
	version = version,
	revision = "1",
	description = "C++ mathematics library for graphics software based on the GLSL specification",
	website = "https://github.com/g-truc/glm",
	git = "https://github.com/g-truc/glm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "G-Truc Creation",
		website = "https://github.com/g-truc/glm",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = {},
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
			files = { "/usr/include/glm/glm.hpp" },
			hints = { dnf = "glm-devel", pacman = "glm", apt = "libglm-dev" },
		},
	},
	tags = { "cpp", "library", "header-only", "math", "opengl" },
	sources = {
		{
			url = "https://github.com/g-truc/glm/archive/refs/tags/" .. version .. ".tar.gz",
			name = "glm-" .. version .. ".tar.gz",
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
			main = {},
			docs = {},
		},
	},
})

local src = "glm-" .. version
local docs_files = { "usr/share/doc/glm" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_DATAROOTDIR=/usr/lib/cmake",
			"-DGLM_BUILD_LIBRARY=OFF",
			"-DGLM_BUILD_TESTS=ON",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- As Arch Linux: the manual and the API reference.
	sh.run([[
		install -d "$ROOT/usr/share/doc"
		cp -r "$SRC/doc" "$ROOT/usr/share/doc/glm"
	]], { SRC = src })
	if sub == "main" then
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/copying.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, then a program built against the staged headers.
		cmake.test("build")
		sh.run([[
			cat > glm-test.cpp <<'CPP'
#include <glm/glm.hpp>
#include <glm/gtc/matrix_transform.hpp>
int main()
{
    glm::mat4 m = glm::translate(glm::mat4(1.0f), glm::vec3(1.0f, 2.0f, 3.0f));
    glm::vec4 p = m * glm::vec4(0.0f, 0.0f, 0.0f, 1.0f);
    return (p.x == 1.0f && p.y == 2.0f && p.z == 3.0f) ? 0 : 1;
}
CPP
			g++ -I"$ROOT/usr/include" glm-test.cpp -o glm-test
			./glm-test
			rm -f glm-test glm-test.cpp
			test -f "$ROOT/usr/lib/cmake/glm/glmConfig.cmake"
		]])
	else
		sh.run([[test -d "$ROOT/usr/share/doc/glm/api"]])
	end
	return true
end
