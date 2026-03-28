#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 04-method-requirements.t (Moo)
#
# Tests ROLE_ALGEBRA.md §4.4-4.5:
#   - Required propagation, satisfaction
#   - Conflicted implies requirement
# =============================================================================

# --- M-REQ-1: Single requirement satisfied by another role ---
{
    package MOO_MREQ1::RReq {
        use Moo::Role;
        requires 'foo';
        sub uses_foo { $_[0]->foo }
    }
    package MOO_MREQ1::RProv {
        use Moo::Role;
        sub foo { 'provided' }
    }

    eval {
        package MOO_MREQ1::C {
            use Moo;
            with 'MOO_MREQ1::RReq', 'MOO_MREQ1::RProv';
        }
    };

    is($@, '', 'M-REQ-1: requirement satisfied by another role');
    is(MOO_MREQ1::C->new->foo, 'provided', 'M-REQ-1: foo returns provided');
    is(MOO_MREQ1::C->new->uses_foo, 'provided', 'M-REQ-1: uses_foo delegates correctly');
}

# --- M-REQ-2: Requirement unsatisfied -> error ---
{
    package MOO_MREQ2::RReq { use Moo::Role; requires 'foo'; }

    my $err = eval {
        package MOO_MREQ2::C {
            use Moo;
            with 'MOO_MREQ2::RReq';
        }
        1;
    };

    ok(!$err, 'M-REQ-2: unsatisfied requirement is an error');
    like($@, qr/foo/, 'M-REQ-2: error mentions foo');
}

# --- M-REQ-3: Requirement satisfied by class method ---
{
    package MOO_MREQ3::RReq { use Moo::Role; requires 'foo'; }

    eval {
        package MOO_MREQ3::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_MREQ3::RReq';
        }
    };

    is($@, '', 'M-REQ-3: class method satisfies requirement');
    is(MOO_MREQ3::C->new->foo, 'C', 'M-REQ-3: foo returns C');
}

# --- M-REQ-4: Multiple requirements, all satisfied ---
{
    package MOO_MREQ4::RReq {
        use Moo::Role;
        requires 'foo';
        requires 'bar';
    }
    package MOO_MREQ4::RProv {
        use Moo::Role;
        sub foo { 'f' }
        sub bar { 'b' }
    }

    eval {
        package MOO_MREQ4::C {
            use Moo;
            with 'MOO_MREQ4::RReq', 'MOO_MREQ4::RProv';
        }
    };

    is($@, '', 'M-REQ-4: all requirements satisfied');
    is(MOO_MREQ4::C->new->foo, 'f', 'M-REQ-4: foo satisfied');
    is(MOO_MREQ4::C->new->bar, 'b', 'M-REQ-4: bar satisfied');
}

# --- M-REQ-5: Multiple requirements, some unsatisfied ---
{
    package MOO_MREQ5::RReq {
        use Moo::Role;
        requires 'foo';
        requires 'bar';
    }
    package MOO_MREQ5::RProv {
        use Moo::Role;
        sub foo { 'f' }
    }

    my $err = eval {
        package MOO_MREQ5::C {
            use Moo;
            with 'MOO_MREQ5::RReq', 'MOO_MREQ5::RProv';
        }
        1;
    };

    ok(!$err, 'M-REQ-5: partial satisfaction is an error');
    like($@, qr/bar/, 'M-REQ-5: error mentions unsatisfied bar');
}

# --- M-REQ-6: Mutual satisfaction (circular requirements) ---
{
    package MOO_MREQ6::RA {
        use Moo::Role;
        requires 'foo';
        sub bar { 'RA::bar' }
    }
    package MOO_MREQ6::RB {
        use Moo::Role;
        requires 'bar';
        sub foo { 'RB::foo' }
    }

    eval {
        package MOO_MREQ6::C {
            use Moo;
            with 'MOO_MREQ6::RA', 'MOO_MREQ6::RB';
        }
    };

    is($@, '', 'M-REQ-6: mutual satisfaction composes cleanly');
    is(MOO_MREQ6::C->new->foo, 'RB::foo', 'M-REQ-6: foo from RB');
    is(MOO_MREQ6::C->new->bar, 'RA::bar', 'M-REQ-6: bar from RA');
}

# --- M-REQ-7: Requirement meets a conflict (NOT satisfied) ---
{
    package MOO_MREQ7::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MREQ7::RB { use Moo::Role; sub foo { 'RB' } }
    package MOO_MREQ7::RReq { use Moo::Role; requires 'foo'; }

    my $err = eval {
        package MOO_MREQ7::C {
            use Moo;
            with 'MOO_MREQ7::RA', 'MOO_MREQ7::RB', 'MOO_MREQ7::RReq';
        }
        1;
    };

    ok(!$err, 'M-REQ-7: Req does not satisfy conflict');
    like($@, qr/foo/, 'M-REQ-7: error mentions foo');
}

# --- M-REQ-8: Requirement propagates through role-into-role ---
{
    package MOO_MREQ8::RReq { use Moo::Role; requires 'foo'; }
    package MOO_MREQ8::RMiddle {
        use Moo::Role;
        with 'MOO_MREQ8::RReq';
        sub bar { 'middle' }
    }

    my $err = eval {
        package MOO_MREQ8::C {
            use Moo;
            with 'MOO_MREQ8::RMiddle';
        }
        1;
    };

    ok(!$err, 'M-REQ-8: requirement propagates through composite role');
    like($@, qr/foo/, 'M-REQ-8: error mentions foo');
}

# --- M-REQ-9: Conflicted implies requirement — resolved by consumer ---
{
    package MOO_MREQ9::RA { use Moo::Role; sub foo { 'RA' } }
    package MOO_MREQ9::RB { use Moo::Role; sub foo { 'RB' } }

    eval {
        package MOO_MREQ9::C {
            use Moo;
            sub foo { 'C' }
            with 'MOO_MREQ9::RA', 'MOO_MREQ9::RB';
        }
    };

    is($@, '', 'M-REQ-9: conflict resolved by consumer method');
    is(MOO_MREQ9::C->new->foo, 'C', 'M-REQ-9: foo from C');
}

done_testing;
