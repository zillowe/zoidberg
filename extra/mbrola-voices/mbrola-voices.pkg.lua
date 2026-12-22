-- Snapshot version: the MBROLA-voices repository has never published a
-- release; fe05a0c (2020-03-30) is its latest commit. Written as other
-- Zoidberg snapshots are (0+git<date>): Zoi's version check does not take
-- the guidelines' "^".
local version = ZOI.VERSION or "0+git20200330"
local sh = REQUIRE("sh")

-- Every MBROLA voice database from numediart's MBROLA-voices repository
-- (the voices' home since MBROLA became free software in 2018), one
-- sub-package per voice, all installed by default. Each voice is laid out
-- as the AUR's mbrola-voices-* packages lay it out: /usr/share/mbrola/<voice>/
-- holds the database, its README and its licence (and phoneme tables some
-- voices ship), where @core/mbrola and eSpeak NG (@core/espeak-ng, its mb-*
-- voices) look for it. The voices' test phrases are left out.
--
-- In extra: the databases are not free software. Their terms (the
-- repository's LICENSE.md and each voice's license.txt, or README.txt for
-- en1, fr1 and fr7) allow use only with the MBROLA program and forbid
-- selling them, but say that "when no charge is made, this database may be
-- copied and distributed freely, provided that this notice is copied and
-- distributed with it", which every voice's own terms repeat; Zoidberg
-- distributes them free of charge with those notices (zlicense), so the
-- built package is published as usual.
--
-- Hashes: there is no release archive, so every file is downloaded from the
-- repository at a fixed commit and pinned by the sha256 in the AUR's
-- mbrola-voices-<voice> PKGBUILD (each built from 6fa9693, 2019-09-09, but
-- ar1, cz1 and es3, built from fe05a0c). Nobody publishes a sha512 for
-- them, and nothing is signed.
local c2019 = "6fa9693c09bc98f21a519dd9460340db964bacab"
local c2020 = "fe05a0ccef6a941207fd6aaad0b31294a1f93a51"

-- Each voice: the commit its files come from and their sha256 values.
local voices = {
	-- An Afrikaans male voice
	af1 = {
		commit = c2019,
		files = {
			["af1"] = "9760046e3f2b007f8c0279d321e5e934afaa8cfb7ec075241108a0e8f3730c7c",
			["license.txt"] = "18ffabda17523165f6560d6fd52509934701c1dbb2796c8110abb29832faf6ef",
			["README.txt"] = "567baf5274075109201f08b24355fcf64d6f7f3d4b33e5b6010cbc2cd849a6f2",
		},
	},
	-- An Arabic male voice
	ar1 = {
		commit = c2020,
		files = {
			["ar1"] = "4bf5dc3769c1e9431e80dd59e5014dc524c34db0797769062e379fbc4faac4b1",
			["license.txt"] = "49ff1ca6cb2ef383623db54aad96a60b02b862394d851abca0e514ab13065ad8",
			["README.txt"] = "053ea21f94ddc8c9705496e92618052cde9111bd11f568553d78ce4651e4320f",
		},
	},
	-- An Arabic male voice
	ar2 = {
		commit = c2019,
		files = {
			["ar2"] = "8791680f98b78392b1dd282bf59a240144dd0262e77453461ee284f344a382c0",
			["license.txt"] = "e311a499255d130a7f78d8c581fea9c4cf4d0eede2972ca5793e8d3b18dd9748",
			["README.txt"] = "4f46b9a558310bbe2afe9fb789912f6332c056739f874c3ab987eb7ccf8191ef",
		},
	},
	-- A Brazilian Portuguese male voice
	br1 = {
		commit = c2019,
		files = {
			["br1"] = "cba475ecb25ee0f6af657e6f35460f3e2f102f8c3eafb0e413c9a3501f6a112f",
			["br1sampa.set"] = "a7b15abe92353aa45b4d7ce5ef39deeafb8da5b36b158d42837054975d2f2887",
			["license.txt"] = "9088a23fc4ad926a9271a7b223448a7ac6747f44ab58000dd182aa6bb6de6fd2",
			["README.txt"] = "86241e4ac020243b876c93be7b638a1742ee9432e5b4e06a9dbc6676e5df87c6",
		},
	},
	-- A Brazilian Portuguese male voice
	br2 = {
		commit = c2019,
		files = {
			["br2"] = "ec26d3d229e5384477c99be1f434eb71de5f18e46f6b9a5eb6092f7f0f09c2f6",
			["license.txt"] = "bb4fd81cbcbf5bed824ed9117d18cc95a2728e33d362ff409d2af5d876dac2e2",
			["README.txt"] = "f248f2947c5c933434dc18739c5185b301a9e87e0ab6da6989e48c388d56674a",
		},
	},
	-- A Brazilian Portuguese male voice
	br3 = {
		commit = c2019,
		files = {
			["br3"] = "6c8c8210affc0866f5bce4a4422330fb840bf1507788543dc36c3f6722d6c9a8",
			["license.txt"] = "b476aa5fdbb8fd87382c0a42202e2d71a0de4fb69156d852d070a1081da2b6cd",
			["README.txt"] = "d2635a7b6305a6f13710d6b1eddfb2d0ffc66965be7c0aebb14f58040d96dc37",
		},
	},
	-- A Brazilian Portoguese male voice
	br4 = {
		commit = c2019,
		files = {
			["br4"] = "c93fa66ebfab790bc255cb77499e7eca055ac1216df0f336fdcc2037c4271bbc",
			["license.txt"] = "04bd516b8f998800e1811fa5fd4abb1956034ec5177185cfd6c9eb480bf208cc",
			["README.txt"] = "1d66e17556fd8b4d414904dd94efbef45e228b8429c61514f85e7299d908a11d",
		},
	},
	-- A Breton female voice
	bz1 = {
		commit = c2019,
		files = {
			["bz1"] = "dbe189bca19083e4b988811b504316e37c47142854d42694f681c7436f1811c1",
			["label.txt"] = "3373621644fbeed6ca4c020b03ec8598d3e311006eb84967e451b0539fe40ad5",
			["license.txt"] = "4c2d90da22c8406a0bea2ce2ccae5d653b72a64a4e93a39b736a3356856df26c",
			["README.txt"] = "82011c47bcf0f1db92b69dc38a7eda4d28ad8d8630e3e423899c0fd609321767",
		},
	},
	-- A Canadian French male voice
	ca1 = {
		commit = c2019,
		files = {
			["ca1"] = "dd2d1ecb4e8a08a1bedfc9429e91aa50b9352772ad35de86acf495fbf03db69a",
			["licence.txt"] = "f1a1e19fe41b69a10085318704f32a96baf80cd806d4f0fbd25a05765979d9f8",
			["README.txt"] = "b3644eb2e456009db2c302e6bae3434db292dcc08bfa350ec8efe6ae277b8a89",
		},
	},
	-- A Canadian French male voice
	ca2 = {
		commit = c2019,
		files = {
			["ca2"] = "7ed9450b8ff8db4af3de15356f158b8e1c0cbe1fb7b4be4e4894147068b1089e",
			["license.txt"] = "286bca345fa83dd9a6e3b76228e2ba132d6c8ec0c6b12ea86a04368dfd375e62",
			["README.txt"] = "33acfea90c59c2df4b00b360c83173dc2663d249d4f8d09dfb58b7d708a9ad5b",
		},
	},
	-- Mandarin Chinese female voice
	cn1 = {
		commit = c2019,
		files = {
			["cn1"] = "f1b726d0739e9e3ab95831e5750fae5be5cfb143f2867faabe79dc873118fa33",
			["License.txt"] = "c92b5a67af00190ce5e6b911e9234c892045538316190758966cd5c42d70822c",
			["README.txt"] = "8c81b4d1a3dae34a736a18035703122629f87f5f47caf65fffbddcaab35cdd34",
		},
	},
	-- A Croation male voice
	cr1 = {
		commit = c2019,
		files = {
			["cr1"] = "b5f85d7c4a8da013a4916945cb567d67d2731ca74a64c30513baa40f119cec44",
			["license.txt"] = "1c627ddbc5ece41fffd669640ecb7856a13ab1e06666bb93146beeff69716867",
			["README.txt"] = "347b9ce510f02863b692d946b95f89370550b2f37c79ab79991f820371b5ebcd",
		},
	},
	-- A Czech female voice
	cz1 = {
		commit = c2020,
		files = {
			["cz1"] = "1e2f577c35f7a13629087c92b58679c27a2e1b04bd7700805c6094e814ee182e",
			["license.txt"] = "c4b3157c116d96e7cd7bcf25f07ec878c60f4f751e369eeb56510c9d234a85d4",
			["README.txt"] = "268dc3a51fa73f39ceda7956c350e7fc9352c568c87d336cd32314daee023b9a",
		},
	},
	-- A Czech male voice
	cz2 = {
		commit = c2019,
		files = {
			["cz2"] = "23f78d232781ce0785fbe1a7549efabc44b92fe7a64f8f2bff0d9aa743455d1f",
			["license.txt"] = "d63b1b1e6ef5f251c3044410fc2aa46f8fa7372a60c8f49092cd73785f0380dd",
			["README.txt"] = "10c60ab223752776e41e9dac1817f8bb791a0454ed83de76b6544033371446ea",
		},
	},
	-- A German female voice
	de1 = {
		commit = c2019,
		files = {
			["de1"] = "405417e16fa10bb777514b8b5c883d6e3427d6d9cdbb92c61a1cc4aba4d65e88",
			["license.txt"] = "5b0bafd2b527efcdba47ced3c8429a357f5e1ce960b548e65995aa507ca19d7d",
			["README.txt"] = "05fc5059986dd56ad55be76453d6a4cd9b96ea8c2b6a0dfdfeb7d2139c47a97e",
		},
	},
	-- A German male voice
	de2 = {
		commit = c2019,
		files = {
			["de2"] = "5fb968f9b5a8fe594958d4a8b77c388c38c39f9a855d08aba4d500c62f899be1",
			["license.txt"] = "36e9dbfdfc3f222e138b1c1d10283f26d6738a4dcf38d0ffb0a0d8997eedc271",
			["README.txt"] = "909da902c3ce5bf10aaa252842760105c9696b095679fc075614da5c9a95a882",
		},
	},
	-- A German female voice
	de3 = {
		commit = c2019,
		files = {
			["de3"] = "480ed66b78b22aebdfe9cc82af078edbd53525efe793bfc22ef6d1047fa48f61",
			["license.txt"] = "0354efc104aa2a33a6417554e69d02c5153d8469552c277a04bf7de65402f090",
			["README.txt"] = "745570e7944a242171c41b24680eedb7457fdd66e91a7065ce9f3f5fd24a368c",
		},
	},
	-- A German male voice
	de4 = {
		commit = c2019,
		files = {
			["de4"] = "78c988d6df3948df369aa5c0d13a2e3668b7a42d0f5e4f0e21d31523f61e502a",
			["license.txt"] = "cd6d9e583e6a949bef4e0c01b1e36ad3ce4fd2bb431608644e8a241862937a07",
			["README.txt"] = "334d9da6f1175c230782053016a64a4b18bf4367416ea96b4b20b9d01b919613",
		},
	},
	-- A German female voice
	de5 = {
		commit = c2019,
		files = {
			["de5"] = "9df792dc04dbf199c041ec60a1e2264c222bb53e40c577cbdbadd4b4b64eeda0",
			["license.txt"] = "821b31279550e789a61b6b943c7d550d49ca371d4cc42154ab3c169faccf5c34",
			["README.txt"] = "0f7ee1fe007b5e2ed6ff07200b90a3a04e28e3ffef55a40eaa62874fa44dbd0e",
		},
	},
	-- A German male voice
	de6 = {
		commit = c2019,
		files = {
			["de6"] = "7c2e7d36b19e9461f28efe531fcd0aade1c4e704b5e2718416b23d9800ef5a88",
			["license.txt"] = "663007569fd8566dedf1bb648d81a42a9277e13ed7aa0ec4cd0c1a11a5cb231f",
			["README.txt"] = "70cb0b2cd68780f6cfdb3dd6d14e4e5ef689ee3f1f7b594a6c1bb1ecfff013db",
		},
	},
	-- A German female voice
	de7 = {
		commit = c2019,
		files = {
			["de7"] = "90d4379057f7e313209a57b3182083ea525bf96aeba491349c4443ac8b5327a1",
			["license.txt"] = "ff7164dc02f1f0a7f5bcace2558b6281e9f8e72def3701ab463d2766131eabe1",
			["README.txt"] = "a644345be3362b418d4693b5788932997f215401bd9609a63af08779f20dff06",
		},
	},
	-- A German Bavarian male voice
	de8 = {
		commit = c2019,
		files = {
			["de8"] = "77f826f8ff4fb5289b80617f160c5943b7096262b1e80988b8794864fb6e0e95",
			["license.txt"] = "bcec37a5581ed06ea24f7e21459646209f31d2b7a6f68c68b87888190452f773",
			["README.txt"] = "cf1257541489ee683aef23418239d5c26a692c59436e37f25ae2683904344c8a",
		},
	},
	-- An Estonian male voice
	ee1 = {
		commit = c2019,
		files = {
			["ee1"] = "94e6aefe1706ed6303d13514ae7fac9669eda121e0d060d76429fe7c43f95258",
			["license.txt"] = "ad8bc98f015dc548a1db5b423bffd0c09c590d03914a939b5f08da9db7e16b33",
			["README.txt"] = "665b1bd4cd55642e0434257cd8ca076c4e3416ee24b76f76c58d74cf43dd9b8d",
		},
	},
	-- A British English male voice
	en1 = {
		commit = c2019,
		files = {
			["en1"] = "edb8eaae6f0e38493d88ed627518632e6ff8a3843bcf08474a1a70aa786fd99f",
			["en1mrpa"] = "35f0b77f4b84638a89c74be5a8a270ad4cf417af73bbb3e847c465095c699931",
			["README.txt"] = "c48496ced464afeb65030cb142246a5b6992b03ee5ef4932b9445660dd47c744",
		},
	},
	-- A Spanish male voice
	es1 = {
		commit = c2019,
		files = {
			["es1"] = "fba1c76b70cd26b46c190780d6af49f1d4d2d945642869c3702d609bca7dfb7c",
			["license.txt"] = "a919dab86b553d48f26ea2abd65bd2a9b0da39fada581703ce1fc12666fd8490",
			["README.txt"] = "4034eeba19f128e8d262cd022ef740f94066ed72e0971a499dab0be4da275445",
		},
	},
	-- A Spanish male voice
	es2 = {
		commit = c2019,
		files = {
			["es2"] = "6ec601537dc99949861c3e3d6d5f329bd0b87cbef61d988bd726c985b1144ac5",
			["license.txt"] = "d1a9f75b5dc66137e300c1c090e8f7f0d62b9cb8d734f5a9731853e2875136b1",
			["README.txt"] = "737233b879fd7038d9bd7ddb10c05b77190795fc928bfc58d342cb0ca524eb5f",
		},
	},
	-- A Spanish male voice
	es3 = {
		commit = c2020,
		files = {
			["es3"] = "c098cb7e7c5f43b508d73811dc980db261df02cf53720a12a8eb761775b71790",
			["license.txt"] = "2e985d7a6eb3cc6afac9900220b674dc5ce4f0c1def4ae82587af2fe6aa6ac94",
			["README.txt"] = "851eb63761c3381e1059e9fb126d8b83e2f922b3cd3635041a3c735e63dd3527",
		},
	},
	-- A Spanish male voice
	es4 = {
		commit = c2019,
		files = {
			["es4"] = "26b6f8e9c717f8cfb5c067fcb3c25ccf1d05d4edf894b0090b87a16c4f3656fd",
			["license.txt"] = "f14b39ed6858dc6b74712b4bf53e1ffcebbdfcd63bc2ddb7d4ce134b33d43560",
			["README.txt"] = "f4bbe613cd223026966d89ba0c7758bf030e73c03916381d9b8c7de414e09d4e",
		},
	},
	-- A French male voice
	fr1 = {
		commit = c2019,
		files = {
			["fr1"] = "b2e9693ab8712c027adf30393aec58291c162be97f5164a209a6a5a7835a53da",
			["README.txt"] = "8dbcb02ff04d66b1aa83aec0fe410820672bb1ed0ab2b8bd5f781d99e2ae561e",
			["TEST/bonjour.pho"] = "088baa3cd4bdccd5c824feb3cc2d3d1109b58c74778e9a34533e52bfb7655320",
		},
	},
	-- A French female voice
	fr2 = {
		commit = c2019,
		files = {
			["fr2"] = "e6269d53b264f5743091397a37a75587e1f16c6c890fa55b2b5f88c67c100339",
			["license.txt"] = "c99b0e6ee05d315edf986bf48d6267e6ab134182f98346c416f977d1ed0da0a6",
			["README.txt"] = "1e2567965338a310a9f773106444a0ba3c0a32005fa52c3635c001053407800c",
		},
	},
	-- A French male voice
	fr3 = {
		commit = c2019,
		files = {
			["fr3"] = "49450f30f01f87e9c17d1364ba2d46fad8a692b7fe6b59347d32dd423bc1c275",
			["license.txt"] = "9ae5fe8d250a2a6b75f8a5054964bcc5ce4516e6c515f7bdde4588ae60ef64c2",
			["README.txt"] = "5ce17b3fa0a6f65ae17801e81fcc0deba1721cf41a6924cc3d2b75b2b9aa3725",
		},
	},
	-- A French female voice
	fr4 = {
		commit = c2019,
		files = {
			["fr4"] = "0c0a916fc32382a8b1f252fdc5c269a2c8dcb8b440971b9bd1960c02b7cb0c93",
			["license.txt"] = "6a8cce60ff27a083cf636286187acec1ffc9ecc80a61e1af97a6e5b6d19f0bcc",
			["README.txt"] = "e8f3f57efeb9f093d32612166d768d5c404d7f2cbfc6217972249657ed69efe5",
		},
	},
	-- A French Belgian voice
	fr5 = {
		commit = c2019,
		files = {
			["fr5"] = "f840031f8267c5eb21f40a94099f170ad6a0871949568bbabbe3287415de79dd",
			["license.txt"] = "7098e6d2442f532816a3f4f9e685c28a24deaebad85fa21dee7dc8f14ec82331",
			["README.txt"] = "dbae84598dba221117f6bc86925dd0c4f9e28adddde06880f65032efb8c576e3",
		},
	},
	-- A French male voice
	fr6 = {
		commit = c2019,
		files = {
			["fr6"] = "9fc122671e752d5e18c5c73f49b6beece999f2836e42aa0d0862777edcd643a2",
			["license.txt"] = "bc78e48be7fcc973ce2cf99446f42554b85601b9743711d68f4066b2677b786d",
			["README.txt"] = "ebe61e2c54401d8619fc4d14db92c3a35f4d2b77f838376f2a9e0433e349b6bc",
		},
	},
	-- A French Belgian voice
	fr7 = {
		commit = c2019,
		files = {
			["fr7"] = "b914fc5204955cad52d91bc816db61a1f8a44eba5224e4e581ec201e45c41327",
			["README.txt"] = "e2b4b428330b6262203185408d9005a220585061d7d3750f61248278656d4e17",
		},
	},
	-- A Greek male voice
	gr1 = {
		commit = c2019,
		files = {
			["gr1"] = "b9f2d8b16b12629f981aed3d2f6ba885ab6752da6521ad40522d2c0086f5fee9",
			["license.txt"] = "9be1e884e4f29e1973350402d24c8753f13976c0eef806e11a4b1b30ca0dae6b",
			["README.txt"] = "3a04f9d40794ae990f311939c1d566c029ad96643c482480a8da3323d065cb2c",
		},
	},
	-- A Greek male voice
	gr2 = {
		commit = c2019,
		files = {
			["gr2"] = "d010de77c61d548582349a17f353a1c9f05015b60a028479601c46d9dbfc02a9",
			["license.txt"] = "a5cb48b405dd2b8131ebb1033a343af993cd4bed14ffd5cbe0086be62e791b13",
			["README.txt"] = "b82dbe228b591cf35fdc9cfadb5db6be803c8360829c1c36f4269b1b9b7129c7",
		},
	},
	-- A Hebrew male voice
	hb1 = {
		commit = c2019,
		files = {
			["hb1"] = "1093d4da40399b8999032bd44c37ef6cfb99ef2b5317771a2c497d8bd5b84749",
			["license.txt"] = "2f374bdc931c18f763a9d1ca5133fd516136ef862f10aca1158c70deb0962f78",
			["README.txt"] = "b768b10268af33adefb02cb3f471e7f14e7ffb706787940183f6742999ec5241",
		},
	},
	-- A Hebrew female voice
	hb2 = {
		commit = c2019,
		files = {
			["hb2"] = "57b157d6baca885e234c0e58e3ffa4341d35a58406bb8ba03c706b3cfb591886",
			["license.txt"] = "f82bab44e4092265ee063f3e858c3aa6759f0e3b2d2f5f8d78610a23fd77b4b2",
			["README.txt"] = "cfdc05267231f6686440882c6126fe37ed058ef090f1402c4bf7b1ee39b47e9d",
		},
	},
	-- A Korean male voice
	hn1 = {
		commit = c2019,
		files = {
			["hn1"] = "dbb2f84a77f0bd6e652e5cfcd8926da8051fd4393f6384fd554ae4d0d2f09504",
			["license.txt"] = "9f53c52f7da3b1beeef0f34c83559babc1fd90205e2f6afb191b7119a0e5bcf9",
			["README.txt"] = "8f470249fb0ad34105861cec8fd797c25c1a38696c42693a3da07d7ffbd05ab2",
		},
	},
	-- A Hungarian female voice
	hu1 = {
		commit = c2019,
		files = {
			["hu1"] = "fd18e03518c0cd58de82422c5a6661f1c2f894c396048167293591ed36444d0a",
			["license.txt"] = "a54c4c91a835df2b628a5a51fab44c6277fcf8effc70e8c5085ea5a078a0a16d",
			["README.txt"] = "fc1f753103bd0300fe9593e48e472178e31cf2765a5513cf4f8b52a39ebea1f9",
		},
	},
	-- An Icelandic male voice
	ic1 = {
		commit = c2019,
		files = {
			["ic1"] = "1764451ebe76f5d4f5efa67937bffe63b8b3da142ccda24cc7b7718999da9c13",
			["license.txt"] = "97aa2370b7084254d2d2768489462aad508245022ccbd0f308ff19a2d575a269",
			["README.txt"] = "5018bdcc2398196a11a9024b07cc76d37218b4ed92d342e1daf5524a10a9680a",
		},
	},
	-- An Indonesian male voice
	id1 = {
		commit = c2019,
		files = {
			["id1"] = "ef0254a32f632468b799c95ff9256bd6f81aa8900f619262618959ad68fa75d0",
			["license.txt"] = "89a85157d9b5112788e501456970bed6cabd980e8016fc1cd33d02a3de9fef29",
			["README.txt"] = "d63a88b3afa1372ac9138ed5082687a0c00f2cd2987ee0cbf0eb59f65f828803",
		},
	},
	-- A Hindi male voice
	in1 = {
		commit = c2019,
		files = {
			["in1"] = "e7a5178af7fac0953c1570dd2d93f85d5ae67cfc272177ed1ca45a7be9d692d4",
			["license.txt"] = "8bd3d6e228c0558c25f98679376d5d1ec3fc3b8c1031ba9a1ba93085aa1df3d5",
			["README.txt"] = "91181650f0f490399249af58ae23041e62f4d26f02e3ea5a46ef5942b39203dc",
		},
	},
	-- A Hindi female voice
	in2 = {
		commit = c2019,
		files = {
			["in2"] = "7ea599a540c6ae64483f9ef86405e8031d7bcd9d85884d00e17815a17ed0368f",
			["license.txt"] = "b0e741d3a89f951711e79564200108bfe8b578847528edf9c7a1bb30d58a10e4",
			["README.txt"] = "bee71159498043fb0f5744e6a82ddc462d20be9476dbcf44dc532fc54d715358",
		},
	},
	-- An Iranian male voice
	ir1 = {
		commit = c2019,
		files = {
			["ir1"] = "acbae88122e1107c9b1ecd54ba8b926eda8f8a1170f8595b69f3828b7db35b97",
			["license.txt"] = "4853584c0ad534b44521f00b02db8ad8a1ae08742cd17cc98836d65da8b35863",
			["README.txt"] = "49b579ec15a0a69a40267a5255874714626046b5c6193ff465f6c7850f512dc9",
		},
	},
	-- An Italian male voice
	it1 = {
		commit = c2019,
		files = {
			["it1"] = "f543f9d79c5eac3046d08c85c24381982d1601bd6ec87cb5898e51097db6bbe1",
			["license.txt"] = "81e57e14bed6e6ce3b808cc74abcb40199ae1840ee3ced9ea1653dc11b40f8c1",
			["README.txt"] = "d10e9bc288487f5b64d70c811bc5b747e7d18167d180fc6a28421f430625908a",
		},
	},
	-- An Italian female voice
	it2 = {
		commit = c2019,
		files = {
			["it2"] = "48eeeb13c93f2a1487a710d232cd11e65187e4a74c3cb9f6d5cb1085ef50bfdd",
			["license.txt"] = "a5aef749ab2d541a37aed2fb1ec49c1ab7084754b714caadc920efa73c17b74e",
			["README.txt"] = "6a1e2fd8fdc2bd9ecf616c485cdc6159d3ec66298658efb9110bf398f6e88925",
		},
	},
	-- An Italian male voice
	it3 = {
		commit = c2019,
		files = {
			["it3"] = "0ce45edcfe858eeea5294f8a00a29b5f934100e5bea92f2fb3d11dccb72e00c9",
			["license.txt"] = "12abbec004ae73af4610140286ee880e689d6815a1a41b99b4542bb2cce3aaf8",
			["README.txt"] = "bfd5c01a58c8ea0b5e069f4b09c9465b9770bbeb4360b24ff70665671b8e700a",
		},
	},
	-- An Italian female voice
	it4 = {
		commit = c2019,
		files = {
			["it4"] = "807a3aba68209b154ce8d3d953165d06092023beee1186ec622c938a33f7692a",
			["license.txt"] = "6fbad2ecaca000f631e9a2e4aac9ef872a5f1a8b037b718d5caea1290d376b97",
			["README.txt"] = "63b097f860646c6a47a4cec004ff3354b85435a2efde56e0f849fc4cdba673aa",
		},
	},
	-- A Japanese male voice
	jp1 = {
		commit = c2019,
		files = {
			["jp1"] = "ee84315b2c71692e2537e45392dc54af87448212b4d1f20089b32660b9530b5d",
			["license.txt"] = "7d2ed74d0c4cb29b0708c695029c05c31b060130660fc49318ba874e3eee7b4c",
			["README.txt"] = "932dc4cb7b9cecd15dda4d898b5dbb9090c7c0d7c0eee9a21cff4ac75983b9fb",
		},
	},
	-- A Japanese female voice
	jp2 = {
		commit = c2019,
		files = {
			["jp2"] = "c6ee2980507c2e7b6bf6c9b5f401e4bde5b4e30a611f82360934279089278df1",
			["license.txt"] = "9cbe97381a349870193a9d7115678b15d473c2dd23c0d5c602b46e868c4932e1",
			["README.txt"] = "aa03f0889c18cf247f1dbeb38136979692a98dcc4312d9dfdf62b6cd2dcdca7c",
		},
	},
	-- A Japanese female voice
	jp3 = {
		commit = c2019,
		files = {
			["jp3"] = "d4220ffef85d86ecf8e1c1a9f1a2a3ee57ee85ea5e88b2680e7d0668d82245e6",
			["license.txt"] = "3d3d0c4a1ceae8de6929ce9ca9a50c6e77e333ec8f7b8ee742b8b9f905fd338c",
			["README.txt"] = "12b1648283d1871ce462427fe03485dbb9caaf4a7dbde787986489b120363299",
		},
	},
	-- A Classical Latin male voice
	la1 = {
		commit = c2019,
		files = {
			["la1"] = "14f0760405123f5ce40c7cf240960f6822fc12c092d9cb6d2b7179f23e3ed3b6",
			["license.txt"] = "e1ccbd77eb5977af0c4140704d950d7e175d7969e24e395d0f001aea8a3d3043",
			["README.txt"] = "6458f18e16acc509e32b9c61179aba2c0198ad4502f14cb5dc7f1fd29ee36e58",
		},
	},
	-- A Lithuanian male voice
	lt1 = {
		commit = c2019,
		files = {
			["lt1"] = "caecd03a27c9fd064dfc718ba28e3523fd6eb5625197eb11902ccbb8671352d7",
			["license.txt"] = "66e5ec071180d9839b569243a2a07a7a14f220e3fa1c18d8124da7b8df96ba3d",
			["README.txt"] = "8e56087fa89fddb0e7c89bfa5d0afb0e5c8c0b50f2b334cd20ff473ff9e9a54d",
		},
	},
	-- A Lithuanian male voice
	lt2 = {
		commit = c2019,
		files = {
			["lt2"] = "855b49a11f962e3e61223f96187f7cbb60844c52748d3ebab17cb0a0ea2b0062",
			["license.txt"] = "c906047a0bbf8c1c51fae8347f472833a73c6ab88f4b62dcecb1a73a1d2802d3",
			["README.txt"] = "ba85289431ab0090b94c9ceedf62f513494656190e5f8f3ffc46953a4c8257f5",
		},
	},
	-- A Malay female voice
	ma1 = {
		commit = c2019,
		files = {
			["ma1"] = "bdd754fcc98ebd236d7aae16a5d59f2a7fe0c4219896fdf613c8375bb5d74865",
			["license.txt"] = "1f74cf058de2c89e0059725edf8dc2e91e662be2f6c642dcad3d6b24fb8f5aab",
			["README.txt"] = "2a6820d17abd2ce42d6d1b33ad21b1f3d30b759949c3ba952669987c660931bb",
		},
	},
	-- A Spanish Mexican male voice
	mx1 = {
		commit = c2019,
		files = {
			["mx1"] = "4b4e09c5eea3c2f385ce51eb280c17223118b560b96c0339deb74dee0d7224dc",
			["license.txt"] = "80de85a36b25f63b991c55a6ee7bbfdd1ab717985c3af42b113a037a39dd328e",
			["README.txt"] = "474ae264946e9d1a8ddebf707ff27e17c67b0b4963722b1aaaff67814894e091",
		},
	},
	-- A Spanish Mexican male voice
	mx2 = {
		commit = c2019,
		files = {
			["mx2"] = "75a5b11e0c8274698856d62ecfc21768fd5e40fb06d0705059c0e691fbc93f9c",
			["license.txt"] = "c6afada73b29734ac8d3f00c38e83027d91e28b9f0f420ae2eb23f7ae2cda527",
			["README.txt"] = "d7d2a6352c3da028ac6241a48c2e423615cc3437953682b81fc7fe5884883453",
		},
	},
	-- A small Dutch male voice
	nl1 = {
		commit = c2019,
		files = {
			["nl1"] = "f31c29fcb59101aad91c12aaf8c02e88d1ef1f712e64c387193fff4686a6e2d9",
			["license.txt"] = "59a9f585e261cea781a35f121eeefcecd876c9d522d36f64adfb2253f6640633",
			["README.txt"] = "cdd169178370ef13a68b7a598913364627cf250a74419e1686f7324ac49a62bc",
		},
	},
	-- A Dutch male voice
	nl2 = {
		commit = c2019,
		files = {
			["nl2"] = "f307f28b504d22f151131eb2299f40bb9872586a77d58d7828514da465d68155",
			["license.txt"] = "c793a6876bdf3b6ee69dc1bf2cce52ce15785a2f85d5bb4d9d766ecd17c8e37e",
			["README.txt"] = "4efae6fbd9c9dd53667011ad6da8e79b4ca3c55c2e48498551e922003b9732de",
		},
	},
	-- A Dutch female voice
	nl3 = {
		commit = c2019,
		files = {
			["nl3"] = "7cb2769500efc33563d82c7ee8162bc7cf174d3b75c750e2f4f3740bc9e26ba2",
			["license.txt"] = "f97ae0a389c15c5acc3e353371185b5be77f5cdf5194ac383a34f51a78b2f0d3",
			["README.txt"] = "e3c3bb069fe70a95136da6472b3cbd4bda93b9594f9deed270af46ad658d743a",
		},
	},
	-- A Maori male voice
	nz1 = {
		commit = c2019,
		files = {
			["nz1"] = "7e23559bc7252971097b2dfd139ff0a4f649c521f15a16c92b89d2e1679f9eac",
			["license.txt"] = "3dd62d740052536e3b9fb5037b429ea87140dc15f6cc279c2f8d5fca6cf900de",
			["README.txt"] = "cebd9d5217e2248e97fd2f49a9b6dcd4a04806df0ac83e10e0c55e0f03295b5f",
		},
	},
	-- A Polish female voice
	pl1 = {
		commit = c2019,
		files = {
			["pl1"] = "994e5e4719b9f788c88e7aea4d8a13dd0674c6ff6b118c68450c1374ccc83d5c",
			["license.txt"] = "1e64b5a81a1bd758771efab3d8147881ce306ebe4aa8baf7f4357af573a9ed99",
			["README.txt"] = "7959bbe24dd7090a8495b978817ad482888cc65b8e29b81f7bee8cf7a9cbf604",
		},
	},
	-- An European Portuguese female voice
	pt1 = {
		commit = c2019,
		files = {
			["pt1"] = "89e368a68a7a3bcff4eb2d934d26d8159c34fc7ccbf5750ac9ca31297054d24e",
			["license.txt"] = "31184ddeeed76e2189daf6778f1bcc3e7f344379e4d0a94b01635017381672c2",
			["README.txt"] = "c84ae931e34b8d9c826710414c60f6aefcea2c08d57fcfdf9e920b2c08c2a927",
		},
	},
	-- A Romanian male voice
	ro1 = {
		commit = c2019,
		files = {
			["ro1"] = "5a0e8d89c3d0e163d620385b291a223eb831abaa7b6856fcf1b57096c4e57eb7",
			["license.txt"] = "d9836a5f798dc3563e02c30b2a4318cd5a2ff5ac6d313d7f8db9eb92cf9eb353",
			["README.txt"] = "840cfbde0872009c2e8977ce4aaa724ac031adddc575ffe6769d7e9a16448823",
			["sampa.txt"] = "adbb003ad9f72d3e57babca914851c4290fff9cf97d512c7fb8e483210c4785a",
		},
	},
	-- A Swedish male voice
	sw1 = {
		commit = c2019,
		files = {
			["sw1"] = "0bcb8c5b5af25cf6d5da97dbadcc7658f009652ab207793f9fda2b0d22c61fd7",
			["license.txt"] = "178ff1c90dda02d55d63ac045ba31abffe7405cc8ea3ef9620f66460f05cdd21",
			["README.txt"] = "2cdbc2217a1a0c238eae6705026ca8e29a81a123db5ebbd2c024a690bbd1d6f4",
		},
	},
	-- A Swedish female voice
	sw2 = {
		commit = c2019,
		files = {
			["sw2"] = "bf2f0de5d075c3bb8930128670d7a367a29dbae541fe053a8dbdc5dedba8105d",
			["license.txt"] = "85a33063126aa25689fb6c142f4d5a3397c3a9107ceffbeb6977b0622bcd00bc",
			["README.txt"] = "a64642aa0162dda228f86cf73e03dcebb6d8f26c5cfbcfa8feab41600933f964",
		},
	},
	-- A Telugu female voice
	tl1 = {
		commit = c2019,
		files = {
			["tl1"] = "0b3598cdab4aee31dd2f035e96b19374e8afee0a3a80fcb9b05ef94e3f99e1eb",
			["license.txt"] = "bffb694dd0cc36c9cb5ab142d892d0e27d101d37aedca50c0d6e1672ff8a17a2",
			["README.txt"] = "0ef5463e5fe6e5277bfc47a8fa280600ec5ec8af1b62ac448b6d860d01169567",
		},
	},
	-- A Turkish male voice
	tr1 = {
		commit = c2019,
		files = {
			["tr1"] = "f3860aadf656a663e0fadea836632e57309a47e17a9297f530a7a7ef48647372",
			["license.txt"] = "a5f29348bc9e27ef3b0e657b56c39492028e8c73734dab7bcb3394c6e2b3cc47",
			["README.txt"] = "28be39fc3d347ec4cc23877de7d3077fe503bddeb1a9d8e71bb9a7b90358cd68",
		},
	},
	-- A Turkish female voice
	tr2 = {
		commit = c2019,
		files = {
			["tr2"] = "9d6a9bac0c3ccb1800a914832d1c5d2766fdf1bb053c092c1657f321de32dca1",
			["license.txt"] = "6c0f88fd7225062bb9c15cdc0b1d4278c00065ce6c279eef6303bfed8b9102de",
			["README.txt"] = "95b4ba55d37a1835e0ae1d3cca8a88e3807e3f6683fc2c528fc8bfdbee08b6ec",
		},
	},
	-- An American English female voice
	us1 = {
		commit = c2019,
		files = {
			["us1"] = "9f1cd90de6334f43cb4f7348cacd0806fb414b0fbc762492bde7000b9e192a9a",
			["license.txt"] = "9d5e5f3f026fec11b1757652631c0e64b12a8d081b4a76268c83e70f1884849a",
			["README.txt"] = "a3ee173369df15511b876d46c7909a36bbc3c565e2978caa6c249dee6df187e3",
			["us1mrpa"] = "b4906370ac6a06c7b2dca3e7c2de7c65e057af69e9bcfd4fc40b93c861e8b376",
		},
	},
	-- An American English male voice
	us2 = {
		commit = c2019,
		files = {
			["us2"] = "75f7f6b605945f4b65713c3ad1fba5be38fb720cde01bdc3d2facf988634c0d5",
			["license.txt"] = "3f902481587fa2c83837935dc8112081b4520ef245c34e773b4ffb1663212cfb",
			["README.txt"] = "6faf2ba98c85bad28ebc33bfd1c65368c4bdc99ecea40b8e7bc1f7e891ce5b78",
		},
	},
	-- An American English male voice
	us3 = {
		commit = c2019,
		files = {
			["us3"] = "7cc5c49e098f80091e34ed0bd50f0af3908ac2427fbbe7d2b16c57defb7611ec",
			["license.txt"] = "2c90316819d7769168d33371232feb2a6f48099bcbb2ca4e9e052d6d82786f65",
			["README.txt"] = "bb8bfe001e96f1215c941b064d3db0956d24c5804d3717a4dbaea5bdd33135c5",
		},
	},
	-- A Venezuelan Spanish voice
	vz1 = {
		commit = c2019,
		files = {
			["vz1"] = "63e0a5fa2c32f682e89e27a48633e536e5ebd211c9680021c95839e3c752612a",
			["license.txt"] = "8313cf6403244bc8eda1547562bcbd2a197550dd74dccb1449922458851cba66",
			["README.txt"] = "2b1c9bb0059169b368830dfb4800a79f3c132bb0536c1843c3b7cdc0cdbb3203",
		},
	},
}

local names = {}
for name in pairs(voices) do
	table.insert(names, name)
end
table.sort(names)

-- A voice's files are saved as <voice>.<file> (several voices have a
-- README.txt and a license.txt).
local function saved(name, file)
	return name .. "." .. string.gsub(file, "/", "_")
