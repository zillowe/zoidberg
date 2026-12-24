-- Version: a .NET runtime release of the current LTS channel (10.0), with
-- the SDK of the 1xx feature band released alongside it (the band Arch
-- Linux builds, and the one OpenTabletDriver's global.json asks for).
-- Update version and sdk_version together, from the release's entry in
-- https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json.
local version = ZOI.VERSION or "10.0.16"
local sdk_version = "10.0.116"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): building .NET from
-- source (the dotnet/dotnet virtual monolithic repository) needs an earlier
-- .NET SDK to start from, plus a bootstrap set of prebuilt NuGet packages,
-- which Zoidberg does not have. Arch Linux's AUR dotnet-core-bin repackages
-- this same SDK tarball; move this recipe to a source build (as Arch
-- Linux's dotnet-core) once Zoidberg can bootstrap one.
--
-- Microsoft's SDK tarball for the release, which carries the host, the
-- runtime, the ASP.NET Core runtime, the targeting packs and the SDK. Its
-- sha512 is the one Microsoft's release metadata lists for the file
-- (release-metadata/10.0/10.0.16/release.json, sdks[10.0.116]; one per
-- architecture, only amd64 is enabled for now). Microsoft signs that file
-- with Authenticode (release.json.<date>.p7s), not OpenPGP, and publishes no
-- OpenPGP signature for the tarballs, so they are pinned by hash.
local sdk_sha512 = {
	x64 = "8b338a75393d4e3d1b0fbd9030dacfe6a4c6701c923f9734b92e8716bd44ca95dcf8c0e9278a4950b4295d51d2d1ce09009e9fbfdc5cbb3236f1e2a76b8f4e12",
	arm64 = "133e39409efcb02806a03e624dcdab4a154814addf0d5af9c404fd67f55ee2755632134b7dd53c6153d71df5e47dd4ad73710862c8d0a28f8abc0fc2e70844a8",
}
-- Microsoft's architecture names.
local msarch = ({ amd64 = "x64", arm64 = "arm64" })[SYSTEM.ARCH] or "x64"
-- The SDK's shell completion scripts, from the dotnet/dotnet tag of this
-- SDK (the tarball does not include them). Pinned by the sha512 values in
-- the AUR dotnet-core-bin PKGBUILD, which takes the same files from a later
-- tag; they are unchanged since.
local completions = {
	["register-completions.bash"] = "9f977e0bd12abc0dda4d914f369c58fce502b4030cf91d4248b32242d98fe5a2bbd8446502feeb914561f310dfd3c113bb6da19bfd5dfa6233109e62d22fa966",
	["register-completions.zsh"] = "3a7f3572a09ea93b2c4512fd1af76eae8b1d7572974ad710b45d46663e031971ab617598da94e6280300c147cea41071a65a10991faca56a29904466a6769668",
}
--
-- Installed in /usr/share/dotnet with /usr/bin/dotnet, as Arch Linux
-- installs .NET, and split as Arch Linux splits it (its package names in
-- brackets):
--   main:                  the SDK: sdk/, sdk-manifests/, templates/
--                          [dotnet-sdk-10.0]
--   host:                  the dotnet and dnx muxers, hostfxr, the profile
--                          script, completions, licences [dotnet-host]
--   runtime:               Microsoft.NETCore.App [dotnet-runtime-10.0]
--   aspnet-runtime:        Microsoft.AspNetCore.App [aspnet-runtime-10.0]
--   targeting-pack:        Microsoft.NETCore.App.Ref and the app host pack
--                          [dotnet-targeting-pack-10.0]
--   aspnet-targeting-pack: Microsoft.AspNetCore.App.Ref
--                          [aspnet-targeting-pack-10.0]
-- Any other pack the tarball carries goes with the SDK. As Fedora, the
-- install location is also recorded in /etc/dotnet, so that app hosts (the
-- programs `dotnet publish` makes) find the runtime without DOTNET_ROOT.

local sources = {
	{
		url = "https://builds.dotnet.microsoft.com/dotnet/Sdk/"
			.. sdk_version
			.. "/dotnet-sdk-"
			.. sdk_version
			.. "-linux-"
			.. msarch
			.. ".tar.gz",
		sha512 = sdk_sha512[msarch],
		extract = "sdk",
	},
}
local completion_files = {}
for file in pairs(completions) do
	table.insert(completion_files, file)
end
table.sort(completion_files)
for _, file in ipairs(completion_files) do
	table.insert(sources, {
		url = "https://raw.githubusercontent.com/dotnet/dotnet/v" .. sdk_version .. "/src/sdk/scripts/" .. file,
		sha512 = completions[file],
	})
end

metadata({
	name = "dotnet",
	repo = "extra",
	version = version,
	revision = "1",
	-- Microsoft's binaries, byte for byte (Arch Linux: !strip; stripping
	-- breaks the single-file app host, dotnet/runtime#54947).
	debug = { strip = false },
	description = ".NET: the runtime, ASP.NET Core and the SDK (C#, F#, Visual Basic)",
	website = "https://dotnet.microsoft.com",
	git = "https://github.com/dotnet/dotnet",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Microsoft and the .NET Foundation",
		website = "https://dotnetfoundation.org",
	},
	sub_packages = {
		"main",
		"host",
		"runtime",
		"aspnet-runtime",
		"targeting-pack",
		"aspnet-targeting-pack",
	},
	main_subs = { "main" },
	sub_bins = {
		main = {},
		host = { "dotnet", "dnx" },
		runtime = {},
		["aspnet-runtime"] = {},
		["targeting-pack"] = {},
		["aspnet-targeting-pack"] = {},
	},
	sub_provides = {
		main = { "dotnet-sdk", "dotnet-sdk-10.0" },
		host = { "dotnet-host", "libhostfxr.so" },
		runtime = { "dotnet-runtime", "dotnet-runtime-10.0" },
		["aspnet-runtime"] = { "aspnet-runtime", "aspnet-runtime-10.0" },
		["targeting-pack"] = { "dotnet-targeting-pack", "dotnet-targeting-pack-10.0" },
		["aspnet-targeting-pack"] = { "aspnet-targeting-pack", "aspnet-targeting-pack-10.0" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	sub_compat = {
		main = {
			hints = { dnf = "dotnet-sdk-10.0", pacman = "dotnet-sdk-10.0", apt = "dotnet-sdk-10.0" },
		},
		host = {
			commands = { "dotnet" },
			hints = { dnf = "dotnet-host", pacman = "dotnet-host", apt = "dotnet-host-10.0" },
		},
		runtime = {
			hints = { dnf = "dotnet-runtime-10.0", pacman = "dotnet-runtime-10.0", apt = "dotnet-runtime-10.0" },
		},
		["aspnet-runtime"] = {
			hints = { dnf = "aspnetcore-runtime-10.0", pacman = "aspnet-runtime-10.0", apt = "aspnetcore-runtime-10.0" },
		},
	},
	tags = { "dotnet", "csharp", "fsharp", "runtime", "sdk", "compiler" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/gzip",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			-- As Arch Linux's dotnet-sdk-10.0.
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@extra/dotnet:host",
					"zoi:@extra/dotnet:runtime",
					"zoi:@extra/dotnet:targeting-pack",
				},
				optional = {
					"zoi:@extra/dotnet:aspnet-runtime: run ASP.NET Core applications",
					"zoi:@extra/dotnet:aspnet-targeting-pack: build ASP.NET Core applications",
				},
			},
			host = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@core/bash-completion: bash completion for dotnet",
				},
			},
			-- As Arch Linux's dotnet-runtime-10.0: the runtime loads ICU,
			-- OpenSSL, Kerberos (GSSAPI) and zlib at run time.
			runtime = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/krb5",
					"zoi:@core/libunwind",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
					"zoi:@extra/dotnet:host",
				},
			},
			["aspnet-runtime"] = {
				required = {
					"zoi:@extra/dotnet:runtime",
				},
			},
			["aspnet-targeting-pack"] = {
				required = {
					"zoi:@extra/dotnet:targeting-pack",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

-- Every shell step gets the versions, Microsoft's architecture name and
-- the unpacked tarball (sdk/).
local env = { VER = version, SDKVER = sdk_version, MSARCH = msarch }

function package(args)
	local sub = (args and args.sub) or "main"
	local steps = {
		main = [[
			D="$ROOT/usr/share/dotnet"
			mkdir -p "$D/packs"
			cp -dr --no-preserve=ownership sdk/sdk sdk/sdk-manifests sdk/templates "$D/"
			# Packs no other sub-package takes.
			for pack in sdk/packs/*; do
				case "${pack##*/}" in
					Microsoft.NETCore.App.Ref | "Microsoft.NETCore.App.Host.linux-$MSARCH" | Microsoft.AspNetCore.App.Ref) ;;
					*) cp -dr --no-preserve=ownership "$pack" "$D/packs/" ;;
				esac
			done
			rmdir --ignore-fail-on-non-empty "$D/packs"
			# As Arch Linux: workloads install per user.
			install -dm755 "$D/metadata/workloads/$SDKVER"
			touch "$D/metadata/workloads/$SDKVER/userlocal"
		]],
		host = [[
			D="$ROOT/usr/share/dotnet"
			install -dm755 "$D" "$ROOT/usr/bin" "$ROOT/usr/lib"
			cp -dr --no-preserve=ownership sdk/dotnet sdk/dnx sdk/host "$D/"
			ln -s /usr/share/dotnet/dotnet "$ROOT/usr/bin/dotnet"
			ln -s /usr/share/dotnet/dnx "$ROOT/usr/bin/dnx"
			ln -s "/usr/share/dotnet/host/fxr/$VER/libhostfxr.so" "$ROOT/usr/lib/libhostfxr.so"
			install -Dm644 "$PKGLUADIR/files/dotnet.sh" -t "$ROOT/etc/profile.d"
			# Where app hosts look for the runtime (as Fedora).
			install -dm755 "$ROOT/etc/dotnet"
			echo /usr/share/dotnet > "$ROOT/etc/dotnet/install_location"
			echo /usr/share/dotnet > "$ROOT/etc/dotnet/install_location_$MSARCH"
			install -Dm644 register-completions.bash "$ROOT/usr/share/bash-completion/completions/dotnet"
			install -Dm644 register-completions.zsh "$ROOT/usr/share/zsh/site-functions/_dotnet"
		]],
		runtime = [[
			install -dm755 "$ROOT/usr/share/dotnet/shared"
			cp -dr --no-preserve=ownership sdk/shared/Microsoft.NETCore.App "$ROOT/usr/share/dotnet/shared/"
		]],
		["aspnet-runtime"] = [[
			install -dm755 "$ROOT/usr/share/dotnet/shared"
			cp -dr --no-preserve=ownership sdk/shared/Microsoft.AspNetCore.App "$ROOT/usr/share/dotnet/shared/"
		]],
		["targeting-pack"] = [[
			install -dm755 "$ROOT/usr/share/dotnet/packs"
			cp -dr --no-preserve=ownership sdk/packs/Microsoft.NETCore.App.Ref \
				"sdk/packs/Microsoft.NETCore.App.Host.linux-$MSARCH" "$ROOT/usr/share/dotnet/packs/"
		]],
		["aspnet-targeting-pack"] = [[
			install -dm755 "$ROOT/usr/share/dotnet/packs"
			cp -dr --no-preserve=ownership sdk/packs/Microsoft.AspNetCore.App.Ref "$ROOT/usr/share/dotnet/packs/"
		]],
	}
	sh.run(steps[sub], env)
	zlicense("sdk/LICENSE.txt", "LICENSE.txt")
	zlicense("sdk/ThirdPartyNotices.txt", "ThirdPartyNotices.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The tarball's SDK runs here and builds and runs a console
		-- program offline (no NuGet packages: the targeting pack and app
		-- host come with it); the staged SDK is this release's.
		main = [[
			test -f "$ROOT/usr/share/dotnet/sdk/$SDKVER/dotnet.dll"
			test -f "$ROOT/usr/share/dotnet/metadata/workloads/$SDKVER/userlocal"
			export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
			w="$(mktemp -d "$PWD/dotnet-test.XXXXXX")"
			mkdir "$w/home"
			export HOME="$w/home" DOTNET_CLI_HOME="$w/home" NUGET_PACKAGES="$w/nuget"
			sdk/dotnet --list-sdks | grep -q "^$SDKVER "
			sdk/dotnet --list-runtimes | grep -q "^Microsoft.NETCore.App $VER "
			mkdir -p "$w/feed" "$w/hello"
			cat > "$w/hello/hello.csproj" <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net10.0</TargetFramework>
  </PropertyGroup>
</Project>
EOF
			echo 'System.Console.WriteLine(6 * 7);' > "$w/hello/Program.cs"
			sdk/dotnet build "$w/hello" -o "$w/out" -p:RestoreSources="$w/feed"
			test "$(sdk/dotnet "$w/out/hello.dll")" = 42
			DOTNET_ROOT="$PWD/sdk" "$w/out/hello" | grep -qx 42
			rm -rf "$w"
		]],
		host = [[
			test -L "$ROOT/usr/bin/dotnet"
			test -x "$ROOT/usr/share/dotnet/dotnet"
			test -f "$ROOT/usr/share/dotnet/host/fxr/$VER/libhostfxr.so"
			test -f "$ROOT/usr/share/bash-completion/completions/dotnet"
			grep -qx /usr/share/dotnet "$ROOT/etc/dotnet/install_location"
			cmp sdk/dotnet "$ROOT/usr/share/dotnet/dotnet"
		]],
		runtime = [[
			R="$ROOT/usr/share/dotnet/shared/Microsoft.NETCore.App/$VER"
			test -f "$R/libcoreclr.so"
			test -f "$R/System.Private.CoreLib.dll"
		]],
		["aspnet-runtime"] = [[
			test -f "$ROOT/usr/share/dotnet/shared/Microsoft.AspNetCore.App/$VER/Microsoft.AspNetCore.dll"
		]],
		["targeting-pack"] = [[
			P="$ROOT/usr/share/dotnet/packs"
			test -d "$P/Microsoft.NETCore.App.Ref/$VER/ref/net10.0"
			test -f "$P/Microsoft.NETCore.App.Host.linux-$MSARCH/$VER/runtimes/linux-$MSARCH/native/apphost"
		]],
		["aspnet-targeting-pack"] = [[
			test -d "$ROOT/usr/share/dotnet/packs/Microsoft.AspNetCore.App.Ref/$VER/ref/net10.0"
		]],
	}
	sh.run(checks[sub], env)
	return true
end
