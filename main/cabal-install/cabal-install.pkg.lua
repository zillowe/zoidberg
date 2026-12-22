local version = ZOI.VERSION or "3.18.2.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")

-- cabal, the command-line interface of Cabal (Haskell's package build
-- and installation tool), built with upstream's bootstrap script
-- (bootstrap/bootstrap.py in the cabal repository), which needs only GHC:
-- it builds cabal-install's Hackage dependencies and the Cabal libraries
-- with Setup.hs, in the order and with the flags of upstream's plan for a
-- GHC 9.12 compiler (bootstrap/linux-9.12.4.json; there is none for 9.12.5,
-- whose boot libraries only differ in patch versions). Arch Linux builds
-- cabal-install against its separately packaged Haskell libraries; Zoidberg
-- does not package Haskell libraries, so the program is linked with them
-- statically, as upstream's own builds are.
--
-- Sources, all from Hackage (none is downloaded at build time):
--   * Cabal-syntax, Cabal, Cabal-hooks, hooks-exe, cabal-install-solver
--     and cabal-install, the repository's own packages the plan builds from
--     the source tree ("local"), taken from their Hackage releases instead
--     (cabal-install-solver's latest is 3.18.1.0, which cabal-install
--     3.18.2.0's ^>=3.18 accepts): sha512 and sha256 from Hackage's index
--     (all-cabal-hashes);
--   * every other package of the plan: the tarball's sha256 is the plan's
--     (Hackage's), its sha512 Hackage's index's, and the Hackage revision of
--     its .cabal file the plan names, pinned by the plan's sha256;
--   * the script and the plan, from the cabal-install-v<version> tag, pinned
--     by sha512 (upstream publishes no digest for them).
--
-- Installed as Arch Linux installs it: the program, its bash completion,
-- and (new here) the manual page `cabal man --raw` writes. Upstream's test
-- suites need the network and a Hackage index; test() runs the staged
-- program without them instead: it builds and runs a package against a local
-- no-index repository.

local tag = "cabal-install-v" .. version
local raw = "https://raw.githubusercontent.com/haskell/cabal/" .. tag .. "/bootstrap/"
-- The plan used (see above).
local plan = "linux-9.12.4.json"

-- The repository's packages (see above): name, version, tarball sha512,
-- tarball sha256.
local cabal_packages = {
	{ "Cabal-syntax", "3.18.2.0", "bfb965f7a82e0c6016e17ed78a7e42e8ab86841d4c65fd604009e5dc4344af238ac5064d391fd52bca3c78bc2635d9788217a2b1f14ab3489bed750a8c1d9be4", "c91ad90715e024b3aa456012bf53a52900a4472566843bcdd3496aefb23618d2" },
	{ "Cabal", "3.18.2.0", "3c3668d1ebb5f81ab246e6089a7171edefb3807c29ecd1ec9fef41c362db85224afeb3e657c8579f10d5362befc5005b2769e29a4f42ad595ba65bfef8884e63", "0da948608f6bd6b37a1cd35990068ac390e3b192841677413757244cc3ff79ff" },
	{ "Cabal-hooks", "3.18", "a2551a32c0cbfdde35f5250be353684d57b4d3500a3bb930a2589c8fa24853c0cc37962f82026c64cda6e9490a81f8449e3514ee6a8601330e7c76c0745897e5", "dad10fa37f6b7423bb4641d1f14f375e58a538aeb59c7aa6f78e22743fd7b471" },
	{ "hooks-exe", "3.18", "474e94bb737957e00629213b0bfb8cdb793cbf48a585aad0a33e6993679490bcc3ac2f4d632aa36af3aff7563d6d5ec9e1650d017f32a193b0e1732cfa6b273d", "2c48bba920f57d59850ab3f9e723c3efc9e98010954a880726e499d4d5d7784c" },
	{ "cabal-install-solver", "3.18.1.0", "3ad446ee62127c644e3a4d238dd1317a702abb878a181aecfdfaf87642107775edb3de79a5190ab15e42ae0e749c3d2d9b4251601872737684e72873e35c21dd", "c6cb1247a8a5ddd65fb340a39a85751ad9caad0811bd3c1add734dfcd0592cc6" },
	{ "cabal-install", version, "38a91cb6356618fc87df06d0b939f715e86aa35997e72f775ba49fa75b51b986e033a1e521ae09591f5bbcaf3d92adb5737bab69895ece0c9cc8f5d7ea7272d7", "1d55fea99bf82b2f4a2ae51bd47313167048ba05aac6290a30752d91cd5f7cb8" },
}

-- The plan's Hackage packages: name, version, .cabal revision, tarball
-- sha512, revised .cabal sha256 (tar appears once: the plan builds two of
-- its libraries).
local plan_deps = {
	{ "alex", "3.5.4.2", 0, "a70c2781b5635f32563b3fb0cdbcf18af82ee9cb091c1e2c4d931bf99285f85b0f28a16371b813bc37e566001e536ff83b90394e659bc5d67e924972d6cacf52", "8db1ce2ae03edd217c408206980e8b3fce7f00b9d4b99f3e3e83b35525d94074" },
	{ "process", "1.6.30.0", 0, "d07e26a1627550e7b50abe5480eddd0072be58951293dca1741bbe315d8aa857e13334b96b465b70687ea21f59fb3a4e0a868198c7f85fe1a9b6c58d01fb66ef", "b74eed77eb3237c4ab6a39f08bcce4712b4486b091712ee20e92c8864f1e80a0" },
	{ "hsc2hs", "0.68.10", 5, "efcaf77e352474e4b4d5c28d71c39a71b05f9a62e0e047d14e5070ad816b99bbc8b64e40dda73f31f35738dc40bd88064ab5f9f18ac58459fd050bfb92f093db", "39b25fd929b02b01a3fe59fec7ca8b2da6f0f9e282276b7a84e63a4702c4d725" },
	{ "network", "3.2.8.0", 0, "9f16b3b69f5c9d34a1cd9313f6ac0e338fa87652d7124f47a68d434a94a761ab645652261c5525ebff17904cc1d519b61aa40fd88113398bedca2232c090f2ef", "c6f02f2626d1d83b3e3521fc2a9832c366e31dd391cb8478bd2d83528459e786" },
	{ "th-compat", "0.1.7", 0, "ce18d49f909353d97753d3d10025b1e2eec0452323b5d7c0b95904ba7c6b5506ab747ccfb0cc03a1379d52740c40eced1588b58b5cc093e2395da6ff534dc08e", "449be09a4e3f46ea4645700c026624c4b6f066f508187326c284dbdea8884bc9" },
	{ "network-uri", "2.6.4.2", 1, "999e94a3053a101d1dc737a26ff93f832040365e949805b1ff5327ade9ab63d20f686c9f1bb3544d6d22c7c6d0b10bfcb64b30aa226d74ed6ad8bbb28fce6c0f", "6fffb57373962b5651a2db8b0af732098b3bf029a7ced76a9855615de2026588" },
	{ "HTTP", "4000.5.0", 1, "a2bf4c2da0f5472d936c7fe51abbbd2bb95dfe9a8fb1aa36e2d687cb7944b901a3f7cea0bdcdbff701c27543f07148575d6db9a3121b4a01a89fa00de423f1a9", "4cf03628597ffc2f3760e3da25dee116a64cfea26013d75dc386c98aecea5f6e" },
	{ "hashable", "1.5.1.0", 0, "7ab5ec0919d58a0ecc30895b635d6cf31563cf5a0058ef3ed40de79a9152e281828e4767158457c303372911bb63a242762b3b46cbe12ae31b85ba927135cebf", "140fc5adad166f7b527567cbd26ff481e8da4a66bdfc84be3ddf28dbeb66f275" },
	{ "unordered-containers", "0.2.21", 2, "b54ebd840d40e92baf303cd2867d7592d3f3f839aa5986c6277014775db4157fab6cae58f92ff32dbd5cc75dfe626b17c5849259397643aa7149484d60acae22", "c5de1fb3377ed3c5f4cd851a771d1acc5c37d2f6bef0a499295c0e8857da5605" },
	{ "async", "2.2.6", 0, "eecbb9b44ae2a04716d0e6029637eb01b58c58d29e2e5daefc148f634d202f14c2cb06e68d0e0a4a9b9382bf49be57dcb424e37cd783ee879baa604848bf1ce1", "45d5587d8a348a7e2b3f04de963fe633db49b49cde10ca1e6f834bef3baecee9" },
	{ "atomic-counter", "0.1.2.4", 0, "b0bcc09026469d4ee3bd4865e5abc0c39e901f3804ef00a7dc262250abd89b4bea62336a989564840bf11d4f7a6098b1ce3a2f54a9900fdc2647331e73bd4eb0", "51c0178c727ef4ccd694514c0a44369eb8593ae83dde42bc5fb5c89d5b4c60b5" },
	{ "base16-bytestring", "1.0.2.0", 1, "61e483c08f3cd81c0ffa891bd6f4aa5ff222d8184880deb5aeeae8184bd6efdbb373ca6bece2cd597490492107c91a2f4fd6ca9c71c712e298bce7418b9f7135", "a694e88f9ec9fc79f0b03f233d3fea592b68f70a34aac2ddb5bcaecb6562e2fd" },
	{ "base64-bytestring", "1.2.1.0", 1, "730d5fd7bd1cf90792d0eea75de1fd333c6cab73f4d178db6d3c7006d77f222734a53bb10ef3a296862ca31338e2ae387acfdd44b119014cff7a0a13362e6e96", "45305ccf8914c66d385b518721472c7b8c858f1986945377f74f85c1e0d49803" },
	{ "splitmix", "0.1.3.2", 0, "56ce1e6a8cf17df4c5f808dfc78f74d35f477c43a23155546ed089d99c87c0bd98e2084bed85b750d451b1c5f46920a8013c3736da55a9336332c5dfba3b768e", "a557cff65eed1f70f3a3b468423cd58e7a9a9564c5cc00c76a13de64dec9bcbd" },
	{ "random", "1.3.1", 0, "89fdc918a18aa416bed3d6344f181f948e17279a85406c5324d05ad2d9b76012e364e63100b887b49596585171b8ee29c4fe85435934bfd394e4f972231bba1c", "0b4f649c3e78713b2ccad1535251ee34b148237fb2229d7058c2b1d9ccc324b8" },
	{ "edit-distance", "0.2.2.1", 1, "67d19c9f5712191f88641d32ff0b84aaf05c2acd71cfa81a17675690ac9076b34aff687afa8501f8b22ddcece12a439e053265d14b70dc155b0e08406050fdd7", "4d33a49cd383d50af090f1b888642d10116e43809f9da6023d9fc6f67d2656ee" },
	{ "cryptohash-sha256", "0.11.102.1", 6, "fb4432050ab1236fc913ba50949ee52a117b0d74509b58868e8ade69bfc6e89e1379dfea48afc76d8527d4fdbaee9dd1d2dcea4530ba95a42441491df005e78c", "0e9de2ccce261e7a5b027e842f6f47f50eb0e6059a0de98a5479f75aa8164107" },
	{ "echo", "0.1.4", 0, "25fa868be5cbbc96adb4457b0e6a2fb7060b889e0dead9acef21038fd438d1ca1ee3c57ee03d91f75271e97cfea71b1d3589f800af70e15cb8cee6a60e041477", "ccce771562c49a2b29a52046ca68c62179e97e8fbeacdae32ca84a85445e8f42" },
	{ "ed25519", "0.0.5.0", 9, "cd2bb28de905c6d659f80f15e82970a9634c959432c73b6fd3b10ebca42a1ce734429e7ac861d0ab328904d99651a6d2fcaaf4d74ab75a3c0be68607e8f54ce9", "f1550ddbe3b53f1087a035667364011460896cc2b1ff328b521c05ed5973bb78" },
	{ "directory-ospath-streaming", "0.3", 1, "19fb40f1cc11a118aff179671e8b9ab8293538221df2ade1910fa179fa456703e26c5f770df8b01924bf66959636dd7bb0fc1d18ff2b839bfdb0b0052340e50a", "6dbfaeade84d388e9b75cdaa6ffe452a44b7f89321bd691350f41b223e2b1898" },
	{ "tar", "0.7.1.0", 1, "4a69a4fb93dfe98e4ec202927eebff42cc1f2c2dc07d166434382fcf41b0aef21f44424fb9266737f2df4ca161c936ff81152197cb65d3d4d08c6fb05cee631f", "6754dab008f513734cf78a8a2eb80b60f3952ce18fd874a88b42edcefc9030dd" },
	{ "zlib", "0.7.1.1", 0, "5e9a5336ca037bf98c913577c055f024cadb1769d37fd9b8e7200d8ae9b751632c83c3ed9ec5437da3caaf72488349b36c3ac374b76d1a6a5c1c9c1e64146cad", "cf2f8f91b10b635bdaa2c3010f40a5562a06ede24b92d819758e7f1b7d04f9f2" },
	{ "hackage-security", "0.6.3.3", 0, "91ab5d7c40b0a3e5e12072c5b5319dfef758fd1e0aa5578ce083289d39abd26aeed523a12ab3ac8b7701b0d7016155261342e5add92e1b89756a9066d2ee60dd", "745341e6c9b8c40296af055771917c0cbcf6ed54398c69a6fd92ae8535d0f94b" },
	{ "open-browser", "0.5.1.0", 0, "23bd1c52f80d82d7c2d2c3a87ce554436aa309774f921683a90f5ed2e1a247e48eca2b12bb0f0bb0c78c743d6d3e61a2a8efeaa379dd889bc749deda66198e3f", "0dc8dc33b9bba0e025e444355f6c2d806f62a4656446961c3647165f80f0d278" },
	{ "regex-base", "0.94.0.3", 0, "0e353ceea13906f0d05d71df50dbae5416c66e23357f688da4d6122385b1d584a8bf4fb580e150fa84da84a658d64ec6fcf1c7b819614768c545ca3bf5168d08", "d6c0c6d1136f5046207a331114ff4130e70640452096de7719bf03e3fceb7c7b" },
	{ "regex-posix", "0.96.0.2", 0, "595f531a431e6110be4f7cd2525a5a24d1782516dadac0081897a8a4882a182fd2858715012f1d5fb924497e6839598cac80909ef893f2e6ac6f6d7e608b39bb", "faf170ca5073e8d538a7a18f727a02a96f2a36c5fd53a1696263a70ab81bc6fe" },
	{ "resolv", "0.2.0.3", 0, "bcf624aaf08855d827e37803dedda4f50f2f219a1a0d7e957f3a7f90414d3e0356f41954ba8a969a9fb36af5b2c8c2fe797e9d1b1dfe379d5e5508be557a5ed7", "36de637c17bb3a37c8b9c1a66d5c37caa11ed8e7cb42284f0372f3d7d6cf684b" },
	{ "safe-exceptions", "0.1.7.4", 1, "d2b5d10a30a5b61f53c536501d9639d6929f73fa3cd007e7b0cf7835f23d3d2a0d242296d2004590e79a000295892a7e5f14ca54a1ed0bb8909a29ea9fc73a7e", "8bb7261bd54bd58acfcb154be6a161fb6d0d31a1852aadc8e927d2ad2d7651d1" },
	{ "semaphore-compat", "2.0.1", 0, "d606d23020df0eb6b7ae3931410b3fcd479c5e40f8336ca14974861f449012aebc2af5f6494e6c096d6003267c2bf64ea969ed61fa6cf37eb383ed45914831ad", "4f18e702a467ab65a808fdcdd7b88d92cc6c5e277bfd9759d3c361e8b8b0ac30" },
}

local sources = {
	{
		url = raw .. "bootstrap.py",
		name = "cabal-bootstrap.py",
		sha512 = "92d6a6af5b78c6d1ce92df4c0bc6fbd83ba629e57b6187f5fc743d64f3d60dcc9bb770a2b9ddcbff2493af652f15d61c4611ecb92b9db328a649df96d406cf23",
	},
	{
		url = raw .. plan,
		name = "cabal-" .. plan,
		sha512 = "b1a77b342ab7dc7e303a3e8e61ebc931598256d53323a7c82ab764d09d2eb37759333dd305f7cacb8dc3b1e759556fde14a6945e305185fc5c5aa767445c473d",
	},
}
for _, p in ipairs(cabal_packages) do
	local id = p[1] .. "-" .. p[2]
	table.insert(sources, {
		url = "https://hackage.haskell.org/package/" .. id .. "/" .. id .. ".tar.gz",
		sha512 = p[3],
		sha256 = p[4],
		-- Unpacked as the repository's directory, where the script
		-- looks for it.
		extract = "cabal-src/" .. p[1],
	})
end
for _, d in ipairs(plan_deps) do
	local id = d[1] .. "-" .. d[2]
	table.insert(sources, {
		url = "https://hackage.haskell.org/package/" .. id .. "/" .. id .. ".tar.gz",
		sha512 = d[4],
		extract = false,
	})
	table.insert(sources, {
		url = "https://hackage.haskell.org/package/" .. id .. "/revision/" .. d[3] .. ".cabal",
		name = d[1] .. ".cabal",
		sha256 = d[5],
	})
end

metadata({
	name = "cabal-install",
	repo = "main",
	version = version,
	revision = "1",
	description = "The command-line interface for Cabal and Hackage",
	website = "https://www.haskell.org/cabal/",
	git = "https://github.com/haskell/cabal",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Cabal Development Team",
		website = "https://www.haskell.org/cabal/",
	},
	bins = { "cabal" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	debug = { sub_package = true },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cabal" },
		hints = { dnf = "cabal-install", pacman = "cabal-install", apt = "cabal-install" },
	},
	tags = { "haskell", "cabal", "build-tool", "package-manager" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/ghc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/libffi",
			"zoi:@core/numactl",
			"zoi:@core/zlib",
			-- cabal drives GHC for everything it builds.
			"zoi:@main/ghc",
		},
		optional = {
			"zoi:@core/curl: downloads from Hackage through curl",
		},
	},
})

