import sys
import unittest
from unittest.mock import patch
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from models import PRESETS, model_for, server_url, request


class ModelsTest(unittest.TestCase):
    def test_core_image_blocks_network_before_resolving_provider(self):
        with patch('models.ai_enabled', return_value=False), patch('models.urllib.request.urlopen') as network:
            with self.assertRaisesRegex(ValueError, 'AI is excluded'):
                request('/api/tags')
            network.assert_not_called()

    def test_api_url_keeps_version_path(self):
        with patch.dict('os.environ', {'AI_PROVIDER': 'api', 'AI_BASE_URL': 'https://gateway.example/v1/'}):
            self.assertEqual(server_url(), 'https://gateway.example/v1')

    def test_unconfigured_endpoint_fails_before_network_access(self):
        with patch.dict("os.environ", {"AI_PROVIDER": "ollama", "OLLAMA_URL": ""}):
            with self.assertRaisesRegex(ValueError, "No model server configured"):
                server_url()

    def test_external_endpoint_uses_configured_base_url(self):
        with patch.dict("os.environ", {"AI_PROVIDER": "ollama", "OLLAMA_URL": "http://coding-model:11434/"}):
            self.assertEqual(server_url(), "http://coding-model:11434")

    def test_invalid_endpoint_is_rejected(self):
        with patch.dict("os.environ", {"AI_PROVIDER": "ollama", "OLLAMA_URL": "file:///tmp/model"}):
            with self.assertRaisesRegex(ValueError, "http:// or https://"):
                server_url()

    def test_all_ram_presets_and_manual_override(self):
        self.assertEqual(set(PRESETS), {"8", "16", "32", "64"})
        self.assertEqual(model_for("8"), "qwen2.5-coder:1.5b")
        self.assertEqual(model_for("16"), "qwen2.5-coder:7b")
        self.assertEqual(model_for("64"), "qwen3-coder-next:q4_K_M")
        self.assertEqual(model_for("32", "qwen2.5-coder:14b"), "qwen2.5-coder:14b")

    def test_cloud_and_malformed_models_are_rejected(self):
        for model in ("qwen3-coder:480b-cloud", "bad tag", "x;id", "--help"):
            with self.subTest(model=model), self.assertRaises(ValueError):
                model_for("16", model)
