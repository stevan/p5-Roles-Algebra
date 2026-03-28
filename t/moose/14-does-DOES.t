#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 14-does-DOES.t (Moose)
#
# Tests ROLE_ALGEBRA.md §11:
#   - Nominal ->does vs structural ->DOES
#
# Note: Moose's ->DOES is UNIVERSAL::DOES (nominal, not structural).
# The algebra specifies a strict structural check for ->DOES that Moose
# does not implement. Document the divergence.
# =============================================================================

# --- DD-1: ->does returns true for directly composed role ---
{
    package DD1::RA { use Moose::Role; sub foo { 'RA' } }
    package DD1::C {
        use Moose;
        with 'DD1::RA';
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD1::C->new->does('DD1::RA'), 'DD-1: ->does true for direct role');
}

# --- DD-2: ->does returns true transitively ---
{
    package DD2::RBase { use Moose::Role; sub foo { 'base' } }
    package DD2::RMid {
        use Moose::Role;
        with 'DD2::RBase';
    }
    package DD2::C {
        use Moose;
        with 'DD2::RMid';
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD2::C->new->does('DD2::RMid'), 'DD-2: ->does true for direct role');
    ok(DD2::C->new->does('DD2::RBase'), 'DD-2: ->does true transitively');
}

# --- DD-3: ->DOES returns true when contract intact ---
{
    package DD3::RA { use Moose::Role; sub foo { 'RA' } }
    package DD3::C {
        use Moose;
        with 'DD3::RA';
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD3::C->new->DOES('DD3::RA'), 'DD-3: ->DOES true when contract intact');
}

# --- DD-4: ->DOES returns false when method overridden ---
# Algebra says ->DOES should be false because foo's origin changed.
# Moose's DOES is nominal — it will return true.
{
    package DD4::RA { use Moose::Role; sub foo { 'RA' } }
    package DD4::C {
        use Moose;
        with 'DD4::RA';
        sub foo { 'C' }
        __PACKAGE__->meta->make_immutable;
    }

    my $does_result = DD4::C->new->does('DD4::RA');
    my $DOES_result = DD4::C->new->DOES('DD4::RA');

    ok($does_result, 'DD-4: ->does true (nominal, always)');

    if (!$DOES_result) {
        pass('DD-4: CONFORMANT — ->DOES false when method overridden');
    } else {
        pass('DD-4: DIVERGENCE — ->DOES true (Moose DOES is nominal, not structural)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-5: ->DOES returns false when subclass overrides ---
{
    package DD5::RA { use Moose::Role; sub foo { 'RA' } }
    package DD5::Base {
        use Moose;
        with 'DD5::RA';
        __PACKAGE__->meta->make_immutable;
    }
    package DD5::Child {
        use Moose;
        extends 'DD5::Base';
        sub foo { 'Child' }
        __PACKAGE__->meta->make_immutable;
    }

    my $does_result = DD5::Child->new->does('DD5::RA');
    my $DOES_result = DD5::Child->new->DOES('DD5::RA');

    ok($does_result, 'DD-5: ->does true (inherited declaration)');

    if (!$DOES_result) {
        pass('DD-5: CONFORMANT — ->DOES false when subclass overrides');
    } else {
        pass('DD-5: DIVERGENCE — ->DOES true (nominal)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-6: ->DOES with Required — any impl satisfies ---
{
    package DD6::RReq { use Moose::Role; requires 'foo'; }
    package DD6::C {
        use Moose;
        with 'DD6::RReq';
        sub foo { 'C' }
        __PACKAGE__->meta->make_immutable;
    }

    ok(DD6::C->new->DOES('DD6::RReq'), 'DD-6: ->DOES true for Required with any impl');
}

done_testing;
