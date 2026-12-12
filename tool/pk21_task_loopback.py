"""Offline Flutter -> FastAPI -> worker acceptance.

From the PK21 backend checkout and its test environment, after flutter pub get:
    python -m pytest -p tests.conftest /path/to/mobile/tool/pk21_task_loopback.py
"""

import asyncio
import json
from pathlib import Path
import shutil
import socket
import subprocess
import threading
import time
import uuid

from fastapi.testclient import TestClient
import uvicorn

from admin.routers import chat
from core.agent_runtime import sandbox_tasks, task_store
from core.agent_runtime.sandbox_provider import LocalTempSandboxProvider
from core.tools import chat_artifacts
from tests.test_chat_delivery_receipts import fixture_app, grant, UID, CHAR
from tests.test_pk21_chat_tasks import _app
from tests.test_sandbox_tasks_flow import _turn, _call
from tests.test_tool_discovery import call, turn
from tests.test_tool_loop import _make_pipeline, _patch_tools_schema, _script_chat_turn


def _run_mobile(app, *, worker=False):
    mobile = Path(__file__).resolve().parents[1]
    with TestClient(app) as client:
        sid = grant(client, "mobile-fixture")["X-Presence-Session"]
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
        server = uvicorn.Server(uvicorn.Config(app, log_level="error", host="127.0.0.1", port=port))
        thread = threading.Thread(target=server.run, kwargs={"sockets": [sock]}, daemon=True)
        thread.start()
        try:
            for _ in range(100):
                if server.started:
                    break
                time.sleep(.05)
            assert server.started
            subprocess.run(
                [
                    shutil.which("flutter"), "test", "--no-pub", "--reporter=expanded",
                    f"--dart-define=PK21_TASK_FIXTURE=http://127.0.0.1:{port}",
                    f"--dart-define=PK21_TASK_SESSION={sid}",
                    f"--dart-define=PK21_TASK_WORKER={'true' if worker else 'false'}",
                    "test/chat_tasks_test.dart",
                ],
                cwd=mobile, check=True, timeout=180,
            )
        finally:
            server.should_exit = True
            thread.join(timeout=5)


def test_mobile_task_http(sandbox, monkeypatch):
    app, _, _ = fixture_app(monkeypatch)
    endpoint = "/v1/chat/tasks"
    app.router.routes.extend(route for route in chat.router.routes if route.path in {endpoint, endpoint + "/ack"})
    now = time.time()
    tid, initial = uuid.uuid4().hex, uuid.uuid4().hex
    artifact = json.loads(chat_artifacts.write_artifact("notes.md", "synthetic", user_id=UID, char_id=CHAR))["id"]

    def set_row(done):
        row = dict(
            task_id=tid, request_id="fixture-request", turn_id=initial,
            status="succeeded" if done else "running", revision=2 if done else 1, summary="整理资料",
            created_at=now - 2, updated_at=now,
        )
        if done:
            row["reply"] = dict(
                msg_id="ffffffffeeeeeeeeddddddddcccccccc",
                turn_id="aaaaaaaabbbbbbbbccccccccdddddddd",
                ts=now, artifact_ids=[artifact], content="整理好了。", delivered_at=None,
            )
        with task_store.scope_lock(UID, CHAR):
            state = task_store.load_unlocked(UID, CHAR)
            state["chat_tasks"] = {tid: row}
            task_store.save_unlocked(UID, CHAR, state)

    set_row(False)
    calls = []

    @app.middleware("http")
    async def advance(request, call_next):
        response = await call_next(request)
        if request.url.path.startswith(endpoint):
            calls.append((request.method, response.status_code))
            if len(calls) == 1:
                set_row(True)
        return response

    _run_mobile(app)
    assert calls == [("GET", 200), ("GET", 200), ("POST", 200), ("GET", 200)]
    with task_store.scope_lock(UID, CHAR):
        saved = task_store.load_unlocked(UID, CHAR)["chat_tasks"][tid]
    assert saved["reply"]["delivered_at"] and saved["revision"] == 3


def test_mobile_worker_resume(sandbox, monkeypatch):
    app, model = _app(monkeypatch)
    monkeypatch.setattr("core.tool_dispatcher.tool_loop_active", lambda uid: True)

    async def forbid_fallback(*args, **kwargs):
        raise AssertionError("Plain model fallback is forbidden here")

    monkeypatch.setattr("core.llm_client.chat", forbid_fallback)
    _patch_tools_schema(monkeypatch, ["start_sandbox_task"])
    chat_turns = _script_chat_turn(monkeypatch, [
        turn(call("start_sandbox_task", {"goal": "write a file", "request_id": "mobile-fixture-job"})),
        turn(content="好。"),
    ])
    model.tools = _make_pipeline().tools
    release = asyncio.Event()
    executions = []
    requests = []

    async def worker(messages, tools, **kwargs):
        await asyncio.wait_for(release.wait(), 45)
        if not executions:
            executions.append("result.txt")
            return _turn(_call("c1", "sandbox_write_file", path="result.txt", content="42"))
        return _turn(_call("c2", "sandbox_submit_result", summary="已写入 42。", artifacts=["result.txt"]))

    @app.middleware("http")
    async def count(request, call_next):
        if request.url.path == "/mobile/chat":
            assert request.headers.get("X-Presence-Tasks") == "1"
        response = await call_next(request)
        if request.url.path in {"/mobile/chat", "/v1/chat/tasks/ack"}:
            requests.append((request.url.path, response.status_code))
        return response

    @app.post("/fixture/release")
    async def finish():
        assert requests == [("/mobile/chat", 200)] * 2 and not executions
        release.set()
        running = [v["task"] for v in sandbox_tasks._running.values()]
        await asyncio.wait_for(asyncio.gather(*running), 10)
        return {"ok": True}

    sandbox_tasks.set_provider_override(LocalTempSandboxProvider())
    sandbox_tasks.set_chat_turn_override(worker)
    try:
        _run_mobile(app, worker=True)
        assert requests == [("/mobile/chat", 200)] * 2 + [("/v1/chat/tasks/ack", 200)]
        assert executions == ["result.txt"] and len(chat_turns) == 2
    finally:
        sandbox_tasks.set_provider_override(None)
        sandbox_tasks.set_chat_turn_override(None)
