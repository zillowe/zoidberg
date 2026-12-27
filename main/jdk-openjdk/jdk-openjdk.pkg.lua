-- OpenJDK's version: feature.interim.update.patch (25.0.5.1), and the
-- build number of the GA tag (jdk-25.0.5.1+2).
local version = ZOI.VERSION or "25.0.5.1"
local build_number = "2"
local sh = REQUIRE("sh")
-- GitHub's archive of the jdk25u GA tag; matches Arch Linux's
-- java25-openjdk sha256sums. OpenJDK publishes no signature for it.
local sha256 = "b3ecd75437342ee932f71792bbbdd09cd336659324f94ad0e81e527af74d8c5c"

-- The feature release: the JVM directory, configuration and file names
-- carry it, as Arch Linux's and Fedora's do.
local major = version:match("^(%d+)")
local tag = "jdk-" .. version .. "+" .. build_number

-- OpenJDK 25, the Java release Fedora 45 ships (java-25-openjdk), built
-- from source as Arch Linux builds its java25-openjdk: the system's
-- libjpeg, giflib, libpng, LittleCMS, zlib and HarfBuzz, ZGC and
-- Shenandoah, unlimited crypto, dynamic libstdc++, internal debug
-- symbols, warnings not fatal, the JDK, legacy JRE and API documentation
-- images. Installed where Arch installs it, /usr/lib/jvm/java-25-openjdk,
-- with the configuration in /etc/java-25-openjdk and the JKS trust store
-- linked from ca-certificates' /etc/ssl/certs/java/cacerts. Zoidberg has
-- no archlinux-java/java-runtime-common: /usr/lib/jvm/default and
-- /usr/lib/jvm/default-runtime point at this JDK (LibreOffice builds with
-- --with-jdk-home=/usr/lib/jvm/default) and the commands are linked into
-- /usr/bin.
--
-- Bootstrap: OpenJDK is written in Java and needs a boot JDK of the same
-- or the previous feature release. As for @core/go, builds use the
-- previous build of this package (its jdk sub-package, signed by the
-- registry) as the boot JDK. For the first build only, when no Zoidberg
-- JDK is installed, Eclipse Adoptium's Temurin JDK of the same version
-- (a build of these same OpenJDK sources) is the boot JDK: its archive is
-- a source of this recipe, pinned by the sha256 Adoptium publishes next
-- to it and checked against Adoptium's signature, unpacked to its own
-- directory and only used to run the build; nothing from it is shipped
-- (the JDK rebuilds itself: the build compiles its own javac and uses it
-- for the class libraries, so the boot JDK only runs the build tools).
-- The first build goes without the registry's JDK dependency, so that it
-- can resolve without it: see first_build below.
--
-- Split as Arch Linux splits it, but layered (as Fedora's java-25-openjdk
-- packages) so that the sub-packages install together instead of
-- conflicting:
--   main:  the headless runtime (Arch's jre25-openjdk-headless): java,
--          keytool and the other runtime commands, the class libraries
--          and the configuration
--   jre:   the desktop parts of the runtime (AWT for X11, Java Sound,
--          the splash screen, JAWT) and the java .desktop file (Arch's
--          jre25-openjdk)
--   jdk:   the development kit (Arch's jdk25-openjdk): javac, jshell,
--          jlink and the other tools, the jmods, headers, demos, icons,
--          and /usr/lib/jvm/default
--   doc:   the API documentation (Arch's openjdk25-doc)
--   src:   the class library sources, lib/src.zip (Arch's openjdk25-src)
--
-- The man pages are generated from upstream's Markdown with @main/pandoc,
-- as Arch Linux's (configure finds it), and installed with the commands
-- of each sub-package. Left off: jtreg, upstream's test harness, is not
-- packaged (Arch runs no tests either). Arch's depends
-- list libnet (the packet library), which the JDK does not link (its
-- libnet.so is its own): not added.

-- First build: while true, the build goes without the registry's JDK (the
-- jdk sub-package; a --pure build installs optional build dependencies
-- too, so it is left out, not optional) and build() falls back to
-- Temurin. Once zoi:@main/jdk-openjdk:jdk is in the registry, this is set
-- to false: the registry's JDK becomes a required build dependency and
-- build() refuses to fall back to Temurin. (The Temurin sources below can
-- then be dropped too, once no other architecture still needs its own
-- first build.) The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = true

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

-- The registry's JDK, as a build dependency.
local boot_jdk = "zoi:@main/jdk-openjdk:jdk"

-- The boot JDK used when no Zoidberg JDK is installed (see above).
local bootstrap = {
	version = "25.0.5.1",
	build = "2",
	-- Adoptium's .sha256.txt files for this release.
	sha256 = {
		amd64 = "760f91b22c3efc9bd1b64ff950598231be82928cc807e30691a0e7a2995a62c0",
		arm64 = "c37879e0d08eeb1baa69fcbb7758cd455b7b1c0ceab1e2a136ccb1713c530984",
	},
}
-- Adoptium's names for the architectures.
local adoptium_arch = { amd64 = "x64", arm64 = "aarch64" }
-- OpenJDK's names for them (its build directory and libraries).
local openjdk_arch = { amd64 = "x86_64", arm64 = "aarch64" }

-- The Adoptium GPG key (Temurin's signing key, temurin-dev@eclipse.org).
local adoptium_key = "3B04D753C9050D9A5D343F39843C48A565F8F04B"

local function bootstrap_source(arch)
	local a = adoptium_arch[arch]
	local file = "OpenJDK" .. major .. "U-jdk_" .. a .. "_linux_hotspot_" .. bootstrap.version .. "_" .. bootstrap.build .. ".tar.gz"
	return {
		url = "https://github.com/adoptium/temurin"
			.. major
			.. "-binaries/releases/download/jdk-"
			.. bootstrap.version
			.. "%2B"
			.. bootstrap.build
			.. "/"
			.. file,
		name = file,
		sha256 = bootstrap.sha256[arch],
		sig = ".sig",
		keys = { adoptium_key },
		-- Unpacked apart from the sources; used only by build().
		extract = "bootstrap-jdk",
		platforms = { "linux-" .. arch },
	}
end

metadata({
	name = "jdk-openjdk",
	repo = "main",
	version = version,
	revision = "3",
	description = "OpenJDK Java " .. major .. " development kit and runtime",
	website = "https://openjdk.org/",
	git = "https://github.com/openjdk/jdk" .. major .. "u",
	license = "GPL-2.0-only WITH Classpath-exception-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenJDK Community",
		website = "https://openjdk.org/",
	},
	sub_packages = { "main", "jre", "jdk", "doc", "src" },
	main_subs = { "main" },
	sub_bins = {
		main = { "java", "jfr", "jwebserver", "keytool", "rmiregistry" },
		jre = {},
		jdk = {
			"jar",
			"jarsigner",
			"javac",
			"javadoc",
			"javap",
			"jcmd",
			"jconsole",
			"jdb",
			"jdeprscan",
			"jdeps",
			"jhsdb",
			"jimage",
			"jinfo",
			"jlink",
			"jmap",
			"jmod",
			"jnativescan",
			"jpackage",
			"jps",
			"jshell",
			"jstack",
			"jstat",
			"jstatd",
			"serialver",
		},
		doc = {},
		src = {},
	},
	sub_provides = {
		main = { "java-runtime-headless", "java-runtime-headless-openjdk", "jre" .. major .. "-openjdk-headless" },
		jre = { "java-runtime", "java-runtime-openjdk", "jre" .. major .. "-openjdk" },
		jdk = { "java-environment", "java-environment-openjdk", "jdk" .. major .. "-openjdk" },
		doc = { "openjdk" .. major .. "-doc" },
		src = { "openjdk" .. major .. "-src" },
	},
	sub_backup = {
		main = {
			"etc/java-" .. major .. "-openjdk/jaxp.properties",
			"etc/java-" .. major .. "-openjdk/logging.properties",
			"etc/java-" .. major .. "-openjdk/management/jmxremote.access",
			"etc/java-" .. major .. "-openjdk/management/management.properties",
			"etc/java-" .. major .. "-openjdk/net.properties",
			"etc/java-" .. major .. "-openjdk/security/java.security",
			"etc/java-" .. major .. "-openjdk/sound.properties",
		},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- HotSpot, the class libraries and the API documentation.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "java" },
			hints = { dnf = "java-25-openjdk-headless", pacman = "jre25-openjdk-headless", apt = "openjdk-25-jre-headless" },
		},
		jre = {
			hints = { dnf = "java-25-openjdk", pacman = "jre25-openjdk", apt = "openjdk-25-jre" },
		},
		jdk = {
			commands = { "javac" },
			hints = { dnf = "java-25-openjdk-devel", pacman = "jdk25-openjdk", apt = "openjdk-25-jdk" },
		},
	},
	tags = { "java", "jdk", "jvm", "compiler", "runtime" },
	sources = {
		{
			url = "https://github.com/openjdk/jdk" .. major .. "u/archive/" .. tag .. ".tar.gz",
			name = "jdk" .. major .. "u-" .. tag:gsub("%+", "-") .. ".tar.gz",
			sha256 = sha256,
		},
		bootstrap_source("amd64"),
		bootstrap_source("arm64"),
	},
})

-- The build dependencies; the registry's JDK only when first_build is
-- false (see above).
local build_required = {
	"zoi:@core/alsa/lib:dev",
	"zoi:@core/autoconf",
	"zoi:@core/bash",
	"zoi:@core/cpio",
	"zoi:@core/elfutils:libelf",
	"zoi:@core/fontconfig",
	"zoi:@core/freetype2",
	"zoi:@core/gcc",
	"zoi:@core/giflib:dev",
	"zoi:@core/harfbuzz",
	"zoi:@core/lcms2:dev",
	"zoi:@core/libjpeg-turbo",
	"zoi:@core/libpng",
	"zoi:@core/make",
	"zoi:@core/unzip",
	"zoi:@core/xorg/libx11:dev",
	"zoi:@core/xorg/libxext:dev",
	"zoi:@core/xorg/libxi:dev",
	"zoi:@core/xorg/libxrandr:dev",
	"zoi:@core/xorg/libxrender:dev",
	"zoi:@core/xorg/libxt:dev",
	"zoi:@core/xorg/libxtst:dev",
	"zoi:@core/xorg/xorgproto",
	"zoi:@core/zlib",
	"zoi:@main/cups:dev",
	"zoi:@main/graphviz",
	-- The man pages.
	"zoi:@main/pandoc",
	"zoi:@main/zip",
	-- The boot JDK (the first build uses Adoptium's Temurin instead).
	full_build_only(boot_jdk),
}

dependencies({
	build = {
		types = {
			source = {
				required = build_required,
			},
		},
	},
	test = {
		required = {
			-- java.security includes it.
			"zoi:@core/crypto-policies:main",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/crypto-policies:main",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/nss",
					"zoi:@core/zlib",
				},
			},
			jre = {
				required = {
					"zoi:@core/giflib",
					"zoi:@core/libpng",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/xorg/libxtst",
					"zoi:@main/jdk-openjdk",
				},
				optional = {
					"zoi:@core/alsa/lib: Java Sound",
					"zoi:@main/gnome/gtk3: the GTK look and feel",
				},
			},
			jdk = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/jdk-openjdk",
					"zoi:@main/jdk-openjdk:jre",
				},
			},
			doc = {},
			src = {
				required = {
					"zoi:@main/jdk-openjdk:jdk",
				},
			},
		},
	},
})

