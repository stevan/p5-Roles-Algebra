package Roles::Algebra::ConformanceTest;

our $VERSION = '0.01';

1;

__END__

=head1 NAME

Roles::Algebra::ConformanceTest - Conformance test suite for the Perl 5 role composition algebra

=head1 DESCRIPTION

This module documents the conformance test suite for the role
composition algebra specified in L<Roles::Algebra::Spec>. The test
suite has no runtime code -- it is a collection of C<.t> files that
exercise four CPAN role implementations against the same algebraic
specification.

The suite measures two dimensions for each module:

=over 4

=item B<Coverage> -- what percentage of the algebra's test files does
the module attempt (non-skipped)?

=item B<Correctness> -- of the attempted tests, what percentage
produce the behavior predicted by the algebra?

=back

The test suite is organized in two layers, mirroring the algebra
itself:

=over 4

=item 1. B<Composition algebra> (files 01-08) -- the core algebraic
operations: identity, conflict, absorption, requirements, fields,
algebraic properties, and diamond composition.

=item 2. B<Resolution and extensions> (files 09-14) -- the policy
layer that sits on top of the algebra: how conflicts are resolved,
inheritance interaction, accessor generation, error reporting,
aliases/excludes, and nominal/structural type checks.

=back

Each test file is self-contained, module-specific, and produces
standard TAP output via L<Test::More>. The same file names appear in
every module directory, making cross-module comparison trivial.

=head1 DESIGN PRINCIPLES

=over 4

=item B<Origin-based identity>

The algebra uses origin-based identity, not content-hash identity.
Two methods conflict if and only if they originate from different
stashes, regardless of whether their bodies are identical. This means
"same value, different origin" produces a conflict, and diamond
deduplication is by origin, not by hash.

=item B<Self-contained test files>

Every test file defines its own roles and classes inline (in BEGIN
blocks where needed). There are no shared test libraries. Each file
can be run in isolation with C<prove>.

=item B<Identical file names across module directories>

The same 14 file names appear in C<t/moose/>, C<t/moo/>,
C<t/role-tiny/>, and C<t/object-pad/>. This makes cross-module
comparison a matter of diffing TAP output.

=item B<Divergence documentation pattern>

When a module's behavior diverges from the algebra, the test uses a
branching C<pass>/C<note> pattern rather than a hard failure. This
documents the divergence without masking it.

=item B<Three conformance tiers>

Results are categorized into three tiers: core algebra (files 01-08),
resolution (files 09-12), and extended features (files 13-14). This
allows statements like "Module X is 100% conformant on core algebra
but diverges on resolution."

=back

=head1 TEST FILES

The suite contains 14 test files per module directory:

    File                            Spec Section    Description
    ------------------------------  ------------    ---------------------------
    01-method-identity.t            4.2-4.4         Required is identity;
                                                    same-origin is idempotent
    02-method-conflict.t            4.3             Different origins produce
                                                    conflicts
    03-method-conflict-absorption.t 4.4             Conflicted absorbs further
                                                    composition
    04-method-requirements.t        4.4-4.5         Required propagation and
                                                    satisfaction
    05-field-identity.t             5.2-5.3         Same-origin field is
                                                    idempotent
    06-field-conflict.t             5.2-5.5         Different-origin fields
                                                    always conflict
    07-algebraic-properties.t       6, 13           Associativity, commutativity,
                                                    idempotency
    08-diamond-composition.t        6.3             Diamond through multiple
                                                    paths
    09-resolution-basic.t           8.1-8.3         Class explicit method
                                                    resolves
    10-resolution-inherited.t       8.3.1           Inherited method behavior
    11-resolution-accessors.t       8.1, 3.2        Generated accessors and
                                                    resolution
    12-resolution-errors.t          8.4-8.5         Multiple errors reported
                                                    together
    13-aliases-excludes.t           12              Pre-composition transforms
    14-does-DOES.t                  11              Nominal vs structural checks

=head1 TEST CASES BY FILE

=head2 01-method-identity.t

Tests L<Roles::Algebra::Spec> section 4.2-4.4: Required is the
identity element, same-origin Defined + Defined is idempotent, and
Required + Conflicted = Conflicted.