end

local sources = {}
for _, name in ipairs(names) do
	local voice = voices[name]
	local files = {}
	for file in pairs(voice.files) do
		table.insert(files, file)
	end
	table.sort(files)
	for _, file in ipairs(files) do
		table.insert(sources, {
			url = "https://raw.githubusercontent.com/numediart/MBROLA-voices/"
				.. voice.commit
				.. "/data/"
				.. name
				.. "/"
				.. file,
			name = saved(name, file),
			sha256 = voice.files[file],
			extract = false,
		})
	end
end

metadata({
	name = "mbrola-voices",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Voice databases for the MBROLA speech synthesizer (all voices)",
	website = "https://github.com/numediart/MBROLA-voices",
	git = "https://github.com/numediart/MBROLA-voices",
	license = "LicenseRef-MBROLA-Voices",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MBROLA project and the voices' authors",
		website = "https://github.com/numediart/MBROLA",
	},
	sub_packages = names,
	main_subs = names,
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "speech", "tts", "voices", "accessibility", "data" },
	sources = sources,
})

local runtime = {}
for _, name in ipairs(names) do
	runtime[name] = { required = { "zoi:@core/mbrola" } }
end

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
	runtime = {
		sub_packages = runtime,
	},
	test = {
		required = {
			-- synthesises with the fr1 voice
			"zoi:@core/mbrola",
		},
	},
})

