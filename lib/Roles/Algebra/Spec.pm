package Roles::Algebra::Spec;

our $VERSION = '0.01';

1;

__END__

=encoding UTF-8

=head1 NAME

Roles::Algebra::Spec - Formal specification of the Perl 5 role composition algebra

=head1 DESCRIPTION

This module contains no code. It is a specification document for the role
composition algebra used by Perl 5's C<feature 'class'>.

The specification defines the algebra governing how roles are composed into
classes and other roles, including method and field conflict detection,
resolution rules, diamond composition, and the interaction between composition
and inheritance.

=head1 PERL 5 ROLE COMPOSITION ALGEBRA

=head2 §1. Overview

This document specifies the algebra governing role composition in
Perl 5's C<feature 'class'>. Role composition is the process by which
a role's methods and fields are incorporated into a consuming class
or role.

The central concept is the B<proto-role>: an intermediate
representation that captures a class's or role's fields, methods,
and their relationships. All classes and roles are built from
proto-roles -- they are the universal substrate of the object system.
Proto-roles are constructed during parsing, composed and resolved at
seal time, and their contents installed into the stash to produce the
final class or role.

The algebra has two sub-algebras -- one for B<methods> and one for
B<fields> -- that share a common structure but differ in their
conflict resolution policies. Both algebras use B<origin-based
identity>: two items are considered "the same" if and only if they
originate from the same stash (package). Content equality is not
considered.

B<Design principles:>

=over 4

=item 1.

B<Proto-roles are the foundation.> Every class and role is built
from a proto-role. The proto-role is the intermediate
representation through which all fields and methods flow.

=item 2.

B<Composition is total.> Composing proto-roles never fails.
Conflicts and unsatisfied requirements are recorded as data, not
raised as exceptions.

=item 3.

B<Resolution is separate.> After composition, a resolution phase
inspects the result and either validates it or reports all errors
at once.

=item 4.

B<Origin identity.> Two methods (or fields) with the same name
are "the same" if they originate from the same stash. This handles
diamond composition naturally.

=item 5.

B<Explicit methods resolve conflicts.> A consumer that provides
its own explicitly declared method with a conflicting name resolves
the conflict. Generated accessor methods do not have this power.
This does not apply to fields -- field conflicts are always errors.

=back

=head2 §2. Proto-Roles

=head3 2.1 Definition

A B<proto-role> is a pair of finite maps plus an origin:

    ProtoRole = {
        methods: { name1: method_slot1, name2: method_slot2, ... },
        fields:  { name1: field_slot1,  name2: field_slot2,  ... },
        origin:  stash
    }

The C<origin> is the stash (package) of the class or role being
defined. It is used for identity comparison during composition: two
methods with the same name and the same origin are considered "the
same" and compose idempotently.

The method and field slot types are defined in §4 and §5 respectively.

=head3 2.2 Lifecycle

A proto-role goes through the following phases:

=over 4

=item 1.

B<Construction> (during parsing): Fields and methods are
accumulated into the proto-role as they are parsed. Generated
accessor methods are recorded alongside their originating field
declarations. Same-name collisions between generated accessors
are detected during this phase. (§3)

=item 2.

B<Composition> (at seal time): The consumer's proto-role is
composed with the proto-roles of all roles consumed via C<:does>,
using the method and field algebras. (§4-§7)

=item 3.

B<Resolution> (at seal time): The composed result is checked for
conflicts and unsatisfied requirements. The consumer's explicitly
declared methods can resolve conflicts and satisfy requirements.
(§8)

=item 4.

B<Sealing>: The resolved proto-role's methods are installed into
the stash, fields are allocated storage, and the class or role
becomes usable.

=back

=head3 2.3 Roles and Classes as Sealed Proto-Roles

A B<role> is a proto-role that has been constructed, had its own
construction-time conflicts resolved, and been sealed. It is
available for composition into other proto-roles via C<:does>.

A B<class> is a proto-role that has been constructed, composed with
its roles, resolved, and sealed. It can additionally instantiate
objects and participate in inheritance.

Both follow the same lifecycle. The difference is that a role defers
final resolution of Required and Conflicted slots to its eventual
consumer, while a class must resolve everything.

=head3 2.4 Retention

The implementation MAY retain proto-roles after sealing for
introspection, efficient C<-E<gt>DOES> checks (§11), and richer runtime
error reporting. The decision of whether to retain and at what cost
is an implementation concern.

=head2 §3. Proto-Role Construction

During parsing of a class or role body, the proto-role is built
incrementally. This section specifies the rules governing that
construction.

=head3 3.1 Accumulation

As the parser encounters declarations in a class or role body:

=over 4

=item *

B<Field declarations> (C<field $x>, C<field @items>, etc.) add
entries to the proto-role's field map. Fields carry metadata
(sigil, default, C<:param> name) but this does not affect
composition identity -- only C<name> and C<origin> matter.

=item *

B<Explicit method declarations> (C<method foo { ... }>) add
entries to the proto-role's method map.

=item *

B<Field attributes> (C<:reader>, C<:writer>) generate accessor
method CVs that are added to the proto-role's method map. These
CVs are compiled at parse time (they must be valid Perl), but
are held in the proto-role rather than installed directly into
the stash. Installation happens only after composition and
resolution succeed at seal time.

=back

Each method entry in the proto-role tracks its B<provenance>: was
it explicitly declared by the author, or generated by a field
attribute? Provenance is used for construction-time collision
detection, for determining which methods have conflict-resolving
power during resolution (§8), and for rich error messages.

=head3 3.2 Same-Name Collision Rules

When a method is added to the proto-role's method map and a method
with the same name already exists, the following rules apply:

B<Generated accessor + generated accessor (different fields):>
The collision is recorded as a construction-time conflict. It may
be resolved by a subsequent explicit method declaration (see below).
If unresolved at seal time, it is an error.

    class Foo {
        field $x :reader;   # generates accessor method 'x'
        field @x :reader;   # generates accessor method 'x' -- collision recorded
    }
    # Error at seal time: Method 'x' conflicts between :reader for
    # field '$x' (line 2) and :reader for field '@x' (line 3)

B<Explicit method + generated accessor (either parsing order):>
The explicit method takes precedence. The generated accessor is
discarded. A warning is issued under C<use warnings 'redefine'> (or
a dedicated warnings category such as C<'class'> if warranted),
mirroring how Perl handles subroutine redeclaration.

    class Foo {
        field $x :reader;   # generates accessor method 'x'
        field @x :reader;   # generates accessor method 'x' -- collision
        method x { ... }    # explicit: resolves the collision (with warning)
    }
    # OK -- Foo's explicit method 'x' is installed

    class Bar {
        field $x :reader;   # generates accessor method 'x'
        method x { ... }    # explicit: takes precedence (with warning)
    }
    # OK -- Bar's explicit method 'x' is installed, generated reader discarded

B<Explicit method + explicit method:>
Standard Perl redeclaration semantics: the later declaration wins,
with a warning under C<use warnings 'redefine'>.

=head3 3.3 Construction-Time vs. Composition-Time Conflicts

Construction-time conflicts (two generated accessors with the same
name within a single class or role) are distinct from composition-
time conflicts (methods from different roles with different origins).

Construction-time conflicts are detected and resolved during the
construction phase, before the composition algebra runs. A proto-role
that exits construction successfully has no unresolved construction-
time conflicts -- they are either resolved by explicit methods during
parsing, or reported as errors at seal time (prior to composition).

