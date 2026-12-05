# Rules PS1 to PS3: no storage that the internet can read without a sign-in.
# ADR 0083 (rules on the plan). The evidence store (modules/evidence-store)
# already sets these values; the rules stop a later change from undoing them.
#
# PS1  An Azure storage account that allows anonymous (public) blob access:
#      allow_nested_items_to_be_public = true.
# PS2  An Azure storage container with container_access_type "blob" or
#      "container" (anonymous read).
# PS3  A Google Cloud bucket or BigQuery dataset IAM grant to allUsers or
#      allAuthenticatedUsers (chapter C03 adds Google Cloud).
#
# PS1 and PS2 have ONE kind of reviewed exception, listed by address in
# data.standing_access.public_storage_allowlist (lab/policy/data/
# standing-access.json): a certificate revocation list. RFC 5280 says a CRL
# must be fetchable by anyone who checks a certificate, without a sign-in,
# and Entra ID fetches it from the internet (backlog D02, ADR 0071). A CRL is
# signed and holds only serial numbers. Without this list C04's gate would
# refuse D02's plan (review 2, 2026-12-05). PS3 has no exception.
package main

import rego.v1

changed(rc) if {
	some action in rc.change.actions
	action in {"create", "update"}
}

deny contains msg if {
	some rc in input.resource_changes
	rc.type == "azurerm_storage_account"
	changed(rc)
	rc.change.after.allow_nested_items_to_be_public == true
	not allowed(rc.address, object.get(data.standing_access, "public_storage_allowlist", []))
	msg := sprintf("PS1 %s: the storage account allows anonymous blob access. Set allow_nested_items_to_be_public = false.", [rc.address])
}

deny contains msg if {
	some rc in input.resource_changes
	rc.type == "azurerm_storage_container"
	changed(rc)
	rc.change.after.container_access_type in {"blob", "container"}
	not allowed(rc.address, object.get(data.standing_access, "public_storage_allowlist", []))
	msg := sprintf("PS2 %s: container_access_type %q gives anonymous read. Use \"private\".", [rc.address, rc.change.after.container_access_type])
}

public_members := {"allUsers", "allAuthenticatedUsers"}

gcp_member_types := {
	"google_storage_bucket_iam_member",
	"google_storage_bucket_iam_binding",
	"google_bigquery_dataset_iam_member",
	"google_bigquery_dataset_iam_binding",
}

gcp_members(after) := {m | m := after.member} if after.member

gcp_members(after) := {m | some m in after.members} if not after.member

deny contains msg if {
	some rc in input.resource_changes
	rc.type in gcp_member_types
	changed(rc)
	some m in gcp_members(rc.change.after)
	m in public_members
	msg := sprintf("PS3 %s: grants %s to %s. No clinical data is public.", [rc.address, rc.change.after.role, m])
}
