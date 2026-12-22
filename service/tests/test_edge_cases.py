"""Tests for error paths, fallbacks and startup/shutdown behaviour."""
from __future__ import annotations

import logging
import sys
import types
from unittest.mock import AsyncMock

import httpx
import pytest
import respx
from fastapi.testclient import TestClient

from app import main
from app.config import Settings
from app.logging_config import configure_logging
from app.providers.acrcloud_provider import AcrCloudProvider
from app.providers.audd_provider import AUDD_ENDPOINT, AudDProvider
from app.providers.base import RecognitionProvider
from app.providers.dejavu_provider import DejavuProvider
from app.providers.ollama_provider import OllamaProvider
from app.providers.selfhosted_peer_provider import SelfHostedPeerProvider

OLLAMA = "http://ollama.test"


# --- Logging and app lifecycle --------------------------------------------
def test_configure_logging_adds_handler_when_none(monkeypatch):
    root = logging.getLogger()
    original_level = root.level
    monkeypatch.setattr(root, "handlers", [])
    try:
        configure_logging("WARNING")
        assert root.level == logging.WARNING
        assert len(root.handlers) == 1
        assert root.handlers[0].stream is sys.stdout
    finally:
        root.setLevel(original_level)


def test_shutdown_closes_orchestrator(monkeypatch):
    orchestrator = AsyncMock()
    monkeypatch.setattr(main, "_orchestrator", orchestrator)
    with TestClient(main.app):
        pass
    orchestrator.aclose.assert_awaited_once()


def test_get_orchestrator_builds_once(monkeypatch):
    monkeypatch.setattr(main, "_orchestrator", None)
    settings = Settings(provider_chain="")
    first = main.get_orchestrator(settings)
    assert main.get_orchestrator(settings) is first


# --- Base provider ---------------------------------------------------------
async def test_base_provider_defaults():
    class Delegating(RecognitionProvider):
        async def recognize(self, audio_bytes, sample_rate_hz):
            return await super().recognize(audio_bytes, sample_rate_hz)

    provider = Delegating()
    assert await provider.is_available() is True
    assert await provider.aclose() is None
    with pytest.raises(NotImplementedError):
        await provider.recognize(b"audio", 16000)


# --- Cloud providers -------------------------------------------------------
async def test_acrcloud_from_settings_unconfigured_is_no_match():
    provider = AcrCloudProvider.from_settings(Settings(acrcloud_enabled=False))
    result = await provider.recognize(b"audio", 16000)
    assert result.matched is False


@respx.mock
async def test_audd_includes_apple_music_link():
    url = "https://music.apple.test/song"
    respx.post(AUDD_ENDPOINT).mock(
        return_value=httpx.Response(
            200,
            json={"status": "success", "result": {"title": "Song", "apple_music": {"url": url}}},
        )
    )
    result = await AudDProvider(api_token="tok").recognize(b"audio", 16000)
    assert result.external_ids == {"apple_music": url}


# --- Dejavu (with a stand-in for the optional package) ---------------------
@pytest.fixture
def fake_dejavu(monkeypatch):
    class FakeDejavu:
        match = None

        def __init__(self, config):
            self.config = config

        def recognize_bytes(self, stream):
            return FakeDejavu.match

    module = types.ModuleType("dejavu")
    module.Dejavu = FakeDejavu
    monkeypatch.setitem(sys.modules, "dejavu", module)
    return FakeDejavu


@pytest.mark.parametrize(
    "match, matched, confidence",
    [
        (None, False, 0.0),
        ({"song_name": "Quiet", "confidence": 0.2}, False, 0.2),
        ({"song_name": "Loud", "confidence": 0.9}, True, 0.9),
    ],
)
async def test_dejavu_match_handling(fake_dejavu, match, matched, confidence):
    fake_dejavu.match = match
    provider = DejavuProvider(db_config={}, min_confidence=0.55)
    assert await provider.is_available() is True
    result = await provider.recognize(b"audio", 16000)
    assert result.matched is matched
    assert (result.confidence or 0.0) == confidence


# --- Ollama ----------------------------------------------------------------
@respx.mock
async def test_ollama_unreachable_is_unavailable():
    respx.get(f"{OLLAMA}/api/tags").mock(side_effect=httpx.ConnectError("refused"))
    assert await OllamaProvider(base_url=OLLAMA, model="m").is_available() is False


@pytest.mark.parametrize("response", ["not json", '{"title": "Song", "confidence": 0}'])
@respx.mock
async def test_ollama_unusable_guess_is_no_match(response):
    respx.post(f"{OLLAMA}/api/generate").mock(
        return_value=httpx.Response(200, json={"response": response})
    )
    provider = OllamaProvider(base_url=OLLAMA, model="m")
    provider.config["extra_context"] = {"transcript": "la la la"}
    result = await provider.recognize(b"audio", 16000)
    assert result.matched is False


# --- Self-hosted peer ------------------------------------------------------
async def test_peer_from_settings_uses_first_url():
    settings = Settings(peer_service_urls="http://a.test/,http://b.test")
    assert SelfHostedPeerProvider.from_settings(settings).peer_url == "http://a.test"


async def test_peer_without_url_is_no_match():
    provider = SelfHostedPeerProvider.from_settings(Settings(peer_service_urls=""))
    result = await provider.recognize(b"audio", 16000)
    assert result.matched is False
