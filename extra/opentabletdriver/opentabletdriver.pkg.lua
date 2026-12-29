local version = ZOI.VERSION or "0.6.8.1"
local sh = REQUIRE("sh")
-- Upstream publishes no source tarball or signature. This is GitHub's
-- archive of the v0.6.8.1 tag, pinned by the sha256 in the AUR
-- opentabletdriver PKGBUILD for this version (no sha512 is published).
local sha256 = "a5e05d3a07e40edf9cf085a0e5c32e4c356a2e588c3d47105ca6585876f47584"

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4): OpenTabletDriver itself is built here from source with
-- @extra/dotnet, which is in extra because it is a repackaged upstream
-- binary (so this package cannot be in main). The NuGet packages it uses
-- are .NET assemblies (managed code) as nuget.org ships them, built into
-- the single-file programs:
--   Eto.Forms 2.5.10/2.5.11 and Eto.Platform.Gtk 2.5.11 (the UI toolkit),
--   GtkSharp, GdkSharp, GioSharp, GLibSharp, AtkSharp, CairoSharp,
--   PangoSharp 3.24.24.34 (GTK 3 bindings), HidSharpCore 1.3.0,
--   WaylandNET 0.2.0, Newtonsoft.Json 13.0.3/13.0.4,
--   System.ComponentModel.Annotations 4.7.0/5.0.0,
--   Microsoft.Extensions.DependencyInjection(.Abstractions) 10.0.1,
--   Octokit 14.0.0, SharpZipLib 1.4.2, System.CommandLine 2.0.1,
--   StreamJsonRpc 2.26.150 with MessagePack(.Annotations) 2.5.307,
--   Nerdbank.MessagePack 1.3.88, Nerdbank.Streams 2.13.16, PolyType 1.4.1,
--   Microsoft.VisualStudio.Threading.Only 17.13.61/18.7.23,
--   Microsoft.VisualStudio.Validation 17.8.8/17.13.22, Validation 2.5.51,
--   Microsoft.NET.StringTools 17.6.3, System.Diagnostics.EventLog 6.0.0,
--   JetBrains.Annotations 2025.2.4 (attributes only).
-- The rest of nuget_pins (xunit, NSubstitute, Microsoft.NET.Test.Sdk and
-- their dependencies) only build and run the unit tests in test().
--
-- Upstream has no NuGet lock file (and the AUR PKGBUILD restores from
-- nuget.org unpinned), so the package set is the one nixpkgs resolved for
-- this release (pkgs/by-name/op/opentabletdriver/deps.json, made with
-- nuget-to-json from this tag's restore of the Daemon, Console, UX.Gtk and
-- Tests projects); every package's sha512 is the packageHash nuget.org
-- publishes in its catalog entry for that version. prepare() downloads
-- them, checks them and restores the projects from that folder only, so no
-- other package version can come in.
--
-- Built as the AUR PKGBUILD builds it (upstream's eng/bash/package.sh
-- --package Generic): Daemon, Console and UX.Gtk published as
-- framework-dependent single-file programs with upstream's options, in
-- /usr/lib/opentabletdriver, run through upstream's otd, otd-daemon and
-- otd-gui scripts; the udev rules generated from the tablet
-- configurations; the systemd user unit (opentabletdriver.service), the
-- desktop file, icons and manual page. Unlike package.sh, the build does
-- not restore the whole solution first (that pulls in the Windows and
-- macOS front ends and the benchmarks, with their packages), only the
-- three programs, as nixpkgs does. Upstream's modprobe.d file stops the
-- kernel's wacom and hid_uclogic drivers from loading, so the tablets are
-- left to the daemon, as on Arch Linux; it conflicts with the DIGImend
-- kernel drivers, which Zoidberg does not package.
-- The release's NuGet packages: id, version, and the sha512 nuget.org
-- publishes for the .nupkg.
local nuget_pins = {
	{ "AtkSharp", "3.24.24.34", "9985de9ed5dfcc376c3880f156f9807d427161509332c1af0fb92897adef17e2e9d21b52b4fd09da5bba9055807356a11e76a5a3659130eb3878c781db493a74" },
	{ "CairoSharp", "3.24.24.34", "8589828a0f64cb377844bb2e7b329c4372c6f4de336c55d27cb74f0373f967df707756f3742a7f02ec145f71262c9114f35f5ebb853c3c57aff972931b2a013b" },
	{ "Castle.Core", "5.1.1", "378a149ebfaa12d00cb35bcaee8806803df7bc75980c9e0c67f36e3e057d6af2abaead24cd8274a9595c7ac74cb9597c9d6913b1125b86e6b156a66f7a1ac2fa" },
	{ "coverlet.collector", "6.0.4", "a0abce1ef08dc1267cbe07de8d8bc69a32a3559ea9cd55de1ea340bad1397364c305b304e1a8a718e41549e0e64123ee706fb38ca23eab3f959928b94193e939" },
	{ "DiffPlex", "1.9.0", "2c25ec7642072d0a5de99a95430caa211236b2d47c5121fbe1470e2f8f011c653df21edab6ec0a6a22e8936ffbda1f8b59c8df5229d97cad1309a4fd8b5568a8" },
	{ "Eto.Forms", "2.5.10", "85fd8b62d26cf43e6f8c03238562fb5126acd83cd0d7d624ef3b6f91d027596ae67d330473116a905d6478c181762587634fa1a71e12ff73c4b8d4e32009fc80" },
	{ "Eto.Forms", "2.5.11", "252d5677d5083f1017c88937ec63c8ca7090bd3ca87bf1ffbe1240e8f7627e49a15e94f715b6a6fd91776e2f59d5a7bad1c1a51ec52c725171eb8f5d68d30fc8" },
	{ "Eto.Platform.Gtk", "2.5.11", "4ee99d7aa44dfb493b6a83e0c25b513ab90ad2770aa2e4dd8b82248603bab319beaca44b1e3eacd7647607dc2d24c09c6cf2c8f1b5ee934287e20c74f063c47b" },
	{ "GdkSharp", "3.24.24.34", "282b559f85853467a4c66a857ecdbc21ed827d33461d7a70ab7762551ff961e31a477779c20e9c5f03e63b3f5c6b0267996ad475693b4cc44aed124f51cdb495" },
	{ "GioSharp", "3.24.24.34", "d819521adcfc7d2db01eb6509739405f8d861d1dcc563a6db35faab7a49096c1a7cb70bba00aee8beb69f618a959d53576910f6378d3c160f32f4079e9cb13e9" },
	{ "GLibSharp", "3.24.24.34", "d7901747cdbc4f4840a1c1bfc3c3a86babd8a4b87486a8b1e0f12f41a6ce4c09c49b91494e8840107b2df0143da5511bba162937fae82db8ce5049b985fa37e4" },
	{ "GtkSharp", "3.24.24.34", "05ebce61e63e0020dcc812baea9018c7bdb4970d5cf328b96cbeebd034ac2b0c68ede7e582ccdaca8fcf86554340ba1b44e5a012c87a14b4142f6b5d8f8e8ea6" },
	{ "HidSharpCore", "1.3.0", "72ac00479da010d9671b734bd82c5ea5e1e4f6b951d5fd90b1086133c6316c9668f534d763541833a2a97fda48dfa96de75940f5c5ce924be19b02b4f50cf356" },
	{ "JetBrains.Annotations", "2025.2.4", "be06fa7ece5f15a1a940d7e4e52ef28d61359aa56fb83ac69289efaa5fe1848ed30e24e00d020c811b67a0e730550d875a38cfbd3cc0ce108f93a31659ce8a74" },
	{ "MessagePack", "2.5.307", "1472ecc828f98b1b8c503d27a2e8c49071297ff687d1f0682b5ef9aa3e0dfab96f6d0f7c2a4464362873ad8f6b0d6a06b0194cb4dda5192116a908b55208d75c" },
	{ "MessagePack.Annotations", "2.5.307", "71cff874717d098989cbd3eda25df90a7d0203bbd69cb5855bcb4a9b17d8d0edbc962d0389aabf809fa432495bb062e6b4649411dc58f8afdfa67f2ec5d04a54" },
	{ "Microsoft.CodeCoverage", "18.0.1", "d1bcebcfebd1e3d13f8ed741c925da2523cfe299709cc1c4daab3225981926e0dd20eb4b505b3022755aee4af1215cf6babe8a25915d4cf5ebdd63177e09c336" },
	{ "Microsoft.Extensions.DependencyInjection", "10.0.1", "a7f3096c3518bf6d93a2b5d50007465dbebf55f3ed4848ba704085ce5ada2fcfcf5a5619cd56f92813bbc43610b1709020bea5cb43c8b57d8ac5028890d65bc3" },
	{ "Microsoft.Extensions.DependencyInjection.Abstractions", "10.0.1", "91fa763dec15c75a2c391c36a4dc7dcf8ef37786db59fc65eb7079e89c967b5995869b089e055b7b407430c8baa507fb6a26a640f049dbe3ade0713016593b79" },
	{ "Microsoft.NET.StringTools", "17.6.3", "87935c5de9971a39e62e39f09655cf1e8b0b7e90b9f8fcb8241369417083329fb3f265a71823dd3cae6982a33516c84fa123d5a4dcdd0cf93f30cbaaa825c56b" },
	{ "Microsoft.NET.Test.Sdk", "18.0.1", "71fa67e085b443e7a6203f1e528712ef17e6c306200ff257e52fb309903697b81c633c59d6fbdf71d64770a92ecc21f880c6c162a719aad067f6e65ad1625152" },
	{ "Microsoft.TestPlatform.ObjectModel", "18.0.1", "a9929cb12e6637b18cc2da5dfad45f02de039a0f3255bb56926f6219fa98d8634e1b6a96f79347eb37ff16b4cb5d3892eeb07bcea8a158611c4aca4e6922bc4d" },
	{ "Microsoft.TestPlatform.TestHost", "18.0.1", "497d459d803ccdc36ffe56d62b71a32e7031f778da966c87c903158be4cd580eb547ac7390b30da42ddfa2d6dfa4385e5c2161c32ff5acaa142f268e39ed2312" },
	{ "Microsoft.VisualStudio.Threading.Only", "17.13.61", "8e4446ac24d975fe85fd4ebac390295ec4d94b415438b0fe7ab2e0ab13b979ad13d41e2fd06c9773900fa83a176830c07843c2b372133a3860bad2cfb9370c63" },
	{ "Microsoft.VisualStudio.Threading.Only", "18.7.23", "f30707ba0e7fbd5016f87d235c26f63abb6fb0ef39b8d0a4a8b73a331827ae45cad22a666ff09510ee54fabdb7fb08830da6dc5b480a94359fc911b593badd40" },
	{ "Microsoft.VisualStudio.Validation", "17.13.22", "dd1abeafcb24f6752fe735864891b2a74edaad9c38a6f6f2232409cef5b7bd2ed12dcf6913f2023c57614080e72b7958dc1edef514192eb22441c2820ef80bd2" },
	{ "Microsoft.VisualStudio.Validation", "17.8.8", "55ac16e290efdac4c1f44c450378a136240f91d7212bf9ba5e004f151e86bca72ef906a51acca9bba6d018bede1456e26296d0168b421303ca31def52c52154e" },
	{ "Nerdbank.MessagePack", "1.3.88", "17f779e967399dc67d453cdcb90f42c54c0717fb715eac89c3e54016151ff3418a1f6cb71a192eb36db56ae63a797054de374df21a0817dc5bff31f7d6c7cad7" },
	{ "Nerdbank.Streams", "2.13.16", "affc8d74a9365d76b1caef3f92be82ba901578a83b3706b3025022d12e682dda2894507f1aaceab04818eda2f8b1ccea8c4afbc56b738c9a043af8b5b970c175" },
	{ "Newtonsoft.Json", "13.0.3", "99b252bc77d1c5f5f7b51fd4ea7d5653e9961d7b3061cf9207f8643a9c7cc9965eebc84d6467f2989bb4723b1a244915cc232a78f894e8b748ca882a7c89fb92" },
	{ "Newtonsoft.Json", "13.0.4", "6d1faff84ff227a83b195dae5f0d8ead44a36187e32e438b0bc243e24092db79ac2daa672ad7493c1240ef97f01c7fbe12b21f7de22acd82132f102eaf82805c" },
	{ "Newtonsoft.Json.Schema", "4.0.1", "ec72db397aacf8d92643395940e36a2d4a0bc8a0c2cf093ed3071b920b261b4b67c4791ade1a2126666ce0eb5d24a4c745a4a30cbe0ca99324fa9597f9a354e2" },
	{ "NSubstitute", "5.3.0", "4bd79c67f48e84fe44631b3a5f5e31e22b24ff83ac92fd0e7dd6ae319d89b2724240296f0caeaa92a05e6012426d6269ae650cb25f95a6cb6e814225819888a0" },
	{ "NSubstitute.Analyzers.CSharp", "1.0.17", "983028527f1a527d450447f78a5b060e3f07118fff73823498352c73bd1f0042af84f8bab12567ca417d334f7fe463d21433db182f1d74d9ba6c4ebc42142fa5" },
	{ "Octokit", "14.0.0", "6ef25f9562de471ff0a7f98b8b51ec0f6f7b914769ce304d1f48021f30667c40e65dbec6b5659e180bf0c01c3149ad46748231e46fc49445ad17511a13ec2a7b" },
	{ "PangoSharp", "3.24.24.34", "88409cfe319bfbd8ea8d950d77a23f0ca2125e442635403554b7424bf9c029e4ef127a71d51cc6ac5554266c144b36bddcc0c6e32a5efe3cad6afbca6b878ac4" },
	{ "PolyType", "1.4.1", "b6bb9c5e8c6f8a01a16869218a740be2cf75d248651912f673f975061e9099d028a1bbd158911f914fba84e0226d0e3f50d6393470e8252981c3d0f08c2effc8" },
	{ "SharpZipLib", "1.4.2", "4e080196e9b20427d1b5abe23943d647c365611247cf571d3cf2575808be7294b9957050aed57fa34326ef8965bbb314e03944693216502d0eb990253dfc94f4" },
	{ "StreamJsonRpc", "2.26.150", "7215f571573cb39652ca5f01c39561766e99afd7b05d7435cea004d5b447a27264730bd5e78d84dc8ac002b5ade9f2c63758de2109633c108f29a67000541a6f" },
	{ "System.CommandLine", "2.0.1", "c177c517e4ad68ad121a82fe2d4e8159f1bc99dd98c59a32f1330d865300d7b3f4654556378d8ac54f47983c9da1e42b66538463bbe39fe6e3a726ae07d94d23" },
	{ "System.ComponentModel.Annotations", "4.7.0", "a06e7cbfb16420c7b0654d6d372a8a6e78a51286d6e88e16d31cb443f873b6355b4d5afcde85cd3c7c2bbd2db82492ab0f294b8a7808948ff39821c2679bead4" },
	{ "System.ComponentModel.Annotations", "5.0.0", "589aac4c669701ce7910f1a327294f15788d3ecff1d6df5d9255651e5201c5411c2312286fab111a6f549fb4de864c8414cfaf2a365deeb6f068c1ffce7c353c" },
	{ "System.Diagnostics.EventLog", "6.0.0", "40103d5b7cb2b41c7cafca629c112c5526bb773d11367ca62918d8864fba8dac2b48151f37671bcf50499d8f8b268489ee1cade2fb8947cc06e205a1fac6784c" },
	{ "Validation", "2.5.51", "4ea002c00673e7aee4a823945f104b0e3eebfc9b0525d5775fb0cd28a1b8560cf39365814b0c1980edfc4f1f15fee4f212faada2a9ae16ec3c71eb7a38158c18" },
	{ "WaylandNET", "0.2.0", "d930f63c407102a466322f0c736cba279a6f0f076ba0ca199ba93c89546158a1bf25dbf2ea9cf09d51635dbb63c2c16c197afae4619a3ed6341ef25f4b8f3c72" },
	{ "xunit", "2.9.3", "dff6b254f0bb35059010d4794446ce81762c6e1a09b26a67c506b9a4ee25c5b8c66dc90eb3ada7b26e242c4af373c9e0ed5e57cf4f2ec158cca9a6462625c2ae" },
	{ "xunit.abstractions", "2.0.3", "3ca26b8b97f4a8440f16f818e82651f571bc2513a5592742fd960b9240d0b880fef84827fb25a307e61fe7b019f14e864653fbcf7dee0d0e3faf90593deaf624" },
	{ "xunit.analyzers", "1.18.0", "632f6d380cd59dc1356af0361ab389a14c53993e9f40939cab1b20f5fe773b1ed8ed5fff06d438195f7383baa7a8ccf2cf299a6eb889e7948629bd4729b3ce38" },
	{ "xunit.assert", "2.9.3", "c1fab008a0214961b2f4ffdd3ea0c64880673d6dec509e3d3047dc4ea345fb90602708f0b476fd484eda8d866e47cca64ddf1dc31a041a79491e27a36e00eff7" },
	{ "xunit.core", "2.9.3", "72fdac3b7eea26421b04bddf5c3227dc43d0db32bc2d0e8590c24d9e7d7173d9fc9a8de293451103831f50d0a6c030c2c7cdd9889791ac9d32d7291ab288cd26" },
	{ "xunit.extensibility.core", "2.4.0", "4d3c560932a8b0785fbc7d7de47e8d848bf8d265d9a5a88153904822378c1c378a4f776bce00b8dfa1c7e1314728cf6135518c9d81b87fe8d48c4b6020bd03ef" },
	{ "xunit.extensibility.core", "2.9.3", "4b46be8e6205fc3ada2ae27e15f59ba97330be970ac633f719dad0cf3e69af7198b60208d977c374086453fe55216a96a27d91e90df55fff6c4c6694fa4a0369" },
	{ "xunit.extensibility.execution", "2.4.0", "adc865d290201f1dbdd5bbe678ed880f9dd39da42ad3a90db09dda95a0448a7bf3cf23ad92f9a8c463ecd408042e383d4914d394eba10077494d325ed0ddb361" },
	{ "xunit.extensibility.execution", "2.9.3", "222768052ac6c3f2a15b366c29721c4ada218ffa111598b36d6794bfed213852de30931e8125b942818dce68d0b85f01b91b42c8f410ba459261d3679df3c090" },
	{ "xunit.runner.visualstudio", "3.1.5", "6ffb6f37d917b54777c124986c2f3421ceb2fdd62561b352bdab588afef58a8ccf857a8ce0468eb87ba3908261f396fec18e9d81fdb993d10d4b2f2337a9a5bd" },
	{ "Xunit.SkippableFact", "1.5.23", "e6b9d20a7a982f4b9f3de8235969e1ac55f453cf250cc8d01c30d0e04d320fc6e096242b45f251291f1c3ef4af98f2f0e724998d843e33c40269e9dbdc6858cb" },
}