This means construction-time conflicts do not propagate through
composition. If a role has two fields that generate conflicting
accessor names, the role must resolve the conflict itself (by
providing an explicit method or by using explicit accessor names
like C<:reader(other_name)>). The conflict cannot be deferred to a
consuming class.

    role Broken {
        field $x :reader;
        field @x :reader;
        # Error: role Broken must resolve this itself
    }

    role Fixed {
        field $x :reader;
        field @x :reader(x_list);   # no collision
    }

=head3 3.4 Provenance vs. Origin

Each method in the proto-role carries two pieces of identity that
serve different purposes:

B<Origin> (stash) -- Used by the composition algebra (§4) for
conflict detection between proto-roles. Two methods with the same
name and the same origin compose idempotently. Two methods with
the same name and different origins conflict.

B<Provenance> (field declaration or explicit) -- Used during
construction for same-class collision detection (§3.2), during
resolution for determining which methods can resolve conflicts
(§8), and for rich diagnostic messages. Provenance tracks I<why>
a method exists: was it explicitly declared, or generated by
C<:reader> on field C<$x>?

The composition algebra operates on origin only. Provenance is
orthogonal metadata for construction and diagnostics.

=head2 §4. Method Algebra

=head3 4.1 Method Slot Variants

A B<method slot> for a given name exists in one of three states:

B<Required(name)>

=over 4

=item *

Declares that C<name> must be provided but has no implementation.

=item *

In Perl 5, this is a bodyless method stub: C<method foo;>

=item *

A Required slot carries no origin -- it is a pure obligation.

=back

B<Defined(name, origin)>

=over 4

=item *

A concrete method implementation for C<name>.

=item *

C<origin> is the stash (package) where the method was originally
defined. Origin is used for identity comparison.

=back

B<Conflicted(name, origins)>

=over 4

=item *

Records that two or more proto-roles provided different
implementations of C<name>.

=item *

C<origins> is the set of distinct origin stashes that contributed
conflicting implementations.

=item *

A Conflicted slot also implies a requirement: the consumer must
resolve the conflict by providing its own implementation. (§4.5)

=back

=head3 4.2 Method Composition Rules

Composition operates on two method slots with the same name. We
write C<compose(left, right)> for the result.

    left \ right          Required         Defined(_, o2)        Conflicted(_, O2)
    --------------------  ---------------  --------------------  ----------------------
    Required              Required         Defined(_, o2)        Conflicted(_, O2)
    Defined(_, o1)        Defined(_, o1)   *(see section 4.3)*   Conflicted(_, {o1}+O2)
    Conflicted(_, O1)     Conflicted(_,O1) Conflicted(_,O1+{o2}) Conflicted(_,O1+O2)

Where:

=over 4

=item *

C<o1>, C<o2> are origin stashes

=item *

C<O1>, C<O2> are sets of origin stashes

=back

=head3 4.3 Defined + Defined

    compose(Defined(n, o1), Defined(n, o2)) =
        if o1 == o2:   Defined(n, o1)          # diamond: same origin, idempotent
        else:           Conflicted(n, {o1, o2}) # different origins: conflict

=head3 4.4 Key Properties

B<Required is the identity element:>

    compose(Required(n), s) = s
    compose(s, Required(n)) = s

B<Conflicted absorbs:>
Once a slot is Conflicted, composing with any Defined adds that
origin to the conflict set. Composing with Required is a no-op
(identity). Composing two Conflicted sets unions their origins.

B<Idempotent for same origin:>

    compose(Defined(n, o), Defined(n, o)) = Defined(n, o)

B<Flat conflict sets:>
Unlike algebras that build binary trees of conflict nodes, this
algebra flattens conflicts into a set of origins. This is
sufficient because Perl 5 role composition uses symmetric
resolution -- the order of composition does not affect conflict
detection, and all origins in a conflict are equally "wrong."

=head3 4.5 A Conflicted Method Is Also Required

A Conflicted method slot carries an implicit requirement: the
consumer must provide its own method to resolve the conflict.

During resolution (§8), a Conflicted slot is treated as both an
error (the conflict) and an obligation (the requirement), and a
consumer-provided explicit method satisfies both.

=head3 4.6 Example: Method Algebra

    role RA { method render { "RA" } }
    role RB { method render { "RB" } }
    role RC { method render;  }          # Required

    compose(Defined(render, RA), Defined(render, RB))
        = Conflicted(render, {RA, RB})          # different origins

    compose(Defined(render, RA), Required(render))
        = Defined(render, RA)                   # Required is identity

    compose(Conflicted(render, {RA, RB}), Defined(render, RC))
        -- but RC has Required(render), not Defined, so:
    compose(Conflicted(render, {RA, RB}), Required(render))
        = Conflicted(render, {RA, RB})          # identity, conflict unchanged

=head2 §5. Field Algebra

=head3 5.1 Field Slot Variants

A B<field slot> for a given name exists in one of two states:

B<Defined(name, origin)>

=over 4

=item *

A concrete field declaration for C<name>.

=item *

C<origin> is the stash where the field was originally declared.

=item *

Fields carry additional metadata (sigil, default, C<:param> name,
C<:reader>/C<:writer> attributes) but these do not affect
composition identity -- only C<name> and C<origin> matter.

=back

B<Conflicted(name, origins)>

=over 4

=item *

Records that two or more proto-roles declared fields with the same
C<name> from different origins.

=item *

Field conflicts are B<unresolvable> -- a class cannot "override"
a field the way it can override a method. The only resolution is
to fix the role hierarchy.

=back

