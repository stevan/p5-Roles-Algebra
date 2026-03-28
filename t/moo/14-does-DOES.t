#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 14-does-DOES.t (Moo)
#
# Tests ROLE_ALGEBRA.md §11:
#   - Nominal ->does vs structural ->DOES
#
# Note: Moo provides ->does via Role::Tiny. ->DOES is UNIVERSAL::DOES.
# The algebra specifies a strict structural check for ->DOES that Moo
# does not implement. Document the divergence.
# =============================================================================

# --- DD-1: ->does returns true for directly composed role ---
{
    package MOO_DD1::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_DD1::C {
        use Moo;
        with 'MOO_DD1::RA';
    }

    ok(MOO_DD1::C->new->does('MOO_DD1::RA'), 'DD-1: ->does true for direct role');
}

# --- DD-2: ->does returns true transitively ---
{
    package MOO_DD2::RBase { use Moo::Role; sub foo { 'base' } }
    package MOO_DD2::RMid {
        use Moo::Role;
        with 'MOO_DD2::RBase';
    }
    package MOO_DD2::C {
        use Moo;
        with 'MOO_DD2::RMid';
    }

    ok(MOO_DD2::C->new->does('MOO_DD2::RMid'), 'DD-2: ->does true for direct role');
    ok(MOO_DD2::C->new->does('MOO_DD2::RBase'), 'DD-2: ->does true transitively');
}

# --- DD-3: ->DOES returns true when contract intact ---
{
    package MOO_DD3::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_DD3::C {
        use Moo;
        with 'MOO_DD3::RA';
    }

    ok(MOO_DD3::C->new->DOES('MOO_DD3::RA'), 'DD-3: ->DOES true when contract intact');
}

# --- DD-4: ->DOES returns false when method overridden ---
# Algebra says ->DOES should be false because foo's origin changed.
# Moo's DOES is nominal — it will return true.
{
    package MOO_DD4::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_DD4::C {
        use Moo;
        sub foo { 'C' }
        with 'MOO_DD4::RA';
    }

    my $does_result = MOO_DD4::C->new->does('MOO_DD4::RA');
    my $DOES_result = MOO_DD4::C->new->DOES('MOO_DD4::RA');

    ok($does_result, 'DD-4: ->does true (nominal, always)');

    if (!$DOES_result) {
        pass('DD-4: CONFORMANT — ->DOES false when method overridden');
    } else {
        pass('DD-4: DIVERGENCE — ->DOES true (Moo DOES is nominal, not structural)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-5: ->DOES returns false when subclass overrides ---
{
    package MOO_DD5::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_DD5::Base {
        use Moo;
        with 'MOO_DD5::RA';
    }
    package MOO_DD5::Child {
        use Moo;
        extends 'MOO_DD5::Base';
        sub foo { 'Child' }
    }

    my $does_result = MOO_DD5::Child->new->does('MOO_DD5::RA');
    my $DOES_result = MOO_DD5::Child->new->DOES('MOO_DD5::RA');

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
    package MOO_DD6::RReq { use Moo::Role; requires 'foo'; }
    package MOO_DD6::C {
        use Moo;
        sub foo { 'C' }
        with 'MOO_DD6::RReq';
    }

    ok(MOO_DD6::C->new->DOES('MOO_DD6::RReq'), 'DD-6: ->DOES true for Required with any impl');
}

done_testing;
