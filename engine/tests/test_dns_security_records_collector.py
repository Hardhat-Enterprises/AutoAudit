"""Unit tests for the SPF and DMARC record selection in DnsSecurityRecordsDataCollector."""

from __future__ import annotations

import pytest

from collectors.exchange.dns.dns_security_records import (
    MULTIPLE_DMARC_RECORDS,
    MULTIPLE_SPF_RECORDS,
    select_dmarc_record,
    select_spf_record,
)


def test_spf_record_selected_from_mixed_txt_records():
    txt_values = [b"\xff\xfe\x00binary", b"google-site-verification=abc", b"V=SPF1 -all"]
    assert select_spf_record(txt_values) == ("V=SPF1 -all", None)


@pytest.mark.parametrize("value", ["v=spf10 -all", "v=spf1\t-all", " v=spf1 -all", "v=ſpf1 -all"])
def test_not_an_spf_record(value):
    assert select_spf_record([value.encode()]) == (None, None)


def test_two_spf_records_are_a_permerror():
    assert select_spf_record([b"v=spf1 -all", b"v=spf1 ~all"]) == (None, MULTIPLE_SPF_RECORDS)


@pytest.mark.parametrize("value", ["v = DMARC1; p=reject", "\tv=\tDMARC1; p=reject"])
def test_dmarc_version_tag_read_by_name(value):
    assert select_dmarc_record([value.encode()]) == (value, None)


@pytest.mark.parametrize(
    "value",
    ["v=dmarc1; p=reject", "v=DMARC10; p=none", "junk; v=DMARC1; p=reject", "v= DMARC1; p=reject"],
)
def test_not_a_dmarc_record(value):
    assert select_dmarc_record([value.encode()]) == (None, None)


def test_record_with_repeated_version_tag_still_counts():
    # RFC 7489 6.6.3: a first segment of v=DMARC1 makes it a DMARC record, so
    # an invalid second one still means none applies. 2.1.10 judges validity.
    txt_values = [
        b"v=DMARC1; p=reject; rua=mailto:a@example.com; ruf=mailto:b@example.com",
        b"v=DMARC1; p=none; v=dmarc1",
    ]
    assert select_dmarc_record(txt_values) == (None, MULTIPLE_DMARC_RECORDS)
