local version = ZOI.VERSION or "4.8"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash is the one in upstream's SHA512-SUMS.txt.
-- (GitHub's release metadata has the same file's SHA256.) Upstream does not
-- sign it.
local sha512 =
	"759ffe8910d93e2c06f32019ae88ccaf71992e06cd6da8dbad331b7213533e99e91309a8e4954850a0b56bef052ce74a6758e7ee1fe9ceae02947a77c404938f"
local sha256 = "c2686fa37cee39830d25424722d9d17a2c942e062efab5792cc0faeae43303d4"

-- The Godot game engine, built as Arch Linux and Fedora build it: upstream's
-- production settings (with LTO) and the system's libraries, linked directly
-- as in Fedora (use_sowrap=no). Kept from Godot's own copies: Clipper2,
-- ENet and minizip (changed by Godot), msdfgen, OpenXR's loader, RVO2,
-- xatlas, and wslay, which has had no release since 2020 and which Godot
-- maintains itself. As Arch, code for CPUs without SSE4.2.
--
-- Left out: the C# version (Arch's godot-mono, which needs @extra/dotnet
-- and NuGet packages from the network) and AccessKit's screen reader
-- support, which upstream takes from prebuilt libraries.
--
-- The export templates are not packaged: they are upstream's builds for
-- every system (1.3 GB), have to match the editor exactly, and the editor
-- downloads them itself (Editor > Manage Export Templates). Games exported
-- with a template built here would run only on Parlex Linux; for that there
-- is the runner, which Fedora ships too.
--   main:   the editor
--   runner: godot-runner, the engine without the editor, for running
--           exported games (godot-runner --main-pack game.pck)

metadata({
	name = "godot",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Cross-platform 2D and 3D game engine",
	website = "https://godotengine.org/",
	git = "https://github.com/godotengine/godot",
	-- Godot is MIT; the others are those of its bundled libraries and files
	-- (COPYRIGHT.txt).
	license = "MIT AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND BSL-1.0 AND CC0-1.0 AND CC-BY-4.0 AND MPL-2.0 AND OFL-1.1 AND Unlicense AND Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Juan Linietsky, Ariel Manzur and the Godot Engine contributors",
		website = "https://godotengine.org/",
	},
	sub_packages = { "main", "runner" },
	main_subs = { "main" },
	sub_bins = {
		main = { "godot" },
		runner = { "godot-runner" },
	},
	sub_provides = {
		main = {},
		runner = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "godot" },
				hints = { dnf = "godot", pacman = "godot", apt = "godot" },
		},
	},
	tags = { "c++", "game-engine", "development", "ide", "gui" },
	sources = {
		{
			url = "https://github.com/godotengine/godot/releases/download/"
				.. version
				.. "-stable/godot-"
				.. version
				.. "-stable.tar.xz",
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/brotli:dev",
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glslang",
					"zoi:@core/harfbuzz",
					"zoi:@core/harfbuzz:icu",
					"zoi:@core/icu",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/scons",
					"zoi:@core/sdl3:dev",
					"zoi:@core/speech-dispatcher",
					"zoi:@core/systemd",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/embree:dev",
					"zoi:@main/graphite",
					"zoi:@main/libdecor",
					"zoi:@main/mbedtls3:dev",
					"zoi:@main/miniupnpc:dev",
					"zoi:@main/recastnavigation:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/brotli:libs",
					"zoi:@core/ca-certificates",
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/glslang",
					"zoi:@core/harfbuzz",
					"zoi:@core/harfbuzz:icu",
					"zoi:@core/icu",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg",
					"zoi:@core/libpng",
					"zoi:@core/libtheora",
					"zoi:@core/libvorbis",
					"zoi:@core/libwebp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/pcre2",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sdl3",
					"zoi:@core/speech-dispatcher:libs",
					"zoi:@core/systemd:libs",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/embree",
					"zoi:@main/graphite",
					"zoi:@main/libdecor",
					"zoi:@main/libglvnd",
					"zoi:@main/mbedtls3",
					"zoi:@main/miniupnpc",
					"zoi:@main/recastnavigation",
				},
			},
			runner = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/brotli:libs",
					"zoi:@core/ca-certificates",
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/glslang",
					"zoi:@core/harfbuzz",
					"zoi:@core/harfbuzz:icu",
					"zoi:@core/icu",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg",
					"zoi:@core/libpng",
					"zoi:@core/libtheora",
					"zoi:@core/libvorbis",
					"zoi:@core/libwebp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/pcre2",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sdl3",
					"zoi:@core/speech-dispatcher:libs",
					"zoi:@core/systemd:libs",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/embree",
					"zoi:@main/graphite",
					"zoi:@main/libdecor",
					"zoi:@main/libglvnd",
					"zoi:@main/mbedtls3",
					"zoi:@main/miniupnpc",
					"zoi:@main/recastnavigation",
				},
			},
		},
	},
})