Test case IDs: M-ID-1 through M-ID-6.

=head3 M-ID-1: Required + Required -> Required

Two roles both require the same method. The composed result still
requires it -- the class must provide an implementation.

    role RReqA { method foo; }
    role RReqB { method foo; }
    class C :does(RReqA) :does(RReqB) { }
    # -> error: foo still required (not satisfied)

Required is the identity element: composing two Required slots for
the same name yields Required.

=head3 M-ID-2: Required + Defined -> Defined

One role requires a method, another provides it. The requirement is
satisfied and the defined implementation wins.

    role RReq { method foo; }
    role RDef { method foo { "RDef" } }
    class C :does(RReq) :does(RDef) { }
    # -> C->new->foo eq "RDef"

=head3 M-ID-3: Defined + Required -> Defined (reverse order)

Same as M-ID-2 but composed in the opposite order. The result is
identical -- composition is commutative for identity operations.

    class C :does(RDef) :does(RReq) { }
    # -> C->new->foo eq "RDef"

=head3 M-ID-4: Same-origin Defined + Defined -> idempotent (diamond)

Two roles that both consumed a common base role. The shared method
has the same origin and composes without conflict.

    role RBase { method foo { "RBase" } }
    role RLeft :does(RBase) { method left { "left" } }
    role RRight :does(RBase) { method right { "right" } }
    class C :does(RLeft) :does(RRight) { }
    # -> C->new->foo eq "RBase", no conflict

Same origin means the method entered both roles from the same stash
(C<RBase>). Origin-based identity deduplicates it.

=head3 M-ID-5: Required + Conflicted -> Conflicted (identity, unchanged)

A Required method composed with an already-Conflicted slot leaves
the conflict intact. Required is the identity element, so it cannot
resolve or absorb a conflict.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RReq { method foo; }
    class C :does(RA) :does(RB) :does(RReq) { }
    # -> foo is still conflicted (RA vs RB), not satisfied by Req

=head3 M-ID-6: Conflicted + Required -> Conflicted (identity, unchanged)

Reverse of M-ID-5. Same result -- the identity element has no effect
on a Conflicted slot regardless of composition order.

    class C :does(RReq) :does(RA) :does(RB) { }
    # -> foo is still conflicted

=head2 02-method-conflict.t

Tests L<Roles::Algebra::Spec> section 4.3: different-origin methods
with the same name produce conflicts.

Test case IDs: M-CON-1 through M-CON-5.

=head3 M-CON-1: Simple two-role conflict

Two roles each define a method C<foo> with different origins. The
composition produces a conflict.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> error: method foo conflicts between RA and RB

=head3 M-CON-2: Conflict with disjoint methods preserved

Two roles conflict on C<foo> but have disjoint methods C<bar> and
C<baz>. The class resolves the conflict; the disjoint methods are
preserved.

    role RA { method foo { "RA" } method bar { "RA" } }
    role RB { method foo { "RB" } method baz { "RB" } }
    class C :does(RA) :does(RB) { method foo { "C" } }
    # -> foo resolved by C, bar from RA, baz from RB

=head3 M-CON-3: Two independent conflicts in one composition

