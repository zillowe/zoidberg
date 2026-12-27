# What lint does not look at: extra.pl DIR (an unpacked archive) prints
# {"findings": [...], "setuid": [...]} for its files, directories and pool.
use strict; use warnings; use JSON::PP;
my $dir = shift;
open my $h, '<', "$dir/manifest.json" or die "manifest: $!"; local $/; my $m = decode_json(<$h>); close $h;
my (@findings, @setuid, %seen);
sub stack_header {    # undef: not an x86-64 program or library, or it has one
    open my $f, '<:raw', shift or return; read($f, my $e, 64) == 64 or return;
    return if substr($e, 0, 5) ne "\x7fELF\x02";
    my ($type, $machine) = unpack 'x16 v v', $e; return if $machine != 62 or ($type != 2 and $type != 3);
    my ($off, $size, $n) = (unpack('x32 Q<', $e), unpack('x54 v v', $e));
    seek $f, $off, 0; read $f, my $ph, $size * $n;
    for (0 .. $n - 1) { return if unpack('V', substr $ph, $_ * $size, 4) == 0x6474e551 }
    return 1;
}
for my $sub (sort keys %{ $m->{mappings} }) {
    my $s = $m->{mappings}{$sub}{scopes}; my $x = $s->{system} // (values %$s)[0] or next;
    for my $k ('dirs', 'files') {
        for my $f (@{ $x->{$k} // [] }) {
            my $path = $f->{dest} // $f->{path}; my $mode = ($f->{mode} // 0) & 07777;
            next if $seen{"$k $path"}++;
            push @setuid, { kind => $k eq 'dirs' ? 'directory' : 'file', path => $path, mode => sprintf('%o', $mode), owner => $f->{owner}, group => $f->{group} } if $mode & 06000;
            if ($k eq 'dirs') {
                push @findings, { check => 'dir-world-writable', level => 'error', sub_package => $sub, path => $path, message => sprintf('directory mode %o lets everyone write it, without the sticky bit', $mode) } if $mode & 02 and !($mode & 01000);
            } elsif ($sub ne 'debug' and stack_header("$dir/pool/$f->{hash}")) {
                push @findings, { check => 'elf-no-stack-header', level => 'error', sub_package => $sub, path => $path, message => 'has no PT_GNU_STACK header, which glibc reads as asking for an executable stack' };
            }
        }
    }
}
# Links to a license text that this archive does not have.
for my $sub (sort keys %{ $m->{mappings} }) {
    next if $sub eq 'debug';
    my $s = $m->{mappings}{$sub}{scopes}; my $x = $s->{system} // (values %$s)[0] or next;
    my %have = map { $_ => 1 } (map { $_->{dest} } @{ $x->{files} // [] }), (map { $_->{link} } @{ $x->{symlinks} // [] });
    for my $l (@{ $x->{symlinks} // [] }) {
        my ($link, $target) = @$l{qw(link target)};
        next unless $link =~ m{/share/licenses/} and !$seen{"link $link"}++;
        my $to = $target =~ m{^/} ? '${usrroot}' . $target : $target =~ m{^\$} ? $target : $link =~ s{[^/]*$}{}r . $target;
        1 while $to =~ s{/\.(?=/|$)}{} or $to =~ s{//}{/} or $to =~ s{/(?!\.\./)[^/]+/\.\.(?=/|$)}{};
        next if $have{$to} or grep { index($_, "$to/") == 0 } keys %have;
        push @findings, { check => 'license-link-dangling', level => 'warning', sub_package => $sub, path => $link, message => "links to $target, which this archive does not have" };
    }
}
print encode_json({ findings => \@findings, setuid => \@setuid });
