#!/usr/bin/env python3
"""Unit tests for scripts/lib/notes/model.py."""
from __future__ import annotations

import http.server
import json
import sys
import threading
from types import SimpleNamespace
import unittest
from unittest import mock
import urllib.request
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SCRIPTS))
from lib.notes import commits, languages, model, versions  # noqa: E402


def model_reply(text, *, completed=True):
    """Responses API events with reasoning, text deltas and a separate terminal event."""
    events = [
        {"type": "response.created", "response": {"status": "in_progress"}},
        {"type": "response.reasoning_summary_text.delta", "delta": "not part of the notes"},
    ]
    step = max(1, len(text) // 3)
    events += [{"type": "response.output_text.delta", "delta": text[start:start + step]}
               for start in range(0, len(text), step)]
    events.append({"type": "response.output_text.done", "text": text})
    if completed:
        events.append({"type": "response.completed", "response": {"status": "completed", "error": None}})
    lines = []
    for event in events:
        lines += [f"event: {event['type']}", "data: " + json.dumps(event), ""]
    return lines


KEY = {"OPENAI_API_KEY": "test-key"}


def translations(english, chinese, korean):
    return {"english": english, "chinese": chinese, "korean": korean}


# The commits the model replies below may cite: the first closes two issues.
FIX_SHA = "a1b2c3d" + "4" * 33
COMMITS = (
    commits.Commit(FIX_SHA, "a1b2c3d", "fix(scene): keep layers in place (#20)", "Fixes #12\nCloses #3\n"),
    commits.Commit("a1b2c99" + "5" * 33, "a1b2c99", "feat(panel): count downloads", ""),
    commits.Commit("c0ffee1" + "6" * 33, "c0ffee1", "docs: record a run", ""),
)


def trilingual(commits=("a1b2c3d",), **sections):
    """A new model reply in the required shape. Omitted sections are empty; a bullet
    without its own `commits` cites `commits`."""
    notes = {"summary": sections.pop("summary", translations("", "", ""))}
    for key, _heading in languages.MODEL_SECTIONS:
        items = sections.pop(key, [])
        notes[key] = [dict(item, commits=list(commits)) if isinstance(item, dict) and "commits" not in item else item
                      for item in items]
    if sections:
        raise AssertionError(f"unknown sections {sorted(sections)}")
    return json.dumps(notes)


WAKE = translations("A crash on wake", "唤醒时不再崩溃", "잠자기에서 깨어날 때 충돌하지 않음")


class ModelReplyTests(unittest.TestCase):
    def test_a_commit_cited_twice_is_kept_once_where_it_was_first_named(self):
        notes = model.parse_notes(trilingual(commits=("A1B2C9", "a1b2c3d4", "a1b2c3d"), fixed=[WAKE]), COMMITS)
        self.assertEqual(notes["fixed"][0].commits, (COMMITS[1], COMMITS[0]))

    def test_the_request_uses_the_openai_responses_api(self):
        url, name, key = model.model_settings(KEY)
        self.assertEqual((url, name, key), ("https://api.openai.com/v1/responses", "gpt-6.3-astra", "test-key"))
        with_version = dict(KEY, RELEASE_NOTES_API_BASE="https://api.openai.com/v1/")
        self.assertEqual(model.model_settings(with_version)[0], url)
        payload = model.request_payload(name, "commit input")
        self.assertEqual(payload["model"], name)
        self.assertEqual(payload["instructions"], model.SYSTEM_PROMPT)
        self.assertEqual(payload["input"], "commit input")
        self.assertEqual(payload["max_output_tokens"], model.MAX_TOKENS)
        self.assertTrue(payload["stream"])
        self.assertFalse(payload["store"])
        self.assertNotIn(key, json.dumps(payload))
        self.assertTrue({"messages", "system", "max_tokens"}.isdisjoint(payload))

    def test_the_output_schema_matches_the_notes_reader(self):
        fmt = model.request_payload(model.MODEL, "changes")["text"]["format"]
        self.assertEqual((fmt["type"], fmt["name"], fmt["strict"]), ("json_schema", "release_notes", True))
        root = fmt["schema"]

        def check_record(record, keys):
            self.assertEqual(record["type"], "object")
            self.assertFalse(record["additionalProperties"])
            self.assertEqual(set(record["required"]), keys)
            self.assertEqual(set(record["properties"]), keys)

        sections = {name for name, _ in languages.MODEL_SECTIONS}
        check_record(root, sections | {"summary"})
        check_record(root["properties"]["summary"], set(languages.BY_CODE))
        for name in sections:
            section = root["properties"][name]
            self.assertEqual(section["type"], "array")
            check_record(section["items"], set(languages.BY_CODE) | {"commits"})
            self.assertEqual(section["items"]["properties"]["commits"]["minItems"], 1)

    def test_the_old_key_and_gateway_are_not_reused(self):
        with self.assertRaisesRegex(versions.NotesError, "OPENAI_API_KEY"):
            model.model_settings({"RELEASE_NOTES_API_KEY": "old-key"})
        with self.assertRaisesRegex(versions.NotesError, "RELEASE_NOTES_API_BASE"):
            model.model_settings(dict(KEY, RELEASE_NOTES_API_BASE="https://old.invalid"))

    def test_valid_json_is_not_published_if_the_stream_breaks(self):
        lines = model_reply(trilingual(fixed=[WAKE]), completed=False)
        for extra in ([], ["data: [DONE]"]):
            with self.subTest(extra=extra), self.assertRaisesRegex(versions.NotesError, "before response.completed"):
                model.streamed_text(lines + extra)

    def test_a_reply_cut_off_at_the_token_limit_stops_the_run(self):
        event = {"type": "response.incomplete", "response": {"incomplete_details": {"reason": "max_output_tokens"}}}
        with self.assertRaisesRegex(versions.NotesError, "output tokens"):
            model.streamed_text(model_reply("{}", completed=False) + ["data: " + json.dumps(event)])

    def test_refusals_and_api_errors_stop_the_run_without_logging_the_body(self):
        for kind in ("error", "response.failed", "response.cancelled", "response.incomplete",
                     "response.refusal.delta", "response.refusal.done"):
            lines = model_reply("{}", completed=False)
            lines.append("data: " + json.dumps({"type": kind, "message": "private detail"}))
            with self.subTest(kind=kind), self.assertRaises(versions.NotesError) as error:
                model.streamed_text(lines)
            self.assertNotIn("private detail", str(error.exception))

    def test_an_empty_response_or_invalid_stream_cannot_be_published(self):
        for lines in (model_reply(""), ["data: broken"], ["data: []"], ["data: {}"],
                      ['data: {"type":"response.output_text.delta","delta":1}'],
                      ['data: {"type":"response.incomplete","response":"invalid"}'],
                      ['data: {"type":"response.incomplete","response":{"incomplete_details":true}}'],
                      ['data: {"type":"response.completed","response":{"status":"failed"}}']):
            with self.subTest(lines=lines), self.assertRaises(versions.NotesError):
                model.streamed_text(lines)


class Gateway(http.server.BaseHTTPRequestHandler):
    """A local stand-in for the gateway: answers each POST with `reply`, keeps the requests."""

    reply = (200, "text/event-stream", b"")
    requests = []

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("content-length", 0)))
        Gateway.requests.append((self.path, {name.lower(): value for name, value in self.headers.items()}, json.loads(body)))
        status, kind, payload = Gateway.reply
        self.send_response(status)
        self.send_header("content-type", kind)
        self.send_header("content-length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def log_message(self, *args):
        pass


class GatewayTransportTests(unittest.TestCase):
    """The real request over HTTP, which the fake transports above never make."""

    def setUp(self):
        Gateway.reply, Gateway.requests = (200, "text/event-stream", b""), []
        # Straight to the local server whatever proxy this machine is set up with.
        urllib.request.install_opener(urllib.request.build_opener(urllib.request.ProxyHandler({})))
        self.addCleanup(urllib.request.install_opener, None)
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Gateway)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        self.url, _, self.key = model.model_settings(
            dict(KEY, RELEASE_NOTES_API_BASE=f"http://127.0.0.1:{server.server_address[1]}"))

    def ask(self):
        return model.streamed_text(model.stream(self.url, self.key, model.request_payload(model.MODEL, "changes")))

    def test_the_reply_streams_back_with_the_headers_the_gateway_needs(self):
        reply = json.dumps({"summary": "", "fixed": ["A crash on wake"]})
        Gateway.reply = (200, "text/event-stream", ("\n".join(model_reply(reply)) + "\n").encode())
        self.assertEqual(self.ask(), reply)
        path, headers, payload = Gateway.requests[0]
        self.assertEqual(path, "/v1/responses")
        self.assertEqual(payload["stream"], True)
        self.assertEqual(headers["authorization"], "Bearer test-key")
        self.assertEqual(headers["user-agent"], model.USER_AGENT)
        self.assertEqual(headers["accept"], "text/event-stream")
        self.assertNotIn("anthropic-version", headers)
        self.assertNotIn("x-api-key", headers)

    def test_unauthorized_responses_do_not_echo_credentials(self):
        Gateway.reply = (401, "application/json", b'{"error":{"message":"Incorrect API key: test-key"}}')
        with self.assertRaisesRegex(versions.NotesError, "HTTP 401.*OPENAI_API_KEY") as error:
            self.ask()
        self.assertNotIn("test-key", str(error.exception))

    def test_a_reply_past_the_deadline_stops_the_run(self):
        Gateway.reply = (200, "text/event-stream", ("\n".join(model_reply("{}")) + "\n").encode())
        deadline = model.DEADLINE
        model.DEADLINE = -1
        self.addCleanup(setattr, model, "DEADLINE", deadline)
        with self.assertRaisesRegex(versions.NotesError, "had not finished"):
            self.ask()

    def test_the_deadline_is_checked_between_the_lines_of_the_reply(self):
        # While the reply is read, before anything decodes its events: a line read in time is
        # passed on, and the next one, read after the deadline, stops the run.
        Gateway.reply = (200, "text/event-stream", ("\n".join(model_reply("{}")) + "\n").encode())
        now = [0.0]
        lines = model.stream(self.url, self.key, model.request_payload(model.MODEL, "changes"))
        self.addCleanup(lines.close)
        with mock.patch.object(model, "time", SimpleNamespace(monotonic=lambda: now[0])):
            next(lines)
            now[0] = model.DEADLINE + 1
            with self.assertRaisesRegex(versions.NotesError, "had not finished"):
                next(lines)