Two roles conflict on both C<foo> and C<bar>. Both conflicts must be
detected.

    role RA { method foo { "RA" } method bar { "RA" } }
    role RB { method foo { "RB" } method bar { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> error: both foo and bar conflict

=head3 M-CON-4: Three roles, conflict only where origins differ

Three roles, two of which conflict on C<foo>. The third provides a
disjoint method C<bar>. Only the actual conflict is an error.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RC { method bar { "RC" } }
    class C :does(RA) :does(RB) :does(RC) { method foo { "C" } }
    # -> foo resolved, bar from RC, no conflict on bar

=head3 M-CON-5: Disjoint roles -- no conflict

Two roles with completely disjoint method sets compose cleanly.

    role RA { method foo { "RA" } }
    role RB { method bar { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> C->new->foo eq "RA", C->new->bar eq "RB"

=head2 03-method-conflict-absorption.t

Tests L<Roles::Algebra::Spec> section 4.4: once a method slot is
Conflicted, further composition absorbs additional providers into
the conflict rather than resolving it.

Test case IDs: M-ABS-1 through M-ABS-4.

=head3 M-ABS-1: Third provider compounds, does not resolve

A third role providing the same method does not resolve the existing
conflict -- it compounds it.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RC { method foo { "RC" } }
    class C :does(RA) :does(RB) :does(RC) { }
    # -> error: foo conflicts between RA, RB, and RC

=head3 M-ABS-2: Conflicted + Defined from new origin -> larger conflict

Same scenario as M-ABS-1, verifying that the third role's method
does not accidentally "win" over the existing conflict.

=head3 M-ABS-3: Conflicted composed with empty role -> conflict persists

An empty role has no methods, so composing it with a conflicted slot
changes nothing. The conflict persists.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role REmpty { }
    class C :does(RA) :does(RB) :does(REmpty) { }
    # -> foo still conflicted between RA and RB

=head3 M-ABS-4: Four roles all providing same method -> four-origin conflict

Four roles each provide C<foo> from different origins. The result is
a four-origin conflict set.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RC { method foo { "RC" } }
    role RD { method foo { "RD" } }
    class C :does(RA) :does(RB) :does(RC) :does(RD) { }
    # -> foo conflicts between all four origins

=head2 04-method-requirements.t

Tests L<Roles::Algebra::Spec> section 4.4-4.5: Required method
propagation, satisfaction by roles and classes, and interaction with
Conflicted slots.

Test case IDs: M-REQ-1 through M-REQ-9.

=head3 M-REQ-1: Single requirement satisfied by another role

One role requires C<foo> and uses it via a delegation method. Another
role provides C<foo>. The requirement is satisfied at composition
time.

    role RReq { method foo; method uses_foo { $self->foo } }
    role RProv { method foo { "provided" } }
    class C :does(RReq) :does(RProv) { }
    # -> C->new->foo eq "provided"
    # -> C->new->uses_foo eq "provided"

=head3 M-REQ-2: Requirement unsatisfied -> error

A role requires C<foo> but no other role or the class provides it.
This is a composition error.

    role RReq { method foo; }
    class C :does(RReq) { }
    # -> error: foo required but not provided

=head3 M-REQ-3: Requirement satisfied by class method

The consuming class provides the required method directly.

    role RReq { method foo; }
    class C :does(RReq) { method foo { "C" } }
    # -> OK, C->new->foo eq "C"

=head3 M-REQ-4: Multiple requirements, all satisfied

A role requires both C<foo> and C<bar>. Another role provides both.

    role RReq { method foo; method bar; }
    role RProv { method foo { "f" } method bar { "b" } }
    class C :does(RReq) :does(RProv) { }
    # -> both satisfied

=head3 M-REQ-5: Multiple requirements, some unsatisfied

A role requires both C<foo> and C<bar>. Another role provides only
C<foo>. The unsatisfied C<bar> requirement produces an error.

    role RReq { method foo; method bar; }
    role RProv { method foo { "f" } }
    class C :does(RReq) :does(RProv) { }
    # -> error: bar required but not provided

=head3 M-REQ-6: Mutual satisfaction (circular requirements)

Two roles each require what the other provides. Composing them
satisfies both requirements simultaneously.

    role RA { method foo; method bar { "RA::bar" } }
    role RB { method bar; method foo { "RB::foo" } }
    class C :does(RA) :does(RB) { }
    # -> foo from RB, bar from RA, no requirements left

=head3 M-REQ-7: Requirement meets a conflict (NOT satisfied)

A Required slot composed with a Conflicted slot does not resolve the
conflict. Required is the identity element -- it leaves Conflicted
unchanged.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RReq { method foo; }
    class C :does(RA) :does(RB) :does(RReq) { }
    # -> foo is Conflicted, Req does not help. Still an error.

=head3 M-REQ-8: Requirement propagates through role-into-role

A role that consumes another role inherits its unsatisfied
requirements. The requirement propagates upward.

    role RReq { method foo; }
    role RMiddle :does(RReq) { method bar { "middle" } }
    # RMiddle still requires foo
    class C :does(RMiddle) { }
    # -> error: foo required but not provided

=head3 M-REQ-9: Conflicted implies requirement -- resolved by consumer

A conflict between two role methods creates an implicit requirement
that the consuming class must resolve by providing its own method.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    class C :does(RA) :does(RB) { method foo { "C" } }
    # -> OK, conflict resolved by C's explicit foo

=head2 05-field-identity.t

Tests L<Roles::Algebra::Spec> section 5.2-5.3: same-origin fields
compose idempotently in diamond scenarios. Applicable to Moose and
Object::Pad only; skipped for Moo and Role::Tiny.

Test case IDs: F-ID-1 through F-ID-2.

=head3 F-ID-1: Diamond -- same field through two paths

A base role defines a field. Two derived roles consume it. When the
class consumes both derived roles, the field appears once.

    role RBase { field $x; }
    role RLeft :does(RBase) { }
    role RRight :does(RBase) { }
    class C :does(RLeft) :does(RRight) { }
    # -> $x exists once, no conflict

=head3 F-ID-2: Diamond with additional fields per branch

Same as F-ID-1 but each branch adds its own field. The shared field
appears once; the branch-specific fields appear once each.

    role RBase { field $shared; }
    role RLeft :does(RBase) { field $left_only; }
    role RRight :does(RBase) { field $right_only; }
    class C :does(RLeft) :does(RRight) { }
    # -> $shared once, $left_only once, $right_only once

=head2 06-field-conflict.t

Tests L<Roles::Algebra::Spec> section 5.2-5.5: fields from different
origins with the same name always conflict. Applicable to Moose and
Object::Pad only; skipped for Moo and Role::Tiny.

Test case IDs: F-CON-1 through F-CON-4.

=head3 F-CON-1: Two roles declare same-named field

Two unrelated roles both declare a field C<$x>. This is an
unresolvable conflict because fields have no resolution mechanism
analogous to class method override.

    role RA { field $x; }
    role RB { field $x; }
    class C :does(RA) :does(RB) { }
    # -> error: field $x conflicts between RA and RB

=head3 F-CON-2: Field conflict is unresolvable by class

Unlike method conflicts, a class cannot resolve a field conflict by
declaring its own field of the same name. The class field is a third
origin, not a resolution.

    role RA { field $x; }
    role RB { field $x; }
    class C :does(RA) :does(RB) { field $x; }
    # -> still error (class's $x is a third origin)

=head3 F-CON-3: Field conflict + method conflict reported together

Both a field and a method conflict exist. Both should be reported.

    role RA { field $x; method foo { "RA" } }
    role RB { field $x; method foo { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> errors for both $x and foo

=head3 F-CON-4: Field conflict but methods compose fine

Two roles conflict on a field but have disjoint methods. Only the
field conflict is an error.

    role RA { field $x; method foo { "RA" } }
    role RB { field $x; method bar { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> error on $x only, methods are fine

=head2 07-algebraic-properties.t

Tests L<Roles::Algebra::Spec> section 6 and section 13:
associativity, commutativity, and idempotency of composition.

Test case IDs: ALG-1 through ALG-5.

=head3 ALG-1: Commutativity -- composition order does not affect conflict detection

Two roles composed in either order produce the same conflict. Neither
order silently "wins."

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    # compose(RA, RB) and compose(RB, RA) both produce conflict on foo

=head3 ALG-2: Associativity -- grouping does not matter

Three conflicting roles produce the same conflict set regardless of
how composition is grouped. Tested via composite roles to control
grouping.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RC { method foo { "RC" } }
    # (RA+RB)+RC and RA+(RB+RC) both produce same conflict set

=head3 ALG-3: Idempotency -- composing a role with itself

Composing a role with itself produces no conflict because the method
origins are identical.

    role RA { method foo { "RA" } }
    class C :does(RA) :does(RA) { }
    # -> no conflict, foo from RA

Some modules may reject duplicate C<:does>; the test documents this
behavior.

=head3 ALG-4: Empty role is identity

Composing with an empty role changes nothing. The empty role
contributes no methods, so the result is identical to the non-empty
role alone.

    role REmpty { }
    role RA { method foo { "RA" } }
    class C :does(RA) :does(REmpty) { }
    # -> C->new->foo eq "RA", no change

=head3 ALG-5: Commutativity of requirement satisfaction

A requirement is satisfied regardless of whether the requiring role
or the providing role is listed first.

    role RReq { method foo; }
    role RProv { method foo { "prov" } }
    # :does(RReq, RProv) and :does(RProv, RReq) both satisfy foo

=head2 08-diamond-composition.t

Tests L<Roles::Algebra::Spec> section 6.3: diamond composition
through multiple inheritance paths.

Test case IDs: DIA-1 through DIA-6.

=head3 DIA-1: Classic diamond -- no conflict

A base role is consumed by two intermediate roles, which are both
consumed by the class. The base method has the same origin through
both paths and composes without conflict.

    role RBase { method m { "base" } }
    role RLeft :does(RBase) { method left { "L" } }
    role RRight :does(RBase) { method right { "R" } }
    class C :does(RLeft) :does(RRight) { }
    # -> m from RBase (idempotent), left, right all present

=head3 DIA-2: Diamond -- one branch overrides

One intermediate role overrides the base method. This creates a
conflict because the method now has two different origins: the
overriding role and the base role (through the non-overriding path).

    role RBase { method m { "base" } }
    role RLeft :does(RBase) { method m { "left" } }
    role RRight :does(RBase) { }
    class C :does(RLeft) :does(RRight) { }
    # -> m conflicts: RLeft origin vs RBase origin (through RRight)

=head3 DIA-3: Diamond -- both branches override, different implementations

Both intermediate roles override the base method with different
implementations. The two overrides have different origins, producing
a conflict.

    role RBase { method m { "base" } }
    role RLeft :does(RBase) { method m { "left" } }
    role RRight :does(RBase) { method m { "right" } }
    class C :does(RLeft) :does(RRight) { }
    # -> m conflicts: RLeft vs RRight

=head3 DIA-4: Diamond -- neither branch overrides

Neither intermediate role overrides the base method. Both paths carry
the same origin, so composition is idempotent. Equivalent to DIA-1.

    role RBase { method m { "base" } }
    role RLeft :does(RBase) { }
    role RRight :does(RBase) { }
    class C :does(RLeft) :does(RRight) { }
    # -> m from RBase, no conflict (same origin)

=head3 DIA-5: Deep diamond -- three levels

The diamond is three levels deep: RBase -> RMid -> RLeft/RRight.
Origin-based identity tracks through any depth.

    role RBase { method m { "base" } }
    role RMid :does(RBase) { }
    role RLeft :does(RMid) { }
    role RRight :does(RMid) { }
    class C :does(RLeft) :does(RRight) { }
    # -> m from RBase, no conflict through any depth

=head3 DIA-6: Diamond with fields (Moose, Object::Pad only)

Same diamond structure but with a field in the base role. The field
and method are both deduplicated by origin.

    role RBase { field $x; method m { "base" } }
    role RLeft :does(RBase) { }
    role RRight :does(RBase) { }
    class C :does(RLeft) :does(RRight) { }
    # -> $x once, m once, no conflicts

=head2 09-resolution-basic.t

Tests L<Roles::Algebra::Spec> section 8.1-8.3: the class's explicit
methods resolve conflicts and satisfy requirements.

Test case IDs: RES-1 through RES-5.

=head3 RES-1: Class method resolves conflict

Two roles conflict on C<foo>. The class provides its own C<foo>,
which resolves the conflict.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    class C :does(RA) :does(RB) { method foo { "C" } }
    # -> C->new->foo eq "C"

=head3 RES-2: Class method satisfies requirement

A role requires C<foo>. The class provides it.

    role RReq { method foo; }
    class C :does(RReq) { method foo { "C" } }
    # -> C->new->foo eq "C"

=head3 RES-3: Class method overrides role method (precedence, not conflict resolution)

The class defines a method that a single role also defines. The class
method takes precedence (flattening property). This is not conflict
resolution -- there is no conflict, just precedence.

    role RA { method foo { "RA" } }
    class C :does(RA) { method foo { "C" } }
    # -> C->new->foo eq "C"

=head3 RES-4: Partial resolution -- one conflict resolved, another left

Two roles conflict on both C<foo> and C<bar>. The class resolves only
C<foo>. The unresolved C<bar> conflict remains an error.

    role RA { method foo { "RA" } method bar { "RA" } }
    role RB { method foo { "RB" } method bar { "RB" } }
    class C :does(RA) :does(RB) { method foo { "C" } }
    # -> foo resolved, bar still conflicts -> error

=head3 RES-5: Role resolves sub-role conflict

A composite role consumes two conflicting sub-roles and provides its
own method to resolve the conflict. The consuming class sees no
conflict.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RC :does(RA) :does(RB) { method foo { "RC" } }
    class C :does(RC) { }
    # -> C->new->foo eq "RC", no conflict

=head2 10-resolution-inherited.t

Tests L<Roles::Algebra::Spec> section 8.3.1: interaction between
inherited methods and role composition. Skipped for Role::Tiny (no
class system).

Test case IDs: RES-INH-1 through RES-INH-3.

=head3 RES-INH-1: Inherited method satisfies Required

A parent class provides a method. A role consumed by the child class
requires it. The inherited method satisfies the requirement.

    role RReq { method foo; }
    class Base { method foo { "Base" } }
    class C :isa(Base) :does(RReq) { }
    # -> OK, foo requirement satisfied by inheritance

=head3 RES-INH-2: Inherited method does NOT resolve Conflicted

Two roles conflict on C<foo>. The parent class provides C<foo>.
However, the inherited method does not resolve the conflict --
only an explicit class method does.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    class Base { method foo { "Base" } }
    class C :isa(Base) :does(RA) :does(RB) { }
    # -> error: foo conflicts, inherited method does not resolve

=head3 RES-INH-3: Role method takes precedence over inherited

A role provides C<foo>. The parent class also provides C<foo>. The
role method wins due to the flattening property.

    role RA { method foo { "RA" } }
    class Base { method foo { "Base" } }
    class C :isa(Base) :does(RA) { }
    # -> C->new->foo eq "RA" (flattening property)

=head2 11-resolution-accessors.t

Tests L<Roles::Algebra::Spec> section 8.1 and section 3.2: generated
accessor methods and their interaction with conflict resolution.
Moose and Object::Pad have full tests. Moo has partial. Skipped for
Role::Tiny.

Test case IDs: RES-ACC-1 through RES-ACC-3.

=head3 RES-ACC-1: Generated accessor does NOT resolve conflict

Two roles conflict on method C<x>. The class declares a field with a
C<:reader> that generates method C<x>. The generated accessor is not
an explicit method and therefore does not resolve the conflict.

    role RA { method x { "RA" } }
    role RB { method x { "RB" } }
    class C :does(RA) :does(RB) { field $x :reader; }
    # -> :reader generates method x, but it is not explicit -> error

=head3 RES-ACC-2: Explicit method resolves where accessor would not

Same conflict as RES-ACC-1, but the class provides an explicit method
instead of a generated accessor.

    role RA { method x { "RA" } }
    role RB { method x { "RB" } }
    class C :does(RA) :does(RB) { method x { "C" } }
    # -> OK, explicit method resolves

=head3 RES-ACC-3: Two fields generating same accessor name -> conflict

Two fields in the same class generate accessors with the same name.
This produces a construction-time conflict.

    class C {
        field $x :reader;
        field @x :reader;
    }
    # -> error: method x conflicts between two generated accessors

=head2 12-resolution-errors.t

Tests L<Roles::Algebra::Spec> section 8.4-8.5: when composition
produces multiple errors, ideally all are reported together rather
than croak-on-first.

Test case IDs: RES-ERR-1 through RES-ERR-3.

=head3 RES-ERR-1: Multiple unresolved conflicts reported at once

Two roles conflict on both C<foo> and C<bar>. The error message
should mention both methods, not just the first one encountered.

    role RA { method foo { "RA" } method bar { "RA" } }
    role RB { method foo { "RB" } method bar { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> error message mentions BOTH foo and bar

=head3 RES-ERR-2: Mixed errors -- conflict + unsatisfied requirement

One pair of roles conflicts on C<foo>. Another role requires C<bar>,
which nobody provides. Both errors should be reported.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    role RReq { method bar; }
    class C :does(RA) :does(RB) :does(RReq) { }
    # -> errors for foo (conflict) AND bar (unsatisfied)

=head3 RES-ERR-3: Field + method errors together (Moose, Object::Pad)

Both a field conflict and a method conflict exist. Both should be
reported in the same error.

    role RA { field $x; method foo { "RA" } }
    role RB { field $x; method foo { "RB" } }
    class C :does(RA) :does(RB) { }
    # -> errors for both $x and foo

=head2 13-aliases-excludes.t

Tests L<Roles::Algebra::Spec> section 12: pre-composition transforms
that rename or remove methods before the composition algebra runs.
Moose only for now.

Test case IDs: AE-1 through AE-4.

=head3 AE-1: Exclude turns Defined into Required

Excluding a method from a role removes its definition and replaces it
with a requirement. The class must then provide the method.

    role RA { method foo { "RA" } method bar { "RA" } }
    class C :does(RA) :excludes(RA::foo) { method foo { "C" } }
    # -> foo from C (satisfies the new requirement), bar from RA

In Moose syntax:

    with 'RA' => { -excludes => ['foo'] };

=head3 AE-2: Alias adds method under new name

Aliasing a method copies it under a new name. The original method
remains.

    role RA { method foo { "RA" } }
    class C :does(RA) :aliases(RA::foo => ra_foo) { }
    # -> C->new->foo eq "RA", C->new->ra_foo eq "RA"

In Moose syntax:

    with 'RA' => { -alias => { foo => 'ra_foo' } };

=head3 AE-3: Alias + exclude combo

Alias a method under a new name and exclude the original. This
effectively renames the method, leaving the original name as a
requirement that the class must satisfy.

    role RA { method foo { "RA" } }
    role RB { method foo { "RB" } }
    class C :does(RA) :does(RB)
            :aliases(RA::foo => ra_foo) :excludes(RA::foo) {
        method foo { "C" }
    }
    # -> foo from C (resolves), ra_foo from RA's original

In Moose syntax:

    with 'RA' => { -alias => { foo => 'ra_foo' }, -excludes => ['foo'] },
         'RB';
    sub foo { 'C' }

=head3 AE-4: Exclude without providing replacement -> error

Excluding a method without providing a replacement leaves an
unsatisfied requirement.

    role RA { method foo { "RA" } }
    class C :does(RA) :excludes(RA::foo) { }
    # -> error: foo is now Required but not provided

=head2 14-does-DOES.t

Tests L<Roles::Algebra::Spec> section 11: the distinction between
nominal type checks (C<does>) and structural/behavioral type checks
(C<DOES>).

Test case IDs: DD-1 through DD-6.

=head3 DD-1: C<does> returns true for directly composed role

    role RA { method foo { "RA" } }
    class C :does(RA) { }
    # -> C->new->does('RA') is true

=head3 DD-2: C<does> returns true transitively

    role RBase { method foo { "base" } }
    role RMid :does(RBase) { }
    class C :does(RMid) { }
    # -> C->new->does('RMid') is true
    # -> C->new->does('RBase') is true

=head3 DD-3: C<DOES> returns true when contract intact

When the class has not overridden any of the role's methods, C<DOES>
returns true -- the behavioral contract is intact.

    role RA { method foo { "RA" } }
    class C :does(RA) { }
    # -> C->new->DOES('RA') is true (foo dispatches to RA's impl)

=head3 DD-4: C<DOES> returns false when method overridden

The class overrides a role method. The nominal relationship (C<does>)
still holds, but the behavioral contract (C<DOES>) is broken.

    role RA { method foo { "RA" } }
    class C :does(RA) { method foo { "C" } }
    # -> C->new->does('RA') is true (nominal)
    # -> C->new->DOES('RA') is false (foo's origin is now C, not RA)

=head3 DD-5: C<DOES> returns false when subclass overrides

A subclass overrides a method that originated from a role consumed by
the parent. The nominal relationship holds through inheritance, but
the behavioral contract is broken.

    role RA { method foo { "RA" } }
    class Base :does(RA) { }
    class Child :isa(Base) { method foo { "Child" } }
    # -> Child->new->does('RA') is true (inherited declaration)
    # -> Child->new->DOES('RA') is false (foo overridden)

=head3 DD-6: C<DOES> with Required -- any implementation satisfies

A role that only requires methods (no definitions) has a purely
structural contract. Any implementation satisfies it.

    role RReq { method foo; }
    class C :does(RReq) { method foo { "C" } }
    # -> C->new->DOES('RReq') is true (Required only needs some impl)

=head1 MODULE COVERAGE

Which test files apply to which modules:

    File                            Moose  Moo   Role::Tiny  Object::Pad
    ------------------------------  -----  ----  ----------  -----------
    01-method-identity              Y      Y     Y           Y
    02-method-conflict              Y      Y     Y           Y
    03-method-conflict-absorption   Y      Y     Y           Y
    04-method-requirements          Y      Y     Y           Y
    05-field-identity               Y      N/A   N/A         Y
    06-field-conflict               Y      N/A   N/A         Y
    07-algebraic-properties         Y      Y     Y           Y
    08-diamond-composition          Y      Y     Y           Y
    09-resolution-basic             Y      Y     Y           Y
    10-resolution-inherited         Y      Y     N/A         Y
    11-resolution-accessors         Y      Y     N/A         Y
    12-resolution-errors            Y      Y     Y           Y
    13-aliases-excludes             Y      N/A   N/A         N/A
    14-does-DOES                    Y      Y     Y           Y

    Applicable files:               14     10    9           12
    Coverage:                       100%   71%   64%         86%

Files marked C<N/A> contain C<plan skip_all =E<gt> 'reason'> and
produce no test output for that module.

=head1 INTERPRETING RESULTS

=head2 Result Categories

=over 4

=item B<PASS>

The test assertion passed -- the module's observed behavior matches
the algebra's prediction. A test case may contain multiple TAP
assertions; all must pass for the test case to be considered PASS.

=item B<DIVERGENCE>

The module behaves differently from the algebra's prediction. The
test uses a branching C<pass>/C<note> pattern to document the
divergence without producing a hard TAP failure. Divergences are
expected and informative -- they reveal where the algebra goes beyond
or differs from current practice.

=item B<CONFORMANT>

In a branching test (one where the module might diverge), the module
matches the algebra. The test records this with a C<pass> and a note
indicating conformance.

=item B<N/A>

The module does not support the feature being tested. The entire test
file is skipped via C<plan skip_all>.

=back

=head2 Coverage x Correctness Matrix

Results are reported as a matrix of coverage and correctness:

=over 4

=item B<Coverage> -- what percentage of the 14 test files a module
attempts (non-skipped).

=item B<Correctness> -- of the attempted tests, what percentage of
individual test cases pass. Reported per-file for granular
comparison.

=back

A module can have high coverage but low correctness (it attempts many
tests but diverges frequently), or low coverage but high correctness
(it attempts few tests but matches the algebra on all of them).

=head2 Conformance Tiers

Results are categorized into three tiers:

=over 4

=item B<Tier 1: Core algebra> (files 01-08)

The composition algebra itself: identity, conflict, absorption,
requirements, fields, algebraic properties, and diamond composition.
This is what must match if we claim the algebra accurately reflects
existing practice.

=item B<Tier 2: Resolution> (files 09-12)

The policy layer: how conflicts are resolved, inheritance
interaction, accessor generation, and error reporting. Divergence
here is expected and informative but does not invalidate the algebra
itself.

=item B<Tier 3: Extended features> (files 13-14)

Module-specific capabilities: aliases/excludes and nominal vs
structural type checks. Informative for completeness.

=back

This tiered structure allows statements like "Role::Tiny is 100%
conformant on core algebra but does not cover resolution or fields."

=head1 RUNNING THE TESTS

    # Run tests for a single module
    prove -v t/moose/
    prove -v t/moo/
    prove -v t/role-tiny/
    prove -v t/object-pad/

    # Run all module tests
    prove -v t/

    # Generate comparison report
    bin/conformance-report

=head1 SEE ALSO

L<Roles::Algebra::Spec> -- the role composition algebra specification
that this test suite validates.

=cut
