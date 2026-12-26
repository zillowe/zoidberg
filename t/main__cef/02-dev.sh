export VER='151.3.24'
export CHROMIUM_VER='151.0.7922.174'
export SHORT='2384915'
#BLOCK
			test -f "$ROOT/usr/include/cef/include/cef_api_versions.h"
			grep -q 'CEF_API_VERSION_LAST' "$ROOT/usr/include/cef/include/cef_api_versions.h"
			w="$(mktemp -d "$PWD/cef-test.XXXXXX")"
			mkdir -p "$w/cmake"
			sed -e "s|/usr/include/cef|$ROOT/usr/include/cef|" \
				-e "s|/usr/lib/cef|$PWD/distrib_minimal/Release|" \
				-e "s|/usr/src/cef|$ROOT/usr/src/cef|" \
				"$ROOT/usr/share/cmake/Modules/FindCEF.cmake" > "$w/cmake/FindCEF.cmake"
			cat > "$w/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.21)
project(cef_test CXX)
list(APPEND CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/cmake")
find_package(CEF REQUIRED)
add_executable(t t.cc)
target_compile_features(t PRIVATE cxx_std_20)
target_link_libraries(t PRIVATE CEF::Wrapper CEF::Library)
EOF
			cat > "$w/t.cc" <<'EOF'
#include "include/cef_app.h"
#include "include/cef_version.h"
#include <cstdio>
int main(int argc, char **argv) {
	CefMainArgs args(argc, argv);
	std::printf("%s\n", CEF_VERSION);
	return argc > 1 ? CefExecuteProcess(args, nullptr, nullptr) : 0;
}
EOF
			cmake -S "$w" -B "$w/build" -G Ninja -DCMAKE_BUILD_TYPE=Release
			cmake --build "$w/build"
			LD_LIBRARY_PATH="$PWD/distrib_minimal/Release" "$w/build/t" | grep -q "^$VER+"
			rm -rf "$w"
		
