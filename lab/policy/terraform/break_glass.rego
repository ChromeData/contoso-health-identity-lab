# Rule BG1 and BG2: a Conditional Access policy must keep its break-glass
# exclusion. ADR 0003 (break-glass exclusions) and ADR 0083 (rules on the plan).
#
# Input: the JSON form of a Terraform plan (`terraform show -json tfplan`).
#
# BG1  A policy that is created or updated has no excluded user and no
#      excluded group at all. Every lab policy excludes the break-glass group.
# BG2  An update removes an exclusion that the policy had before. This is the
#      quiet way to lose the break-glass path: the policy still has other
#      exclusions, but not the one that mattered.
#
# A policy that is deleted is not checked here: deleting a policy cannot lock
# anyone out.
package main

import rego.v1

ca_type := "azuread_conditional_access_policy"

ca_changes contains rc if {
	some rc in input.resource_changes
	rc.type == ca_type
	some action in rc.change.actions
	action in {"create", "update"}
}

# The users block of a policy, before or after the change. The azuread
# provider writes nested blocks as lists of one object.
users_block(state) := u if {
	u := state.conditions[0].users[0]
} else := {}

exclusions(state) := {x |
	u := users_block(state)
	some field in ["excluded_groups", "excluded_users"]
	some x in object.get(u, field, [])
}

deny contains msg if {
	some rc in ca_changes
	count(exclusions(rc.change.after)) == 0
	not unknown_exclusions(rc)
	msg := sprintf("BG1 %s: the Conditional Access policy excludes no user and no group. Every policy must exclude the break-glass group (ADR 0003).", [rc.address])
}

deny contains msg if {
	some rc in ca_changes
	"update" in rc.change.actions
	before := exclusions(rc.change.before)
	after := exclusions(rc.change.after)
	removed := before - after
	count(removed) > 0
	not unknown_exclusions(rc)
	msg := sprintf("BG2 %s: the change removes %d exclusion(s) the policy had before (%s). Removing a break-glass exclusion needs its own reviewed exception (ADR 0003).", [rc.address, count(removed), concat(", ", sort(removed))])
}

# A value that is not known until apply (for example the id of a group that
# the same plan creates) is in after_unknown. Such a policy is not judged on
# its exclusions: the id is not empty, it is not known yet.
unknown_exclusions(rc) if {
	u := rc.change.after_unknown.conditions[0].users[0]
	some field in ["excluded_groups", "excluded_users"]
	unknown_value(u[field])
}

unknown_value(v) if v == true

unknown_value(v) if {
	is_array(v)
	some x in v
	x == true
}
