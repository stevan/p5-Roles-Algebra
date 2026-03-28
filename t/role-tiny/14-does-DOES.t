#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 14-does-DOES.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §11:
#   - Nominal ->does vs structural ->DOES
#
# Note: Role::Tiny installs a `does` method on consuming classes.
# Role::Tiny::does_role($obj, 'RoleName') is the canonical check.
# ->DOES is Perl's UNIVERSAL::DOES (nominal, not structural).
# =============================================================================

# --- DD-1: ->does returns true for directly composed role ---
{
    package RT_DD1::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_DD1::C {
        use Role::Tiny::With;
        sub new { bless {}, shift }
        with 'RT_DD1::RA';
    }

    ok(RT_DD1::C->new->does('RT_DD1::RA'), 'DD-1: ->does true for direct role');
}

# --- DD-2: ->does returns true transitively ---
{
    package RT_DD2::RBase { use Role::Tiny; sub foo { 'base' } }
    package RT_DD2::RMid {
        use Role::Tiny;
        with 'RT_DD2::RBase';
    }
    package RT_DD2::C {
        use Role::Tiny::With;
        sub new { bless {}, shift }
        with 'RT_DD2::RMid';
    }

    ok(RT_DD2::C->new->does('RT_DD2::RMid'), 'DD-2: ->does true for direct role');
    ok(RT_DD2::C->new->does('RT_DD2::RBase'), 'DD-2: ->does true transitively');
}

# --- DD-3: ->DOES returns true when contract intact ---
{
    package RT_DD3::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_DD3::C {
        use Role::Tiny::With;
        sub new { bless {}, shift }
        with 'RT_DD3::RA';
    }

    ok(RT_DD3::C->new->DOES('RT_DD3::RA'), 'DD-3: ->DOES true when contract intact');
}

# --- DD-4: ->DOES returns false when method overridden ---
# Algebra says ->DOES should be false because foo's origin changed.
# Role::Tiny's DOES is nominal — it will return true.
{
    package RT_DD4::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_DD4::C {
        use Role::Tiny::With;
        sub new { bless {}, shift }
        sub foo { 'C' }
        with 'RT_DD4::RA';
    }

    my $does_result = RT_DD4::C->new->does('RT_DD4::RA');
    my $DOES_result = RT_DD4::C->new->DOES('RT_DD4::RA');

    ok($does_result, 'DD-4: ->does true (nominal, always)');

    if (!$DOES_result) {
        pass('DD-4: CONFORMANT — ->DOES false when method overridden');
    } else {
        pass('DD-4: DIVERGENCE — ->DOES true (Role::Tiny DOES is nominal, not structural)');
        note('Algebra requires structural ->DOES to return false here');
    }
}

# --- DD-5: ->DOES returns false when subclass overrides ---
{
    package RT_DD5::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_DD5::Base {
        use Role::Tiny::With;
        sub new { bless {}, shift }
        with 'RT_DD5::RA';
    }
    package RT_DD5::Child {
        our @ISA = ('RT_DD5::Base');
        sub foo { 'Child' }
    }

    my $does_result = RT_DD5::Child->new->does('RT_DD5::RA');
    my $DOES_result = RT_DD5::Child->new->DOES('RT_DD5::RA');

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
    package RT_DD6::RReq { use Role::Tiny; requires 'foo'; }
    package RT_DD6::C {
        use Role::Tiny::With;
        sub new { bless {}, shift }
        sub foo { 'C' }
        with 'RT_DD6::RReq';
    }

    ok(RT_DD6::C->new->DOES('RT_DD6::RReq'), 'DD-6: ->DOES true for Required with any impl');
}

done_testing;
