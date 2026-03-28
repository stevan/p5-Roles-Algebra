#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 06-field-conflict.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §5.2-5.5:
#   - Different-origin fields always conflict
#
# Object::Pad detects field conflicts via accessor method clashes.
# When two roles define `field $x :reader`, the generated `x` accessor
# methods clash, producing a compile-time error. This is CONFORMANT
# with the algebra (unlike Moose which silently allows it).
# =============================================================================

use Object::Pad;

# --- F-CON-1: Two roles declare same-named field with accessor ---
{
    role OP06_FCON1_RA {
        field $x :reader = 'RA';
    }
    role OP06_FCON1_RB {
        field $x :reader = 'RB';
    }

    my $err = eval q{
        use Object::Pad;
        class OP06_FCON1_C :does(OP06_FCON1_RA) :does(OP06_FCON1_RB) { }
        1;
    };

    # Object::Pad detects the accessor clash — CONFORMANT with algebra.
    ok(!$err, 'F-CON-1: CONFORMANT — Object::Pad detects field accessor conflict');
    like($@, qr/x/, 'F-CON-1: error mentions accessor x');
}

# --- F-CON-2: Field conflict is unresolvable by class ---
{
    role OP06_FCON2_RA {
        field $x :reader = 'RA';
    }
    role OP06_FCON2_RB {
        field $x :reader = 'RB';
    }

    my $err = eval q{
        use Object::Pad;
        class OP06_FCON2_C :does(OP06_FCON2_RA) :does(OP06_FCON2_RB) {
            field $x :reader = 'C';
        }
        1;
    };

    # Object::Pad: accessor clash is fatal, cannot be overridden.
    # CONFORMANT: algebra says field conflicts are unresolvable.
    ok(!$err, 'F-CON-2: CONFORMANT — field conflict unresolvable by class');
    like($@, qr/x/, 'F-CON-2: error mentions x');
}

# --- F-CON-3: Field conflict + method conflict reported together ---
{
    role OP06_FCON3_RA {
        field $x :reader = 'RA';
        method foo { 'RA' }
    }
    role OP06_FCON3_RB {
        field $x :reader = 'RB';
        method foo { 'RB' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP06_FCON3_C :does(OP06_FCON3_RA) :does(OP06_FCON3_RB) { }
        1;
    };

    ok(!$err, 'F-CON-3: at least one conflict detected');
    my $mentions_foo = ($@ =~ /foo/) ? 1 : 0;
    my $mentions_x   = ($@ =~ /\bx\b/) ? 1 : 0;

    if ($mentions_foo && $mentions_x) {
        pass('F-CON-3: CONFORMANT — both method and field accessor conflicts reported');
    } elsif ($mentions_x) {
        pass('F-CON-3: PARTIAL — Object::Pad reports accessor conflict first, stops before method conflict');
        note('Algebra wants both errors reported together');
    } elsif ($mentions_foo) {
        pass('F-CON-3: PARTIAL — Object::Pad reports method conflict first, not field accessor');
        note('Object::Pad may detect method clashes before field accessor clashes');
    } else {
        fail('F-CON-3: unexpected error pattern');
        note("Error: $@");
    }
}

# --- F-CON-4: Field conflict but methods compose fine ---
{
    role OP06_FCON4_RA {
        field $x :reader = 'RA';
        method foo { 'RA' }
    }
    role OP06_FCON4_RB {
        field $x :reader = 'RB';
        method bar { 'RB' }
    }

    my $err = eval q{
        use Object::Pad;
        class OP06_FCON4_C :does(OP06_FCON4_RA) :does(OP06_FCON4_RB) { }
        1;
    };

    # Algebra says error on field $x only, methods fine.
    # Object::Pad should detect the accessor clash on x.
    ok(!$err, 'F-CON-4: CONFORMANT — Object::Pad detects field-only conflict');
    like($@, qr/x/, 'F-CON-4: error mentions accessor x');
}

done_testing;
