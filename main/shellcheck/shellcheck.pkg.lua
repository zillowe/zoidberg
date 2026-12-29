local version = ZOI.VERSION or "0.12.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- ShellCheck from Hackage, pinned by the sha256 of Hackage's index and the
-- sha512 all-cabal-hashes records for it. Upstream signs nothing.
local sha512 =
	"41508fcd9907c6a874f0afff3eca5598dd8b092b500d595898cb06ea617776eacbb737c0916c44a49a7fc8a8efe35349a2d410dca2ff9a8c7941d83f073a0843"
local sha256 = "a82490087c5ab6b9992ad2db05c0966c92a7522e9f3493ff2e416904e44e30e9"

-- ShellCheck, with its manual page (written with pandoc, as upstream's
-- manpage script does) and upstream's test suite.
--
-- Its Haskell libraries are sources of this recipe, as main/pandoc's are
-- and for the same reasons (explained there): cabal builds them offline
-- from a local no-index repository that holds exactly these tarballs, and
-- links them into the program. They are ShellCheck's dependency closure in
-- Stackage's nightly-2026-12-19 snapshot (GHC 9.12.5, as @main/ghc), less
-- GHC's own libraries. Each tarball is pinned by the sha256 of Hackage's
-- index and the sha512 all-cabal-hashes records for it; a Hackage revision
-- of a .cabal file the snapshot uses is a source too, pinned by the sha256
-- the snapshot gives for it. Updating ShellCheck means taking the list from
-- a snapshot that has the new version.