There is no Required variant for fields. Fields are always concrete
declarations. (A role cannot declare "I need a field named C<$x>
but I don't provide it.")

=head3 5.2 Field Composition Rules

    left \ right           Defined(_, o2)         Conflicted(_, O2)
    ---------------------  ---------------------  -----------------------
    Defined(_, o1)         *(see section 5.3)*    Conflicted(_, {o1}+O2)
    Conflicted(_, O1)      Conflicted(_,O1+{o2})  Conflicted(_, O1+O2)

=head3 5.3 Defined + Defined

    compose(Defined(n, o1), Defined(n, o2)) =
        if o1 == o2:   Defined(n, o1)          # diamond: same origin, idempotent
        else:           Conflicted(n, {o1, o2}) # different origins: conflict

=head3 5.4 Key Properties

Same as the method algebra minus the identity element (no Required
variant):

=over 4

=item *

B<Idempotent for same origin>

=item *

B<Conflicted absorbs>

=item *

B<Flat conflict sets>

=back

=head3 5.5 Why Fields Cannot Be Resolved

Unlike methods, where a consumer can provide its own implementation
that replaces/resolves the conflict, fields allocate storage in
the object. Two fields with the same name from different origins
would:

=over 4

=item *

Occupy different storage slots (different field indices)

=item *

Have independent initialization logic

=item *

Have potentially different C<:param> names, defaults, and accessors

=back

A class cannot "override" a field to unify these. The class can
declare its own field with the same name, but that creates a I<third>
field, not a resolution. Therefore field conflicts are always errors.

=head2 §6. Composition

=head3 6.1 Pointwise Composition

Composing two proto-roles operates pointwise over each map:

    compose_proto_roles(PR1, PR2) = {
        methods: { n: compose(PR1.methods[n], PR2.methods[n])
                   for each n in keys(PR1.methods) + keys(PR2.methods) },
        fields:  { n: compose(PR1.fields[n], PR2.fields[n])
                   for each n in keys(PR1.fields) + keys(PR2.fields) }
    }

When a method key exists in one proto-role but not the other, the
present entry passes through unchanged. Algebraically, the absent
side acts as Required (the identity element), so the composition
result is the present entry. This is a notational convenience --
no Required entry is actually created for absent keys. A proto-role
that says nothing about a name is not the same as one that requires
it; but the algebraic effect during composition is identical.

For the field map, there is no identity element. A field present
in only one proto-role enters the result directly -- there is nothing
to compose with.

=head3 6.2 Multi-Role Composition

When a consumer composes multiple roles C<R1, R2, ..., Rn>, the
composition is performed by folding:

    result = compose_proto_roles(R1, compose_proto_roles(R2, ... compose_proto_roles(Rn-1, Rn)))

Because composition is associative (up to origin-set equality in
Conflicted nodes) and commutative (origin sets are unordered), the
fold order does not matter. The result is the same regardless of
the order roles are composed.

=head3 6.3 Diamond Composition

Diamond composition occurs when the same role is reached through
multiple paths:

    role Base { method m { ... } field $x; }
    role Left :does(Base) { ... }
    role Right :does(Base) { ... }
    class C :does(Left) :does(Right) { ... }

When composing Left and Right into C, Base's methods and fields
appear in both Left and Right. Because they share the same origin
(Base's stash), the composition is idempotent:

    compose(Defined("m", Base), Defined("m", Base)) = Defined("m", Base)
    compose(Defined("$x", Base), Defined("$x", Base)) = Defined("$x", Base)

No conflict. The method and field each appear once in the result.

B<Note on diamond fields and storage:> Even though the algebra
says diamond fields compose idempotently, the I<implementation> must
ensure that the field occupies a single storage slot, not duplicate
slots. This is an implementation concern, not an algebraic one -- the
algebra says "this is the same field" and the implementation must
honor that by allocating it once.

=head2 §7. Composition Pipeline

At seal time, the composition algorithm receives:

=over 4

=item 1.

The B<consumer's proto-role> (constructed during parsing, with
all construction-time conflicts resolved per §3).

=item 2.

The B<sealed proto-roles> of all roles from C<:does> attributes.

=back

=head3 7.1 Consumer Participates in Composition

The consumer's proto-role is composed alongside the role proto-roles
using the same algebra. It is not treated specially during
composition -- only during resolution (§8).

    all_proto_roles = [ConsumerPR, Role1PR, Role2PR, ...]
    composed = fold(compose_proto_roles, all_proto_roles)

This means the consumer's fields and methods (including generated
accessors) can conflict with role content. For example, if a class
declares C<field $x> and a role also declares C<field $x>, the
composition produces C<Conflicted($x, {Consumer, Role})> -- correctly
detecting the collision.

Similarly, if a class has C<field $y :reader(x)> and a role has
C<method x>, the composition produces C<Conflicted(x, {Consumer, Role})>.
During resolution, only the consumer's I<explicit> methods can resolve
such conflicts -- the generated accessor cannot.

=head3 7.2 Example: Consumer Proto-Role in Composition

    role Identifiable {
        field $id :param :reader;    # field $id, method id
    }

    class User :does(Identifiable) {
        field $id :param :reader;    # field $id, method id (different origin)
        field $name :param :reader;  # field $name, method name
    }

User's proto-role:

    UserPR = {
        methods: { id: Defined(id, User), name: Defined(name, User) },
        fields:  { $id: Defined($id, User), $name: Defined($name, User) }
    }

Identifiable's proto-role:

    IdentifiablePR = {
        methods: { id: Defined(id, Identifiable) },
        fields:  { $id: Defined($id, Identifiable) }
    }

Composition:

    methods: {
        id:   compose(Defined(id, User), Defined(id, Identifiable))
            = Conflicted(id, {User, Identifiable})
        name: Defined(name, User)   # only in User, passes through
    }
    fields: {
        $id:   compose(Defined($id, User), Defined($id, Identifiable))
             = Conflicted($id, {User, Identifiable})
        $name: Defined($name, User) # only in User, passes through
    }

Resolution: C<$id> field conflict is unresolvable -- always an error.
User could resolve C<method id> by providing an explicit C<method id>,
but the field conflict remains.

    Role composition errors in class User:
      - Field '$id' conflicts between role Identifiable and class User

=head2 §8. Resolution

Resolution is a separate phase that runs after composition is
complete. It examines the composed result and produces either a
validated structure or a list of all errors.

=head3 8.1 Consumer-Provided Methods

During resolution, only the consumer's B<explicitly declared
methods> have the power to resolve conflicts and satisfy
requirements. A method generated by a field attribute (C<:reader>,
C<:writer>) is part of the composed content -- it participates in
composition like any other method -- but it is not an explicit act
of resolution by the class author.

This distinction is grounded in provenance (§3.4): the proto-role
knows which methods were explicitly declared and which were
generated. Resolution uses this information to determine what
counts as "consumer-provided."

=head3 8.2 Resolution Context

Resolution depends on whether the consumer is a B<class> or a
B<role>.

B<For roles> (abstract consumers):

=over 4

=item *

A role's explicit method resolves a Conflicted or Required slot
from composition with its sub-roles, just as a class method would.

=item *

Any remaining Conflicted method slots propagate to the consuming
role's interface. They carry forward the requirement for eventual
resolution by a downstream consumer.

=item *

Any remaining Required method slots propagate to the consuming
role.

=item *

Conflicted field slots are errors -- even role-into-role
composition cannot have field conflicts.

=back

B<For classes> (concrete consumers):

=over 4

=item *

A class's explicit method resolves a Conflicted or Required slot.

=item *

An B<inherited method> (from the superclass chain) also
satisfies a Required slot. Per the original traits paper: "These
methods can be implemented in the class itself, in a direct or
indirect superclass, or by another trait that is used by the
class." However, an inherited method does B<not> resolve a
Conflicted slot -- only an explicitly declared class method can
do that. (Rationale: inheriting a method is passive; resolving a
conflict should be an explicit act by the class author.)

=item *

All remaining Conflicted method slots are errors.

=item *

All remaining Required method slots are errors.

=item *

All Conflicted field slots are errors (always).

=back

=head3 8.3 Resolution Rules

When the consumer provides an explicit method C<m> and the composed
result has a slot for C<m>:

    resolve(Conflicted(m, origins), consumer_explicit=m) -> OK
        The consumer's method is installed. The role methods are discarded.

    resolve(Required(m), consumer_explicit=m) -> OK
        The consumer's method satisfies the requirement.

    resolve(Defined(m, role_origin), consumer_explicit=m) -> OK
        The consumer's method takes precedence over the role method.
        (This is standard override, not conflict resolution.)

Note: because the consumer's proto-role participates in composition
(§7.1), the consumer's explicit method C<m> and a role's C<m> will
have already composed into C<Conflicted(m, {Consumer, Role})>. The
resolution rule for Conflicted handles this case -- the consumer's
explicit method resolves the conflict it created.

=head3 8.3.1 Inherited Method Satisfaction (Classes Only)

When a class does not provide its own method C<m> but inherits one
from its superclass chain:

    resolve(Required(m), class_inherits=m) -> OK
        The inherited method satisfies the requirement.

    resolve(Conflicted(m, origins), class_inherits=m) -> ERROR
        An inherited method does NOT resolve a conflict.
        The class must explicitly provide its own method.

    resolve(Defined(m, role_origin), class_inherits=m) -> OK
        The role method takes precedence over the inherited method.
        (Flattening property: role methods behave as if defined in
        the class, so they shadow superclass methods.)