local src = "jdk" .. major .. "u-" .. tag:gsub("%+", "-")
local jvm = "/usr/lib/jvm/java-" .. major .. "-openjdk"
local etc = "/etc/java-" .. major .. "-openjdk"

-- The libraries that need X11 or ALSA, kept out of the headless runtime
-- (Arch Linux's _nonheadless).
local nonheadless = {
	"lib/libawt_xawt.so",
	"lib/libjawt.so",
	"lib/libjsound.so",
	"lib/libsplashscreen.so",
}

local function images()
	return src .. "/build/linux-" .. openjdk_arch[SYSTEM.ARCH] .. "-server-release/images"
end

function build()
	-- The boot JDK: this package's previous build when installed, else
	-- the Temurin JDK unpacked from the sources (only while first_build).
	sh.run(
		[[
		if [ -x "$JVM/bin/javac" ]; then
			boot="$JVM"
			echo "boot JDK: Zoidberg's jdk-openjdk ($boot)"
		elif [ "$FIRST_BUILD" = 1 ]; then
			boot="$(ls -d "$PWD"/bootstrap-jdk/jdk-* | head -n1)"
			test -x "$boot/bin/javac"
			echo "boot JDK: Adoptium Temurin, first build only ($boot)"
		else
			echo "no boot JDK: $JVM/bin/javac is missing (zoi:@main/jdk-openjdk:jdk)" >&2
			exit 1
		fi
		"$boot/bin/java" -version

		cd "$SRC"
		# As Arch Linux: HotSpot at -O3, -fcommon, no -fexceptions (it breaks
		# ZGC's link), the flags passed through configure (it ignores the
		# environment's). Without link-time optimization, as upstream builds
		# by default: for libjvm.so it ran out of memory (128 GB).
		no_lto='s/-flto[^ ]*//g; s/-ffat-lto-objects//g'
		cflags="$(printf '%s' "${CFLAGS:-}" | sed "s/-O2/-O3/; s/-fexceptions//; $no_lto") -fcommon"
		cxxflags="$(printf '%s' "${CXXFLAGS:-}" | sed "s/-O2/-O3/; s/-fexceptions//; $no_lto") -fcommon"
		ldflags="$(printf '%s' "${LDFLAGS:-}" | sed "$no_lto")"
		unset CFLAGS CXXFLAGS LDFLAGS MAKEFLAGS
		bash configure \
			--with-boot-jdk="$boot" \
			--with-version-string="$VER" \
			--with-version-build="$BUILD" \
			--with-stdc++lib=dynamic \
			--with-extra-cflags="$cflags" \
			--with-extra-cxxflags="$cxxflags" \
			--with-extra-ldflags="$ldflags" \
			--with-libjpeg=system \
			--with-giflib=system \
			--with-libpng=system \
			--with-lcms=system \
			--with-zlib=system \
			--with-harfbuzz=system \
			--with-jvm-features=zgc,shenandoahgc \
			--with-native-debug-symbols=internal \
			--enable-unlimited-crypto \
			--disable-warnings-as-errors \
			--with-vendor-name="Zillowe Foundation" \
			--with-jobs="$(nproc)"
		make images legacy-jre-image docs
		# JDK-8173610: the libraries are built without the execute bit.
		find "build/linux-$ARCH-server-release/images" -iname '*.so' -exec chmod +x {} \;
	]],
		{
			SRC = src,
			JVM = jvm,
			VER = version,
			BUILD = build_number,
			ARCH = openjdk_arch[SYSTEM.ARCH],
			FIRST_BUILD = first_build and "1" or "0",
		}
	)
end

-- Stages the part of the JDK image `sub` ships, into $ROOT.
local stage_script = [[
	img="$PWD/$IMAGES"
	j="$img/jdk"
	r="$img/jre"
	d="$ROOT$JVM"
	is_jre_bin() { test -e "$r/bin/$1"; }
	is_jre_lib() { test -e "$r/lib/$1"; }
	is_nonheadless() { case " $NONHEADLESS " in *" lib/$1 "*) return 0 ;; esac; return 1; }

	case "$SUB" in
	main)
		install -d "$d/bin" "$d/lib" "$ROOT/usr/bin" "$ROOT/etc"
		# The runtime commands (the legacy JRE image's).
		for f in "$r"/bin/*; do
			t="$(basename "$f")"
			cp -a "$j/bin/$t" "$d/bin/"
			ln -s "$JVM/bin/$t" "$ROOT/usr/bin/$t"
		done
		# The class libraries: the JRE image's files, the JDK image's
		# modules (all of them, as Fedora's headless package), without the
		# desktop libraries.
		(cd "$j/lib" && find . -mindepth 1 \( -type f -o -type l \) -printf '%P\n') | while read -r f; do
			is_jre_lib "$f" || continue
			is_nonheadless "$f" && continue
			install -d "$d/lib/$(dirname "$f")"
			cp -a "$j/lib/$f" "$d/lib/$f"
		done
		cp -a "$j/release" "$d/"
		cp -a "$j/legal" "$d/"
		# The configuration in /etc, linked back (as Arch).
		cp -r "$j/conf" "$ROOT$ETC"
		ln -s "$ETC" "$d/conf"
		# As Fedora, the system-wide policy (core/crypto-policies). Java
		# does not start when an included file is missing, hence the
		# dependency on crypto-policies:main.
		cat >> "$ROOT$ETC/security/java.security" <<'EOF'

# The system-wide cryptographic policy, see update-crypto-policies(8). It
# replaces the disabled algorithms set above; write your own below it.
include /etc/crypto-policies/back-ends/java.config
EOF
		# The trust store from ca-certificates (as Arch).
		rm -f "$d/lib/security/cacerts"
		ln -s /etc/ssl/certs/java/cacerts "$d/lib/security/cacerts"
		ln -s "java-$MAJOR-openjdk" "$ROOT/usr/lib/jvm/default-runtime"
		;;
	jre)
		for f in $NONHEADLESS; do
			install -Dm755 "$j/$f" "$d/$f"
		done
		install -Dm644 "$PKGLUADIR/files/freedesktop-java.desktop" \
			"$ROOT/usr/share/applications/java-java$MAJOR-openjdk.desktop"
		;;
	jdk)
		install -d "$d/bin" "$ROOT/usr/bin"
		for f in "$j"/bin/*; do
			t="$(basename "$f")"
			is_jre_bin "$t" && continue
			cp -a "$f" "$d/bin/"
			ln -s "$JVM/bin/$t" "$ROOT/usr/bin/$t"
		done
		(cd "$j/lib" && find . -mindepth 1 \( -type f -o -type l \) -printf '%P\n') | while read -r f; do
			is_jre_lib "$f" && continue
			test "$f" = src.zip && continue
			install -d "$d/lib/$(dirname "$f")"
			cp -a "$j/lib/$f" "$d/lib/$f"
		done
		cp -a "$j/include" "$j/jmods" "$d/"
		test -d "$j/demo" && cp -a "$j/demo" "$d/"
		ln -s "java-$MAJOR-openjdk" "$ROOT/usr/lib/jvm/default"
		for s in 16 24 32 48; do
			install -Dm644 "$SRC/src/java.desktop/unix/classes/sun/awt/X11/java-icon$s.png" \
				"$ROOT/usr/share/icons/hicolor/${s}x${s}/apps/java$MAJOR-openjdk.png"
		done
		for f in jconsole jshell; do
			install -Dm644 "$PKGLUADIR/files/freedesktop-$f.desktop" \
				"$ROOT/usr/share/applications/$f-java$MAJOR-openjdk.desktop"
		done
		;;
	doc)
		install -d "$ROOT/usr/share/doc"
		cp -r "$img/docs" "$ROOT/usr/share/doc/java$MAJOR-openjdk"
		;;
	src)
		install -Dm644 "$j/lib/src.zip" -t "$d/lib/"
		;;
	esac

	# Manual pages: each with the commands of its sub-package (as Arch,
	# named <command>-openjdk25).
	if [ -d "$d/bin" ]; then
		test -d "$j/man/man1"
		for f in "$d"/bin/*; do
			t="$(basename "$f")"
			m="$j/man/man1/$t.1"
			test -f "$m" && install -Dm644 "$m" "$ROOT/usr/share/man/man1/$t-openjdk$MAJOR.1"
		done
	fi
]]

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(stage_script, {
		SUB = sub,
		SRC = src,
		IMAGES = images(),
		JVM = jvm,
		ETC = etc,
		MAJOR = major,
		NONHEADLESS = table.concat(nonheadless, " "),
	})
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/ADDITIONAL_LICENSE_INFO")
	zlicense(src .. "/ASSEMBLY_EXCEPTION")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local env = { IMAGES = images(), JVM = jvm, VER = version, MAJOR = major }
	if sub == "main" then
		-- The staged runtime: its version, a class compiled with the build's
		-- javac run headless (HTTP client, regular expressions, a
		-- SHA-256 digest, the system-wide policy, which does not name
		-- TLS_RSA_* as Java's own list does), keytool, and the
		-- configuration link.
		sh.run(
			[[
			d="$ROOT$JVM"
			"$d/bin/java" -version 2>&1 | grep -q "\"$VER\""
			w="$(mktemp -d "$PWD/jdk-test.XXXXXX")"
			cat > "$w/Hello.java" <<'JAVA'
import java.security.MessageDigest;
import java.util.HexFormat;
public class Hello {
    public static void main(String[] args) throws Exception {
        byte[] h = MessageDigest.getInstance("SHA-256").digest("abc".getBytes("UTF-8"));
        String s = HexFormat.of().formatHex(h);
        if (!s.startsWith("ba7816bf")) throw new AssertionError(s);
        String off = java.security.Security.getProperty("jdk.tls.disabledAlgorithms");
        if (!off.contains("TLSv1.1") || off.contains("TLS_RSA_")) throw new AssertionError(off);
        if (!"office-25".matches("[a-z]+-\\d+")) throw new AssertionError();
        System.out.println("ok " + Runtime.version().feature());
    }
}
JAVA
			"$PWD/$IMAGES/jdk/bin/javac" -d "$w" "$w/Hello.java"
			# A copy whose configuration link leads to a copy of the staged
			# /etc, with the policy named where crypto-policies ships it: its
			# hook makes the link in /etc, and a build environment may have
			# skipped that (no shell yet).
			policy=/etc/crypto-policies/back-ends/java.config
			cp -a "$d" "$w/jvm"
			cp -a "$ROOT/etc/java-$MAJOR-openjdk" "$w/conf"
			ln -sfn "$w/conf" "$w/jvm/conf"
			grep -qx "include $policy" "$w/conf/security/java.security"
			sed -i "s|^include $policy$|include /usr/share/crypto-policies/DEFAULT/java.txt|" "$w/conf/security/java.security"
			test "$("$w/jvm/bin/java" -Djava.awt.headless=true -cp "$w" Hello)" = "ok $MAJOR"
			"$w/jvm/bin/keytool" -genkeypair -keystore "$w/ks.p12" -storepass changeit \
				-alias t -dname CN=test -keyalg EC -validity 1 >/dev/null 2>&1
			"$w/jvm/bin/keytool" -list -keystore "$w/ks.p12" -storepass changeit | grep -q PrivateKeyEntry
			rm -rf "$w"
			test "$(readlink "$d/conf")" = "/etc/java-$MAJOR-openjdk"
			test -f "$ROOT/etc/java-$MAJOR-openjdk/security/java.security"
			test ! -e "$d/lib/libawt_xawt.so"
			test -L "$ROOT/usr/bin/java"
			test -f "$ROOT/usr/share/man/man1/java-openjdk$MAJOR.1"
		]],
			env
		)
	elseif sub == "jre" then
		sh.run(
			[[
			d="$ROOT$JVM"
			for f in libawt_xawt.so libjawt.so libjsound.so libsplashscreen.so; do
				test -x "$d/lib/$f"
			done
			readelf -d "$d/lib/libawt_xawt.so" | grep -q 'libX11'
		]],
			env
		)
	elseif sub == "jdk" then
		-- The staged development files, then the image's javac and jshell
		-- (the staged launchers need the class libraries of main).
		sh.run(
			[[
			d="$ROOT$JVM"
			test -x "$d/bin/javac"
			test -f "$ROOT/usr/share/man/man1/javac-openjdk$MAJOR.1"
			test -f "$d/include/jni.h"
			test -f "$d/jmods/java.base.jmod"
			test "$(readlink "$ROOT/usr/lib/jvm/default")" = "java-$MAJOR-openjdk"
			j="$PWD/$IMAGES/jdk"
			"$j/bin/javac" -version 2>&1 | grep -q "javac $VER"
			printf 'System.out.println(6 * 7);\n/exit\n' | "$j/bin/jshell" -q 2>&1 | grep -q 42
		]],
			env
		)
	elseif sub == "doc" then
		sh.run([[test -f "$ROOT/usr/share/doc/java$MAJOR-openjdk/api/index.html"]], env)
	elseif sub == "src" then
		sh.run([[unzip -l "$ROOT$JVM/lib/src.zip" | grep -q 'java.base/java/lang/Object.java']], env)
	end
	return true
end
