#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 09-resolution-basic.t (Moose)
#
# Tests ROLE_ALGEBRA.md §8.1-8.3:
#   - Explicit class method resolves conflicts and satisfies requirements
# =============================================================================

# --- RES-1: Class method resolves conflict ---
{
    package RES1::RA { use Moose::Role; sub foo { 'RA' } }
    package RES1::RB { use Moose::Role; sub foo { 'RB' } }

    eval {
        package RES1::C {
            use Moose;
            with 'RES1::RA', 'RES1::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-1: class method resolves conflict');
    is(RES1::C->new->foo, 'C', 'RES-1: foo from C');
}

# --- RES-2: Class method satisfies requirement ---
{
    package RES2::RReq { use Moose::Role; requires 'foo'; }

    eval {
        package RES2::C {
            use Moose;
            with 'RES2::RReq';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-2: class method satisfies requirement');
    is(RES2::C->new->foo, 'C', 'RES-2: foo from C');
}

# --- RES-3: Class method overrides role method (precedence) ---
{
    package RES3::RA { use Moose::Role; sub foo { 'RA' } }

    eval {
        package RES3::C {
            use Moose;
            with 'RES3::RA';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-3: class method overrides role method');
    is(RES3::C->new->foo, 'C', 'RES-3: foo from C');
}

# --- RES-4: Partial resolution — one resolved, one left ---
{
    package RES4::RA {
        use Moose::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RES4::RB {
        use Moose::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RES4::C {
            use Moose;
            with 'RES4::RA', 'RES4::RB';
            sub foo { 'C' }
            __PACKAGE__->meta->make_immutable;
        }
        1;
    };

    # foo is resolved, but bar still conflicts
    ok(!$err, 'RES-4: partial resolution still errors');
    like($@, qr/bar/, 'RES-4: error mentions unresolved bar');
}

# --- RES-5: Role resolves sub-role conflict ---
{
    package RES5::RA { use Moose::Role; sub foo { 'RA' } }
    package RES5::RB { use Moose::Role; sub foo { 'RB' } }
    package RES5::RC {
        use Moose::Role;
        with 'RES5::RA', 'RES5::RB';
        sub foo { 'RC' }
    }

    eval {
        package RES5::C {
            use Moose;
            with 'RES5::RC';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'RES-5: role resolves sub-role conflict');
    is(RES5::C->new->foo, 'RC', 'RES-5: foo from RC');
}

done_testing;