class PromptBudgetTests(unittest.TestCase):
    """How much of the commit bodies one prompt carries."""

    def prompt(self, *bodies):
        """The prompt for one user-visible commit per body, in the order given."""
        entries = [(f"{index:07x}", "fix(scene): something", body, False) for index, body in enumerate(bodies)]
        return model.model_prompt("0.2.1", "v0.2.0", entries)

    def test_the_body_that_crosses_the_budget_is_read_whole_and_the_next_is_left_out(self):
        size = model.BODY_LIMIT - 1
        started = -(-model.BODIES_BUDGET // size)
        bodies = [f"{index:03d}".ljust(size, "x") for index in range(started + 1)]
        prompt = self.prompt(*bodies)
        self.assertEqual([body[:3] for body in bodies if f"    {body}\n" in prompt], [body[:3] for body in bodies[:started]])
        self.assertGreater(started * size, model.BODIES_BUDGET, "The last body read runs past the budget")

    def test_a_long_body_is_cut_before_it_is_charged(self):
        cost = model.BODY_LIMIT + 1  # The cut body and its ellipsis.
        exactly, rest = divmod(model.BODIES_BUDGET, cost)
        long = [f"{index:03d}".ljust(model.BODY_LIMIT * 2, "x") for index in range(exactly + 1)]
        prompt = self.prompt("r" * rest, *long)
        self.assertEqual([body[:3] for body in long if f"    {body[:model.BODY_LIMIT]}…\n" in prompt],
                         [body[:3] for body in long[:exactly]], "Each body costs its cut length, so the budget ends exactly there")

    def test_a_budget_reads_bodies_until_it_is_spent(self):
        budget = model.BodyBudget(4)
        self.assertEqual(budget.lines("first\nbody", "  "), ["  first", "  body"],
                         "A body that starts inside the budget is read whole")
        self.assertEqual(budget.lines("second", "  "), [])

    def test_a_squash_merge_and_the_commits_after_it_share_one_budget(self):
        size = model.BODY_LIMIT - 1
        started = -(-model.BODIES_BUDGET // size)
        merged = [f"{index:03d}".ljust(size, "y") for index in range(started + 1)]
        prompt = self.prompt("\n\n".join(f"* fix(scene): part {body[:3]}\n\n{body}" for body in merged), "after the merge")
        self.assertEqual([body[:3] for body in merged if f"      {body}\n" in prompt], [body[:3] for body in merged[:started]])
        self.assertIn(f"    * fix(scene): part {merged[-1][:3]}\n", prompt, "A commit past the budget still brings its subject")
        self.assertNotIn("after the merge", prompt)


if __name__ == "__main__":
    unittest.main()
