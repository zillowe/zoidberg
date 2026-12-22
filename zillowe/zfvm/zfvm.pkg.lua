local version = ZOI.VERSION or "0.1.0"
-- The commit the v<version> tag named when this version was packaged:
-- the clone is checked against it (upstream publishes no signed archive).
local commit = "9a3714277ea674bed928ab03e62595924702673a"

metadata({
	name = "zfvm",
	repo = "zillowe",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "A Rust implementation of the ZF Versioning Method (ZFVM).",
	website = "https://zillowe.qzz.io/docs/akuolwa/zfvm",
	git = "https://gitlab.com/zillowe/zillowex/akuolwa/zfvm",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	license = "Apache-2.0",
	bins = { "zfvm" },
	types = { "source" },
	tags = { "zillowe", "version", "cli" },
	platforms = { "linux-amd64" },
})

dependencies({
	build = {
		types = {
			source = {
				required = { "zoi:@core/rust", "zoi:@core/git", "zoi:@core/asciidoctor" },
			},
		},
	},
})

function prepare()
	-- The tag, which must still point at the commit it named when this
	-- version was packaged.
	cmd(
		[[
		rm -rf source
		git clone -q --depth 1 --branch "v$VER" "$URL" source
		test "$(git -C source rev-parse HEAD)" = "$COMMIT"
	]],
		{ check = true, env = { VER = version, URL = PKG.git, COMMIT = commit } }
	)
	cmd("cd source")
	cmd("cargo fetch --locked")
end

function build()
	cmd("cd source")
	cmd("cargo build --release --locked -p zfvm-cli")
	cmd("asciidoctor --backend manpage --out-file man/zfvm.1 man/zfvm.adoc")
	cmd("asciidoctor --backend manpage --out-file man/zfvm.3 man/zfvm-lib.adoc")
end

function package()
	zcp("source/target/release/zfvm", "${pkgstore}/bin/zfvm")
	zman("source/man/zfvm.1")
	zman("source/man/zfvm.3")
end

function uninstall() end

function test()
	cmd(
		[["$BIN/zfvm" --version | grep -qF "$VER"]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin", VER = version } }
	)
	return true
end
