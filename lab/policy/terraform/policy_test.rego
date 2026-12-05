# Unit tests for the plan rules. Run: opa test lab/policy/terraform lab/policy/data -v
# Each rule has at least one plan it must refuse and one it must let through.
package main_test

import rego.v1

import data.main

allow_data := {"standing_access": {
	"directory_role_assignment_allowlist": ["module.pim.azuread_directory_role_assignment.pim_tier*"],
	"azure_role_assignment_allowlist": ["azurerm_role_assignment.reviewed_owner"],
}}

ca(actions, before_ex, after_ex) := {"resource_changes": [{
	"address": "module.conditional_access.azuread_conditional_access_policy.require_mfa_all_users",
	"type": "azuread_conditional_access_policy",
	"change": {
		"actions": actions,
		"before": {"conditions": [{"users": [{"included_users": ["All"], "excluded_groups": before_ex, "excluded_users": []}]}]},
		"after": {"conditions": [{"users": [{"included_users": ["All"], "excluded_groups": after_ex, "excluded_users": []}]}]},
		"after_unknown": {},
	},
}]}

bg := "aaaaaaaa-0000-4000-8000-00000000b001"

other := "aaaaaaaa-0000-4000-8000-00000000c002"

has_prefix(set, p) if {
	some m in set
	startswith(m, p)
}

# --- BG1 / BG2 ---------------------------------------------------------------

test_bg_policy_with_break_glass_exclusion_passes if {
	count(main.deny) == 0 with input as ca(["create"], null, [bg])
}

test_bg1_new_policy_without_any_exclusion_is_refused if {
	has_prefix(main.deny, "BG1 ") with input as ca(["create"], null, [])
}

test_bg2_update_that_drops_break_glass_is_refused if {
	# The policy keeps another exclusion, so BG1 alone would not catch it.
	denies := main.deny with input as ca(["update"], [bg, other], [other])
	has_prefix(denies, "BG2 ")
	not has_prefix(denies, "BG1 ")
}

test_bg2_adding_an_exclusion_is_not_refused if {
	count(main.deny) == 0 with input as ca(["update"], [bg], [bg, other])
}

test_bg_exclusion_known_only_after_apply_is_not_judged if {
	plan := {"resource_changes": [{
		"address": "azuread_conditional_access_policy.new",
		"type": "azuread_conditional_access_policy",
		"change": {
			"actions": ["create"],
			"after": {"conditions": [{"users": [{"included_users": ["All"]}]}]},
			"after_unknown": {"conditions": [{"users": [{"excluded_groups": true}]}]},
		},
	}]}
	count(main.deny) == 0 with input as plan
}

test_bg_deleted_policy_is_not_judged if {
	plan := {"resource_changes": [{
		"address": "azuread_conditional_access_policy.old",
		"type": "azuread_conditional_access_policy",
		"change": {"actions": ["delete"], "before": {}, "after": null},
	}]}
	count(main.deny) == 0 with input as plan
}

# --- SP1 / SP2 / SP3 ---------------------------------------------------------

role(address) := {"resource_changes": [{
	"address": address,
	"type": "azuread_directory_role_assignment",
	"change": {"actions": ["create"], "after": {"role_id": "62e90394-69f5-4237-9190-012177145e10"}},
}]}

test_sp1_new_direct_role_assignment_is_refused if {
	has_prefix(main.deny, "SP1 ") with input as role("azuread_directory_role_assignment.helpdesk_alice")
		with data.standing_access as allow_data.standing_access
}

test_sp1_role_held_by_a_pim_group_is_allowed if {
	count(main.deny) == 0 with input as role("module.pim.azuread_directory_role_assignment.pim_tier[\"tier1_helpdesk\"]")
		with data.standing_access as allow_data.standing_access
}

pag(after) := {"resource_changes": [{
	"address": "azuread_privileged_access_group_assignment_schedule.x",
	"type": "azuread_privileged_access_group_assignment_schedule",
	"change": {"actions": ["create"], "after": after},
}]}

test_sp2_permanent_active_group_membership_is_refused if {
	has_prefix(main.deny, "SP2 ") with input as pag({"assignment_type": "member", "permanent_assignment": true})
}

test_sp2_active_membership_with_no_end_is_refused if {
	has_prefix(main.deny, "SP2 ") with input as pag({"assignment_type": "member", "duration": "", "expiration_date": ""})
}

test_sp2_active_membership_for_eight_hours_is_allowed if {
	count(main.deny) == 0 with input as pag({"assignment_type": "member", "permanent_assignment": false, "duration": "PT8H"})
}

azrole(address, name, scope) := {"resource_changes": [{
	"address": address,
	"type": "azurerm_role_assignment",
	"change": {"actions": ["create"], "after": {"role_definition_name": name, "scope": scope}},
}]}

sub := "/subscriptions/22222222-2222-2222-2222-222222222222"

