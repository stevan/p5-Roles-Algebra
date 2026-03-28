#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 05-field-identity.t (Object::Pad)
#
# Tests ROLE_ALGEBRA.md §5.2-5.3:
#   - Same-origin field composes idempotently (diamond)
#
# Object::Pad has real private fields (field $x), not Moose-style attributes.
# Fields are accessed via :reader accessors. Diamond dedup works correctly.
# =============================================================================

use Object::Pad;

# --- F-ID-1: Diamond — same field through two paths ---
{
    role OP05_FID1_RBase {
        field $x :reader = 'base';
    }
    role OP05_FID1_RLeft :does(OP05_FID1_RBase) { }
    role OP05_FID1_RRight :does(OP05_FID1_RBase) { }

    my $err = eval q{
        use Object::Pad;
        class OP05_FID1_C :does(OP05_FID1_RLeft) :does(OP05_FID1_RRight) { }
        1;
    };

    is($@, '', 'F-ID-1: diamond field composes without error');
    is(OP05_FID1_C->new->x, 'base', 'F-ID-1: x has base value');
}

# --- F-ID-2: Diamond with additional fields per branch ---
{
    role OP05_FID2_RBase {
        field $shared :reader = 'shared';
    }
    role OP05_FID2_RLeft :does(OP05_FID2_RBase) {
        field $left_only :reader = 'left';
    }
    role OP05_FID2_RRight :does(OP05_FID2_RBase) {
        field $right_only :reader = 'right';
    }

    my $err = eval q{
        use Object::Pad;
        class OP05_FID2_C :does(OP05_FID2_RLeft) :does(OP05_FID2_RRight) { }
        1;
    };

    is($@, '', 'F-ID-2: diamond with extra fields composes without error');
    is(OP05_FID2_C->new->shared, 'shared', 'F-ID-2: shared field present');
    is(OP05_FID2_C->new->left_only, 'left', 'F-ID-2: left_only field present');
    is(OP05_FID2_C->new->right_only, 'right', 'F-ID-2: right_only field present');
}

done_testing;
