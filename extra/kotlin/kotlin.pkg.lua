local version = ZOI.VERSION or "2.5.0"
local sh = REQUIRE("sh")
-- Repackaged upstream build (Zoidberg guidelines, 3.4): the Kotlin compiler
-- is written in Kotlin and built with Gradle, which Zoidberg does not
-- package, from an earlier Kotlin compiler and hundreds of prebuilt jars
-- that Gradle downloads. Arch Linux and Gentoo repackage this same zip.
-- Move it to a source build once Zoidberg has Gradle and a Kotlin to start
-- from.
--
-- The sha512 is Gentoo's Manifest; upstream publishes the sha256 beside the
-- zip. Upstream does not sign it.
local sha512 =
	"eb77aec98030de8b549dd1f92adc1e5610e3e0fbfdfcf29edba2e9ca438d7eb14e2dee4eb11b282ecced2d19e9895e2f889a24a97260b66118bf8b40e57cee56"
local sha256 = "eed3e0c994d7588d27f74e80c5623a97118006d78ed2c5bb756af97903815a27"

-- The Kotlin compiler for the JVM, JavaScript and WebAssembly, with its
-- standard library, scripting support and compiler plug-ins, unpacked as
-- upstream ships it into /usr/share/kotlin. The programs in /usr/bin are
-- links: upstream's scripts follow them to find the rest, so unlike Arch
-- Linux this recipe changes none of them. Kotlin/Native, a separate
-- download with its own LLVM, is not included.

metadata({
	name = "kotlin",
	repo = "extra",
	version = version,
	revision = "1",
	-- Upstream's jars, byte for byte (no native code of its own).
	debug = { strip = false },
	description = "Statically typed programming language for the JVM, JavaScript and WebAssembly",
	website = "https://kotlinlang.org/",
	git = "https://github.com/JetBrains/kotlin",
	-- The compiler is Apache-2.0; license/README.md and
	-- license/third_party list the bundled libraries' licenses.
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "JetBrains and the Kotlin contributors",
		website = "https://kotlinlang.org/",
	},
	bins = { "kapt", "kotlin", "kotlinc", "kotlinc-js", "kotlinc-jvm", "kotlinc-wasm", "kotlinr" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	compat = {
		commands = { "kotlinc" },
		hints = { pacman = "kotlin" },
	},
	tags = { "kotlin", "java", "compiler", "language" },
	sources = {
		{
			url = "https://github.com/JetBrains/kotlin/releases/download/v"
				.. version
				.. "/kotlin-compiler-"
				.. version
				.. ".zip",
			sha512 = sha512,
			sha256 = sha256,
			-- Unpacked by prepare() with unzip, which keeps the files' modes.
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/unzip",
					-- test() compiles and runs a program.
					"zoi:@main/jdk-openjdk",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@main/jdk-openjdk",
		},
		optional = {
			"zoi:@core/nodejs: running programs compiled to JavaScript or WebAssembly",
			"zoi:@main/jdk-openjdk:jdk: annotation processing with kapt",
		},
	},
})

function prepare()
	sh.run(
		[[
		rm -rf kotlinc
		unzip -q "kotlin-compiler-$VER.zip"
		test "$(cat kotlinc/build.txt)" = "$VER"
	]],
		{ VER = version }
	)
end

function package()
	sh.run([[
		home="$ROOT/usr/share/kotlin"
		install -d "$home" "$ROOT/usr/bin"
		cp -a kotlinc/bin kotlinc/lib kotlinc/build.txt "$home/"
		rm "$home"/bin/*.bat
		for f in "$home"/bin/*; do
			ln -s "../share/kotlin/bin/$(basename "$f")" "$ROOT/usr/bin/"
		done
	]])
	zlicense("kotlinc/license/LICENSE.txt")
	zlicense("kotlinc/license/NOTICE.txt")
	zlicense("kotlinc/license/README.md")
	zlicense("kotlinc/license/third_party")
end

function test()
	-- The staged compiler, through its links: its version, then a program
	-- compiled to a jar with the runtime and run.
	sh.run(
		[[
		bin="$ROOT/usr/bin"
		for f in kapt kotlin kotlinc kotlinc-js kotlinc-jvm kotlinc-wasm kotlinr; do
			test -x "$bin/$f"
		done
		"$bin/kotlinc" -version 2>&1 | grep -qF "$VER"
		w="$(mktemp -d "$PWD/kotlin-test.XXXXXX")"
		printf 'fun main() = println(listOf("hello", "from", "kotlin").joinToString(" "))\n' > "$w/hello.kt"
		"$bin/kotlinc" "$w/hello.kt" -include-runtime -d "$w/hello.jar"
		java -jar "$w/hello.jar" | grep -qx 'hello from kotlin'
		"$bin/kotlinr" -classpath "$w/hello.jar" HelloKt | grep -qx 'hello from kotlin'
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
