import sys
import threading
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import ccsd_mock  # noqa: E402

MOCK_LOGIN = "lab-test-only"


@pytest.fixture()
def start_mock(monkeypatch):
    """Factory: start_mock({"rate-limit"}) -> base URL of a fresh mock with those faults."""
    monkeypatch.setenv("MOCK_CTRL_PASSWORD", MOCK_LOGIN)
    servers = []

    def _start(faults=frozenset()):
        server = ccsd_mock.make_server(0, set(faults))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        servers.append(server)
        return f"http://127.0.0.1:{server.server_address[1]}"

    yield _start
    for server in servers:
        server.shutdown()
        server.server_close()
