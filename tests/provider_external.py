"""Use local mock servers; never contact or charge an external model provider."""

import contextlib
import json
import os
import subprocess
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

AI_ENABLED = Path('/opt/workbench/ai-enabled').read_text().strip() == 'true'


@unittest.skipUnless(AI_ENABLED, 'AI is deliberately excluded from the core image')
class ExternalProviderTest(unittest.TestCase):
    @contextlib.contextmanager
    def endpoint(self, provider):
        received = []

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_GET(self):
                self.send_response(200)
                self.send_header('Content-Type', 'application/json')
                self.end_headers()
                if self.path.endswith('/models'):
                    body = {'data': [{'id': 'mock-model'}]}
                elif self.path.endswith('/tags'):
                    body = {'models': [{'name': 'mock-model'}]}
                else:
                    body = {'version': 'mock'}
                self.wfile.write(json.dumps(body).encode())

            def do_POST(self):
                body = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
                received.append((self.path, self.headers.get('Authorization'), body))
                self.send_response(200)
                self.send_header('Content-Type', 'text/event-stream' if provider == 'api' else 'application/x-ndjson')
                self.end_headers()
                if provider == 'api':
                    packets = [
                        {'id': 'mock', 'object': 'chat.completion.chunk', 'choices': [{'index': 0, 'delta': {'role': 'assistant', 'content': 'READY'}, 'finish_reason': None}]},
                        {'id': 'mock', 'object': 'chat.completion.chunk', 'choices': [{'index': 0, 'delta': {}, 'finish_reason': 'stop'}]},
                    ]
                    self.wfile.write(''.join('data: ' + json.dumps(packet) + '\n\n' for packet in packets).encode() + b'data: [DONE]\n\n')
                else:
                    self.wfile.write(json.dumps({'model': 'mock-model', 'message': {'role': 'assistant', 'content': 'READY'}, 'done': True}).encode() + b'\n')

        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        environment = dict(os.environ, AI_PROVIDER=provider, AI_MODEL='mock-model', AI_API_KEY='mock-key', AI_API_KEY_FILE='')
        base = f'http://127.0.0.1:{server.server_port}'
        environment['AI_BASE_URL' if provider == 'api' else 'OLLAMA_URL'] = base + ('/v1' if provider == 'api' else '')
        try:
            yield environment, received
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=5)

    def test_cli_ollama_and_remote_api_streaming(self):
        for provider in ('ollama', 'api'):
            with self.subTest(provider=provider), self.endpoint(provider) as (environment, received):
                result = subprocess.run(['workbench', 'model', 'test'], env=environment, text=True, capture_output=True, timeout=20)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn('READY', result.stdout)
                path, authorization, body = received[0]
                self.assertEqual(body['model'], 'mock-model')
                if provider == 'api':
                    self.assertEqual(path, '/v1/chat/completions')
                    self.assertEqual(authorization, 'Bearer mock-key')
                    self.assertNotIn('options', body)
                else:
                    self.assertEqual(path, '/api/chat')
                    self.assertIsNone(authorization)
                    self.assertEqual(body['options']['num_gpu'], 0)

    def test_neovim_chat_uses_configured_provider(self):
        script = '''
local finished = false
local status
vim.api.nvim_create_autocmd('User', {
  pattern = 'CodeCompanionRequestFinished',
  callback = function(event) finished = true; status = event.data.status end,
})
local ok, err = pcall(function()
  local chat = require('codecompanion').chat({ user_prompt = 'Reply READY.', hidden = true })
  assert(vim.wait(20000, function() return finished end, 100), 'Provider request timed out')
  assert(status == 'success', 'Provider request failed: ' .. tostring(status))
  assert(vim.wait(5000, function()
    for _, message in ipairs(chat.messages) do
      if message.role == 'llm' and message.content == 'READY' then return true end
    end
    return false
  end, 100), 'Assistant response not added to chat')
end)
if not ok then vim.api.nvim_err_writeln(tostring(err)); vim.cmd('cquit 1') end
vim.cmd('qa!')
'''
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'provider.lua'
            path.write_text(script)
            for provider in ('ollama', 'api'):
                with self.subTest(provider=provider), self.endpoint(provider) as (environment, received):
                    result = subprocess.run(['nvim', '--headless', '+luafile ' + str(path)], env=environment, text=True, capture_output=True, timeout=35)
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                    self.assertTrue(received)
