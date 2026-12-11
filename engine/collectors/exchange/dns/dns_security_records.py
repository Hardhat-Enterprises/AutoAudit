"""DNS security records collector.

CIS Microsoft 365 Foundations Benchmark Controls:
    v6.0.0: 2.1.8, 2.1.10

Control Descriptions:
    2.1.8 - Ensure that SPF records are published for all Exchange Domains
    2.1.10 - Ensure DMARC Records for all Exchange Online domains are published

Connection Method: Microsoft Graph API + DNS queries
Required Scopes: Domain.Read.All
Graph Endpoint: /domains
DNS Records: SPF (TXT), DMARC (_dmarc.{domain} TXT)

Note: This collector uses a two-step approach:
    1. Retrieve tenant domains via Microsoft Graph API
    2. Query DNS for SPF and DMARC records for each verified domain
"""

import re
from typing import Any

from collectors.base import BaseDataCollector
from collectors.graph_client import GraphClient

# Records are selected on each TXT record's raw bytes, so an unrelated record
# that isn't valid UTF-8 can't break the lookup, and case is matched in ASCII
# only (so "v=ſpf1" isn't "v=spf1"). Only the selected record is decoded.

# RFC 7208 4.5: an SPF record starts with "v=spf1" (any case) followed by an
# ASCII space or the end of the record. CIS 2.1.8's Rego uses the same rule.
SPF_RECORD = re.compile(rb"[vV]=[sS][pP][fF]1( |\Z)")

# More than one SPF record is a permerror (RFC 7208 4.5), which 2.1.8 fails.
MULTIPLE_SPF_RECORDS = "Multiple SPF records"

# RFC 7489 6.6.3: more than one DMARC record means none applies, which 2.1.10
# fails.
MULTIPLE_DMARC_RECORDS = "Multiple DMARC records"

# DMARC tag names and values are trimmed of ASCII space and tab only (RFC 7489
# WSP), as 2.1.10's Rego does, so a Unicode space such as U+00A0 isn't trimmed.
DMARC_WSP = b" \t"


def txt_record_bytes(rdata: Any) -> bytes:
    """Join a TXT record's character strings without decoding them."""
    return b"".join(s if isinstance(s, bytes) else s.encode() for s in rdata.strings)


def is_dmarc_record(value: bytes) -> bool:
    """The first segment is v=DMARC1, read by name with spaces trimmed (as 2.1.10 does).

    This only decides which records count (RFC 7489 6.6.3). Whether a record
    is valid, such as having no second version tag, is left to 2.1.10. The
    version value is case-sensitive (RFC 7489 6.4), so v=dmarc1 isn't a DMARC
    record.
    """
    name, sep, version = value.split(b";", 1)[0].partition(b"=")
    return (
        bool(sep)
        and name.strip(DMARC_WSP).lower() == b"v"
        and version.strip(DMARC_WSP) == b"DMARC1"
    )


def _select(
    txt_values: list[bytes], matches: Any, multiple_error: str
) -> tuple[str | None, str | None]:
    records = [value for value in txt_values if matches(value)]
    if len(records) > 1:
        return None, multiple_error
    return (records[0].decode() if records else None), None


def select_spf_record(txt_values: list[bytes]) -> tuple[str | None, str | None]:
    """Return (spf_record, spf_error) for a domain's raw TXT values."""
    return _select(txt_values, SPF_RECORD.match, MULTIPLE_SPF_RECORDS)


def select_dmarc_record(txt_values: list[bytes]) -> tuple[str | None, str | None]:
    """Return (dmarc_record, dmarc_error) for _dmarc's raw TXT values."""
    return _select(txt_values, is_dmarc_record, MULTIPLE_DMARC_RECORDS)


class DnsSecurityRecordsDataCollector(BaseDataCollector):
    """Collects DNS security records (SPF, DMARC) for CIS compliance evaluation.

    This collector retrieves all verified domains from the tenant via Graph API,
    then performs DNS lookups for SPF and DMARC records on each domain.
    """

    async def collect(self, client: GraphClient) -> dict[str, Any]:
        """Collect DNS security records for all tenant domains.

        Returns:
            Dict containing:
            - domains: List of domain records with SPF/DMARC data
            - total_domains: Number of verified domains checked
        """
        import dns.resolver

        # Step 1: Get domains from Graph API
        domains = await client.get_domains()

        # Step 2: Filter for verified domains
        verified_domains = [d for d in domains if d.get("isVerified", False)]

        domain_records = []
        for domain in verified_domains:
            domain_id = domain.get("id")

            record = {
                "domain": domain_id,
                "is_verified": True,
                "is_default": domain.get("isDefault", False),
                "is_initial": domain.get("isInitial", False),
                "authentication_type": domain.get("authenticationType"),
                "spf_record": None,
                "dmarc_record": None,
                "dmarc_policy": None,
                "spf_error": None,
                "dmarc_error": None,
            }

            # Query SPF record (TXT record at domain root)
            try:
                answers = dns.resolver.resolve(domain_id, "TXT")
                txt_values = [txt_record_bytes(rdata) for rdata in answers]
                record["spf_record"], record["spf_error"] = select_spf_record(txt_values)
            except dns.resolver.NXDOMAIN:
                record["spf_error"] = "Domain not found"
            except dns.resolver.NoAnswer:
                record["spf_error"] = "No TXT records"
            except dns.resolver.NoNameservers:
                record["spf_error"] = "No nameservers available"
            except dns.resolver.Timeout:
                record["spf_error"] = "DNS query timeout"
            except Exception as e:
                record["spf_error"] = str(e)

            # Query DMARC record (TXT record at _dmarc.{domain})
            dmarc_domain = f"_dmarc.{domain_id}"
            try:
                answers = dns.resolver.resolve(dmarc_domain, "TXT")
                txt_values = [txt_record_bytes(rdata) for rdata in answers]
                record["dmarc_record"], record["dmarc_error"] = select_dmarc_record(txt_values)
                if record["dmarc_record"] is not None:
                    record["dmarc_policy"] = self._parse_dmarc_policy(record["dmarc_record"])
            except dns.resolver.NXDOMAIN:
                record["dmarc_error"] = "DMARC record not found"
            except dns.resolver.NoAnswer:
                record["dmarc_error"] = "No DMARC TXT record"
            except dns.resolver.NoNameservers:
                record["dmarc_error"] = "No nameservers available"
            except dns.resolver.Timeout:
                record["dmarc_error"] = "DNS query timeout"
            except Exception as e:
                record["dmarc_error"] = str(e)

            domain_records.append(record)

        return {
            "domains": domain_records,
            "total_domains": len(domain_records),
        }

    def _parse_dmarc_policy(self, dmarc_record: str) -> dict[str, str]:
        """Parse DMARC record into key-value pairs.

        Args:
            dmarc_record: Raw DMARC TXT record value

        Returns:
            Dict with DMARC policy settings (p, sp, rua, ruf, pct, etc.)
        """
        policy = {}
        # Split by semicolons and parse key=value pairs
        parts = dmarc_record.split(";")
        for part in parts:
            part = part.strip()
            if "=" in part:
                key, value = part.split("=", 1)
                policy[key.strip()] = value.strip()
        return policy