=head3 8.4 Resolution Order

The resolution phase proceeds as:

=over 4

=item 1.

B<Compose> all proto-roles (consumer + roles) using the method
and field algebras.

=item 2.

B<Identify> the consumer's explicit methods (by provenance).

=item 3.

B<Check explicit methods> against the composed result:

=over 4

=item *

For each Conflicted method slot: if the consumer provides an
explicit method, the conflict is resolved.

=item *

For each Required method slot: if the consumer provides an
explicit method (or, for classes, inherits one), the
requirement is satisfied.

=back

=item 4.

B<Collect errors> from any remaining Conflicted method slots,
Required method slots (for classes), and all Conflicted field
slots.

=item 5.

B<Report> all errors at once, or proceed with installation.

=back

=head3 8.5 Error Reporting

Resolution collects B<all> errors before reporting, rather than
failing on the first one. This allows developers to see the full
picture and fix all issues at once.

Error categories:

=over 4

=item 1.

B<Unresolved method conflicts:>
C<Method 'm' conflicts between Role1 and Role2>
(and the consumer does not provide an explicit 'm')

=item 2.

B<Unsatisfied required methods:>
C<Method 'm' is required by Role1 but not provided>
(and neither the class/role nor any composed role provides 'm')

=item 3.

B<Field conflicts:>
C<Field '$x' conflicts between Role1 and Role2>
(always an error, no resolution possible)

=back

Because proto-roles track provenance, error messages for conflicts
involving generated accessor methods can be enriched:

=over 4

=item *

C<Method 'x' conflicts between role R and :reader for field '$x'
(at line 5)> -- explains why the method exists and what field
produced it.

=back

The error message should list all categories together so the
developer sees everything at once.

=head3 8.6 Example: Conflict Resolved by Explicit Method

    role RA { method render { "RA" } }
    role RB { method render { "RB" } }

    class Widget :does(RA) :does(RB) {
        method render { "Widget" }
    }

Composition (WidgetPR + RA + RB):

    methods: {
        render: compose(Defined(render, Widget),
                  compose(Defined(render, RA), Defined(render, RB)))
              = compose(Defined(render, Widget), Conflicted(render, {RA, RB}))
              = Conflicted(render, {Widget, RA, RB})
    }

Resolution: Widget provides explicit C<method render> -> conflict
resolved. Widget's own C<render> is installed.

=head3 8.7 Example: Multiple Errors Reported Together

    role RA { method m1 { ... } method m2 { ... } field $x; }
    role RB { method m1 { ... } method m2 { ... } field $x; }

    class C :does(RA) :does(RB) {
        method m1 { ... }   # resolves m1 conflict
        # does NOT resolve m2 or $x
    }

Resolution:

=over 4

=item *

C<m1>: Conflicted({C, RA, RB}) -> C provides explicit C<m1> -> resolved

=item *

C<m2>: Conflicted({RA, RB}) -> C does NOT provide C<m2> -> ERROR

=item *

C<$x>: Conflicted({RA, RB}) -> always error -> ERROR

=back

    Role composition errors in class C:
      - Method 'm2' conflicts between RA and RB
      - Field '$x' conflicts between RA and RB

=head2 §9. ADJUST Block Composition

ADJUST blocks are B<not modeled as slots> in the algebra. They are
anonymous code blocks that execute during object construction and
do not participate in conflict detection or resolution.

Their composition rule is:

=over 4

=item 1.

Collect ADJUST blocks from all composed role proto-roles.

=item 2.

Apply diamond deduplication: if the same ADJUST block (by origin
CV identity) would appear multiple times, include it only once.

=item 3.

Collect the consumer's own ADJUST blocks.

=back

Execution order among ADJUST blocks is not specified by the algebra.
By the time ADJUST blocks run, all composition conflicts have
already been detected and resolved, so the order of execution
cannot affect the correctness of the composition. Execution order
is an implementation detail.

ADJUST blocks that reference fields must have their field indices
adjusted to account for the consumer's field layout (this is an
implementation detail handled by the field offset mechanism).

=head2 §10. Interaction with Inheritance

When a class has both a superclass (C<:isa>) and roles (C<:does>),
the composition order is:

=over 4

=item 1.

B<Superclass fields> occupy indices C<[0, super_field_count)>.

=item 2.

B<Role fields> are composed and occupy indices starting at
C<super_field_count>.

=item 3.

B<Class's own fields> occupy indices after all role fields.

=back

For methods, three precedence levels apply (following the original
traits paper):

=over 4

=item 1.

B<Class explicit methods take precedence over role methods.>
A class's explicitly declared method overrides any role Defined
slot and resolves any Conflicted or Required slot.

=item 2.

B<Role methods take precedence over superclass methods.>
This follows from the flattening property: role methods behave
as if defined in the class itself, so they shadow inherited
methods.

=item 3.

B<Inherited methods satisfy requirements but do not resolve
conflicts.> A method inherited from the superclass satisfies
a Required slot (the requirement is met). However, an inherited
method does B<not> resolve a Conflicted slot -- the class must
explicitly provide its own method to do that.

=back

=head2 §11. C<-E<gt>does> and C<-E<gt>DOES> Semantics

Role composition introduces two runtime query methods with
deliberately different semantics: one nominal (reflects programmer
intent) and one structural (verifies contract fulfillment).

=head3 11.1 C<:does> -- Compile-Time Declaration

The C<:does(RoleName)> attribute on a class or role is a compile-time
declaration of intent: "I compose this role." It is the input to
the composition algorithm.

=head3 11.2 C<-E<gt>does('RoleName')> -- Nominal Check

C<$obj-E<gt>does('RoleName')> (and C<ClassName-E<gt>does('RoleName')>)
returns true if and only if the class declared C<:does(RoleName)>,
directly or transitively through another composed role.

This is a B<nominal> check. It echoes what the programmer wrote.
It does not verify that the role's contract is actually fulfilled
at runtime -- because the class may have overridden role methods,
a subclass may have overridden them further, or future features
like C<:aliases>/C<:excludes> may have altered the composition.

C<-E<gt>does> answers: I<"Did the programmer declare this relationship?">

=head3 11.2.1 C<does> as Infix Operator

Perl 5.36+ provides C<isa> as an infix operator:

    if ($obj isa ClassName) { ... }

We add C<does> as an infix operator with the same pattern:

    if ($obj does RoleName) { ... }

This is syntactic sugar for C<$obj-E<gt>does('RoleName')> -- it is the
nominal check. It follows the same precedence and semantics as
infix C<isa>, but checks role composition rather than class
inheritance.

Like C<isa>, the right-hand side is a bareword (package name), not
a string. This makes it a natural companion:

    if ($obj isa Widget)      { ... }  # class check
    if ($obj does Drawable)   { ... }  # role check (nominal)

=head3 11.3 C<-E<gt>DOES('RoleName')> -- Structural Contract Check

C<$obj-E<gt>DOES('RoleName')> returns true if and only if the object
actually fulfills the role's complete interface contract right now.

This is a B<strict structural check>. It inspects the role's
proto-role and verifies each slot against the object's actual method
dispatch table:

B<For each Defined(name, origin) method in the role's proto-role:>
The method that C<$obj-E<gt>name> would dispatch to must have the
same origin stash as the role's method. That is, the role's
original implementation is still the one that would be called --
it has not been overridden by the class, a subclass, or any
other mechanism.

