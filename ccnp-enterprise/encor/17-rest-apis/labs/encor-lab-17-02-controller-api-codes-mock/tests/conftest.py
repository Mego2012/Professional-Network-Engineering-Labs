import sys
import threading
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import controller_mock  # noqa: E402


@pytest.fixture()
def mock_url(monkeypatch):
    monkeypatch.setenv("MOCK_CTRL_PASSWORD", "lab-test-only")
    monkeypatch.setenv("LAB_CTRL_PASSWORD", "lab-test-only")
    server = controller_mock.make_server(0)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    yield f"http://127.0.0.1:{server.server_address[1]}"
    server.shutdown()
    server.server_close()