function package(args)
	local name = (args and args.sub) or names[1]
	local voice = voices[name]
	local files = {}
	local licenses = {}
	for file in pairs(voice.files) do
		if not string.find(file, "/", 1, true) then
			table.insert(files, file)
			local lower = string.lower(file)
			if lower == "license.txt" or lower == "licence.txt" or lower == "readme.txt" then
				table.insert(licenses, file)
			end
		end
	end
	table.sort(files)
	table.sort(licenses)
	for _, file in ipairs(files) do
		sh.run([[install -Dm644 "$SAVED" "$ROOT/usr/share/mbrola/$VOICE/$FILE"]], {
			SAVED = saved(name, file),
			VOICE = name,
			FILE = file,
		})
	end
	-- The voice's terms (and README, which holds them for some voices).
	for _, file in ipairs(licenses) do
		zlicense(saved(name, file), file)
	end
end

function test(args)
	local name = (args and args.sub) or names[1]
	-- The voice database is in place and is an MBROLA database; fr1 also
	-- synthesises its test phrase with @core/mbrola.
	sh.run(
		[[
		db="$ROOT/usr/share/mbrola/$VOICE/$VOICE"
		test -s "$db"
		if [ "$VOICE" = fr1 ]; then
			mbrola "$db" fr1.TEST_bonjour.pho bonjour.wav
			test -s bonjour.wav
			rm bonjour.wav
		fi
	]],
		{ VOICE = name }
	)
	return true
end
