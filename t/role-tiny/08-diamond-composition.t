#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 08-diamond-composition.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §6.3:
#   - Diamond composition through multiple paths
# =============================================================================

# --- DIA-1: Classic diamond — no conflict ---
{
    package RT_DIA1::RBase { use Role::Tiny; sub m { 'base' } }
    package RT_DIA1::RLeft {
        use Role::Tiny;
        with 'RT_DIA1::RBase';
        sub left { 'L' }
    }
    package RT_DIA1::RRight {
        use Role::Tiny;
        with 'RT_DIA1::RBase';
        sub right { 'R' }
    }

    eval {
        package RT_DIA1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_DIA1::RLeft', 'RT_DIA1::RRight';
        }
    };

    is($@, '', 'DIA-1: classic diamond composes without error');
    is(RT_DIA1::C->new->m, 'base', 'DIA-1: m from RBase');
    is(RT_DIA1::C->new->left, 'L', 'DIA-1: left present');
    is(RT_DIA1::C->new->right, 'R', 'DIA-1: right present');
}

# --- DIA-2: Diamond — one branch overrides ---
{
    package RT_DIA2::RBase { use Role::Tiny; sub m { 'base' } }
    package RT_DIA2::RLeft {
        use Role::Tiny;
        with 'RT_DIA2::RBase';
        sub m { 'left' }  # overrides RBase::m
    }
    package RT_DIA2::RRight {
        use Role::Tiny;
        with 'RT_DIA2::RBase';
    }

    my $err = eval {
        package RT_DIA2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_DIA2::RLeft', 'RT_DIA2::RRight';
        }
        1;
    };

    # m has different origins: RLeft vs RBase (through RRight)
    ok(!$err, 'DIA-2: one-branch override produces conflict');
    like($@, qr/m\b/, 'DIA-2: error mentions method m');
}

# --- DIA-3: Diamond — both branches override, different implementations ---
{
    package RT_DIA3::RBase { use Role::Tiny; sub m { 'base' } }
    package RT_DIA3::RLeft {
        use Role::Tiny;
        with 'RT_DIA3::RBase';
        sub m { 'left' }
    }
    package RT_DIA3::RRight {
        use Role::Tiny;
        with 'RT_DIA3::RBase';
        sub m { 'right' }
    }

    my $err = eval {
        package RT_DIA3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_DIA3::RLeft', 'RT_DIA3::RRight';
        }
        1;
    };

    ok(!$err, 'DIA-3: both-override diamond produces conflict');
    like($@, qr/m\b/, 'DIA-3: error mentions method m');
}

# --- DIA-4: Diamond — neither branch overrides ---
{
    package RT_DIA4::RBase { use Role::Tiny; sub m { 'base' } }
    package RT_DIA4::RLeft {
        use Role::Tiny;
        with 'RT_DIA4::RBase';
    }
    package RT_DIA4::RRight {
        use Role::Tiny;
        with 'RT_DIA4::RBase';
    }

    eval {
        package RT_DIA4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_DIA4::RLeft', 'RT_DIA4::RRight';
        }
    };

    is($@, '', 'DIA-4: neither-override diamond composes without error');
    is(RT_DIA4::C->new->m, 'base', 'DIA-4: m from RBase');
}

# --- DIA-5: Deep diamond — three levels ---
{
    package RT_DIA5::RBase { use Role::Tiny; sub m { 'base' } }
    package RT_DIA5::RMid {
        use Role::Tiny;
        with 'RT_DIA5::RBase';
    }
    package RT_DIA5::RLeft {
        use Role::Tiny;
        with 'RT_DIA5::RMid';
    }
    package RT_DIA5::RRight {
        use Role::Tiny;
        with 'RT_DIA5::RMid';
    }

    eval {
        package RT_DIA5::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_DIA5::RLeft', 'RT_DIA5::RRight';
        }
    };

    is($@, '', 'DIA-5: deep diamond composes without error');
    is(RT_DIA5::C->new->m, 'base', 'DIA-5: m from RBase through three levels');
}

# --- DIA-6: Diamond with fields (skipped — Role::Tiny has no field system) ---
{
    # Role::Tiny has no attribute/field system, so we test only the method
    # portion of DIA-6 (diamond with method deduplication).
    package RT_DIA6::RBase {
        use Role::Tiny;
        sub m { 'base' }
    }
    package RT_DIA6::RLeft {
        use Role::Tiny;
        with 'RT_DIA6::RBase';
    }
    package RT_DIA6::RRight {
        use Role::Tiny;
        with 'RT_DIA6::RBase';
    }

    eval {
        package RT_DIA6::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_DIA6::RLeft', 'RT_DIA6::RRight';
        }
    };

    is($@, '', 'DIA-6: diamond composes without error (field portion skipped)');
    is(RT_DIA6::C->new->m, 'base', 'DIA-6: method m present');
    note('DIA-6: field assertions skipped — Role::Tiny has no field system');
}

done_testing;