-- The plan's packages: each saved as the script names them.
local function plan_ids()
	local ids = {}
	for _, d in ipairs(plan_deps) do
		table.insert(ids, d[1] .. "-" .. d[2])
	end
	return table.concat(ids, " ")
end

-- The repository's packages, by name.
local function cabal_names()
	local names = {}
	for _, p in ipairs(cabal_packages) do
		table.insert(names, p[1] .. "-" .. p[2])
	end
	return table.concat(names, " ")
end

function build()
	once.run("built", function()
		sh.run(
			[[
			top="$PWD"
			# The repository's packages, each in a directory named after it (the
			# Hackage tarball unpacked one level deeper).
			for id in $CABAL_PACKAGES; do
				name="${id%-*}"
				mv "cabal-src/$name/$id" "cabal-src/$name.tmp"
				rmdir "cabal-src/$name"
				mv "cabal-src/$name.tmp" "cabal-src/$name"
				# The script runs a Setup.hs in each, which an sdist of a
				# Simple package may leave out (as it does for Hackage ones).
				if ! ls "cabal-src/$name"/Setup.*hs >/dev/null 2>&1; then
					printf 'import Distribution.Simple\nmain = defaultMain\n' > "cabal-src/$name/Setup.hs"
				fi
			done

			# The script's sources archive: the Hackage tarballs and .cabal files
			# and the plan (as plan-bootstrap.json). The plan's list of boot
			# libraries is the 9.12.4 compiler's: emptied, as the script only
			# checks that those exact versions are installed.
			mkdir -p cabal-sources
			for id in $PLAN_IDS; do
				mv "$id.tar.gz" cabal-sources/
				mv "${id%-*}.cabal" cabal-sources/
			done
			python3 -I -c '
import json, sys
plan = json.load(open(sys.argv[1]))
plan["builtin"] = []
json.dump(plan, open(sys.argv[2], "w"))
' "cabal-$PLAN" cabal-sources/plan-bootstrap.json
			tar -czf cabal-sources.tar.gz -C cabal-sources .

			cd cabal-src
			ghc --version
			python3 "$top/cabal-bootstrap.py" -w "$(command -v ghc)" \
				-s "$top/cabal-sources.tar.gz" -j "$(nproc)" --no-archive
			test -x _build/bin/cabal
			cd "$top"
			cabal-src/_build/bin/cabal man --raw > cabal.1
		]],
			{ PLAN = plan, PLAN_IDS = plan_ids(), CABAL_PACKAGES = cabal_names() }
		)
	end)
