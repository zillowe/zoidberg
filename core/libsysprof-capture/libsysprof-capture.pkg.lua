local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball of Sysprof; the hash matches Alpine Linux's
-- APKBUILD (sha512). GNOME publishes no signatures for it (Arch Linux
-- builds the git tag).
local sha512 =
	"110840fa6a2f87a8eaa7424dc9d1fcd4cbc60345216dda856eeeeccec042e94d25e9c4587c083339a57d736f77f8e550d0a83eaceefbcac32750f98b4d19dc88"
local series = version:match("^(%d+)")

-- Only Sysprof's capture library, as Arch Linux's libsysprof-capture split
-- package: the static library, headers and pkg-config file that GLib (its
-- sysprof option) and other GNOME libraries link in to write profiler
-- marks. Built as GLib builds Sysprof as a subproject: no GTK profiler,
-- libsysprof, sysprofd, tools, help, examples or tests.

metadata({
	name = "libsysprof-capture",
	repo = "core",
	version = version,
	revision = "1",
	description = "The capture library of the Sysprof profiler",
	website = "https://apps.gnome.org/Sysprof/",
	git = "https://gitlab.gnome.org/GNOME/sysprof",
	license = "BSD-2-Clause-Patent",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the Sysprof contributors",
		website = "https://gitlab.gnome.org/GNOME/sysprof",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "profiling", "gnome", "devel" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/sysprof/" .. series .. "/sysprof-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/sysprof/" .. series .. "/sysprof-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "sysprof-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtk=false",
			"-Dlibsysprof=false",
			"-Dsysprofd=none",
			"-Dpolkit-agent=disabled",
			"-Ddebuginfod=disabled",
			"-Dintrospection=disabled",
			"-Ddocs=false",
			"-Dhelp=false",
			"-Dtools=false",
			"-Dtests=false",
			"-Dexamples=false",
			"-Dinstall-static=true",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/src/libsysprof-capture/COPYING")
end

function test()
	-- A program linked with the staged static library writes a capture
	-- file with a mark, which the library's reader reads back.
	sh.run([[
		pc="$(ls "$ROOT"/usr/lib/pkgconfig/sysprof-capture-*.pc)"
		test -f "$ROOT"/usr/lib/libsysprof-capture-*.a
		pkgname="$(basename "$pc" .pc)"
		cat > capture-test.c <<'C'
#include <unistd.h>
#include <sysprof-capture.h>
int main(void)
{
	SysprofCaptureWriter *w = sysprof_capture_writer_new("capture-test.syscap", 0);
	if (!w)
		return 1;
	sysprof_capture_writer_add_mark(w, SYSPROF_CAPTURE_CURRENT_TIME, -1, getpid(), 10,
		"zoi", "test", "a mark");
	sysprof_capture_writer_flush(w);
	sysprof_capture_writer_unref(w);
	SysprofCaptureReader *r = sysprof_capture_reader_new("capture-test.syscap");
	if (!r)
		return 2;
	SysprofCaptureFrameType type;
	int marks = 0;
	while (sysprof_capture_reader_peek_type(r, &type)) {
		if (type == SYSPROF_CAPTURE_FRAME_MARK)
			marks++;
		if (!sysprof_capture_reader_skip(r))
			break;
	}
	sysprof_capture_reader_unref(r);
	return marks == 1 ? 0 : 3;
}
C
		gcc capture-test.c -o capture-test $(PKG_CONFIG_SYSROOT_DIR="$ROOT" \
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --cflags --libs --static "$pkgname")
		./capture-test
	]])
	return true
end
