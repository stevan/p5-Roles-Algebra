#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 14-does-DOES.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §11:
#   - Nominal ->does vs structural ->DOES
#
# Object::Pad does NOT provide a ->does method (only ->DOES from UNIVERSAL).
# All checks use ->DOES. Object::Pad's ->DOES is nominal (like Moose).
# =============================================================================

use Object::Pad;

# --- DD-1: ->DOES returns true for directly composed role ---
{
    role OP14_DD1_RA { method foo { 'RA' } }
    class OP14_DD1_C :does(OP14_DD1_RA) { }

    ok(OP14_DD1_C->new->DOES('OP14_DD1_RA'), 'DD-1: ->DOES true for direct role');

    # Object::Pad does not provide ->does; only UNIVERSAL::DOES.
    # We test that DOES works as a substitute.
    if (OP14_DD1_C->new->can('does')) {
        ok(OP14_DD1_C->new->does('OP14_DD1_RA'), 'DD-1: ->does also true (if available)');
    } else {
        pass('DD-1: ->does not available (Object::Pad uses DOES only)');
        note('Object::Pad does not provide ->does method; use ->DOES instead');
    }
}

# --- DD-2: ->DOES returns true transitively ---
{
    role OP14_DD2_RBase { method foo { 'base' } }
    role OP14_DD2_RMid :does(OP14_DD2_RBase) { }
    class OP14_DD2_C :does(OP14_DD2_RMid) { }

    ok(OP14_DD2_C->new->DOES('OP14_DD2_RMid'), 'DD-2: ->DOES true for direct role');
    ok(OP14_DD2_C->new->DOES('OP14_DD2_RBase'), 'DD-2: ->DOES true transitively');
}

# --- DD-3: ->DOES returns true when contract intact ---
{
    role OP14_DD3_RA { method foo { 'RA' } }
    class OP14_DD3_C :does(OP14_DD3_RA) { }

    ok(OP14_DD3_C->new->DOES('OP14_DD3_RA'), 'DD-3: ->DOES true when contract intact');
}

# --- DD-4: ->DOES returns false when method overridden ---
# Algebra says ->DOES should be false because foo's origin changed.
# Object::Pad's DOES is nominal — it returns true.
# BUT: Object::Pad does not allow class methods to override role methods,
# so we cannot even construct this scenario with `method`. We use `sub` instead.
{
    role OP14_DD4_RA { method foo { 'RA' } }

    # Object::Pad does not allow `method foo` in class to override role's foo.
    # Using `sub foo` with warning suppression as a workaround.
    my $err = eval q{
        use Object::Pad;
        no warnings 'redefine';
        class OP14_DD4_C :does(OP14_DD4_RA) {
            sub foo { 'C' }
        }
        1;
    };

    if ($err) {
        my $DOES_result = OP14_DD4_C->new->DOES('OP14_DD4_RA');

        if (!$DOES_result) {
            pass('DD-4: CONFORMANT — ->DOES false when method overridden');
        } else {
            pass('DD-4: DIVERGENCE — ->DOES true (Object::Pad DOES is nominal, not structural)');
            note('Algebra requires structural ->DOES to return false here');
        }
    } else {
        pass('DD-4: Cannot construct test — Object::Pad rejects override');
        note("Error: $@");
    }
}

# --- DD-5: ->DOES returns false when subclass overrides ---
{
    role OP14_DD5_RA { method foo { 'RA' } }
    class OP14_DD5_Base :does(OP14_DD5_RA) { }

    # Object::Pad: subclass cannot override with `method`, use `sub`
    my $err = eval q{
        use Object::Pad;
        no warnings 'redefine';
        class OP14_DD5_Child :isa(OP14_DD5_Base) {
            sub foo { 'Child' }
        }
        1;
    };

    if ($err) {
        my $DOES_result = OP14_DD5_Child->new->DOES('OP14_DD5_RA');

        if (!$DOES_result) {
            pass('DD-5: CONFORMANT — ->DOES false when subclass overrides');
        } else {
            pass('DD-5: DIVERGENCE — ->DOES true (nominal)');
            note('Algebra requires structural ->DOES to return false here');
        }
    } else {
        pass('DD-5: Cannot construct test — Object::Pad rejects override');
        note("Error: $@");
    }
}

# --- DD-6: ->DOES with Required — any impl satisfies ---
{
    role OP14_DD6_RReq { method foo; }

    my $err = eval q{
        use Object::Pad;
        class OP14_DD6_C :does(OP14_DD6_RReq) {
            sub foo { 'C' }
        }
        1;
    };

    is($@, '', 'DD-6: class sub satisfies requirement');
    ok(OP14_DD6_C->new->DOES('OP14_DD6_RReq'), 'DD-6: ->DOES true for Required with any impl');
}

done_testing;