end

function package()
	sh.run([[
		install -Dm755 cabal-src/_build/bin/cabal "$ROOT/usr/bin/cabal"
		install -Dm644 cabal.1 "$ROOT/usr/share/man/man1/cabal.1"
		install -Dm644 cabal-src/cabal-install/bash-completion/cabal \
			"$ROOT/usr/share/bash-completion/completions/cabal"
	]])
	zlicense("cabal-src/cabal-install/LICENSE")
end

function test()
	-- The staged program, offline: its version, then a package (a library
	-- and an executable using it) built against a local no-index
	-- repository holding one dependency, and run. Not with --offline: cabal
	-- counts any repository's package as a download, a local one's too. The
	-- local repository is the only one configured, so nothing is fetched.
	sh.run(
		[[
		cabal="$ROOT/usr/bin/cabal"
		"$cabal" --numeric-version | grep -qx "$VER"
		w="$(mktemp -d "$PWD/cabal-test.XXXXXX")"
		export CABAL_DIR="$w/cabal-home"
		mkdir -p "$CABAL_DIR" "$w/repo" "$w/dep/src" "$w/app"
		cat > "$CABAL_DIR/config" <<EOF
repository local
  url: file+noindex://$w/repo
EOF
		cat > "$w/dep/dep.cabal" <<'EOF'
cabal-version: 3.0
name: dep
version: 1.0
build-type: Simple
library
  exposed-modules: Dep
  hs-source-dirs: src
  build-depends: base
  default-language: Haskell2010
EOF
		printf 'module Dep (twice) where\ntwice :: Int -> Int\ntwice = (* 2)\n' > "$w/dep/src/Dep.hs"
		(cd "$w/dep" && "$cabal" sdist -o "$w/repo")
		test -f "$w/repo/dep-1.0.tar.gz"
		cat > "$w/app/app.cabal" <<'EOF'
cabal-version: 3.0
name: app
version: 0.1
build-type: Simple
executable app
  main-is: Main.hs
  build-depends: base, containers, dep
  default-language: Haskell2010
EOF
		printf 'import qualified Data.Map as M\nimport Dep\nmain :: IO ()\nmain = print (M.lookup 1 (M.fromList [(1 :: Int, twice 21)]))\n' > "$w/app/Main.hs"
		printf 'packages: .\nactive-repositories: local\n' > "$w/app/cabal.project"
		cd "$w/app"
		"$cabal" build
		test "$("$cabal" run -v0 app)" = "Just 42"
		cd - >/dev/null
		test -f "$ROOT/usr/share/man/man1/cabal.1"
		grep -q '^\.TH' "$ROOT/usr/share/man/man1/cabal.1"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