B<For each Required(name) method in the role's proto-role:>
C<$obj-E<gt>can(name)> must return true. Some implementation must
exist. (Since the role never provided an implementation, any
concrete method satisfies this -- the role only cares that the
method is available, not who wrote it.)

C<-E<gt>DOES> answers: I<"Does this object actually fulfill the
contract?">

When proto-roles are retained after sealing (§2.4), C<-E<gt>DOES> can
walk the retained proto-role directly rather than reconstructing
the role's interface. This provides a natural, precomputed data
structure for the structural check.

=head3 11.4 When They Disagree

C<-E<gt>does> and C<-E<gt>DOES> can legitimately return different values:

    role Drawable {
        method draw { ... }       # Defined(draw, Drawable)
        method visible;           # Required(visible)
    }

    class Widget :does(Drawable) {
        method visible { 1 }      # satisfies requirement
    }
    # Widget->new->does('Drawable')  -> true  (declared)
    # Widget->new->DOES('Drawable')  -> true  (contract fulfilled:
    #   draw is Drawable's CV, visible is provided)

    class FancyWidget :isa(Widget) {
        method draw { ... }       # overrides Drawable's draw
    }
    # FancyWidget->new->does('Drawable')  -> true  (inherited declaration)
    # FancyWidget->new->DOES('Drawable')  -> false (draw's origin is
    #   now FancyWidget, not Drawable -- contract broken)

The subclass broke the contract I<at a distance>. C<-E<gt>does> still
returns true because Widget declared C<:does(Drawable)> and
FancyWidget inherits that declaration. C<-E<gt>DOES> returns false
because the structural check fails -- C<draw> no longer dispatches
to Drawable's implementation.

Similarly, a class method override breaks the contract:

    class Button :does(Drawable) {
        method visible { 1 }
        method draw { ... }       # overrides Drawable's draw
    }
    # Button->new->does('Drawable')  -> true   (declared)
    # Button->new->DOES('Drawable')  -> false  (draw overridden)

This is intentional. C<:does> is a statement of intent; C<-E<gt>does>
echoes it. C<-E<gt>DOES> is a verification tool -- it tells you whether
the intent is actually being honored at runtime.

=head3 11.5 Transitivity

Both C<-E<gt>does> and C<-E<gt>DOES> are transitive, but in different ways:

B<C<-E<gt>does> follows the composition graph.>
If C<role A :does(B)> and C<class C :does(A)>, then
C<C-E<gt>new-E<gt>does('B')> is true because B was transitively composed
through A.

B<C<-E<gt>DOES> checks each role's contract independently.>
C<C-E<gt>new-E<gt>DOES('B')> verifies B's interface against the object
directly -- it does not matter that B was composed through A. If
B defines C<method m> and that method has been overridden somewhere
in the chain, C<-E<gt>DOES('B')> returns false regardless of how B
was originally composed in.

This independence is the key property: C<-E<gt>DOES> is a pure
structural check. It doesn't care about composition history. It
looks at the role's proto-role, looks at the object's dispatch
table, and checks whether they match.

=head3 11.6 Relationship to C<UNIVERSAL::DOES>

Perl's existing C<UNIVERSAL::DOES> (from Perl 5.10) is a nominal
check -- it defaults to the same behavior as C<isa>. Our C<-E<gt>DOES>
on role-aware classes overrides this with the strict structural
semantics described above.

For classes that do not use C<feature 'class'>, C<-E<gt>DOES> retains
its existing C<UNIVERSAL::DOES> behavior (backwards compatible).

=head2 §12. C<:aliases> and C<:excludes> -- Pre-Composition Transforms

=head3 12.1 Motivation

The original traits paper acknowledges that aliasing and exclusion
break the role contract. In practice, large-scale Perl codebases
have shown that these are sometimes necessary -- when doing it "the
right way" (fixing the roles themselves) is either impossible
(third-party code) or needs to be deferred until later.

These operations are B<not part of the composition algebra>. The
algebra (§4-§5) remains clean and total -- it knows nothing about
aliases or exclusions. Instead, C<:aliases> and C<:excludes> are
B<pre-composition transforms> that create a modified copy of a
role's sealed proto-role before it enters the composition pipeline.
The original proto-role is untouched (the role may be composed
elsewhere without modification).

=head3 12.2 Syntax

C<:aliases> and C<:excludes> are class-level attributes, separate
from C<:does>, and only valid when C<:does> is present:

    class Foo :does(Bar, Baz)
              :aliases(Bar::baz => bar_baz)
              :excludes(Baz::gorch)
    {
        ...
    }

Both attributes are qualified with the role name (C<Bar::baz>, not
just C<baz>) to make explicit which role is being modified. This
avoids ambiguity when multiple roles provide methods with the same
name.

Multiple aliases or exclusions can be specified:

    class Foo :does(Bar, Baz)
              :aliases(Bar::baz => bar_baz, Bar::quux => bar_quux)
              :excludes(Baz::gorch, Baz::wibble)
    {
        ...
    }

=head3 12.3 Semantics

C<:aliases> and C<:excludes> are applied B<after> the role's sealed
proto-role is loaded but B<before> it enters composition. They
operate on a I<copy> of the role's proto-role -- the original is
never mutated.

B<C<:excludes(Role::method)>>
Removes C<method> from the copied proto-role's method map and
replaces it with C<Required(method)>. The method is no longer
provided by the role, but the obligation remains -- the class (or
another role) must provide it. This is exactly how the original
traits paper defines exclusion: "suppresses these methods and turns
them into requirements."

    Before: Role = { method: Defined(method, Role), ... }
    After:  Role = { method: Required(method), ... }

