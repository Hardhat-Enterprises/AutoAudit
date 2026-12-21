"""Unit tests for DkimSigningConfigDataCollector."""

from __future__ import annotations

import asyncio
from unittest.mock import AsyncMock

from collectors.exchange.authentication.dkim_signing_config import (
    DkimSigningConfigDataCollector,
)


def test_status_is_passed_through():
    # CIS 2.1.9 fails an enabled config whose Status isn't "Valid".
    client = AsyncMock()
    client.run_cmdlet.return_value = {"Domain": "contoso.com", "Enabled": True, "Status": "CnameMissing"}

    result = asyncio.run(DkimSigningConfigDataCollector().collect(client))

    assert result["dkim_configs"] == [{"Domain": "contoso.com", "Enabled": True, "Status": "CnameMissing"}]


def test_non_object_rows_are_kept_but_skipped_in_summaries():
    configs = [None, {"Domain": "contoso.com", "Enabled": True, "Status": "Valid"}]
    client = AsyncMock()
    client.run_cmdlet.return_value = configs

    result = asyncio.run(DkimSigningConfigDataCollector().collect(client))

    assert result["dkim_configs"] == configs
    assert result["domains_with_dkim_enabled"] == ["contoso.com"]
    assert result["domains_with_dkim_disabled"] == []
    assert result["total_domains"] == 1
