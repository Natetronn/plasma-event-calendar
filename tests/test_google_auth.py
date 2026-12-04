# Tests for package/contents/scripts/google_auth.py. Run from the repo root:
#   python3 -m unittest discover -s tests
# Google and the keyring are replaced by fakes; nothing here touches the network or the real
# keyring. The login tests do run the real loopback listener on 127.0.0.1.
import json
import os
import stat
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.parse
import urllib.request
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'package', 'contents', 'scripts'))
import google_auth # noqa: E402

ALL_SCOPES = ' '.join(google_auth.SCOPES)


class FakeKeyring:
	"""Stands in for run_secret_tool: one item, stored the way secret-tool would."""
	def __init__(self, value=None):
		self.value = json.dumps(value) if value is not None else None
		self.calls = []

	def __call__(self, args, stdin_text=None):
		self.calls.append((args, stdin_text))
		if args[0] == 'lookup':
			if self.value is None:
				return subprocess.CompletedProcess(args, 1, '', '')
			return subprocess.CompletedProcess(args, 0, self.value, '')
		if args[0] == 'store':
			self.value = stdin_text
			return subprocess.CompletedProcess(args, 0, '', '')
		raise AssertionError('unexpected secret-tool call: {}'.format(args))

	@property
	def data(self):
		return json.loads(self.value) if self.value is not None else None


class FakeGoogle:
	"""Stands in for post_form: answers the token and revoke endpoints."""
	def __init__(self, token_response=(200, None), network_error=False):
		self.token_response = token_response
		self.network_error = network_error
		self.requests = []
		self.revoked = []

	def __call__(self, url, fields):
		self.requests.append((url, dict(fields)))
		if self.network_error:
			raise google_auth.NetworkError('no route to host')
		if url == google_auth.REVOKE_URL:
			self.revoked.append(fields['token'])
			return 200, {}
		if url == google_auth.TOKEN_URL:
			status, body = self.token_response
			if body is None:
				body = {
					'access_token': 'access-1',
					'expires_in': 3599,
					'token_type': 'Bearer',
					'refresh_token': 'refresh-1',
					'scope': ALL_SCOPES,
				}
			return status, body
		raise AssertionError('unexpected URL: ' + url)


def browser_that_answers(query_for_state):
	"""A fake browser: follows the consent URL straight to the redirect, like Google would."""
	seen = {}

	def open_browser(url):
		params = urllib.parse.parse_qs(urllib.parse.urlparse(url).query)
		seen['params'] = params
		redirect = params['redirect_uri'][0]

		def visit():
			# A stray request first (wrong state): must be ignored, not end the login.
			try:
				urllib.request.urlopen(redirect + '/?code=evil&state=wrong', timeout=5)
			except urllib.error.HTTPError as e:
				seen['stray_status'] = e.code
				e.close()
			query = urllib.parse.urlencode(query_for_state(params['state'][0]))
			with urllib.request.urlopen(redirect + '/?' + query, timeout=5) as response:
				seen['status'] = response.status

		threading.Thread(target=visit, daemon=True).start()
	return open_browser, seen


class MissingScopesTest(unittest.TestCase):
	def test_all_granted(self):
		self.assertEqual(google_auth.missing_scopes(ALL_SCOPES), [])

	def test_unticked_tasks(self):
		granted = google_auth.SCOPE_CALENDAR_EVENTS + ' ' + google_auth.SCOPE_CALENDAR_LIST
		self.assertEqual(google_auth.missing_scopes(granted), ['tasks'])

	def test_full_calendar_scope_covers_both_calendar_scopes(self):
		granted = google_auth.SCOPE_CALENDAR_FULL + ' ' + google_auth.SCOPE_TASKS
		self.assertEqual(google_auth.missing_scopes(granted), [])

	def test_nothing_granted(self):
		self.assertEqual(google_auth.missing_scopes(''), ['calendar_events', 'calendar_list', 'tasks'])