test_sp3_owner_on_the_subscription_is_refused if {
	has_prefix(main.deny, "SP3 ") with input as azrole("azurerm_role_assignment.x", "Owner", sub)
		with data.standing_access as allow_data.standing_access
}

test_sp3_contributor_on_a_management_group_is_refused if {
	has_prefix(main.deny, "SP3 ") with input as azrole("azurerm_role_assignment.x", "Contributor", "/providers/Microsoft.Management/managementGroups/contoso")
		with data.standing_access as allow_data.standing_access
}

test_sp3_role_by_definition_id_is_refused if {
	plan := {"resource_changes": [{
		"address": "azurerm_role_assignment.by_id",
		"type": "azurerm_role_assignment",
		"change": {"actions": ["create"], "after": {"role_definition_id": "/subscriptions/2/providers/Microsoft.Authorization/roleDefinitions/8e3af657-a8ff-443c-a75c-2fe8c4bcb635", "scope": sub}},
	}]}
	has_prefix(main.deny, "SP3 ") with input as plan
		with data.standing_access as allow_data.standing_access
}

test_sp3_contributor_on_a_resource_group_is_allowed if {
	count(main.deny) == 0 with input as azrole("azurerm_role_assignment.x", "Contributor", sprintf("%s/resourceGroups/rg-identity-lab", [sub]))
		with data.standing_access as allow_data.standing_access
}

test_sp3_reader_on_the_subscription_is_allowed if {
	count(main.deny) == 0 with input as azrole("azurerm_role_assignment.x", "Reader", sub)
		with data.standing_access as allow_data.standing_access
}

test_sp3_reviewed_exception_is_allowed if {
	count(main.deny) == 0 with input as azrole("azurerm_role_assignment.reviewed_owner", "Owner", sub)
		with data.standing_access as allow_data.standing_access
}

# --- PS1 / PS2 / PS3 ---------------------------------------------------------

one(type, after) := {"resource_changes": [{
	"address": sprintf("%s.x", [type]),
	"type": type,
	"change": {"actions": ["create"], "after": after},
}]}

test_ps1_public_blob_access_is_refused if {
	has_prefix(main.deny, "PS1 ") with input as one("azurerm_storage_account", {"allow_nested_items_to_be_public": true})
}

test_ps1_private_account_is_allowed if {
	count(main.deny) == 0 with input as one("azurerm_storage_account", {"allow_nested_items_to_be_public": false})
}

test_ps2_anonymous_container_is_refused if {
	has_prefix(main.deny, "PS2 ") with input as one("azurerm_storage_container", {"container_access_type": "blob"})
}

test_ps2_private_container_is_allowed if {
	count(main.deny) == 0 with input as one("azurerm_storage_container", {"container_access_type": "private"})
}

# The reviewed CRL exception (backlog D02): the real addresses of the
# cba-trust module pass PS1 and PS2 with the committed allowlist; any other
# public account or container is still refused with the same allowlist.
crl_data := {"standing_access": {"public_storage_allowlist": [
	"module.cba_trust*.azurerm_storage_account.crl",
	"module.cba_trust*.azurerm_storage_container.crl",
]}}

at(address, type, after) := {"resource_changes": [{
	"address": address,
	"type": type,
	"change": {"actions": ["create"], "after": after},
}]}

test_ps1_reviewed_crl_account_is_allowed if {
	count(main.deny) == 0 with input as at("module.cba_trust[0].azurerm_storage_account.crl", "azurerm_storage_account", {"allow_nested_items_to_be_public": true})
		with data.standing_access as crl_data.standing_access
}

test_ps2_reviewed_crl_container_is_allowed if {
	count(main.deny) == 0 with input as at("module.cba_trust[0].azurerm_storage_container.crl", "azurerm_storage_container", {"container_access_type": "blob"})
		with data.standing_access as crl_data.standing_access
}

test_ps1_other_public_account_is_refused_despite_the_crl_exception if {
	has_prefix(main.deny, "PS1 ") with input as at("module.reports.azurerm_storage_account.crl_copy", "azurerm_storage_account", {"allow_nested_items_to_be_public": true})
		with data.standing_access as crl_data.standing_access
}

test_ps3_bucket_for_all_users_is_refused if {
	has_prefix(main.deny, "PS3 ") with input as one("google_storage_bucket_iam_member", {"role": "roles/storage.objectViewer", "member": "allUsers"})
}

test_ps3_dataset_binding_with_all_authenticated_users_is_refused if {
	has_prefix(main.deny, "PS3 ") with input as one("google_bigquery_dataset_iam_binding", {"role": "roles/bigquery.dataViewer", "members": ["group:x@contoso.test", "allAuthenticatedUsers"]})
}

test_ps3_dataset_grant_to_a_federated_group_is_allowed if {
	count(main.deny) == 0 with input as one("google_bigquery_dataset_iam_member", {"role": "roles/bigquery.dataViewer", "member": "principalSet://iam.googleapis.com/locations/global/workforcePools/contoso-health/group/abc"})
}