B<C<:aliases(Role::method =E<gt> new_name)>>
Adds a copy of C<method> under C<new_name> in the copied proto-role's
method map. The original method is B<not removed> -- aliasing
creates an additional entry, not a rename. (This matches the
original traits paper: "aliasing just establishes an alternative
name without affecting the original one.") If the intent is to
alias and then exclude the original, both must be specified:

    class Foo :does(Bar, Baz)
              :aliases(Bar::baz => bar_baz)
              :excludes(Bar::baz)
    {
        ...
    }

The alias has the same origin as the original method (it is the
same CV), so diamond deduplication still works correctly.

    Before: Role = { baz: Defined(baz, Bar), ... }
    After:  Role = { baz: Required(baz), bar_baz: Defined(bar_baz, Bar), ... }

=head3 12.4 Effect on C<-E<gt>does> and C<-E<gt>DOES>

C<:aliases> and C<:excludes> break the role contract. This is
reflected in the C<-E<gt>does> / C<-E<gt>DOES> distinction:

    role Bar {
        method baz { "Bar::baz" }
        method quux { "Bar::quux" }
    }

    class Foo :does(Bar) :excludes(Bar::baz) {
        method baz { "Foo::baz" }   # must provide, since excluded -> Required
    }

    Foo->new->does('Bar');   # true  -- Foo declared :does(Bar)
    Foo->new->DOES('Bar');   # false -- baz's origin is Foo, not Bar

C<-E<gt>does> is nominal and always reflects the declaration. C<-E<gt>DOES>
is structural and detects that the contract was broken by the
exclusion (and subsequent re-implementation with a different
origin).

=head3 12.5 Restriction to Classes

C<:aliases> and C<:excludes> are only available on B<classes>, not
on roles. A role that composes sub-roles should resolve conflicts
by providing its own methods (the clean algebraic way), not by
aliasing or excluding. This keeps the role composition graph clean
and limits contract-breaking to the point of final consumption.

If a role author finds themselves wanting C<:excludes>, that is a
signal that the sub-roles should be refactored. The escape hatch
is reserved for the class author, who is assembling concrete
behavior from potentially uncoordinated third-party roles.

=head3 12.6 Design Rationale

B<Why separate attributes, not inline syntax?>

Moose puts aliases and exclusions inside the C<with> statement:

    with 'Role' => { -alias => { foo => 'role_foo' }, -excludes => ['foo'] };

This spec uses separate C<:aliases> and C<:excludes> attributes for
several reasons:

=over 4

=item 1.

B<Visibility.> Separate attributes make it immediately obvious
that something unusual is happening. They stand out visually as
modifications to the normal C<:does> contract.

=item 2.

B<Removability.> When the underlying conflict is fixed in the
codebase (roles are refactored, methods renamed, etc.), the
C<:aliases>/C<:excludes> attributes can be deleted independently
without modifying the C<:does> attribute. This encourages
treating them as temporary workarounds.

=item 3.

B<Clarity of intent.> C<:does(Bar, Baz)> states what you want
to compose. C<:excludes(Baz::gorch)> states what you're working
around. Mixing these into a single attribute conflates intent
with workaround.

=item 4.

B<Not a feature to use liberally.> The separate syntax and the
required role-qualification (C<Bar::baz>, not just C<baz>) add
deliberate friction. This is an escape hatch, not a composition
tool.

=back

=head2 §13. Algebraic Properties Summary

=head3 Method Algebra

    Property          Holds?  Notes
    ----------------  ------  ------------------------------------------------
    Totality          Yes     Composition never fails
    Associativity     Yes     Conflict sets are flat (union), so grouping
                              doesn't matter
    Commutativity     Yes     Origin sets are unordered
    Identity element  Yes     Required is the identity
    Idempotency       Yes     Same origin = same slot

=head3 Field Algebra

    Property          Holds?  Notes
    ----------------  ------  ------------------------------------------------
    Totality          Yes     Composition never fails
    Associativity     Yes     Conflict sets are flat (union)
    Commutativity     Yes     Origin sets are unordered
    Identity element  No      No Required variant for fields
    Idempotency       Yes     Same origin = same slot

=head2 §14. Differences from Current Implementation

The current implementation (C<S_class_compose_roles> in C<class.c>)
differs from this specification in several ways:

=over 4

=item 1.

B<Immediate croak on conflict.> The current code calls C<croak>
as soon as a method or field conflict is detected. The spec
requires collecting all errors and reporting them together.

=item 2.

B<No class-provided resolution for method conflicts.> The
current code does not check whether the class provides a method
that would resolve a conflict. It croaks unconditionally. The
spec requires checking consumer-provided explicit methods before
declaring a conflict unresolved.

=item 3.

B<Installation-order override.> Currently, class methods are
installed in the stash first, and role composition skips methods
that already exist. The spec models this explicitly: the
consumer's proto-role participates in composition, and its
explicit methods resolve conflicts during the resolution phase.

=item 4.

B<Diamond field duplication.> The current implementation may
allocate duplicate storage slots for diamond-composed fields
(each composition path allocates its own indices). The spec
requires that diamond fields (same origin) occupy a single slot.

=item 5.

B<Accessor methods bypass composition.> Currently, C<:reader>
and C<:writer> generate methods at parse time and install them
directly into the stash. This means accessor methods from
different fields can silently overwrite each other, and they
do not participate in role composition conflict detection. The
spec requires that accessor methods are held in the proto-role
and composed at seal time alongside role methods.

=item 6.

B<No role-provided conflict resolution.> The current code does
not allow a composite role to resolve conflicts from its
sub-roles by providing its own method. The spec requires
symmetric resolution: both classes and roles can resolve
conflicts via explicit methods.

=item 7.

B<No proto-role intermediate representation.> The current code
does not build a unified intermediate representation during
parsing. Fields and methods are processed independently.
The spec introduces proto-roles as the universal substrate
through which all fields and methods flow.

=back

=head2 §15. Relationship to Moose Role Composition

This specification is a direct descendant of Moose's role
composition model, which itself follows the original traits paper
(Scharli et al., 2003). The core semantics are intentionally
faithful to what Moose established. This section documents what is
the same, what differs, and what is new.

=head3 15.1 Shared Semantics

The following behaviors are identical to Moose:

=over 4

=item *

B<Origin-based identity.> Two methods conflict if they have the
same name but originate from different packages. Two methods from
the same origin (diamond case) compose idempotently.

=item *

B<Class methods take precedence over role methods.> A class that
provides its own method with the same name as a role method wins.
The role method is not installed.

=item *

B<Class methods resolve conflicts.> When two roles provide
conflicting methods, the class can resolve the conflict by
providing its own implementation.

=item *

B<Roles can resolve sub-role conflicts.> A composite role that
provides its own method resolves conflicts among its composed
sub-roles, just as a class would.

=item *

B<Required methods propagate through roles.> A required method
that is not satisfied during role-into-role composition becomes
a requirement of the composite role.

=item *

B<Concrete methods satisfy requirements.> A concrete method from
one role satisfies a required method from another role during
composition.

=item *

B<Inherited methods satisfy requirements.> A method inherited
from the superclass chain satisfies a Required slot. (Moose uses
C<-E<gt>can()> for this check.)

=item *

B<Inherited methods do NOT resolve conflicts.> A method inherited
from the superclass does not resolve a method conflict between
roles. The class must explicitly provide its own method.

=item *

B<Conflicting methods become required.> When two roles conflict
on a method, the consumer must provide an implementation. In
Moose this is implicit (croak unless resolved); in this spec the
Conflicted state carries an explicit requirement.

=item *

B<Required methods in classes are errors.> If a class fails to
satisfy a required method (from a role or from an unresolved
conflict), it is a compile-time error.

=back

=head3 15.2 Differences from Moose

These are behavioral differences, not just implementation details:

=over 4

=item 1.

B<C<requires> syntax.> Moose uses an explicit C<requires 'foo'>
declaration. Perl 5 core uses a bodyless method stub:
C<method foo;>. The semantics are identical -- both declare an
obligation without providing an implementation. The stub form
is more natural in core Perl since it mirrors forward
declarations.

=item 2.

B<C<:aliases>/C<:excludes> are separate attributes, not inline.>
Moose puts aliases and exclusions inside the C<with> statement.
This spec provides C<:aliases> and C<:excludes> as separate
class-level attributes (§12), deliberately separated from
C<:does> to make them visible as workarounds rather than normal
composition tools. They are also restricted to classes only --
roles cannot use them.

=back

=head3 15.3 Improvements over Moose

These are areas where this specification improves upon Moose's
behavior:

B<1. All errors reported at once.>

Moose croaks on the first composition error (conflict or
unsatisfied requirement), forcing the developer to fix one problem,
recompile, discover the next, fix it, recompile, and so on.

This spec collects all composition errors -- method conflicts,
unsatisfied requirements, and field conflicts -- and reports them
together in a single diagnostic. This is especially valuable when
composing many roles, where multiple independent problems may exist
simultaneously.

    # Moose: you see this first...
    #   'foo' conflicts between Role::A and Role::B
    # ...fix it, recompile, then discover...
    #   'bar' requires method 'baz'

    # This spec: you see everything at once
    #   Role composition errors in class Widget:
    #     - Method 'foo' conflicts between Role::A and Role::B
    #     - Method 'baz' is required by Role::Bar but not provided
    #     - Field '$id' conflicts between Role::A and Role::C

B<2. Field (attribute) conflict detection.>

Moose has no conflict detection for attributes. When two roles
provide an attribute with the same name, one silently wins
(last-applied). This can cause subtle bugs where a role's
attribute (with its default, type constraint, and builder) is
quietly replaced by another role's version.

    # Moose: no error, Logger's $level silently replaces Prioritized's
    package Prioritized { use Moose::Role; has 'level' => (is => 'ro', default => 1); }
    package Logger     { use Moose::Role; has 'level' => (is => 'ro', default => 'info'); }
    package MyApp      { use Moose; with 'Prioritized', 'Logger'; }

This spec treats fields as first-class participants in the
composition algebra. Field conflicts (same name, different origin)
are always errors, because fields allocate object storage and
cannot be meaningfully "overridden."

B<3. Accessor method conflict detection via proto-roles.>

In Moose, attribute accessors are installed into the stash as
regular methods. This means they participate in method conflict
detection between roles -- but only incidentally. The connection
between an accessor method and its originating attribute is lost
in error messages, and conflicts between accessors within the
same class are not detected at all.

This spec holds each field and its generated accessor methods
within the proto-role structure (§2-§3). This provides:

=over 4

=item *

B<Same-class accessor conflicts caught.> Two fields in the same
class that generate methods with the same name (e.g.,
C<field $x :reader> and C<field @x :reader>) are detected during
proto-role construction (§3.2) rather than silently overwriting.

=item *

B<Rich error messages.> Because the proto-role tracks provenance
-- which field declaration generated each method -- error messages
can explain I<why> a method exists:
C<Method 'x' conflicts between :reader for field '$x' and
:reader for field '@x'>
rather than just naming two packages.

=item *

B<Unified composition pipeline.> Class fields, role fields, and
their accessor methods all flow through proto-roles. There is
no special case for "class-local accessors" vs "role-composed
methods" -- they are all entries in proto-roles and compose by
the same rules.

=back

B<4. Explicit algebraic model.>

Moose's role composition is implemented procedurally: walk the
roles, check for conflicts, croak or install. The logic is spread
across C<Moose::Meta::Role::Application::*> classes and interleaved
with Moose's meta-object protocol.

This spec defines composition as a pure, total algebraic operation
(§4-§5) separate from resolution (§8). This separation makes the
semantics easier to reason about, test, and verify. The algebra
can be tested independently of the resolution policy, and the
resolution policy can be tested against known-good composed
structures.

B<5. Proto-role as universal intermediate representation.>

Moose has no unified intermediate representation. Roles are
C<Moose::Meta::Role> objects, classes are C<Moose::Meta::Class>
objects, and the composition logic treats them differently.
Attribute accessors are generated and installed separately from
role composition.

This spec introduces proto-roles as the universal substrate:
classes and roles share the same representation during construction,
composition, and resolution. This unification eliminates special
cases and ensures all methods and fields -- whether explicitly
declared, generated by attributes, or composed from roles -- are
subject to the same conflict detection rules.

=head2 §16. Implementation Concerns

This section catalogs potential performance and memory concerns
that should be addressed during implementation. These are not
blocking issues for the specification -- they are recorded here so
they are not forgotten when the spec moves to implementation.

=head3 16.1 High Severity

B<Diamond field deduplication and index assignment (§6.3).> The
spec requires that diamond-composed fields occupy a single storage
slot. The current implementation allocates duplicate slots (known
limitation). Fixing this requires either detecting diamonds before
field index assignment, or retroactively reassigning indices --
which cascades into optree adjustments for every reference to
those fields.

=head3 16.2 Medium Severity

B<Accessor CVs held from parse to seal time (§3.1).> Currently,
accessor methods are generated and installed into the stash
immediately at parse time. The spec holds them in the proto-role
structure until seal time. This extends CV lifetime and requires
cleanup on both success and failure paths. The proto-role provides
a natural container for these CVs, but their lifecycle must be
carefully managed.

B<Full composed result materialized before resolution (§7-8).>
The current implementation composes incrementally (install or
croak). The spec requires materializing the entire composed result
as a temporary data structure before anything is installed. For
the common case (1-3 roles, no conflicts) this structure is small,
but it must still be allocated and freed.

B<CV cloning timing relative to diamond detection.> If the
implementation clones a CV before discovering it is a diamond
duplicate, the clone is wasted. The composition algebra handles
diamonds at the abstract level, but the implementation must be
careful to defer expensive operations (cv_clone, optree walks)
until after composition determines which items actually need
installation.

B<ADJUST block and method optree adjustment (§9, §10).> Composed
role methods and ADJUST blocks that reference fields need field
index adjustments. The current implementation uses runtime magic
offsets (per-field-access cost). The alternative -- compile-time
optree walks -- trades runtime cost for seal-time cost. Either
way there is a cost, and with diamond composition the dedup check
must happen before or after the adjustment work.

B<C<-E<gt>DOES> runtime method dispatch check (§11.3).> Each C<-E<gt>DOES>
call walks the role's proto-role and performs a method resolution
per entry to check origin identity. This is O(methods x MRO depth)
at runtime. If proto-roles are retained after sealing, this
provides a precomputed structure to walk, but the per-method
dispatch check is still needed. If C<-E<gt>DOES> is used in tight
loops for type-checking, this could be a hot path.

=head3 16.3 Low Severity

B<Proto-role structure overhead.> Each class and role allocates
a proto-role structure during parsing. This is a pair of maps plus
metadata -- modest overhead per class/role. For classes with many
fields, the proto-role's field map and method map grow accordingly,
but these are bounded by the number of declarations (not the number
of objects instantiated).

B<Error collection data structures (§8.5).> Cold path only
(errors are rare), but requires a growable structure that is
either speculatively allocated or lazily initialized.

B<Origin sets in Conflicted slots (§4, §5).> Small dynamically-
sized collections per conflicted slot, requiring heap allocation
and linear scans for dedup during set union. In practice N is
very small.

B<C<:aliases>/C<:excludes> requiring proto-role copy (§12).> These
transforms cannot mutate the original role's proto-role (the role
may be composed elsewhere). Requires materializing a mutable copy
of the role's proto-role for this consumer. Rare escape hatch,
cold path.