-- The Hackage packages (see above): name, version, .cabal revision used,
-- tarball sha512, tarball sha256, and the revised .cabal file's sha256 (nil
-- for revision 0, the tarball's own).
local hackage = {
	{ "aeson", "2.2.5.1", 0, "b45913ca7f955916428f63586b7972d6b19639d8143976caeb476930dbc5dfd20c21f8d7402e70f43fc59a50aa3cbdc711c23201874588e1498848ca375b099a", "ea82d650c0bbd8877dbf13a03b9baae3be7ed4a65f4e8cfe5b4eacb4f5beae75", nil },
	{ "assoc", "1.1.1", 2, "3cfcfe84d755dce076c77f2a415bb1a69f80739c3494b9c262fded8861dfc73cdff2fdce15bf476d1a5a94cff7d9def5027b21042bb1d36f73fbd1255df79e49", "231149b7fef09f5dd95af51228615e3b296dbd0faadeca053e0644a4b13b0ff6", "766b1040eda5255bfcf10e1a9859c06d0ed6ad0e2ac87ed915bb035574d10ae4" },
	{ "base-orphans", "0.9.4", 0, "32af9cf55fd126621bea6d704ab4be8b6b09625e3b47e9e669bdc6fbe968390927e5d32926a72dee66d7e99c546f9795b873fd866af7ad6fa648e1947088ec97", "08cc283a31350f7bd28b2a5d31af693ee337f2593d3e7222999b72dd4954c72b", nil },
	{ "bifunctors", "5.6.3", 1, "a6d11e1b36fefa3687f4d6cf40a6317a6d4fe29a6f774f702211c72272fb06dec84ffca662393abdea51692c57481cdc4fde05ece208f8a9add9fced55d19534", "ad7a357f022f4c780c505040d73f1c06a4fd697b4a0bab6123bbd73b55d8115c", "58f1d66db71ed9dd70648eaca1a0986b29354b3a69b5bfd729ce1a896766466e" },
	{ "character-ps", "0.1", 0, "848e9ca6a06316daf20dae36e924ba6e186eeb4115b07fd94ff61f01a58ff4e95a45f34482e8db292c80207714bfc8c1612e45de329efeb06c72b30dbb28a73e", "22de71fde38b236d3e9168a832b5e1e75d1fb4f4028667bdf747b3b4c8c1529c", nil },
	{ "comonad", "5.0.10", 0, "0d9cfbf05cda5952cae159bc60ca74a4e29a3b152fc1eace4e6c1e18cd9f2d83731eb175a72bf655ef084568ef7a9a909beab4349b87373f1e179ff9ead3332a", "e9739df2bf5944958062a4ea73bde3bf35c0879cee0944edf7f05bebf993f9c1", nil },
	{ "contravariant", "1.5.6", 0, "f6d6e7216fcbe21c0f7727ff7087e14547d383c8d8d021dc3c0e5898bfd0601d3917cf3d03234ada9737809cb4805508a7c2768881c731e2537e10982cbcf83a", "65f3260354ee5fd1f2c7ffc54cff99d22b794c254f053734979ad37820e6efe3", nil },
	{ "data-fix", "0.3.4", 2, "108051feb64062526aaec0792bc0a81f5c79a11c4d7995647837f5f1e7086afec1c80804c1485123b08c2206d8a5fe9d11a5d30fd31477f201a545f240a2c744", "8df052d18c047ab9e9200536a8799b5af3997ebecbbb091a7384b6be8416ab37", "200360c49cc81cf8b8bbdf49afd4aee03fffd09d3395b080a7e7c65fcf01d313" },
	{ "Diff", "1.0.2", 0, "93b693e1117aa45d7c168d592b44feea49337f8f6df13e6f6910b6676b8aff1f7b3d67dab2e24254af238a61eb53603a8665c23f233d0dc4f59ca10d194c82f1", "cd7e26d3d5ebf7f2c1a7525aebe251fbcbffee2a6362db634b4be23b9e354d85", nil },
	{ "distributive", "0.6.3", 0, "59cbdfd873746be57ba947b3e19999f274374734e2ab23ac40705d34bf7d877d08a8682635074d6bb5b68f1051578f6f08a70329f8cd249c3e7a4390f102be2a", "aeeb028a23db9f9b073e24a6bd766b79b9d58c2b407b06bf33296c27e9264baa", nil },
	{ "dlist", "1.0", 2, "8985b9e775e8d99c3d8cf59eabfb7ed13c395482186b086831a79afea9b980ee59e386856df82dcc030f430be55cc95fa057e962776fe37a371e8be5ae19abef", "173d637328bb173fcc365f30d29ff4a94292a1e0e5558aeb3dfc11de81510115", "854727594c5a816ab3d10f15b1bc4fedaf9e3f7d1ef517a2bb9011f29ba261d2" },
	{ "fgl", "5.8.3.1", 0, "bc924f04c31884b526021e11143d8862bc52e1c014cef7881eae427c4a2f1f227617dcc16fcf30f840683c0757b028fce46b1c24b56d0544c3f328ed834aaa4b", "02f71384d3f286f8473a58c55ed3ca040f4d142ca4badf5c024ab077bc40362f", nil },
	{ "hashable", "1.5.1.0", 0, "7ab5ec0919d58a0ecc30895b635d6cf31563cf5a0058ef3ed40de79a9152e281828e4767158457c303372911bb63a242762b3b46cbe12ae31b85ba927135cebf", "ed0b7c10ce92c9ffe45420dadc38c6d39db486ff3633ff13567cc9f75f79b112", nil },
	{ "indexed-traversable", "0.1.5", 0, "54354f819258fe547e7857f6f0d7332f513eb29cce6f13e906495f4efbbd4a4ac4a7467629d7a2cc1cd8f77fb0012eb33997c505afac4d9d35955d17a31ba6ba", "6423597d3528ac66c54beaab9f5408429c0a29b8cb98c45a1645f255aef7fef0", nil },
	{ "indexed-traversable-instances", "0.1.2.1", 0, "89e18985a5bd21533cdea792341ade0bf58b553421f354275bc4a50dc4549ff25807bf5300ee1763f5a535a50e9ce0b53a8cfa8cc845dfa269257a7941b404ee", "e69d41f23a95463c2e03aee03374a4f489c72f7bf235be251499c4cca9411fec", nil },
	{ "integer-conversion", "0.1.1", 2, "e702254eb5932900571159483d93876a8e4b372a2a9f9698d4640c35ea8354bdef9555e1b89c18689fd4c238fa6810592c7f709bfa17125e9a1b3dcfbe9ff864", "c18164a048073310f6353ebc64c9037b52a4b8299963ce05e027bcf60e22155a", "123d1b088404f0976500c68d8105978aa2e32908ce5508e32aebd237f0447c9f" },
	{ "integer-logarithms", "1.0.5", 0, "9a3ffe8ad811d1ac743fcff9c4270e62d46e2c0dab11b0af381bd09edd627b6ef31933ae430e196f1009dfefd7819ee2bfa1a891a09ed78a2b93febc2d7a0e36", "66dff6f1f778fe1ec689139fe125cd4e6a95643734c651c891eafa2c50669459", nil },
	{ "network-uri", "2.6.4.2", 1, "999e94a3053a101d1dc737a26ff93f832040365e949805b1ff5327ade9ab63d20f686c9f1bb3544d6d22c7c6d0b10bfcb64b30aa226d74ed6ad8bbb28fce6c0f", "9c188973126e893250b881f20e8811dca06c223c23402b06f7a1f2e995797228", "6fffb57373962b5651a2db8b0af732098b3bf029a7ced76a9855615de2026588" },
	{ "OneTuple", "0.4.3", 0, "ac5b4c6c74c83a936ffb6bcf9f061bee08cf2c8047d49280530644cbf1d7c44755c9d50451963c269fa16ba1c62ca72fea8d7e5481bbf74f030f73d0ba22d482", "643d1f48e63480ac6d03a8f0ab5976d66527c9b42b1fca81d1bf373d10099c6b", nil },
	{ "primitive", "0.9.1.0", 1, "e57face42b62a6ae552ad2f3a20251bc7e4913d7114355535f1581899da9c45d33b27976fc09670452dbe870b3bac00d0831c0556756ae831c9121769b7e6a05", "44b4de41813c7bc5db8a57f87c3612a069b65086946268ba165097252ebd3d76", "756b222c715bc6ef5ba81fa69cdbaa20c5c53beb6f16f174b8bacc93a6d239f0" },
	{ "QuickCheck", "2.17.1.0", 0, "1dcd38a9909521e0d558a1e09c60da5b376bde7d98d1f9b4a709a560d477a746bba93424d8086d082d04ef340f05f2c5b2ad0530228c81fb94a468ee7bd5bf8a", "0830434f54629d4d2f4751059556c94f9b3980fdd5466a7a19334a630c7b7937", nil },
	{ "random", "1.3.1", 1, "89fdc918a18aa416bed3d6344f181f948e17279a85406c5324d05ad2d9b76012e364e63100b887b49596585171b8ee29c4fe85435934bfd394e4f972231bba1c", "d840ac83f265b0cfa2a678f8ec78627eb50cf9be2f067c52c8a4239c29b71a35", "f64d1dbe08731d1b34fa604d6581f82d3b950b96be407b94fb542b166200ab28" },
	{ "regex-base", "0.94.0.3", 0, "0e353ceea13906f0d05d71df50dbae5416c66e23357f688da4d6122385b1d584a8bf4fb580e150fa84da84a658d64ec6fcf1c7b819614768c545ca3bf5168d08", "e8ca2dee598c790dd1c1c4359bdd1e495d9b881f5aa1f539c22f0dd5563747bf", nil },
	{ "regex-tdfa", "1.3.2.7", 0, "64aa3b6859beb84b07cd1c95b60626e3e85751288ea4a791578dc78a8e79e561bffb4e9238b7282c05dc640b0234280b9a7e68ab6c1c0251f70990ba8b433eee", "909b50d0cb703bbd8f0e627eda5d7101bcfc7c373205b2e1a2187e9accf9a862", nil },
	{ "scientific", "0.3.10.0", 0, "f6de29006f9b3726f8ec3477a2e1d25b59bf982a4097027794329df037c45e5335ac17965e8e9cb9b05b63c61cab42842a88c6741c8fa8924875b01a8aef86a9", "1d096837ba690ca3712f243472bc9fbb17574f8f29f4caf391a83739401c9016", nil },
	{ "semialign", "1.3.1.1", 0, "f5f2b80b96b9bb142bc16c29ba42c2a30b5cfc45f929f97468077a051f11d1e30c94123f183124d5ba0f03e2a02c8099d1979c1fc561f805d3ac99c21e06364d", "8ce1f72e7f259422c3af72996e2656ca4a5d69828cad9005ba571b9447607a08", nil },
	{ "semigroupoids", "6.0.2", 1, "2b1491278276bbccab3b834d64c7f2b3d882224297b45111e1c35360a98f59eb399b3c5ff1061578399b57c3241c7ad849acfcf6c0bf5b00b3a7cc28b9624458", "e48258e49542245ef6c58d7f419a83d1d1ab91b013d92c3b5c8c7c048daaa12e", "52c5a346fdf74380618f67ff784989ef9078498dbbdff09e4d8e2fed20202e2c" },
	{ "splitmix", "0.1.3.2", 0, "56ce1e6a8cf17df4c5f808dfc78f74d35f477c43a23155546ed089d99c87c0bd98e2084bed85b750d451b1c5f46920a8013c3736da55a9336332c5dfba3b768e", "a61d4e8b30f5a16526d7d31171b674ae7924d2207f378060d13363bd8794de8c", nil },
	{ "StateVar", "1.2.2", 0, "d4330b43471ed73e2c70e0686575f7987f617ae1c03d9d5b0ea89d5ec55be2470b6d917e4ecc6d52c4d46fc8afbeea16194667815ce0bbecb1f637d7277f86e6", "5e4b39da395656a59827b0280508aafdc70335798b50e5d6fd52596026251825", nil },
	{ "strict", "0.5.1", 1, "059e94e8d21ef66b852515ee80daebc32e9de28af786f8ec65badb584ff67d59d603a699980ac84d46ef5fe3ceb048d6e968881ed9d82b5cb0efdb8833a64cc1", "77719280c2a86312e748227bfa732eeaae0e7df48d57acc3c2e5b7b07afe2f8b", "58c373b7c7748cbb4a5a6c8c15073f99a1c10a9a9bb6894ac33f43a5cdb901f2" },
	{ "tagged", "0.8.10", 2, "6c3dbfe6fa1a7a4b8987d320cea0d59922da2036ffdb7fc43331ca8dfd7a8b078f4600eda85bf84ab6c4b229b889b0fa6368f5dbdb57bbe16836fc6d6378159e", "17ef791eb4caf314a3b4b158827a0f1f4b695c2a24af0875f09e3d8c10f56c5d", "435d941c96a187f55b27803ad08ac387f5ec89f11e604f3cd7c959c29136dcd6" },
	{ "text-iso8601", "0.1.1.2", 0, "9315c23e2296c9f8fcbc72369a5db43879aada3961c865db3903bac615e8cd2c43306d9da71d467b8f57c4f9a053410d3ee69b449d32dbe77a8d0804f42cccbb", "ddbb13aec70a2fd54c7a25bf85e38a467d0d5599980d21f4925b3c706f8f7398", nil },
	{ "text-short", "0.1.6.1", 0, "5596b32ebd55e516cdae835136a4b6efb0b45c8304aecdc3933872ee5c3455bda32363dad5db9f878171deb0e2e9ba35f1182fe52c289b895dcbc07061ae8fce", "83669f402354274fbcdc75126443af733267b955e451f72c0c6d86ae8da87416", nil },
	{ "th-abstraction", "0.7.2.0", 0, "efd64e297fb3705c55c4df8f754f91bb90a8a0636eee1f6279f48231b9b390d115ca9ff63c7bf7d7b43d1b955ced078ef16634f1bcb1cbc22327d742f811c56d", "946654bcd8ea2dff7d0058061861a8c898be9addf20c92d3cfa53b679e737622", nil },
	{ "th-compat", "0.1.7", 0, "ce18d49f909353d97753d3d10025b1e2eec0452323b5d7c0b95904ba7c6b5506ab747ccfb0cc03a1379d52740c40eced1588b58b5cc093e2395da6ff534dc08e", "9e26f12230d38ae56dcf94f8c139799dc3b7376f3434d35ce74847a0a24fd5ff", nil },
	{ "these", "1.2.1", 3, "591f19347600b12b88e24a426f22707ec6b55b28ac451dc20fa1a7a9343c0278ac8130014a0224bde48ad26aa0b93f7ea745213174e7195d5afde251397641fa", "17d6d933365edabf801a16842c1403bdd37cc5300faa2fcca980decdab22e4de", "ba1aec9a502eb2b3f90ef254f420468a3c4e5b9b7e8324e3ddc7035143c92640" },
	{ "time-compat", "1.9.9", 1, "cf4926f53448580ec8452ecdf12e31a9dc5f4641ca82690d66a210deef04cc6f3f37482cdc48eb19f06cd35f467c02b955b208b35a2756ccfb4c9e93ccbf072a", "90fadded53cf9c15855eebf809e9536af8f85d00e32b82f7c8b506d2fadf7c25", "0c291e0c3c87ee08b2517107b62901b102a040dc86203b53bdf07a96ff5632e0" },
	{ "transformers-compat", "0.7.2", 0, "9bcc4b5aebbc6ec0b05ac8499ec79102e766ae8c2c919343f7d20ebb451fedb3a00647dc0baff5e998dd0b67f1ffbe725a14e0abf299a6b2656c219f8330856e", "b62c7304c9f3cbc9463d0739aa85cb9489f217ea092b9d625d417514fbcc9d6a", nil },
	{ "unordered-containers", "0.2.21.1", 0, "3b85cde5f9c6dd0cf9515ad19a909a6317d7efdf8e34b0f4f7de3509eefa915aad1aa45264cb65d6a938ce3a92459cd8c21c288c783aa25b631ff9685c96d7c5", "e8ac23020ac14c7f87e8f6f104fe3969c22d4c18e41f5f6270c850b9c03a279a", nil },
	{ "uuid-types", "1.0.6.1", 0, "9f67801b6bebd29c7c6e305c322e13c7c702a3b290a1aa436eeaa7d32b51337a9746f086496e8c11cdc9149bb575aa9b8d5a2f075121525909b3f123ee33c453", "9f00f278b9711104b6acc1404d9f0d45c1183b4987cf9c07403bebc05c0c3024", nil },
	{ "vector", "0.13.2.0", 5, "d52ad78c8859284bce141254f6a29b0e0175a9db8c15505bc0e35fed1b9027736ad00a42f55d465c81b4738be67c6655cc11276ca85af3c740f55c86708e15a3", "28f203c786cbf8ac6dc3fea3378ec36f34173d505fb4a1dd60fc8418ad91c423", "3ec12de580ee31ceac89b314fd00b5057ed40198c0b3d9e9dafa54c1941e6942" },
	{ "vector-stream", "0.1.0.1", 4, "07562f6feefcff34c09b853ac0c379122edda0b8c9dc0e843e6f076a08cf61559a9acf0fea164cd211cfa27b8a0a666b87bbfd7c631437e637093387829678cc", "d0f507334bdea5431a2f07f525a97f29e76522c32210f5de6d5a2b4f1d42bf7c", "483be6df13c72169a917640589666f9fece7bea9fa13fcd41d052dab37ea289e" },
	{ "witherable", "0.5", 2, "2f82f0b85928666a6ae24c08030ecfe4c9d94c87ae118e29ac8de73b7d7e9c9bccada0be40762ebd752864d79c3b862101f2ca7e59bd189d47ca6a67fae2d410", "48434cc1e465b13cbc0133a90c3ec0d827c93b77ce95807fe0a38b65f4918cd1", "a5600431df5d297f098c322c7fbc2ece804e44ade0bb2022a838de24604d6275" },
}

