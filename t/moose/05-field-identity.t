#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;

# =============================================================================
# Test: 05-field-identity.t (Moose)
#
# Tests ROLE_ALGEBRA.md §5.2-5.3:
#   - Same-origin field composes idempotently (diamond)
#
# Note: Moose uses "attributes" (has) rather than "fields". Moose does NOT
# do field/attribute conflict detection — it silently allows last-applied
# to win. These tests document that behavior.
# =============================================================================

# --- F-ID-1: Diamond — same attribute through two paths ---
{
    package FID1::RBase {
        use Moose::Role;
        has 'x' => (is => 'ro', default => 'base');
    }
    package FID1::RLeft {
        use Moose::Role;
        with 'FID1::RBase';
    }
    package FID1::RRight {
        use Moose::Role;
        with 'FID1::RBase';
    }

    eval {
        package FID1::C {
            use Moose;
            with 'FID1::RLeft', 'FID1::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'F-ID-1: diamond attribute composes without error');
    is(FID1::C->new->x, 'base', 'F-ID-1: x has base value');
}

# --- F-ID-2: Diamond with additional attributes per branch ---
{
    package FID2::RBase {
        use Moose::Role;
        has 'shared' => (is => 'ro', default => 'shared');
    }
    package FID2::RLeft {
        use Moose::Role;
        with 'FID2::RBase';
        has 'left_only' => (is => 'ro', default => 'left');
    }
    package FID2::RRight {
        use Moose::Role;
        with 'FID2::RBase';
        has 'right_only' => (is => 'ro', default => 'right');
    }

    eval {
        package FID2::C {
            use Moose;
            with 'FID2::RLeft', 'FID2::RRight';
            __PACKAGE__->meta->make_immutable;
        }
    };

    is($@, '', 'F-ID-2: diamond with extra attrs composes without error');
    is(FID2::C->new->shared, 'shared', 'F-ID-2: shared attr present');
    is(FID2::C->new->left_only, 'left', 'F-ID-2: left_only attr present');
    is(FID2::C->new->right_only, 'right', 'F-ID-2: right_only attr present');
}

done_testing;