B<Intermediate fold results during multi-role composition (§6.2).>
Folding N roles produces N-1 intermediate composed structures.
Each must be freed promptly after the next fold step completes.

B<MRO walking for inherited method satisfaction (§8.3.1).>
Checking C<can()> for each unsatisfied Required slot walks the MRO.
Bounded by the typically small number of required methods and
shallow hierarchies.

=head2 §17. Worked Examples

=head3 Example 1: Simple Composition, No Conflicts

    role Printable {
        method to_string;   # Required
    }

    role Serializable {
        method serialize { ... }  # Defined, origin=Serializable
    }

    class Document :does(Printable) :does(Serializable) {
        method to_string { ... }  # explicit method
    }

B<Proto-role construction:>

    PrintablePR   = { methods: { to_string: Required },
                      fields: {} }
    SerializablePR = { methods: { serialize: Defined(serialize, Serializable) },
                       fields: {} }
    DocumentPR    = { methods: { to_string: Defined(to_string, Document) },
                      fields: {} }

B<Composition (DocumentPR + PrintablePR + SerializablePR):>

    methods: {
        to_string: compose(Defined(to_string, Document), Required(to_string))
                 = Defined(to_string, Document)
        serialize: Defined(serialize, Serializable)
    }
    fields: {}

B<Resolution (class = Document):>

