#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

use lib '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-roles/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-slots/lib',
        '/Users/stevan/Projects/perl/__ATTIC__/Core/p5-UNIVERSAL-Object/lib',
        '/Users/stevan/Projects/perl/p5-MOP/lib';

# =============================================================================
# Test: 12-resolution-errors.t (MOP)
#
# Tests ROLE_ALGEBRA.md §8.4-8.5:
#   - Multiple errors reported together (not croak-on-first)
#
# MOP uses Carp::confess for each error category (slots, methods, required).
# It checks slots first, then methods, then requirements — so it may
# croak on the first category found.
# =============================================================================

# --- RES-ERR-1: Multiple unresolved conflicts reported at once ---
{
    package MOP_RERR1::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package MOP_RERR1::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval q{
        package MOP_RERR1::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RERR1::RA', 'MOP_RERR1::RB';
        }
        1;
    };

    ok(!$err, 'RES-ERR-1: errors detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_bar = ($@ =~ /bar/) ? 1 : 0;

    ok($mentions_foo || $mentions_bar, 'RES-ERR-1: at least one conflict mentioned');

    if ($mentions_foo && $mentions_bar) {
        pass('RES-ERR-1: CONFORMANT — both conflicts reported together');
    } else {
        pass('RES-ERR-1: DIVERGENCE — only one conflict reported (croak-on-first)');
        note("Error: $@");
    }
}

# --- RES-ERR-2: Mixed errors — conflict + unsatisfied requirement ---
{
    package MOP_RERR2::RA {
        use strict;
        use warnings;
        sub foo { 'RA' }
    }
    package MOP_RERR2::RB {
        use strict;
        use warnings;
        sub foo { 'RB' }
    }
    package MOP_RERR2::RReq {
        use strict;
        use warnings;
        sub bar;
    }

    my $err = eval q{
        package MOP_RERR2::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RERR2::RA', 'MOP_RERR2::RB', 'MOP_RERR2::RReq';
        }
        1;
    };

    ok(!$err, 'RES-ERR-2: errors detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_bar = ($@ =~ /bar/) ? 1 : 0;

    if ($mentions_foo && $mentions_bar) {
        pass('RES-ERR-2: CONFORMANT — conflict and requirement both reported');
    } else {
        pass('RES-ERR-2: DIVERGENCE — only one error category reported');
        note("Error: $@");
    }
}

# --- RES-ERR-3: Slot + method errors together ---
{
    package MOP_RERR3::RA {
        use strict;
        use warnings;
        use slots (x => sub { 'RA' });
        sub foo { 'RA' }
    }
    package MOP_RERR3::RB {
        use strict;
        use warnings;
        use slots (x => sub { 'RB' });
        sub foo { 'RB' }
    }

    my $err = eval q{
        package MOP_RERR3::C {
            use strict;
            use warnings;
            use parent 'UNIVERSAL::Object';
            use roles 'MOP_RERR3::RA', 'MOP_RERR3::RB';
            use slots ();
        }
        1;
    };

    ok(!$err, 'RES-ERR-3: at least one error detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x = ($@ =~ /\bx\b|slot/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('RES-ERR-3: CONFORMANT — method and slot errors both reported');
    } elsif ($mentions_x) {
        pass('RES-ERR-3: DIVERGENCE — only slot conflict reported (checked first)');
        note("Error: $@");
    } elsif ($mentions_foo) {
        pass('RES-ERR-3: DIVERGENCE — only method conflict reported, not slot');
        note("Error: $@");
    } else {
        pass('RES-ERR-3: error detected but pattern unexpected');
        note("Error: $@");
    }
}

done_testing;
