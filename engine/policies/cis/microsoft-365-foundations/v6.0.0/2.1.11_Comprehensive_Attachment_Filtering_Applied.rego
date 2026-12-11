# METADATA
# title: Ensure comprehensive attachment filtering is applied
# description: |
#   The Common Attachment Types Filter lets a user block known and custom malicious file types
#   from being attached to emails. The policy provided by Microsoft covers 53 extensions
#   and an additional custom list of extensions can be defined. CIS passes a policy that
#   covers at least 90% of the 184 listed extensions, allowing for documented exceptions.
#
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.11
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_11

import rego.v1

default result := {
    "compliant": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

attach_exts := [
    "7z","a3x","ace","ade","adp","ani","app","appinstaller","applescript","application",
    "appref-ms","appx","appxbundle","arj","asd","asx","bas","bat","bgi","bz2","cab",
    "chm","cmd","com","cpl","crt","cs","csh","daa","dbf","dcr","deb","desktopthemepackfile",
    "dex","diagcab","dif","dir","dll","dmg","doc","docm","dot","dotm","elf","eml","exe",
    "fxp","gadget","gz","hlp","hta","htc","htm","html","hwpx","ics","img","inf","ins","iqy",
    "iso","isp","jar","jnlp","js","jse","kext","ksh","lha","lib","library-ms","lnk","lzh",
    "macho","mam","mda","mdb","mde","mdt","mdw","mdz","mht","mhtml","mof","msc","msi","msix",
    "msp","msrcincident","mst","ocx","odt","ops","oxps","pcd","pif","plg","pot","potm","ppa",
    "ppam","ppkg","pps","ppsm","ppt","pptm","prf","prg","ps1","ps11","ps11xml","ps1xml","ps2",
    "ps2xml","psc1","psc2","pub","py","pyc","pyo","pyw","pyz","pyzw","rar","reg","rev","rtf",
    "scf","scpt","scr","sct","searchConnector-ms","service","settingcontent-ms","sh","shb",
    "shs","shtm","shtml","sldm","slk","so","spl","stm","svg","swf","sys","tar","theme","themepack",
    "timer","uif","url","uue","vb","vbe","vbs","vhd","vhdx","vxd","wbk","website","wim","wiz",
    "ws","wsc","wsf","wsh","xla","xlam","xlc","xll","xlm","xls","xlsb","xlsm","xlt","xltm","xlw",
    "xnk","xps","xsl","xz","z"
]

# At least 90% adoption of the extension list is required by CIS to pass
passing_value := 0.9

max_missing := floor(count(attach_exts) * (1 - passing_value))

policy := object.get(input, "default_policy", null)

enable_file_filter := object.get(policy, "EnableFileFilter", null)

file_types := object.get(policy, "FileTypes", null)

# Enough evidence to decide passed, failed, or needs review
evidence_complete if {
    is_object(policy)
    is_boolean(enable_file_filter)
    is_array(file_types)
}

evidence_problem := "No default malware filter policy (default_policy) was returned" if {
	not is_object(policy)
} else := "default_policy.EnableFileFilter is not true or false" if {
	not is_boolean(enable_file_filter)
} else := "default_policy.FileTypes is not a list"

# Exchange and the CIS script compare extensions case-insensitively
configured := {lower(t) | some t in file_types; is_string(t)}

missing := [ext | some ext in attach_exts; not lower(ext) in configured]

details := {
	"EnableFileFilter": enable_file_filter,
	"known_extensions_count": count(attach_exts),
	"missing_count": count(missing),
	"missing_extensions": missing,
	"max_missing_allowed": max_missing,
	"passing_threshold": passing_value,
}

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": evidence_problem,
	"affected_resources": [],
	"details": {},
} if {
	not evidence_complete
}

# 2. fail - common attachment types filter is off
result := {
	"status": "failed",
	"reason": null,
	"message": "The common attachment types filter (EnableFileFilter) is not enabled.",
	"affected_resources": ["MalwareFilterPolicy"],
	"details": details,
} if {
	evidence_complete
	enable_file_filter == false
}

# 3. fail - filter is on but covers too few of the recommended extensions
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"Attachment filtering misses %d of %d recommended extensions (at most %d may be missing).",
		[count(missing), count(attach_exts), max_missing],
	),
	"affected_resources": ["MalwareFilterPolicy"],
	"details": details,
} if {
	evidence_complete
	enable_file_filter == true
	count(missing) > max_missing
}

# 4. pass - filter on and nothing missing
result := {
	"status": "passed",
	"reason": null,
	"message": "Comprehensive attachment filtering is applied and covers all recommended extensions.",
	"affected_resources": [],
	"details": details,
} if {
	evidence_complete
	enable_file_filter == true
	count(missing) == 0
}

# 5. needs_review - filter is on, between 90-99% adoption: a person confirms any exceptions are documented
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf("%d of %d recommended extensions are not blocked; confirm these are documented exceptions.", [count(missing), count(attach_exts)]),
	"affected_resources": ["MalwareFilterPolicy"],
	"details": details,
} if {
	evidence_complete
	enable_file_filter == true
	count(missing) > 0
	count(missing) <= max_missing
}
