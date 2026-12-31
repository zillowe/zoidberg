local version = ZOI.VERSION or "1.10.18"
local sh = REQUIRE("sh")
-- Matches the .sha512 file Apache publishes next to the release (Arch
-- Linux pins the same tarball by sha256); the release's signature is
-- checked below.
local sha512 =
	"78d8ffcc53f439fc7e0365fb6b59677653e5f74698ce64271a07badd37561de6188621e6e87eb33ed5950ab352a04ff8bdc794e87e8561767eca4c6154ca4704"
-- Ant's release managers' keys, as listed by Arch Linux (validpgpkeys);
-- 1.10.18 is signed with a subkey of Stefan Bodewig's ed25519 key. Arch
-- also lists his older DSA-1024 key and an expired key of Jaikiran Pai,
-- which Zoi's verifier refuses: left out.
local signing_keys = {
	"BC26C53AF531F8B4B3F5930AAFBD3AF8EAFA72DA",
	"0A123C1ED3F13A6A0140E166C71FB765CD9DE313",
}

-- Apache Ant, the Java build tool LibreOffice's build uses
-- (--with-ant-home=/usr/share/ant), built from source as Arch Linux
-- builds it: bootstrap.sh with the system JDK, then Ant building its own
-- distribution. Installed as Arch installs it: /usr/share/ant with its
-- scripts, the jars in /usr/share/java/ant (linked as
-- /usr/share/ant/lib), /usr/bin/ant and Arch's /etc/ant.conf.
-- Left off: Arch's build first downloads the optional tasks' libraries
-- (fetch.xml: JUnit, Hamcrest), which a build without network cannot do,
-- and JUnit and Hamcrest are not packaged; the tasks that need them are
-- skipped by Ant's own build (it builds what it finds the libraries for).
--
-- main: Ant
-- docs: the manual (Arch's ant-doc)

metadata({
	name = "ant",
	repo = "main",
	version = version,
	revision = "2",
	description = "Java based build tool",
	website = "https://ant.apache.org/",
	git = "https://github.com/apache/ant",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Apache Software Foundation",
		website = "https://ant.apache.org/",
	},
	sub_packages = { "main", "docs" },
	-- docs was called doc before.
	sub_replaces = {
		docs = { "@main/ant:doc" },
	},
	main_subs = { "main" },
	sub_bins = {
		main = { "ant" },
		docs = {},
	},
	sub_provides = {
		main = { "apache-ant" },
		docs = { "apache-ant-doc" },
	},
	sub_backup = {
		main = { "etc/ant.conf" },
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
			commands = { "ant" },
			hints = { dnf = "ant", pacman = "ant", apt = "ant" },
		},
	},
	tags = { "java", "build-system", "cli" },
	sources = {
		{
			url = {
				"https://downloads.apache.org/ant/source/apache-ant-" .. version .. "-src.tar.bz2",
				"https://archive.apache.org/dist/ant/source/apache-ant-" .. version .. "-src.tar.bz2",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/which",
					"zoi:@main/jdk-openjdk:jdk",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/which",
					-- Ant compiles Java: a JDK (Arch's java-environment).
					"zoi:@main/jdk-openjdk:jdk",
				},
			},
			docs = {},
		},
	},
})

local src = "apache-ant-" .. version

function build()
	-- As Arch Linux, without fetch.xml (see above) and so without the API
	-- documentation, which needs JUnit.
	sh.run(
		[[
		cd "$SRC"
		export JAVA_HOME=/usr/lib/jvm/default
		./bootstrap.sh
		bootstrap/bin/ant dist -Djavadoc.notrequired=true
	]],
		{ SRC = src }
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- Arch Linux's package_ant() and package_ant-doc().
	sh.run(
		[[
		cd "$SRC/apache-ant-$VER"
		if [ "$SUB" = main ]; then
			h="$ROOT/usr/share/ant"
			install -d "$h"
			cp -Rp etc "$h"
			find bin -type f ! -name '*.bat' ! -name '*.cmd' -exec install -Dm755 {} -t "$h/bin" \;
			install -d "$ROOT/usr/bin"
			ln -s /usr/share/ant/bin/ant "$ROOT/usr/bin/ant"
			install -Dm644 "$PKGLUADIR/files/ant.conf" -t "$ROOT/etc"
			install -Dm644 lib/*.jar -t "$ROOT/usr/share/java/ant"
			ln -s /usr/share/java/ant "$h/lib"
		else
			install -d "$ROOT/usr/share/doc/ant"
			cp -r manual/* "$ROOT/usr/share/doc/ant"
		fi
	]],
		{ SRC = src, VER = version, SUB = sub }
	)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- The distribution's ant (its jars are the staged ones) compiling
		-- and running a class from a build file.
		sh.run(
			[[
			export JAVA_HOME=/usr/lib/jvm/default
			test -f "$ROOT/usr/share/java/ant/ant.jar"
			test -f "$ROOT/usr/share/java/ant/ant-launcher.jar"
			w="$(mktemp -d "$PWD/ant-test.XXXXXX")"
			mkdir -p "$w/src"
			cat > "$w/src/Hello.java" <<'JAVA'
public class Hello {
    public static void main(String[] args) { System.out.println("hello from ant"); }
}
JAVA
			cat > "$w/build.xml" <<'XML'
<project name="t" default="run">
  <target name="run">
    <mkdir dir="classes"/>
    <javac srcdir="src" destdir="classes" includeantruntime="false"/>
    <java classname="Hello" classpath="classes" fork="true"/>
  </target>
</project>
XML
			ANT_HOME="$PWD/$SRC/apache-ant-$VER" "$PWD/$SRC/apache-ant-$VER/bin/ant" -f "$w/build.xml" | grep -q 'hello from ant'
			"$PWD/$SRC/apache-ant-$VER/bin/ant" -version | grep -q "$VER"
			rm -rf "$w"
		]],
			{ SRC = src, VER = version }
		)
	else
		sh.run([[test -f "$ROOT/usr/share/doc/ant/index.html"]])
	end
	return true
end