class KeyringTest(unittest.TestCase):
	def test_secret_tool_missing(self):
		with mock.patch('shutil.which', return_value=None):
			with self.assertRaises(google_auth.KeyringError) as ctx:
				google_auth.keyring_read()
		self.assertEqual(ctx.exception.code, 'secret_tool_missing')

	def test_nothing_saved(self):
		with mock.patch('shutil.which', return_value='/usr/bin/secret-tool'), \
				mock.patch('subprocess.run', return_value=subprocess.CompletedProcess([], 1, '', '')):
			self.assertIsNone(google_auth.keyring_read())

	def test_keyring_error(self):
		failed = subprocess.CompletedProcess([], 1, '', 'Cannot autolaunch D-Bus without X11\n')
		with mock.patch('shutil.which', return_value='/usr/bin/secret-tool'), \
				mock.patch('subprocess.run', return_value=failed):
			with self.assertRaises(google_auth.KeyringError) as ctx:
				google_auth.keyring_read()
		self.assertEqual(ctx.exception.code, 'keyring')
		self.assertIn('D-Bus', ctx.exception.detail)

	def test_secret_goes_on_stdin_not_the_command_line(self):
		ok = subprocess.CompletedProcess([], 0, '', '')
		with mock.patch('shutil.which', return_value='/usr/bin/secret-tool'), \
				mock.patch('subprocess.run', return_value=ok) as run:
			google_auth.keyring_write({'refresh_token': 'very-secret'})
		argv = run.call_args.args[0]
		self.assertEqual(argv[:2], ['/usr/bin/secret-tool', 'store'])
		self.assertFalse(any('very-secret' in arg for arg in argv))
		self.assertIn('very-secret', run.call_args.kwargs['input'])


class AccessTokenTest(unittest.TestCase):
	SAVED = {'client_id': 'id-1', 'client_secret': 'secret-1', 'refresh_token': 'refresh-1'}

	def run_access_token(self, keyring, google):
		with mock.patch.object(google_auth, 'run_secret_tool', keyring), \
				mock.patch.object(google_auth, 'post_form', google):
			return google_auth.access_token()

	def test_not_signed_in(self):
		result = self.run_access_token(FakeKeyring(), FakeGoogle())
		self.assertEqual(result, {'error': 'not_signed_in'})

	def test_returns_only_the_access_token(self):
		google = FakeGoogle()
		result = self.run_access_token(FakeKeyring(self.SAVED), google)
		self.assertEqual(result, {'access_token': 'access-1', 'expires_in': 3599, 'token_type': 'Bearer'})
		url, fields = google.requests[0]
		self.assertEqual(fields['grant_type'], 'refresh_token')
		self.assertEqual(fields['refresh_token'], 'refresh-1')
		self.assertEqual(fields['client_secret'], 'secret-1')

	def test_invalid_grant(self):
		google = FakeGoogle(token_response=(400, {'error': 'invalid_grant', 'error_description': 'Token has been expired or revoked.'}))
		result = self.run_access_token(FakeKeyring(self.SAVED), google)
		self.assertEqual(result, {'error': 'invalid_grant'})

	def test_network_error(self):
		result = self.run_access_token(FakeKeyring(self.SAVED), FakeGoogle(network_error=True))
		self.assertEqual(result['error'], 'network')

	def test_keyring_problem(self):
		def broken(args, stdin_text=None):
			raise google_auth.KeyringError('secret_tool_missing')
		result = self.run_access_token(broken, FakeGoogle())
		self.assertEqual(result['error'], 'secret_tool_missing')


class LogoutTest(unittest.TestCase):
	def test_revokes_and_keeps_the_client(self):
		keyring = FakeKeyring({'client_id': 'id-1', 'client_secret': 'secret-1', 'refresh_token': 'refresh-1'})
		google = FakeGoogle()
		with mock.patch.object(google_auth, 'run_secret_tool', keyring), \
				mock.patch.object(google_auth, 'post_form', google):
			result = google_auth.logout()
		self.assertEqual(result, {'ok': True, 'revoked': True})
		self.assertEqual(google.revoked, ['refresh-1'])
		self.assertEqual(keyring.data, {'client_id': 'id-1', 'client_secret': 'secret-1'})

	def test_already_logged_out(self):
		google = FakeGoogle()
		with mock.patch.object(google_auth, 'run_secret_tool', FakeKeyring()), \
				mock.patch.object(google_auth, 'post_form', google):
			self.assertEqual(google_auth.logout(), {'ok': True, 'revoked': False})
		self.assertEqual(google.requests, [])