local src = "godot-" .. version .. "-stable"

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			# The distribution's compiler flags choose the CPU, as in Arch Linux.
			sed -i 's/env.Append(CCFLAGS=\["-msse4.2", "-mpopcnt"\])/pass/' SConstruct
			if grep -q 'msse4\.2' SConstruct; then exit 1; fi
			# The libraries that are not used.
			for l in brotli embree freetype glslang graphite harfbuzz icu4c libogg libpng \
				libtheora libvorbis libwebp linuxbsd_headers mbedtls miniupnpc pcre2 recastnavigation sdl zlib zstd; do
				rm -rf "thirdparty/$l"
			done
			# This file names Godot's own copy even with builtin_pcre2=no.
			sed -i 's|<thirdparty/pcre2/src/pcre2.h>|<pcre2.h>|' core/string/regex.cpp
			if grep -rq 'thirdparty/pcre2/' core modules --include='*.cpp' --include='*.h'; then exit 1; fi
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- The editor, then the runner. The runner accepts a game's path, which
		-- upstream's release templates refuse.
		sh.run([[
			cd "$SRC"
			export BUILD_NAME=parlex
			export PKG_CONFIG_PATH="/usr/lib/mbedtls3/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
			for target in editor template_release; do
				scons -j"$(nproc)" \
					platform=linuxbsd \
					arch=x86_64 \
					target="$target" \
					production=yes \
					debug_symbols=yes \
					progress=no \
					werror=no \
					cflags="$CFLAGS -w" \
					cxxflags="$CXXFLAGS -w" \
					linkflags="$LDFLAGS" \
					accesskit=no \
					disable_exceptions=no \
					disable_path_overrides=no \
					use_sowrap=no \
					use_static_cpp=no \
					system_certs_path=/etc/ssl/certs/ca-certificates.crt \
					builtin_brotli=no \
					builtin_certs=no \
					builtin_embree=no \
					builtin_freetype=no \
					builtin_glslang=no \
					builtin_graphite=no \
					builtin_harfbuzz=no \
					builtin_icu4c=no \
					builtin_libjpeg_turbo=no \
					builtin_libogg=no \
					builtin_libpng=no \
					builtin_libtheora=no \
					builtin_libvorbis=no \
					builtin_libwebp=no \
					builtin_mbedtls=no \
					builtin_miniupnpc=no \
					builtin_pcre2=no \
					builtin_recastnavigation=no \
					builtin_sdl=no \
					builtin_zlib=no \
					builtin_zstd=no
			done
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "runner" then
		sh.run([[
			install -Dm755 "$SRC/bin/godot.linuxbsd.template_release.x86_64" "$ROOT/usr/bin/godot-runner"
		]], { SRC = src })
	else
		-- The MIME type's namespace is corrected as in Arch Linux: with
		-- upstream's, update-mime-database ignores the file.
		sh.run([[
			cd "$SRC"
			install -Dm755 bin/godot.linuxbsd.editor.x86_64 "$ROOT/usr/bin/godot"
			install -Dm644 misc/logo/icon.svg "$ROOT/usr/share/icons/hicolor/scalable/apps/godot.svg"
			install -Dm644 misc/logo/icon.png "$ROOT/usr/share/icons/hicolor/256x256/apps/godot.png"
			cd misc/dist/linux
			install -Dm644 org.godotengine.Godot.desktop -t "$ROOT/usr/share/applications"
			install -Dm644 org.godotengine.Godot.appdata.xml -t "$ROOT/usr/share/metainfo"
			install -Dm644 org.godotengine.Godot.xml -t "$ROOT/usr/share/mime/packages"
			sed -i 's,https://specifications.freedesktop.org/shared-mime-info-spec,http://www.freedesktop.org/standards/shared-mime-info,' \
				"$ROOT/usr/share/mime/packages/org.godotengine.Godot.xml"
		]], { SRC = src })
		zman(src .. "/misc/dist/linux/godot.6")
		zshell(src .. "/misc/dist/shell/godot.bash-completion", "bash")
		zshell(src .. "/misc/dist/shell/_godot.zsh-completion", "zsh")
		zshell(src .. "/misc/dist/shell/godot.fish", "fish")
	end

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/COPYRIGHT.txt")
	zlicense(src .. "/misc/logo/LICENSE.txt", "logo-LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged editor runs a script without a display.
		main = [[
			export HOME="$(mktemp -d "$PWD/godot-home.XXXXXX")"
			export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/data" XDG_CACHE_HOME="$HOME/cache"
			mkdir -p "$HOME/game"
			printf 'config_version=5\n' > "$HOME/game/project.godot"
			cat > "$HOME/game/main.gd" <<'GD'
extends SceneTree
func _init():
	print("answer ", 6 * 7)
	quit()
GD
			"$ROOT/usr/bin/godot" --version | grep -q "^$VER\\.stable"
			"$ROOT/usr/bin/godot" --headless --path "$HOME/game" --script res://main.gd | grep -qx 'answer 42'
			test -s "$ROOT/usr/share/applications/org.godotengine.Godot.desktop"
			grep -q 'freedesktop.org/standards/shared-mime-info' "$ROOT/usr/share/mime/packages/org.godotengine.Godot.xml"
			rm -rf "$HOME"
		]],
		-- The staged runner runs the same script.
		runner = [[
			export HOME="$(mktemp -d "$PWD/godot-home.XXXXXX")"
			export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/data" XDG_CACHE_HOME="$HOME/cache"
			mkdir -p "$HOME/game"
			printf 'config_version=5\n' > "$HOME/game/project.godot"
			cat > "$HOME/game/main.gd" <<'GD'
extends SceneTree
func _init():
	print("answer ", 6 * 7)
	quit()
GD
			"$ROOT/usr/bin/godot-runner" --headless --path "$HOME/game" --script res://main.gd | grep -qx 'answer 42'
			rm -rf "$HOME"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
