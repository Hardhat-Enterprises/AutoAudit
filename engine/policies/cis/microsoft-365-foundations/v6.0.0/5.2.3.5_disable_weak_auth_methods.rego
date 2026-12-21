# METADATA
# title: Ensure weak authentication methods are disabled
# description: Disable SMS and voice authentication methods.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/authenticationmethodspolicy
#   description: Authentication methods policy
# custom:
#   control_id: CIS-5.2.3.5
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_3_5

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

status_for(true) := "passed"
status_for(false) := "failed"

evidence_complete if {
  is_boolean(sms)
  is_boolean(voice)
}

# Either enabled method is sufficient to fail.
evidence_complete if sms == true

evidence_complete if voice == true

sms := object.get(input, "sms_enabled", null)
voice := object.get(input, "voice_enabled", null)

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine SMS/Voice authentication method status",
  "details": {"evidence_available": false},
} if {
  not evidence_complete
}

default compliant := false

compliant if {
  sms == false
  voice == false
}

msg := "Weak authentication methods (SMS, Voice) are disabled" if compliant
msg := sprintf("Weak authentication methods enabled (sms=%v, voice=%v)", [sms, voice]) if not compliant

result := output if {
  evidence_complete

  output := {
    "status": status_for(compliant),
    "reason": null,
    "message": msg,
    "details": {
      "sms_enabled": sms,
      "voice_enabled": voice,
    },
  }
}
