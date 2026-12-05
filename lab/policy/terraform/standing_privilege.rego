# Rules SP1 to SP3: no new standing privileged access. ADR 0002 (PIM for
# Groups), ADR 0020 (PIM activation design), ADR 0083 (rules on the plan).
#
# SP1  A new Entra directory role assignment (azuread_directory_role_assignment
#      or azuread_directory_role_member). In this lab a directory role is held
#      by a PIM-for-Groups group, and people are only eligible for the group.
#      The few reviewed exceptions are listed by address in
#      data.standing_access.directory_role_assignment_allowlist
#      (lab/policy/data/standing-access.json). A new address fails until a
#      reviewer adds it there.
# SP2  An ACTIVE PIM-for-Groups assignment (azuread_privileged_access_group_
#      assignment_schedule) that is permanent or has no end. An active
#      membership in a privileged group is standing access with extra steps.
# SP3  An Azure role assignment of a privileged role at subscription or
#      management-group scope (Owner, User Access Administrator, Role Based
#      Access Control Administrator, Contributor), unless its address is in
#      data.standing_access.azure_role_assignment_allowlist.
package main

import rego.v1

created(rc) if "create" in rc.change.actions

# Allowlist entries are addresses with an optional trailing "*" (any index or
# key). Example: "module.pim.azuread_directory_role_assignment.pim_tier*".
allowed(address, patterns) if {
	some p in patterns
	glob.match(p, [], address)
}

directory_role_types := {"azuread_directory_role_assignment", "azuread_directory_role_member"}

deny contains msg if {
	some rc in input.resource_changes
	rc.type in directory_role_types
	created(rc)
	not allowed(rc.address, data.standing_access.directory_role_assignment_allowlist)
	msg := sprintf("SP1 %s: a new standing Entra directory role assignment. Give the role to a PIM-for-Groups group and make people eligible (ADR 0002). If this is a reviewed exception, add its address to lab/policy/data/standing-access.json in its own pull request.", [rc.address])
}

deny contains msg if {
	some rc in input.resource_changes
	rc.type == "azuread_privileged_access_group_assignment_schedule"
	some action in rc.change.actions
	action in {"create", "update"}
	no_end(rc.change.after)
	msg := sprintf("SP2 %s: an active PIM-for-Groups assignment with no end. Use an eligibility schedule, or give the active assignment a duration or an expiration date (ADR 0020).", [rc.address])
}

no_end(after) if after.permanent_assignment == true

no_end(after) if {
	not after.permanent_assignment
	object.get(after, "duration", "") in {"", null}
	object.get(after, "expiration_date", "") in {"", null}
}

privileged_azure_roles := {
	"Owner",
	"User Access Administrator",
	"Role Based Access Control Administrator",
	"Contributor",
}

# The built-in role definition ids of the same four roles (a plan can name the
# role by id instead of by name).
privileged_azure_role_ids := {
	"8e3af657-a8ff-443c-a75c-2fe8c4bcb635", # Owner
	"18d7d88d-d35e-4fb5-a5c3-7773c20a72d9", # User Access Administrator
	"f58310d9-a9f6-439a-9e8d-f62e7b41a168", # Role Based Access Control Administrator
	"b24988ac-6180-42a0-ab88-20f7382dd24c", # Contributor
}

privileged_role(after) if after.role_definition_name in privileged_azure_roles

privileged_role(after) if {
	some id in privileged_azure_role_ids
	endswith(lower(object.get(after, "role_definition_id", "")), id)
}

# Subscription scope: exactly /subscriptions/<id>. Management group scope:
# /providers/Microsoft.Management/managementGroups/<name>.
broad_scope(scope) if regex.match(`^/subscriptions/[^/]+/?$`, scope)

broad_scope(scope) if regex.match(`(?i)^/providers/Microsoft\.Management/managementGroups/[^/]+/?$`, scope)

deny contains msg if {
	some rc in input.resource_changes
	rc.type == "azurerm_role_assignment"
	created(rc)
	privileged_role(rc.change.after)
	broad_scope(rc.change.after.scope)
	not allowed(rc.address, data.standing_access.azure_role_assignment_allowlist)
	msg := sprintf("SP3 %s: a standing privileged Azure role at subscription or management-group scope. Use PIM for Azure resources or narrow the scope to a resource group.", [rc.address])
}
