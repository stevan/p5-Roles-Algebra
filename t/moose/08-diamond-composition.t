#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 08-diamond-composition.t (Moose)
#
# Tests ROLE_ALGEBRA.md §6.3:
#   - Diamond composition through multiple paths
# =============================================================================

# --- DIA-1: Classic diamond — no conflict ---
{
    package DIA1::RBase { use Moose::Role; sub m { 'base' } }
    package DIA1::RLeft {
        use Moose::Role;
        with 'DIA1::RBase';
        sub left { 'L' }
    }
    package DIA1::RRight {
        use Moose::Role;
        with 'DIA1::RBase';
        sub right { 'R' }
    }

    eval {
        package DIA1::C {
            use Moose;
            with 'DIA1::RLeft', 'DIA1::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-1: classic diamond composes without error');
    is(DIA1::C->new->m, 'base', 'DIA-1: m from RBase');
    is(DIA1::C->new->left, 'L', 'DIA-1: left present');
    is(DIA1::C->new->right, 'R', 'DIA-1: right present');
}

# --- DIA-2: Diamond — one branch overrides ---
{
    package DIA2::RBase { use Moose::Role; sub m { 'base' } }
    package DIA2::RLeft {
        use Moose::Role;
        with 'DIA2::RBase';
        sub m { 'left' }  # overrides RBase::m
    }
    package DIA2::RRight {
        use Moose::Role;
        with 'DIA2::RBase';
    }

    my $err = eval {
        package DIA2::C {
            use Moose;
            with 'DIA2::RLeft', 'DIA2::RRight';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # m has different origins: RLeft vs RBase (through RRight)
    ok(!$err, 'DIA-2: one-branch override produces conflict');
    like($@, qr/m\b/, 'DIA-2: error mentions method m');
}

# --- DIA-3: Diamond — both branches override, different implementations ---
{
    package DIA3::RBase { use Moose::Role; sub m { 'base' } }
    package DIA3::RLeft {
        use Moose::Role;
        with 'DIA3::RBase';
        sub m { 'left' }
    }
    package DIA3::RRight {
        use Moose::Role;
        with 'DIA3::RBase';
        sub m { 'right' }
    }

    my $err = eval {
        package DIA3::C {
            use Moose;
            with 'DIA3::RLeft', 'DIA3::RRight';
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    ok(!$err, 'DIA-3: both-override diamond produces conflict');
    like($@, qr/m\b/, 'DIA-3: error mentions method m');
}

# --- DIA-4: Diamond — neither branch overrides ---
{
    package DIA4::RBase { use Moose::Role; sub m { 'base' } }
    package DIA4::RLeft {
        use Moose::Role;
        with 'DIA4::RBase';
    }
    package DIA4::RRight {
        use Moose::Role;
        with 'DIA4::RBase';
    }

    eval {
        package DIA4::C {
            use Moose;
            with 'DIA4::RLeft', 'DIA4::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-4: neither-override diamond composes without error');
    is(DIA4::C->new->m, 'base', 'DIA-4: m from RBase');
}

# --- DIA-5: Deep diamond — three levels ---
{
    package DIA5::RBase { use Moose::Role; sub m { 'base' } }
    package DIA5::RMid {
        use Moose::Role;
        with 'DIA5::RBase';
    }
    package DIA5::RLeft {
        use Moose::Role;
        with 'DIA5::RMid';
    }
    package DIA5::RRight {
        use Moose::Role;
        with 'DIA5::RMid';
    }

    eval {
        package DIA5::C {
            use Moose;
            with 'DIA5::RLeft', 'DIA5::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-5: deep diamond composes without error');
    is(DIA5::C->new->m, 'base', 'DIA-5: m from RBase through three levels');
}

# --- DIA-6: Diamond with attributes ---
{
    package DIA6::RBase {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'base');
        sub m { 'base' }
    }
    package DIA6::RLeft {
        use Moose::Role;
        with 'DIA6::RBase';
    }
    package DIA6::RRight {
        use Moose::Role;
        with 'DIA6::RBase';
    }

    eval {
        package DIA6::C {
            use Moose;
            with 'DIA6::RLeft', 'DIA6::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'DIA-6: diamond with attributes composes without error');
    is(DIA6::C->new->x, 'base', 'DIA-6: attribute x present');
    is(DIA6::C->new->m, 'base', 'DIA-6: method m present');
}

done_testing;
