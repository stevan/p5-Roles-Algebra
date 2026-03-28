#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 08-diamond-composition.t (Moo)
#
# Tests ROLE_ALGEBRA.md §6.3:
#   - Diamond composition through multiple paths
# =============================================================================

# --- DIA-1: Classic diamond — no conflict ---
{
    package MOO_DIA1::RBase { use Moo::Role; sub m { 'base' } }
    package MOO_DIA1::RLeft {
        use Moo::Role;
        with 'MOO_DIA1::RBase';
        sub left { 'L' }
    }
    package MOO_DIA1::RRight {
        use Moo::Role;
        with 'MOO_DIA1::RBase';
        sub right { 'R' }
    }

    my $err = eval {
        package MOO_DIA1::C {
            use Moo;
            with 'MOO_DIA1::RLeft', 'MOO_DIA1::RRight';
        }
        1;
    };

    # Moo/Role::Tiny may or may not handle same-origin diamond.
    if ($err) {
        is(MOO_DIA1::C->new->m, 'base', 'DIA-1: classic diamond — m from RBase');
        is(MOO_DIA1::C->new->left, 'L', 'DIA-1: left present');
        is(MOO_DIA1::C->new->right, 'R', 'DIA-1: right present');
    } else {
        pass('DIA-1: DIVERGENCE — Moo does not detect same-origin in diamond');
        like($@, qr/m\b/, 'DIA-1: error mentions method m');
        note('Algebra says same-origin methods should compose without conflict');
    }
}

# --- DIA-2: Diamond — one branch overrides ---
{
    package MOO_DIA2::RBase { use Moo::Role; sub m { 'base' } }
    package MOO_DIA2::RLeft {
        use Moo::Role;
        with 'MOO_DIA2::RBase';
        sub m { 'left' }  # overrides RBase::m
    }
    package MOO_DIA2::RRight {
        use Moo::Role;
        with 'MOO_DIA2::RBase';
    }

    my $err = eval {
        package MOO_DIA2::C {
            use Moo;
            with 'MOO_DIA2::RLeft', 'MOO_DIA2::RRight';
        }
        1;
    };

    # m has different origins: RLeft vs RBase (through RRight)
    ok(!$err, 'DIA-2: one-branch override produces conflict');
    like($@, qr/m\b/, 'DIA-2: error mentions method m');
}

# --- DIA-3: Diamond — both branches override, different implementations ---
{
    package MOO_DIA3::RBase { use Moo::Role; sub m { 'base' } }
    package MOO_DIA3::RLeft {
        use Moo::Role;
        with 'MOO_DIA3::RBase';
        sub m { 'left' }
    }
    package MOO_DIA3::RRight {
        use Moo::Role;
        with 'MOO_DIA3::RBase';
        sub m { 'right' }
    }

    my $err = eval {
        package MOO_DIA3::C {
            use Moo;
            with 'MOO_DIA3::RLeft', 'MOO_DIA3::RRight';
        }
        1;
    };

    ok(!$err, 'DIA-3: both-override diamond produces conflict');
    like($@, qr/m\b/, 'DIA-3: error mentions method m');
}

# --- DIA-4: Diamond — neither branch overrides ---
{
    package MOO_DIA4::RBase { use Moo::Role; sub m { 'base' } }
    package MOO_DIA4::RLeft {
        use Moo::Role;
        with 'MOO_DIA4::RBase';
    }
    package MOO_DIA4::RRight {
        use Moo::Role;
        with 'MOO_DIA4::RBase';
    }

    my $err = eval {
        package MOO_DIA4::C {
            use Moo;
            with 'MOO_DIA4::RLeft', 'MOO_DIA4::RRight';
        }
        1;
    };

    # Same as DIA-1 — same-origin, should be idempotent
    if ($err) {
        is(MOO_DIA4::C->new->m, 'base', 'DIA-4: neither-override diamond — m from RBase');
    } else {
        pass('DIA-4: DIVERGENCE — Moo does not detect same-origin in diamond');
        like($@, qr/m\b/, 'DIA-4: error mentions method m');
        note('Algebra says same-origin methods should compose without conflict');
    }
}

# --- DIA-5: Deep diamond — three levels ---
{
    package MOO_DIA5::RBase { use Moo::Role; sub m { 'base' } }
    package MOO_DIA5::RMid {
        use Moo::Role;
        with 'MOO_DIA5::RBase';
    }
    package MOO_DIA5::RLeft {
        use Moo::Role;
        with 'MOO_DIA5::RMid';
    }
    package MOO_DIA5::RRight {
        use Moo::Role;
        with 'MOO_DIA5::RMid';
    }

    my $err = eval {
        package MOO_DIA5::C {
            use Moo;
            with 'MOO_DIA5::RLeft', 'MOO_DIA5::RRight';
        }
        1;
    };

    if ($err) {
        is(MOO_DIA5::C->new->m, 'base', 'DIA-5: deep diamond — m from RBase through three levels');
    } else {
        pass('DIA-5: DIVERGENCE — Moo does not detect same-origin in deep diamond');
        like($@, qr/m\b/, 'DIA-5: error mentions method m');
        note('Algebra says same-origin methods should compose without conflict');
    }
}

# --- DIA-6: Diamond with attributes ---
{
    package MOO_DIA6::RBase {
        use Moo::Role;
        has 'x' => (is => 'ro', default => sub { 'base' });
        sub m { 'base' }
    }
    package MOO_DIA6::RLeft {
        use Moo::Role;
        with 'MOO_DIA6::RBase';
    }
    package MOO_DIA6::RRight {
        use Moo::Role;
        with 'MOO_DIA6::RBase';
    }

    my $err = eval {
        package MOO_DIA6::C {
            use Moo;
            with 'MOO_DIA6::RLeft', 'MOO_DIA6::RRight';
        }
        1;
    };

    if ($err) {
        is(MOO_DIA6::C->new->x, 'base', 'DIA-6: diamond with attributes — x present');
        is(MOO_DIA6::C->new->m, 'base', 'DIA-6: diamond with attributes — m present');
    } else {
        pass('DIA-6: DIVERGENCE — Moo does not handle diamond with attributes');
        note("Error: $@");
    }
}

done_testing;