local sources = {
	{
		url = "https://hackage.haskell.org/package/ShellCheck-" .. version .. "/ShellCheck-" .. version .. ".tar.gz",
		sha512 = sha512,
		sha256 = sha256,
	},
}
for _, p in ipairs(hackage) do
	local id = p[1] .. "-" .. p[2]
	table.insert(sources, {
		url = "https://hackage.haskell.org/package/" .. id .. "/" .. id .. ".tar.gz",
		sha512 = p[4],
		sha256 = p[5],
		extract = false,
	})
	if p[6] then
		table.insert(sources, {
			url = "https://hackage.haskell.org/package/" .. id .. "/revision/" .. p[3] .. ".cabal",
			name = id .. ".cabal",
			sha256 = p[6],
		})
	end
end

metadata({
	name = "shellcheck",
	repo = "main",
	version = version,
	revision = "1",
	description = "Static analysis tool that finds mistakes in shell scripts",
	website = "https://www.shellcheck.net/",
	git = "https://github.com/koalaman/shellcheck",
	-- ShellCheck's license, then those of the Hackage packages linked in.
	license = "GPL-3.0-or-later AND BSD-3-Clause AND BSD-2-Clause AND MIT AND ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vidar Holen and the ShellCheck contributors",
		website = "https://www.shellcheck.net/",
	},
	bins = { "shellcheck" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	debug = { sub_package = true },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "shellcheck" },
		hints = { dnf = "ShellCheck", pacman = "shellcheck", apt = "shellcheck" },
	},
	tags = { "shell", "bash", "linter", "haskell", "cli" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@main/cabal-install",
					"zoi:@main/ghc",
					-- the manual page
					"zoi:@main/pandoc",
				},
			},
		},
	},
	runtime = {
		-- The Haskell libraries are linked statically; the GHC runtime
		-- links GMP, libffi and libnuma.
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/libffi",
			"zoi:@core/numactl",
		},
	},
})

