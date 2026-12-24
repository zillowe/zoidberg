local version = ZOI.VERSION or "0.21.8.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"0a2ae5d86dc635df0a126f1483d917c8fd41cc0c534869ae0612291394b76fb1b2ab6ba27d2f020e123de979338a970d6653fa574d000826b4792be4c1075150"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag
-- signed by Niels De Graef, A7C626E13F9AD776776BD9CA1D8A57CF2E8D36A3, which
-- needs a checkout). The tarball is pinned by hash; the hash matches
-- Gentoo's Manifest (sha512).
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it (with TPM2 support, the GIR and typelib data,
-- the Vala bindings and the API reference), split as Arch Linux:
--   main: the library, secret-tool, the introspection data and Vala API
--   docs: the API reference built with gi-docgen (Arch's libsecret-docs)
-- Upstream's tests run as Arch Linux's check(): against a software TPM
-- (swtpm, reached through tpm2-abrmd on a private session bus) and mock
-- Secret Services written for gjs and Python's D-Bus and GObject bindings;
-- test() also uses the parts of the staged library that need no Secret
-- Service.

metadata({
	name = "libsecret",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Library for storing and retrieving passwords and other secrets",
	website = "https://gnome.pages.gitlab.gnome.org/libsecret/",
	git = "https://gitlab.gnome.org/GNOME/libsecret",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libsecret contributors",
		website = "https://gitlab.gnome.org/GNOME/libsecret",
	},
	bins = { "secret-tool" },
	provides = { "libsecret-1.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libsecret-1.so.0" },
			hints = { dnf = "libsecret", pacman = "libsecret" },
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	-- Binaries and libraries of sub-packages other than the ones above.
	sub_bins = { docs = {} },
	sub_provides = { docs = {} },
	tags = { "c", "library", "secrets", "security" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libsecret/" .. series .. "/libsecret-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libsecret/" .. series .. "/libsecret-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					-- The manual page (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					-- The API reference.
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The GIR and typelib data.
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libgcrypt",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/tpm2-tss",
					-- The Vala bindings (vapigen).
					"zoi:@core/vala",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgcrypt",
					"zoi:@core/tpm2-tss",
				},
				-- Arch Linux's optional org.freedesktop.secrets: a secret
				-- storage backend (KeePassXC and KWallet's secret service
				-- can stand in for gnome-keyring).
				optional = {
					"zoi:@main/gnome/gnome-keyring: secret storage backend (org.freedesktop.secrets)",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests (Arch Linux's checkdepends): the session
			-- bus, the software TPM and its resource manager, and the
			-- mock services' languages
			"zoi:@core/dbus",
			"zoi:@core/swtpm",
			"zoi:@main/gnome/gjs",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pygobject",
			"zoi:@main/tpm2-abrmd",
		},
	},
})

local src = "libsecret-" .. version

function prepare()
	-- As Arch Linux: the secure memory tests fail in containers.
	once.run("prepared", function()
		sh.run([[sed -ri '/test-(secmem|dh-length)/d' "$SRC/egg/meson.build"]], { SRC = src })
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson): TPM2 support, the
	-- GIR data, the Vala bindings and the API reference (gi-docgen) at
	-- their defaults (enabled).
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dpython.bytecompile=1",
			"-Dgtk_doc=true",
			"-Dintrospection=true",
			"-Dvapi=true",
			"-Dtest_setup=disabled",
			"-Dtpm2=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	if sub == "docs" then
		files.keep({ "usr/share/doc" })
	else
		sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -s "$ROOT/usr/share/doc/libsecret-1/index.html"]])
		return true
	end
	-- Upstream's tests, as Arch Linux's check(): a session bus with
	-- tpm2-abrmd in front of a fresh swtpm; both want to be told that the
	-- build runs as root.
	sh.run([=[
		dbus-run-session -- sh -ec '
			export TPM_PATH="$PWD/tpm"
			rm -rf "$TPM_PATH"
			mkdir -p "$TPM_PATH"
			export XDG_CONFIG_HOME="$PWD/tpm-config"
			swtpm_setup --create-config-files overwrite,root
			swtpm_setup --tpm2 --tpm-state "$TPM_PATH" --createek --allow-signing \
				--decryption --overwrite --display
			swtpm socket --tpm2 --flags startup-clear \
				--server type=unixio,path="$TPM_PATH/socket" \
				--ctrl type=unixio,path="$TPM_PATH/socket.ctrl" &
			p1=$!
			sleep 1
			tpm2-abrmd --allow-root --tcti=swtpm:path="$TPM_PATH/socket" --session --flush-all &
			p2=$!
			trap "kill $p1 $p2; wait" EXIT
			export TCTI=tabrmd:bus_type=session
			meson test -C build --print-errorlogs
		'
	]=])
	-- A program built against the staged library makes a password schema
	-- and a secret value, which need no Secret Service (storing and looking
	-- up do); and secret-tool, its manual page and the library's TPM2 link.
	sh.run([[
		test -x "$ROOT/usr/bin/secret-tool"
		ls "$ROOT"/usr/share/man/man1/secret-tool.1* >/dev/null
		readelf -d "$ROOT/usr/lib/libsecret-1.so.0" | grep -q 'libtss2-esys'
		# The introspection data and Vala bindings.
		test -s "$ROOT/usr/share/gir-1.0/Secret-1.gir"
		test -s "$ROOT/usr/lib/girepository-1.0/Secret-1.typelib"
		test -s "$ROOT/usr/share/vala/vapi/libsecret-1.vapi"
		w="$(mktemp -d "$PWD/libsecret-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <libsecret/secret.h>
int main(void)
{
	const SecretSchema *s = secret_schema_new("org.zoi.Test", SECRET_SCHEMA_NONE,
		"user", SECRET_SCHEMA_ATTRIBUTE_STRING, NULL);
	if (!s || strcmp(s->name, "org.zoi.Test"))
		return 1;
	SecretValue *v = secret_value_new("hunter2", -1, "text/plain");
	int ok = strcmp(secret_value_get_text(v), "hunter2") == 0;
	secret_value_unref(v);
	secret_schema_unref((SecretSchema *)s);
	return ok ? 0 : 2;
}
C
		gcc t.c -o t -I"$ROOT/usr/include/libsecret-1" $(pkg-config --cflags gio-2.0) \
			-L"$ROOT/usr/lib" -lsecret-1 $(pkg-config --libs gio-2.0)
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
