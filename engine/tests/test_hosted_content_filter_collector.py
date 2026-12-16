"""Unit tests for HostedContentFilterDataCollector."""

from __future__ import annotations

import asyncio
from unittest.mock import AsyncMock

from collectors.exchange.protection.hosted_content_filter import (
    HostedContentFilterDataCollector,
)


def test_non_object_rows_are_kept_but_skipped_in_summaries():
    # CIS 2.1.14 judges the raw list, so a malformed row must reach it.
    default = {"Name": "Default", "IsDefault": True, "AllowedSenderDomains": ["example.net"]}
    policies = [None, "x", default]
    client = AsyncMock()
    client.run_cmdlet.return_value = policies

    result = asyncio.run(HostedContentFilterDataCollector().collect(client))

    assert result["content_filter_policies"] == policies
    assert result["default_policy"] == default
    assert result["allowed_sender_domains"] == ["example.net"]
    assert result["total_policies"] == 1
