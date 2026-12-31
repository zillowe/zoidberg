local version = ZOI.VERSION or "1.27.5"
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. The release is also signed; the
-- signature is verified below.
local sha512 =
	"01f9ab35cf9860028a5f8528823658c7e4905404719e7714ea7e6978748c9817401c1361d3e025e12cc3f07b3cabdedc1910a5cc4a8adc75b3d578eb92dabace"
-- Google's Linux package signing key, which signs Go releases; listed as a
-- valid key by Arch Linux.
local signing_key = "EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"

-- As Arch Linux builds it, and with upstream's whole test suite (run.bash)
-- as Arch runs it.
--
-- Bootstrap: Go is written in Go. As Arch Linux, the previous build of
-- this package (core/go, signed by the registry) is the bootstrap
-- toolchain; Go 1.27 needs Go 1.24.6 or later for it. Since Go 1.21 the
-- toolchain's build is reproducible whatever bootstrap compiler built it,
-- so the result does not depend on which earlier go was used, and no
-- prebuilt binary from outside the registry is needed. (A registry
-- without core/go yet would need it built once with any Go >= 1.24.6.)
--
-- Rocky Linux builds the same 1.27.5 with Red Hat's FIPS patches (OpenSSL
-- backed crypto), the race detector rebuilt from LLVM's sources, and
-- patches skipping tests on its own build machines; not taken (the race
-- detector here is upstream's, shipped in the source tarball).

metadata({
	name = "go",
	repo = "core",
	version = version,
	revision = "3",
	description = "Core compiler tools for the Go programming language",
	website = "https://go.dev/",
	git = "https://go.googlesource.com/go",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Go Authors",
		website = "https://go.dev/",
	},
	-- GCC's Go front end has the two commands too (@core/gcc:gcc-go); these
	-- are the default.
	alternatives = {
		{ name = "go", path = "${usrroot}/usr/lib/go/bin/go", link = "${usrroot}/usr/bin/go", priority = 100 },
		{ name = "gofmt", path = "${usrroot}/usr/lib/go/bin/gofmt", link = "${usrroot}/usr/bin/gofmt", priority = 100 },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	ci = {
		-- The build and the whole test suite: long on the default 2-vCPU
		-- runner.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	-- As Arch Linux (options=(!strip), then only the commands stripped):
	-- the sources, tests and libraries in GOROOT include ELF files the
	-- standard library's tests read (debug/elf testdata, the race
	-- detector's objects); stripping them breaks `go test` there.
	debug = {
		exclude = {
			"usr/lib/go/src/**",
			"usr/lib/go/test/**",
			"usr/lib/go/misc/**",
			"usr/lib/go/lib/**",
		},
	},
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "go" },
		hints = { dnf = "gcc-go", pacman = "go" },
	},
	tags = { "go", "compiler", "toolchain" },
	sources = {
		{
			url = "https://go.dev/dl/go" .. version .. ".src.tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- Go is built with Go (GOROOT_BOOTSTRAP).
					"zoi:@core/go",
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

function build()
	-- As Arch Linux. DWARF 5 is off, as Arch Linux (its debugedit does not
	-- read Go's DWARF 5 yet).
	sh.run([[
		export GOROOT_FINAL=/usr/lib/go
		export GOROOT_BOOTSTRAP=/usr/lib/go
		export GOEXPERIMENT=nodwarf5
		cd go/src
		./make.bash -v
	]])
end

function package()
	sh.run([[
		cd go
		goarch="$(./bin/go env GOARCH)"
		install -d "$ROOT/usr/lib/go" "$ROOT/usr/share/doc/go" \
			"$ROOT/usr/lib/go/pkg/linux_${goarch}_dynlink" "$ROOT/usr/lib/go/pkg/linux_${goarch}_race"
		cp -a bin pkg src lib misc api test "$ROOT/usr/lib/go"
		cp -r doc/* "$ROOT/usr/share/doc/go"
		ln -sf /usr/share/doc/go "$ROOT/usr/lib/go/doc"
		install -Dm644 VERSION "$ROOT/usr/lib/go/VERSION"
		rm -rf "$ROOT/usr/lib/go/pkg/bootstrap" "$ROOT/usr/lib/go/pkg/obj/go-build"
		# The default environment (go.dev/issue/57179).
		install -Dm644 go.env "$ROOT/usr/lib/go/go.env"
	]])
	zlicense("go/LICENSE")
end

-- Tests of run.bash (its dist test names) left out, as Arch Linux: the
-- sanitizer tests' LeakSanitizer crashes (go.dev/issue/74476).
local skipped_dist_tests = {
	"cmd/cgo/internal/testsanitizers",
}

function test()
	-- Upstream's whole test suite, as Arch Linux runs it: every package's
	-- tests in short mode (no external network), cgo, the race detector
	-- and the toolchain's own tests, on the toolchain just built, with
	-- longer timeouts for a loaded CI machine. It goes on after a failure
	-- (-k) and fails at the end.
	sh.run(
		[[
		export GO_TEST_TIMEOUT_SCALE=3
		export PATH="$PWD/go/bin:$PATH"
		cd go/src
		./run.bash --no-rebuild -v -v -v -k -run "!($SKIP)"
	]],
		{ SKIP = table.concat(skipped_dist_tests, "|") }
	)

	-- Then the staged toolchain, run from where it is installed: a module
	-- with a test, built and vetted, a cgo program, and gofmt.
	sh.run(
		[[
		export GOTOOLCHAIN=local GOPROXY=off GOFLAGS=-mod=mod
		go="$ROOT/usr/lib/go/bin/go"
		# go and gofmt are alternatives, links that Zoi makes.
		test ! -e "$ROOT/usr/bin/go"
		test ! -e "$ROOT/usr/bin/gofmt"
		# The version carries the experiments it was built with
		# (go1.27.5-X:nodwarf5).
		"$go" version | grep -qE "go$VER(-X:[^ ]+)? linux/amd64"
		test "$("$go" env GOROOT)" = "$(realpath "$ROOT/usr/lib/go")"
		w="$(mktemp -d "$PWD/go-test.XXXXXX")"
		export GOPATH="$w/gopath" GOCACHE="$w/cache"
		mkdir "$w/m"
		cd "$w/m"
		printf 'module example.invalid/m\n\ngo 1.27\n' > go.mod
		cat > main.go <<'GO'
package main

/*
static int twice(int x) { return 2 * x; }
*/
import "C"

import "fmt"

func half(x int) int { return x / 2 }

func main() { fmt.Println(int(C.twice(21)), half(84)) }
GO
		cat > main_test.go <<'GO'
package main

import "testing"

func TestHalf(t *testing.T) {
	if half(10) != 5 {
		t.Fatal("half(10) != 5")
	}
}
GO
		"$go" vet ./...
		"$go" test ./...
		"$go" build -o m .
		test "$(./m)" = "42 42"
		test -z "$("$ROOT/usr/lib/go/bin/gofmt" -l .)"
		cd - >/dev/null
		chmod -R u+w "$w"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
