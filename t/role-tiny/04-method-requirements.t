#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 04-method-requirements.t (Role::Tiny)
#
# Tests ROLE_ALGEBRA.md §4.4-4.5:
#   - Required propagation, satisfaction
#   - Conflicted implies requirement
# =============================================================================

# --- M-REQ-1: Single requirement satisfied by another role ---
{
    package RT_MREQ1::RReq {
        use Role::Tiny;
        requires 'foo';
        sub uses_foo { $_[0]->foo }
    }
    package RT_MREQ1::RProv {
        use Role::Tiny;
        sub foo { 'provided' }
    }

    eval {
        package RT_MREQ1::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ1::RReq', 'RT_MREQ1::RProv';
        }
    };

    is($@, '', 'M-REQ-1: requirement satisfied by another role');
    is(RT_MREQ1::C->new->foo, 'provided', 'M-REQ-1: foo returns provided');
    is(RT_MREQ1::C->new->uses_foo, 'provided', 'M-REQ-1: uses_foo delegates correctly');
}

# --- M-REQ-2: Requirement unsatisfied -> error ---
{
    package RT_MREQ2::RReq { use Role::Tiny; requires 'foo'; }

    my $err = eval {
        package RT_MREQ2::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ2::RReq';
        }
        1;
    };

    ok(!$err, 'M-REQ-2: unsatisfied requirement is an error');
    like($@, qr/foo/, 'M-REQ-2: error mentions foo');
}

# --- M-REQ-3: Requirement satisfied by class method ---
{
    package RT_MREQ3::RReq { use Role::Tiny; requires 'foo'; }

    eval {
        package RT_MREQ3::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_MREQ3::RReq';
        }
    };

    is($@, '', 'M-REQ-3: class method satisfies requirement');
    is(RT_MREQ3::C->new->foo, 'C', 'M-REQ-3: foo returns C');
}

# --- M-REQ-4: Multiple requirements, all satisfied ---
{
    package RT_MREQ4::RReq {
        use Role::Tiny;
        requires 'foo';
        requires 'bar';
    }
    package RT_MREQ4::RProv {
        use Role::Tiny;
        sub foo { 'f' }
        sub bar { 'b' }
    }

    eval {
        package RT_MREQ4::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ4::RReq', 'RT_MREQ4::RProv';
        }
    };

    is($@, '', 'M-REQ-4: all requirements satisfied');
    is(RT_MREQ4::C->new->foo, 'f', 'M-REQ-4: foo satisfied');
    is(RT_MREQ4::C->new->bar, 'b', 'M-REQ-4: bar satisfied');
}

# --- M-REQ-5: Multiple requirements, some unsatisfied ---
{
    package RT_MREQ5::RReq {
        use Role::Tiny;
        requires 'foo';
        requires 'bar';
    }
    package RT_MREQ5::RProv {
        use Role::Tiny;
        sub foo { 'f' }
    }

    my $err = eval {
        package RT_MREQ5::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ5::RReq', 'RT_MREQ5::RProv';
        }
        1;
    };

    ok(!$err, 'M-REQ-5: partial satisfaction is an error');
    like($@, qr/bar/, 'M-REQ-5: error mentions unsatisfied bar');
}

# --- M-REQ-6: Mutual satisfaction (circular requirements) ---
{
    package RT_MREQ6::RA {
        use Role::Tiny;
        requires 'foo';
        sub bar { 'RA::bar' }
    }
    package RT_MREQ6::RB {
        use Role::Tiny;
        requires 'bar';
        sub foo { 'RB::foo' }
    }

    eval {
        package RT_MREQ6::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ6::RA', 'RT_MREQ6::RB';
        }
    };

    is($@, '', 'M-REQ-6: mutual satisfaction composes cleanly');
    is(RT_MREQ6::C->new->foo, 'RB::foo', 'M-REQ-6: foo from RB');
    is(RT_MREQ6::C->new->bar, 'RA::bar', 'M-REQ-6: bar from RA');
}

# --- M-REQ-7: Requirement meets a conflict (NOT satisfied) ---
{
    package RT_MREQ7::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MREQ7::RB { use Role::Tiny; sub foo { 'RB' } }
    package RT_MREQ7::RReq { use Role::Tiny; requires 'foo'; }

    my $err = eval {
        package RT_MREQ7::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ7::RA', 'RT_MREQ7::RB', 'RT_MREQ7::RReq';
        }
        1;
    };

    ok(!$err, 'M-REQ-7: Req does not satisfy conflict');
    like($@, qr/foo/, 'M-REQ-7: error mentions foo');
}

# --- M-REQ-8: Requirement propagates through role-into-role ---
{
    package RT_MREQ8::RReq { use Role::Tiny; requires 'foo'; }
    package RT_MREQ8::RMiddle {
        use Role::Tiny;
        with 'RT_MREQ8::RReq';
        sub bar { 'middle' }
    }

    my $err = eval {
        package RT_MREQ8::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            with 'RT_MREQ8::RMiddle';
        }
        1;
    };

    ok(!$err, 'M-REQ-8: requirement propagates through composite role');
    like($@, qr/foo/, 'M-REQ-8: error mentions foo');
}

# --- M-REQ-9: Conflicted implies requirement — resolved by consumer ---
{
    package RT_MREQ9::RA { use Role::Tiny; sub foo { 'RA' } }
    package RT_MREQ9::RB { use Role::Tiny; sub foo { 'RB' } }

    eval {
        package RT_MREQ9::C {
            use Role::Tiny::With;
            sub new { bless {}, shift }
            sub foo { 'C' }
            with 'RT_MREQ9::RA', 'RT_MREQ9::RB';
        }
    };

    is($@, '', 'M-REQ-9: conflict resolved by consumer method');
    is(RT_MREQ9::C->new->foo, 'C', 'M-REQ-9: foo from C');
}

done_testing;