class LoginTest(unittest.TestCase):
	def setUp(self):
		# Use a random port, so the tests never collide with a real login on the preferred one.
		patcher = mock.patch.object(google_auth, 'PREFERRED_PORT', 0)
		patcher.start()
		self.addCleanup(patcher.stop)

	def run_login(self, keyring, google, browser, client_secret='secret-1'):
		with mock.patch.object(google_auth, 'run_secret_tool', keyring), \
				mock.patch.object(google_auth, 'post_form', google):
			return google_auth.login('id-1', client_secret, timeout=10, open_browser=browser)

	def test_success_saves_the_login_in_the_keyring(self):
		keyring, google = FakeKeyring(), FakeGoogle()
		browser, seen = browser_that_answers(lambda state: {'code': 'code-1', 'state': state})
		self.assertEqual(self.run_login(keyring, google, browser), 'OK')

		self.assertEqual(seen['stray_status'], 400)
		self.assertEqual(seen['status'], 200)
		params = seen['params']
		self.assertEqual(params['scope'][0].split(), list(google_auth.SCOPES))
		self.assertEqual(params['code_challenge_method'][0], 'S256')
		self.assertEqual(params['access_type'][0], 'offline')

		url, fields = google.requests[0]
		self.assertEqual(url, google_auth.TOKEN_URL)
		self.assertEqual(fields['code'], 'code-1')
		self.assertEqual(fields['redirect_uri'], params['redirect_uri'][0])
		self.assertTrue(43 <= len(fields['code_verifier']) <= 128)
		self.assertEqual(keyring.data, {'client_id': 'id-1', 'client_secret': 'secret-1', 'refresh_token': 'refresh-1'})

	def test_reuses_the_saved_secret_for_the_same_client(self):
		keyring = FakeKeyring({'client_id': 'id-1', 'client_secret': 'saved-secret'})
		google = FakeGoogle()
		browser, _ = browser_that_answers(lambda state: {'code': 'code-1', 'state': state})
		self.assertEqual(self.run_login(keyring, google, browser, client_secret=''), 'OK')
		self.assertEqual(google.requests[0][1]['client_secret'], 'saved-secret')

	def test_missing_secret_for_a_different_client(self):
		keyring = FakeKeyring({'client_id': 'another-client', 'client_secret': 'saved-secret'})
		browser = mock.Mock()
		self.assertEqual(self.run_login(keyring, FakeGoogle(), browser, client_secret=''), 'ERROR:missing_client_secret')
		browser.assert_not_called()

	def test_user_cancels(self):
		keyring = FakeKeyring()
		browser, _ = browser_that_answers(lambda state: {'error': 'access_denied', 'state': state})
		self.assertEqual(self.run_login(keyring, FakeGoogle(), browser), 'ERROR:access_denied')
		self.assertIsNone(keyring.data)

	def test_unticked_permission_is_refused_and_revoked(self):
		keyring = FakeKeyring()
		google = FakeGoogle(token_response=(200, {
			'access_token': 'access-1',
			'refresh_token': 'refresh-1',
			'expires_in': 3599,
			'scope': google_auth.SCOPE_CALENDAR_EVENTS + ' ' + google_auth.SCOPE_CALENDAR_LIST,
		}))
		browser, _ = browser_that_answers(lambda state: {'code': 'code-1', 'state': state})
		self.assertEqual(self.run_login(keyring, google, browser), 'ERROR:missing_scopes:tasks')
		self.assertEqual(google.revoked, ['refresh-1'])
		self.assertIsNone(keyring.data)

	def test_token_exchange_error(self):
		google = FakeGoogle(token_response=(401, {'error': 'invalid_client', 'error_description': 'Unauthorized'}))
		browser, _ = browser_that_answers(lambda state: {'code': 'code-1', 'state': state})
		self.assertEqual(self.run_login(FakeKeyring(), google, browser), 'ERROR:token:Unauthorized')

	def test_keyring_unavailable_before_opening_the_browser(self):
		def broken(args, stdin_text=None):
			raise google_auth.KeyringError('secret_tool_missing')
		browser = mock.Mock()
		self.assertEqual(self.run_login(broken, FakeGoogle(), browser), 'ERROR:secret_tool_missing')
		browser.assert_not_called()


class ResultFileTest(unittest.TestCase):
	def test_owner_only(self):
		with tempfile.TemporaryDirectory() as tmp:
			path = os.path.join(tmp, 'result')
			google_auth.write_result_file(path, 'OK')
			self.assertEqual(stat.S_IMODE(os.stat(path).st_mode), 0o600)
			with open(path) as f:
				self.assertEqual(f.read(), 'OK\n')

	def test_refuses_a_planted_symlink(self):
		with tempfile.TemporaryDirectory() as tmp:
			target = os.path.join(tmp, 'target')
			link = os.path.join(tmp, 'result')
			os.symlink(target, link)
			with self.assertRaises(OSError):
				google_auth.write_result_file(link, 'OK')
			self.assertFalse(os.path.exists(target))


if __name__ == '__main__':
	unittest.main()
