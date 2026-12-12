# METADATA
# title: Ensure mailbox audit actions are configured
# description: |
#   Mailbox auditing should capture comprehensive audit actions for Admin,
#   Delegate, and Owner operations. The default audit actions may not cover
#   all necessary activities for security investigations and compliance.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.1.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_1_2

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

status_for(true) := "passed"
status_for(false) := "failed"

evidence_complete if {
    is_array(input.mailboxes)
    count(input.mailboxes) > 0
    every mailbox in input.mailboxes {
        mailbox_evidence_complete(mailbox)
    }
}

evidence_complete if {
    is_array(input.mailboxes)
    some mailbox in input.mailboxes
    mailbox_fails(mailbox)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Required mailbox audit action evidence is missing or invalid",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

# Required audit actions per CIS benchmark
required_admin_actions := {"ApplyRecord", "Copy", "Create", "FolderBind", "HardDelete", "Move", "MoveToDeletedItems", "SendAs", "SendOnBehalf", "SoftDelete", "Update", "UpdateCalendarDelegation", "UpdateFolderPermissions", "UpdateInboxRules"}
required_delegate_actions := {"ApplyRecord", "Create", "FolderBind", "HardDelete", "Move", "MoveToDeletedItems", "SendAs", "SendOnBehalf", "SoftDelete", "Update", "UpdateFolderPermissions", "UpdateInboxRules"}
required_owner_actions := {"ApplyRecord", "Create", "HardDelete", "MailboxLogin", "Move", "MoveToDeletedItems", "SoftDelete", "Update", "UpdateCalendarDelegation", "UpdateFolderPermissions", "UpdateInboxRules"}

mailbox_evidence_complete(mailbox) if {
    is_array(mailbox.AuditAdmin)
    is_array(mailbox.AuditDelegate)
    is_array(mailbox.AuditOwner)
}

# A present list that omits a required action establishes failure.
mailbox_fails(mailbox) if {
    is_array(mailbox.AuditAdmin)
    actions := {action | some action in mailbox.AuditAdmin}
    count(required_admin_actions - actions) > 0
}

mailbox_fails(mailbox) if {
    is_array(mailbox.AuditDelegate)
    actions := {action | some action in mailbox.AuditDelegate}
    count(required_delegate_actions - actions) > 0
}

mailbox_fails(mailbox) if {
    is_array(mailbox.AuditOwner)
    actions := {action | some action in mailbox.AuditOwner}
    count(required_owner_actions - actions) > 0
}

result := output if {
    evidence_complete
    mailboxes := input.mailboxes
    total := count(mailboxes)

    # Find non-compliant mailboxes
    non_compliant := [object.get(m, "UserPrincipalName", "Mailbox (identity unavailable)") | some m in mailboxes; mailbox_fails(m)]

    compliant_count := count([mailbox |
        some mailbox in mailboxes
        mailbox_evidence_complete(mailbox)
        not mailbox_fails(mailbox)
    ])
    compliant := count(non_compliant) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(total, non_compliant),
        "affected_resources": non_compliant,
        "details": {
            "total_mailboxes": total,
            "compliant_mailboxes": compliant_count,
            "unassessed_mailboxes": (total - compliant_count) - count(non_compliant),
            "non_compliant_mailboxes": count(non_compliant),
        },
    }
}

generate_message(total, non_compliant) := msg if {
    count(non_compliant) == 0
    msg := sprintf("All %d mailbox(es) have required audit actions configured", [total])
}

generate_message(total, non_compliant) := msg if {
    count(non_compliant) > 0
    msg := sprintf("%d of %d mailbox(es) are missing required audit actions", [count(non_compliant), total])
}
