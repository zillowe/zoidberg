local version = ZOI.VERSION or "3.8.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"893b89cb647e2b7384fd75261513124b594637e7c9e228e9797cb9dda70f35516b8797e7240ab4d4c27c9dc64243b76bcf2287f34174572a8a9d738f1f4f0cc4"
-- Upstream publishes release tarballs without signatures; the hash below
-- matches the SHA-256 GitHub records for the release asset.

-- As Arch Linux builds it, with upstream's DejaGnu test suite as Arch runs
-- it.

metadata({
	name = "libffi",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Portable foreign function interface library",
	website = "https://sourceware.org/libffi/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anthony Green",
		website = "https://sourceware.org/libffi/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libffi.so.8" },
		hints = { dnf = "libffi", pacman = "libffi" },
	},
	tags = { "c", "library", "ffi" },
	sources = {
		{
			url = "https://github.com/libffi/libffi/releases/download/v" .. version .. "/libffi-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the test suite (runtest)
					"zoi:@core/dejagnu",
					"zoi:@core/gcc",
					"zoi:@core/make",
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

local src = "libffi-" .. version

function build()
	-- Arch Linux's options; static trampolines stay off until ghc and
	-- gobject-introspection work with them (libffi PR 647).
	autotools.configure(src, {
		"--disable-static",
		"--disable-multi-os-directory",
		"--disable-exec-static-tramp",
		"--enable-pax_emutramp",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]])
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then a program built
	-- against the staged library calls a function through ffi_call and
	-- through a closure.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/libffi-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <ffi.h>
static int add(int a, int b) { return a + b; }
static void twice(ffi_cif *cif, void *ret, void **args, void *data)
{
	*(ffi_arg *)ret = 2 * *(int *)args[0];
}
int main(void)
{
	ffi_cif cif;
	ffi_type *args[2] = { &ffi_type_sint, &ffi_type_sint };
	int a = 20, b = 22;
	void *vals[2] = { &a, &b };
	ffi_arg r;
	if (ffi_prep_cif(&cif, FFI_DEFAULT_ABI, 2, &ffi_type_sint, args) != FFI_OK)
		return 1;
	ffi_call(&cif, FFI_FN(add), &r, vals);
	if ((int)r != 42)
		return 2;
	void *code;
	ffi_closure *c = ffi_closure_alloc(sizeof(ffi_closure), &code);
	ffi_cif cif1;
	ffi_prep_cif(&cif1, FFI_DEFAULT_ABI, 1, &ffi_type_sint, args);
	if (ffi_prep_closure_loc(c, &cif1, twice, NULL, code) != FFI_OK)
		return 3;
	int got = ((int (*)(int))code)(21);
	ffi_closure_free(c);
	return got == 42 ? 0 : 4;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lffi
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
