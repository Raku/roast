use Test;
use lib $*PROGRAM.parent(2).add("packages/Test-Helpers");
use Test::Util;

plan 29;

=begin description

Testing parameter traits for subroutines

=end description

# L<S06/"Parameter traits">

my $foo=1;

# test twice, once with assignment and once with increment, rakudo
# used to catch the first but not the latter.
#
throws-like '
    my $tmp = 1;
    sub mods_param ($x) { $x++; }
    mods_param($tmp)
    ',
    X::Multi::NoMatch,
    'can\'t modify parameter, constant by default';

throws-like '
    my $tmp = 1;
    sub mods_param ($x) { $x = 1; }
    mods_param($tmp)
    ',
    Exception,
    'can\'t modify parameter, constant by default';

# is readonly
throws-like 'sub mods_param_constant ($x is readonly) { $x++; };
             mods_param_constant($foo);',
             X::Multi::NoMatch,
            'can\'t modify constant parameter, constant by default';

sub mods_param_rw ($x is rw) { $x++; }
dies-ok  { mods_param_rw(1) }, 'can\'t modify constant even if we claim it\'s rw';
sub mods_param_rw_enforces ($x is rw) { $x; }
throws-like { mods_param_rw_enforces(1) },
    X::Parameter::RW,
    'is rw dies in signature binding if passed a literal Int';
throws-like { mods_param_rw_enforces($[1,2]) },
    X::Parameter::RW,
    'is rw dies in signature binding if passed an itemized array';

lives-ok  { mods_param_rw($foo) }, 'pass by "is rw" doesn\'t die';
is($foo, 2, 'pass by reference works');

# https://github.com/Raku/old-issue-tracker/issues/5728
multi sub param_rw_ro ($x is rw) { "fee $x" }
multi sub param_rw_ro ($x) { "foo $x" }
$foo = "fie";
is param_rw_ro($foo), "fee fie", 'trait "is rw" used to narrow multi-dispatch';
is param_rw_ro("fum"), "foo fum", 'trait "is rw" used to narrow multi-dispatch (converse)';

# is copy
$foo=1;
sub mods_param_copy ($x is copy) {$x++;}
lives-ok { mods_param_copy($foo) }, 'is copy';
is($foo, 1, 'pass by value works');

# `is copy` from a readonly source: the copy must be writable
my constant RO = 5;
sub mods_param_copy_constant ($x is copy)       { $x = 9; $x }
sub mods_param_copy_native   (int32 $x is copy) { $x = 9; $x }
sub mods_param_copy_boxed    (Int $x is copy)   { $x = 9; $x }
sub mods_param_copy_named    (:$x is copy)      { $x = 9; $x }
sub mods_param_copy_default  ($x is copy = RO)  { $x = 9; $x }
is mods_param_copy_constant(RO),  9, 'is copy of a constant';
is mods_param_copy_native(RO),    9, 'is copy of a constant, native';
is mods_param_copy_boxed(RO),     9, 'is copy of a constant, boxed';
is mods_param_copy_named(:x(RO)), 9, 'is copy of a constant, named';
is mods_param_copy_default(),     9, 'is copy defaulting to a constant';
is RO, 5, 'the constant is unchanged';

# same test with default value
sub boom ($arg is copy = 0) { $arg++ }

lives-ok { boom(42) }, "can modify a copy";


# is raw
{
    $foo=1;
    sub mods_param_raw ($x is raw) { $x++;  }
    dies-ok { mods_param_raw(1); }, 'is raw with non-lvalue';
    lives-ok { mods_param_raw($foo); }, 'is raw with non-lvalue';
    is($foo, 2, 'is raw works');
}


# with <-> we should still obey readonly traits
{
    my $anon1 = <-> $a is readonly, $b { $b++ };
    my $anon2 = <-> $a is readonly, $b { $a++ };
    my $x = 1;
    $anon1($x, $x);
    is($x, 2,                   '<-> does not override explicit traits (sanity)');
    #?rakudo 2 todo 'is readonly does not override'
    dies-ok({ $anon2($x, $x) }, '<-> does not override explicit traits');
    is($x, 2,                   '<-> does not override explicit traits (sanity)');
}


{
    try { EVAL 'my $gack; sub oh_noes( $gack is nonesuch ) { }' };

    ok  $!  ~~ Exception,  "Can't use an unknown trait";
    ok "$!" ~~ /trait/,    'error message mentions trait';
    ok "$!" ~~ /nonesuch/, 'error message mentions the name of the trait';
}

# https://github.com/Raku/old-issue-tracker/issues/6661
is_run ｢
    sub infix:<foo1> is tighter(&[**]) is tighter(&[**])
             is looser(&[**])  is looser(&[**])
             is equiv(&[**])   is equiv(&[**]) {}
    sub infix:<foo2> is rw is rw {}
    sub infix:<foo3> is default is default {}
    sub infix:<foo5> is raw is raw {}
    -> $ is readonly is readonly {}
    print 'pass';
｣, {:err{
    .lc.contains: <duplicate tighter looser equiv rw default readonly raw>.all
}, :out<pass>}, 'duplicate traits warn';

# vim: expandtab shiftwidth=4