local src = "ShellCheck-" .. version

-- The Hackage packages' file names, for build().
local function hackage_ids()
	local ids = {}
	for _, p in ipairs(hackage) do
		table.insert(ids, p[1] .. "-" .. p[2])
	end
	return table.concat(ids, " ")
end

function build()
	once.run("built", function()
		sh.run(
			[[
			top="$PWD"
			# cabal's own directory, the repository and the project, in the
			# build tree.
			export LANG=C.UTF-8
			export CABAL_DIR="$top/cabal-home"
			# The local no-index repository: the tarballs and revised .cabal
			# files, named as cabal looks for them.
			mkdir -p "$top/hackage" "$CABAL_DIR" "$top/shellcheck-project"
			for id in $IDS; do
				mv "$top/$id.tar.gz" "$top/hackage/"
				if [ -f "$top/$id.cabal" ]; then
					mv "$top/$id.cabal" "$top/hackage/"
				fi
			done
			# vector also has a public library of benchmarks, whose own
			# dependencies the solver would ask for.
			sed -i '/^library benchmarks-O2/,$d' "$top"/hackage/vector-0*.cabal
			cat > "$CABAL_DIR/config" <<EOF
repository zoi-hackage
  url: file+noindex://$top/hackage
jobs: $(nproc)
EOF
			# ShellCheck is the project's package; everything else comes from
			# the repository, with Stackage's flags for the snapshot.
			cat > "$top/shellcheck-project/cabal.project" <<EOF
packages: $top/$SRC
active-repositories: zoi-hackage
constraints:
  hashable -arch-native,
  QuickCheck -old-random
executable-stripping: False
library-stripping: False
package ShellCheck
  tests: True
  ghc-options: -optl-Wl,-z,relro,-z,now
EOF
			ghc --version
			cabal --version
			cd "$top/shellcheck-project"
			# (Not --offline, which refuses a local repository's packages too;
			# the configuration above names no other.)
			cabal build exe:shellcheck test:test-shellcheck
			cp "$(cabal list-bin exe:shellcheck)" "$top/shellcheck"
			cp "$(cabal list-bin test:test-shellcheck)" "$top/test-shellcheck"
			cd "$top"
			# As upstream's manpage script.
			pandoc -s -f markdown-smart -t man "$SRC/shellcheck.1.md" -o shellcheck.1
		]],
			{ SRC = src, IDS = hackage_ids() }
		)
	end)
