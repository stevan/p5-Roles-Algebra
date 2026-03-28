#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 09-resolution-basic.t (Moo)
#
# Tests ROLE_ALGEBRA.md §8.1-8.3:
#   - Explicit class method resolves conflicts and satisfies requirements
#
# Note: In Moo, the class method must be defined BEFORE 'with' to resolve
# conflicts, unlike Moose where methods defined after 'with' also work.
# =============================================================================

# --- RES-1: Class method resolves conflict ---
{
    package MOO_RES1::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_RES1::RB { use Moo::Role; sub foo { 'RB' } }

    eval {
        package MOO_RES1::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_RES1::RA', 'MOO_RES1::RB';
        }
    };

    is($@, '', 'RES-1: class method resolves conflict');
    is(MOO_RES1::C->new->foo, 'C', 'RES-1: foo from C');
}

# --- RES-2: Class method satisfies requirement ---
{
    package MOO_RES2::RReq { use Moo::Role; requires 'foo'; }

    eval {
        package MOO_RES2::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_RES2::RReq';
        }
    };

    is($@, '', 'RES-2: class method satisfies requirement');
    is(MOO_RES2::C->new->foo, 'C', 'RES-2: foo from C');
}

# --- RES-3: Class method overrides role method (precedence) ---
{
    package MOO_RES3::RA { use Moo::Role; sub foo { 'RA' } }

    eval {
        package MOO_RES3::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_RES3::RA';
        }
    };

    is($@, '', 'RES-3: class method overrides role method');
    is(MOO_RES3::C->new->foo, 'C', 'RES-3: foo from C');
}

# --- RES-4: Partial resolution — one resolved, one left ---
{
    package MOO_RES4::RA {
        use Moo::Role;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package MOO_RES4::RB {
        use Moo::Role;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package MOO_RES4::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_RES4::RA', 'MOO_RES4::RB';
        }
        1;
    };

    # foo is resolved, but bar still conflicts
    ok(!$err, 'RES-4: partial resolution still errors');
    like($@, qr/bar/, 'RES-4: error mentions unresolved bar');
}

# --- RES-5: Role resolves sub-role conflict ---
{
    package MOO_RES5::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_RES5::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_RES5::RC {
        use Moo::Role;
        sub foo { 'RC' }
        with 'MOO_RES5::RA', 'MOO_RES5::RB';
    }

    eval {
        package MOO_RES5::C {
            use Moo;
            with 'MOO_RES5::RC';
        }
    };

    is($@, '', 'RES-5: role resolves sub-role conflict');
    is(MOO_RES5::C->new->foo, 'RC', 'RES-5: foo from RC');
}

done_testing;
