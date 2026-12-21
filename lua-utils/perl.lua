-- Perl modules built with ExtUtils::MakeMaker (Makefile.PL), from the source
-- tree `dir`, into the vendor directories as Arch Linux installs them.
local sh = REQUIRE("sh")
local M = {}

--- Configures (answering prompts with their defaults) and builds.
function M.build(dir)
	sh.run(
		[[
		cd "$DIR"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		{ DIR = dir }
	)
end

--- Installs into the staged root, without the build host's bookkeeping files
--- (perllocal.pod, .packlist) or the empty directories they leave.
function M.install(dir)
	sh.run(
		[[
		make -C "$DIR" install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		{ DIR = dir }
	)
end

--- Loads each of `modules` (Foo::Bar) from the staged vendor directories:
--- the pure-Perl one and the one for compiled (XS) modules, whose path has
--- perl's version in it (/usr/lib/perl5/5.44/vendor_perl), as perl reports
--- them.
function M.test_load(modules)
	sh.run(
		[[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		for module in $MODULES; do
			perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -M"$module" -e 1
		done
	]],
		{ MODULES = table.concat(modules, " ") }
	)
end

return M