end

function package()
	sh.run([[
		install -Dm755 shellcheck "$ROOT/usr/bin/shellcheck"
		install -Dm644 shellcheck.1 "$ROOT/usr/share/man/man1/shellcheck.1"

		# The licenses of the Hackage packages built into the program (those
		# in cabal's build plan), each from its tarball.
		python3 -I -c '
import json, os, re, sys, tarfile
plan, repo, dest = sys.argv[1:4]
units = json.load(open(plan))["install-plan"]
ids = sorted({u["pkg-name"] + "-" + u["pkg-version"] for u in units
              if u.get("pkg-src", {}).get("type") == "repo-tar"})
if len(ids) < 25:
    sys.exit("unexpected build plan: %d Hackage packages" % len(ids))
pat = re.compile(r"^[^/]+/(LICEN[CS]E|COPYING|COPYRIGHT)[^/]*$", re.I)
for i in ids:
    with tarfile.open(os.path.join(repo, i + ".tar.gz")) as t:
        members = [m for m in t.getmembers() if m.isfile() and pat.match(m.name)]
        if not members:
            sys.exit("no license in " + i)
        out = os.path.join(dest, i)
        os.makedirs(out, exist_ok=True)
        for m in members:
            with open(os.path.join(out, os.path.basename(m.name)), "wb") as f:
                f.write(t.extractfile(m).read())
' shellcheck-project/dist-newstyle/cache/plan.json hackage "$ROOT/usr/share/licenses/shellcheck/hackage"
	]])
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's test suite, then the staged program: it finds an unquoted
	-- variable (as text and JSON, with exit status 1) and passes a clean
	-- script.
	sh.run(
		[[
		export LANG=C.UTF-8
		(cd "$SRC" && ../test-shellcheck)
		s="$ROOT/usr/bin/shellcheck"
		"$s" --version | grep -qx "version: $VER"
		w="$(mktemp -d "$PWD/shellcheck-test.XXXXXX")"
		printf '#!/bin/sh\nrm $1\n' > "$w/bad.sh"
		printf '#!/bin/sh\nrm "$1"\n' > "$w/good.sh"
		status=0
		"$s" -f gcc "$w/bad.sh" > "$w/out" || status=$?
		test "$status" = 1
		grep -q 'SC2086' "$w/out"
		{ "$s" -f json1 "$w/bad.sh" || true; } | python3 -c 'import json, sys; assert json.load(sys.stdin)["comments"][0]["code"] == 2086'
		"$s" "$w/good.sh"
		grep -q '^\.TH' "$ROOT/usr/share/man/man1/shellcheck.1"
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
