#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 09-resolution-basic.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §8.1-8.3:
#   - Explicit class method resolves conflicts and satisfies requirements
#
# Note: In Role::Tiny, methods defined in the package BEFORE `with` take
# precedence over role methods. Methods defined AFTER `with` simply overwrite.
# =============================================================================

# --- RES-1: Class method resolves conflict ---
{
    package RT_RES1::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_RES1::RB { use Role::Tiny; sub foo { 'RB' } }

    eval {
        package RT_RES1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_RES1::RA', 'RT_RES1::RB';
        }
    };

    is($@, '', 'RES-1: class method resolves conflict');
    is(RT_RES1::C->new->foo, 'C', 'RES-1: foo from C');
}

# --- RES-2: Class method satisfies requirement ---
{
    package RT_RES2::RReq { use Role::Tiny; requires 'foo'; }

    eval {
        package RT_RES2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_RES2::RReq';
        }
    };

    is($@, '', 'RES-2: class method satisfies requirement');
    is(RT_RES2::C->new->foo, 'C', 'RES-2: foo from C');
}

# --- RES-3: Class method overrides role method (precedence) ---
{
    package RT_RES3::RA { use Role::Tiny; sub foo { 'RA' } }

    eval {
        package RT_RES3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_RES3::RA';
        }
    };

    is($@, '', 'RES-3: class method overrides role method');
    is(RT_RES3::C->new->foo, 'C', 'RES-3: foo from C');
}

# --- RES-4: Partial resolution — one resolved, one left ---
{
    package RT_RES4::RA {
        use Role::Tiny;
        sub foo { 'RA' }
        sub bar { 'RA' }
    }
    package RT_RES4::RB {
        use Role::Tiny;
        sub foo { 'RB' }
        sub bar { 'RB' }
    }

    my $err = eval {
        package RT_RES4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_RES4::RA', 'RT_RES4::RB';
        }
        1;
    };

    # foo is resolved, but bar still conflicts
    ok(!$err, 'RES-4: partial resolution still errors');
    like($@, qr/bar/, 'RES-4: error mentions unresolved bar');
}

# --- RES-5: Role resolves sub-role conflict ---
{
    package RT_RES5::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_RES5::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_RES5::RC {
        use Role::Tiny;
        with 'RT_RES5::RA', 'RT_RES5::RB';
        sub foo { 'RC' }
    }

    eval {
        package RT_RES5::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_RES5::RC';
        }
    };

    is($@, '', 'RES-5: role resolves sub-role conflict');
    is(RT_RES5::C->new->foo, 'RC', 'RES-5: foo from RC');
}

done_testing;