metadata({
	name = "opentabletdriver",
	repo = "extra",
	version = version,
	revision = "2",
	-- Stripping breaks .NET single-file programs (dotnet/runtime#54947;
	-- the AUR PKGBUILD sets !strip). Their debug information is embedded
	-- (DebugType=embedded, as upstream builds).
	debug = { strip = false },
	description = "Open source, cross-platform, user-mode tablet driver",
	long_description = [[
OpenTabletDriver is a driver for drawing tablets of many makers. It runs as a normal program instead of in the kernel.

- Sets which area of the tablet reaches which area of the screen
- Gives the buttons of the pen and the tablet something to do
- Smooths or changes the movement of the pen with filters
- Takes more filters and output modes as plugins

The driver runs in the background, and this program changes its settings.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/OpenTabletDriver/OpenTabletDriver.Web/808fbb261b340cc60ef0935551b7a089738bedd4/OpenTabletDriver.Web/wwwroot/images/opentabletdriver-gui-gnome40.png", caption = "The area of the tablet and the screen" },
	},
	categories = { "system", "create" },
	website = "https://opentabletdriver.net",
	git = "https://github.com/OpenTabletDriver/OpenTabletDriver",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenTabletDriver contributors",
		website = "https://opentabletdriver.net",
	},
	bins = { "otd", "otd-daemon", "otd-gui" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	compat = {
		commands = { "otd", "otd-daemon", "otd-gui" },
		hints = { pacman = "opentabletdriver" },
	},
	tags = { "tablet", "driver", "drawing", "input", "gtk", "dotnet" },
	sources = {
		{
			url = "https://github.com/OpenTabletDriver/OpenTabletDriver/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "OpenTabletDriver-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/curl",
					"zoi:@core/gzip",
					"zoi:@core/sed",
					"zoi:@extra/dotnet",
					"zoi:@extra/dotnet:aspnet-targeting-pack",
					-- generate-rules.sh
					"zoi:@main/jq",
				},
			},
		},
	},
	-- As Arch Linux (dotnet-runtime-10.0, gtk3, libevdev; libxrandr and
	-- libx11 optional), with nixpkgs' libnotify for the GUI's
	-- notifications and Ayatana's AppIndicator for the tray icon: Eto.Forms'
	-- GTK tray icon loads Ubuntu's libappindicator3.so.1 (not packaged),
	-- so package() links that name, in the programs' directory (searched
	-- first for native libraries), to Ayatana's API-compatible
	-- libayatana-appindicator3.so.1; without it the GUI runs without a
	-- tray icon, as before.
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@extra/dotnet:runtime",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/libevdev",
		},
		optional = {
			"zoi:@core/xorg/libx11: X11 display support",
			"zoi:@core/xorg/libxrandr: X11 display querying support",
			"zoi:@main/libayatana-appindicator: the GUI's tray icon",
			"zoi:@main/libnotify: desktop notifications from the GUI",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

-- The pins as "id version sha512" lines, for the shell.
local pin_lines = {}
for _, pin in ipairs(nuget_pins) do
	table.insert(pin_lines, pin[1] .. " " .. pin[2] .. " " .. pin[3])
end

-- Microsoft's runtime identifier for this architecture.
local rid = "linux-" .. (({ amd64 = "x64", arm64 = "arm64" })[SYSTEM.ARCH] or "x64")

-- Every shell step gets these. The .NET SDK keeps its state, the NuGet
-- package folder and caches in the build directory, and stays offline.
local env = {
	VER = version,
	RID = rid,
	NUGET_PINS = table.concat(pin_lines, "\n"),
	DOTNET_CLI_TELEMETRY_OPTOUT = "1",
	DOTNET_NOLOGO = "1",
	DOTNET_SKIP_FIRST_TIME_EXPERIENCE = "1",
	DOTNET_GENERATE_ASPNET_CERTIFICATE = "0",
	-- Package signatures are checked without fetching revocation lists;
	-- every package is pinned by hash anyway.
	NUGET_CERT_REVOCATION_MODE = "offline",
}
-- Paths under the build directory, set at the start of every step.
local setup = [[
	export DOTNET_CLI_HOME="$PWD/dotnet-home" NUGET_PACKAGES="$PWD/nuget-packages"
	export OTD_CONFIGURATIONS="$PWD/OpenTabletDriver-$VER/OpenTabletDriver.Configurations/Configurations"
	S="$PWD/OpenTabletDriver-$VER"
]]

function prepare()
	sh.run(
		setup
			.. [==[
		mkdir -p nuget-feed
		printf '%s\n' "$NUGET_PINS" | while read -r id ver sum; do
			lid="$(printf '%s' "$id" | tr '[:upper:]' '[:lower:]')"
			lver="$(printf '%s' "$ver" | tr '[:upper:]' '[:lower:]')"
			f="nuget-feed/$lid.$lver.nupkg"
			curl -fsSL --retry 5 --retry-all-errors -o "$f" \
				"https://api.nuget.org/v3-flatcontainer/$lid/$lver/$lid.$lver.nupkg"
			echo "$sum  $f" | sha512sum -c --quiet -
		done
	]==],
		env
	)
end

function build()
	-- eng/bash/lib.sh's build(): framework-dependent single-file programs.
	sh.run(
		setup
			.. [[
		# Here and not in prepare(), which runs in another directory: restoring
		# notes the packages' full paths.
		# Only the pinned folder is a package source.
		cat > "$S/nuget.config" <<EOF
<configuration>
  <packageSources>
    <clear />
    <add key="pinned" value="$PWD/nuget-feed" />
  </packageSources>
</configuration>
EOF
		cd "$S"
		# The tests first: restoring them rewrites the shared projects'
		# assets without the runtime identifier, which the programs'
		# restore then adds back.
		# (dotnet writes its errors to stdout, which the log does not show.)
		dotnet restore OpenTabletDriver.Tests >&2
		for p in OpenTabletDriver.Daemon OpenTabletDriver.Console OpenTabletDriver.UX.Gtk; do
			# Without the runtime's own packages: the programs use the
			# installed runtime.
			dotnet restore "$p" --runtime "$RID" -p:EnableRuntimePackDownload=false >&2
		done
		for p in OpenTabletDriver.Daemon OpenTabletDriver.Console OpenTabletDriver.UX.Gtk; do
			dotnet publish "$p" --no-restore --framework net10.0 \
				--configuration Release --runtime "$RID" --output dist \
				--no-self-contained -p:PublishTrimmed=false \
				-p:DebugType=embedded -p:SuppressNETCoreSdkPreviewMessage=true \
				-p:VersionSuffix= -p:PublishSingleFile=true >&2
		done
		# Upstream's Generic packaging without its build step: the
		# wrapper scripts, units, modprobe.d and modules-load.d files,
		# udev rules, desktop file, icons and manual page, in gen/files.
		VERSION_SUFFIX= ./eng/bash/package.sh --package Generic \
			--runtime "$RID" --build false --output gen
	]],
		env
	)
end

function package()
	sh.run(
		setup
			.. [[
		cp -r "$S/gen/files/." "$ROOT/"
		install -dm755 "$ROOT/usr/lib/opentabletdriver"
		cp "$S"/dist/* "$ROOT/usr/lib/opentabletdriver/"
		ln -s ../libayatana-appindicator3.so.1 "$ROOT/usr/lib/opentabletdriver/libappindicator3.so.1"
		# The licence goes through zlicense().
		rm "$ROOT/usr/share/doc/opentabletdriver/LICENSE"
		rmdir -p --ignore-fail-on-non-empty "$ROOT/usr/share/doc/opentabletdriver"
	]],
		env
	)
	zlicense("OpenTabletDriver-" .. version .. "/LICENSE", "LICENSE")
end

function test()
	-- Upstream's unit tests, without the ones nixpkgs leaves out (the
	-- updater's need the network; the timer's depends on the machine's
	-- load); the installed programs run on the installed runtime layout
	-- and report this version; the generated files are in place.
	sh.run(
		setup
			.. [[
		L="$ROOT/usr/lib/opentabletdriver"
		cd "$S"
		dotnet test OpenTabletDriver.Tests --no-restore --configuration Release \
			--filter 'FullyQualifiedName!~OpenTabletDriver.Tests.UpdaterTests&FullyQualifiedName!=OpenTabletDriver.Tests.TimerTests.TimerAccuracy'
		for exe in OpenTabletDriver.Daemon OpenTabletDriver.Console OpenTabletDriver.UX.Gtk; do
			test -x "$L/$exe"
		done
		"$L/OpenTabletDriver.Daemon" --version | grep -q "$VER"
		test "$(readlink "$L/libappindicator3.so.1")" = ../libayatana-appindicator3.so.1
		grep -q /usr/lib/opentabletdriver/OpenTabletDriver.Daemon "$ROOT/usr/bin/otd-daemon"
		test -x "$ROOT/usr/bin/otd" && test -x "$ROOT/usr/bin/otd-gui"
		grep -q 'ATTRS{idVendor}' "$ROOT/usr/lib/udev/rules.d/70-opentabletdriver.rules"
		grep -q '^ExecStart=otd-daemon' "$ROOT/usr/lib/systemd/user/opentabletdriver.service"
		grep -q '^Exec=otd-gui' "$ROOT/usr/share/applications/opentabletdriver.desktop"
		test -f "$ROOT/usr/share/pixmaps/otd.png"
		ls "$ROOT"/usr/share/man/man*/*.gz > /dev/null
	]],
		env
	)
	return true
end