=over 4

=item *

C<to_string>: Defined with Document's origin. No conflict, no
requirement. Document's explicit method is used.

=item *

C<serialize>: Defined with Serializable's origin. Installed from
Serializable.

=item *

Result: OK

=back

=head3 Example 2: Diamond -- No Conflict

    role Base { method id { ... } field $name; }
    role Left :does(Base) { method left_thing { ... } }
    role Right :does(Base) { method right_thing { ... } }

    class C :does(Left) :does(Right) { }

After Left and Right each compose Base, their sealed proto-roles
carry Base's content:

    LeftPR  = { methods: { id: Defined(id, Base), left_thing: Defined(left_thing, Left) },
                fields:  { $name: Defined($name, Base) } }
    RightPR = { methods: { id: Defined(id, Base), right_thing: Defined(right_thing, Right) },
                fields:  { $name: Defined($name, Base) } }
    CPR     = { methods: {}, fields: {} }

B<Composition (CPR + LeftPR + RightPR):>

    methods: {
        id:          compose(Defined(id, Base), Defined(id, Base)) = Defined(id, Base)
        left_thing:  Defined(left_thing, Left)
        right_thing: Defined(right_thing, Right)
    }
    fields: {
        $name: compose(Defined($name, Base), Defined($name, Base)) = Defined($name, Base)
    }

No conflicts. Diamond resolved by origin identity.

=head3 Example 3: Role Resolves Sub-Role Conflict

    role Drawable { method render { "draw" } }
    role Printable { method render { "print" } }

    role Displayable :does(Drawable) :does(Printable) {
        method render { "display" }  # explicit, resolves the conflict
    }

    class Widget :does(Displayable) { }

B<Composition of DrawablePR + PrintablePR + DisplayablePR
(during Displayable's seal):>

    methods: {
        render: compose(Defined(render, Displayable),
                  compose(Defined(render, Drawable), Defined(render, Printable)))
              = compose(Defined(render, Displayable), Conflicted(render, {Drawable, Printable}))
              = Conflicted(render, {Displayable, Drawable, Printable})
    }

B<Resolution (consumer = Displayable, a role):>
Displayable provides explicit C<method render> -> conflict resolved.
Displayable's sealed proto-role carries: C<render> as
Defined(render, Displayable).

B<Composition of WidgetPR + DisplayablePR (during Widget's seal):>

    methods: { render: Defined(render, Displayable) }

Widget receives C<render> as Defined -- no conflict, no requirement.

=head3 Example 4: Same-Class Accessor Conflict (Construction-Time)

    class Foo {
        field $x :reader = 10;
        field @x :reader = (1, 2, 3);
    }

B<Proto-role construction:>

=over 4

=item 1.

C<field $x :reader> -> adds C<$x> to field map, adds generated
C<method x> (provenance: C<:reader> for C<$x>) to method map.

=item 2.

C<field @x :reader> -> adds C<@x> to field map (different name,
no collision). Tries to add generated C<method x> -- collision
with existing generated C<method x> from step 1. Construction-
time conflict recorded.

=back

No explicit C<method x> follows -> error at seal time:

    Method 'x' conflicts between :reader for field '$x' (line 2)
    and :reader for field '@x' (line 3)

=head3 Example 5: Same-Class Accessor Conflict Resolved

    class Foo {
        field $x :reader = 10;
        field @x :reader = (1, 2, 3);
        method x { ... }   # explicit, resolves (with redefine warning)
    }

B<Proto-role construction:>
Same as Example 4, but C<method x> is encountered after the
collision. The explicit method takes precedence -- the construction-
time conflict is resolved. Warning issued under
C<use warnings 'redefine'>.

FooPR exits construction cleanly:

    FooPR = {
        methods: { x: Defined(x, Foo) },    # explicit, provenance: explicit
        fields:  { $x: Defined($x, Foo), @x: Defined(@x, Foo) }
    }

=head3 Example 6: Role Accessor vs. Class Accessor Conflict

    role Identifiable {
        field $id :param :reader;   # field $id, generated method id
    }

    class User :does(Identifiable) {
        field $id :param :reader;   # field $id, generated method id
        field $name :param :reader;
    }

B<Composition (UserPR + IdentifiablePR):>

    fields: {
        $id:   Conflicted($id, {User, Identifiable})   # different origins
        $name: Defined($name, User)
    }
    methods: {
        id:   Conflicted(id, {User, Identifiable})      # different origins
        name: Defined(name, User)
    }

B<Resolution (class = User):>

=over 4

=item *

C<$id> field conflict -> unresolvable, ERROR.

=item *

C<id> method conflict -> User has no I<explicit> C<method id>
(the C<id> in UserPR was generated by C<:reader>, not explicit)
-> ERROR.

=item *

Even if User provided an explicit C<method id> to resolve the
method conflict, the field conflict remains.

=back

    Role composition errors in class User:
      - Field '$id' conflicts between role Identifiable and class User

=head3 Example 7: Role Composes Role -- Deferred Resolution

    role Eq {
        method equal_to;  # Required
    }

    role Comparable :does(Eq) {
        method compare;          # Required
        method equal_to { ... }  # explicit, satisfies Eq's requirement
        method less_than { ... } # explicit
    }

B<Composition of ComparablePR + EqPR (during Comparable's seal):>

    methods: {
        equal_to: compose(Defined(equal_to, Comparable), Required(equal_to))
                = Defined(equal_to, Comparable)
        compare:  Required(compare)
        less_than: Defined(less_than, Comparable)
    }

B<Resolution (consumer = Comparable, a role):>

=over 4

=item *

C<equal_to>: Defined -> OK

=item *

C<compare>: Required -> propagates (Comparable is a role)

=item *

C<less_than>: Defined -> OK

=back

Comparable's sealed proto-role carries: C<equal_to> (Defined),
C<compare> (Required), C<less_than> (Defined). Any class composing
Comparable must provide C<compare>.

=head3 Example 8: Inherited Method Satisfies Requirement

    role Renderable {
        method render;   # Required
    }

    class Base {
        method render { "base" }
    }

    class Widget :isa(Base) :does(Renderable) { }

B<Composition (WidgetPR + RenderablePR):>

    methods: { render: Required(render) }

B<Resolution (class = Widget):>

=over 4

=item *

C<render>: Required -> Widget does not provide an explicit method,
but inherits C<render> from Base -> satisfied.

=item *

Result: OK

=back

=head3 Example 9: Inherited Method Does NOT Resolve Conflict

    role RA { method render { "RA" } }
    role RB { method render { "RB" } }

    class Base {
        method render { "base" }
    }

    class Widget :isa(Base) :does(RA) :does(RB) { }

B<Composition (WidgetPR + RA + RB):>

    methods: { render: Conflicted(render, {RA, RB}) }

B<Resolution (class = Widget):>

=over 4

=item *

C<render>: Conflicted({RA, RB}) -> Widget does not provide an
explicit method. Widget inherits C<render> from Base, but
inherited methods do NOT resolve conflicts -> ERROR.

=back

    Role composition errors in class Widget:
      - Method 'render' conflicts between RA and RB

Widget must add an explicit C<method render { ... }> to resolve.

=head1 SEE ALSO

L<Roles::Algebra::ConformanceTest> - Conformance test suite for this specification

=cut
