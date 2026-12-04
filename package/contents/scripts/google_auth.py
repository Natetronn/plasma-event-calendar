#!/usr/bin/python3
# Google login for the widget. This script is the only code that ever sees the Google refresh
# token: it logs in, keeps the login in the system keyring (Secret Service, through secret-tool;
# on Plasma that is KWallet), turns it into short-lived access tokens, and revokes it on logout.
# The widget's QML only ever receives an access token, which Google expires after an hour, and
# nothing secret is written to the widget's config file.
#
#   login --client-id ID [--client-secret S] --result-file F
#       Opens Google's consent page in the browser, waits for its redirect to 127.0.0.1,
#       exchanges the code for tokens and saves them in the keyring. Writes one line to F:
#         OK
#         ERROR:<code>[:<detail>]
#       --client-secret can be left out to reuse the secret already saved for the same client.
#   access-token     Prints {"access_token", "expires_in", "token_type"} or {"error", ...}.
#   logout           Revokes the login at Google and removes it from the keyring. Prints JSON.
#   status           Prints {"keyring", "client_id", "signed_in"}; never contacts Google.
#
# Login flow: Google's loopback redirect for desktop apps, with PKCE and a state value
# (RFC 8252, RFC 7636): https://developers.google.com/identity/protocols/oauth2/native-app
# Google's device flow can't be used: it rejects the Google Tasks scope ("Invalid device flow
# scope"). The script binds the port BEFORE opening the browser, since Google can redirect back
# very quickly when the user is already logged in. The login result goes to a file rather than
# stdout because Plasma's "executable" engine never reliably reports the output of a command
# that runs for minutes; the widget launches this in the background and polls the file.
#
# A Desktop app client's secret isn't confidential (Google says so for installed apps): PKCE is
# what protects the login. It is still kept in the keyring with the refresh token, so the config
# file holds nothing useful to anyone who reads it.
import argparse
import base64
import hashlib
import html
import http.server
import json
import os
import secrets
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser

AUTH_URL = 'https://accounts.google.com/o/oauth2/v2/auth'
TOKEN_URL = 'https://oauth2.googleapis.com/token'
REVOKE_URL = 'https://oauth2.googleapis.com/revoke'

# The narrowest scopes that cover what the widget does: list the user's calendars (read only),
# read/create/edit/delete events, and read/write tasks. Not the full "calendar" scope, which
# would also let the login delete whole calendars and change their sharing.
SCOPE_CALENDAR_EVENTS = 'https://www.googleapis.com/auth/calendar.events'
SCOPE_CALENDAR_LIST = 'https://www.googleapis.com/auth/calendar.calendarlist.readonly'
SCOPE_TASKS = 'https://www.googleapis.com/auth/tasks'
SCOPES = (SCOPE_CALENDAR_EVENTS, SCOPE_CALENDAR_LIST, SCOPE_TASKS)

# Broader scopes that also satisfy a requirement, in case Google reports one of them.
SCOPE_CALENDAR_FULL = 'https://www.googleapis.com/auth/calendar'
SCOPE_ALTERNATIVES = {
	SCOPE_CALENDAR_EVENTS: ('calendar_events', (SCOPE_CALENDAR_EVENTS, SCOPE_CALENDAR_FULL)),
	SCOPE_CALENDAR_LIST: ('calendar_list', (
		SCOPE_CALENDAR_LIST,
		'https://www.googleapis.com/auth/calendar.calendarlist',
		'https://www.googleapis.com/auth/calendar.readonly',
		SCOPE_CALENDAR_FULL,
	)),
	SCOPE_TASKS: ('tasks', (SCOPE_TASKS,)),
}

# Tried first so an existing setup keeps working; any free port works for a Desktop app client.
PREFERRED_PORT = 48212
HTTP_TIMEOUT = 30
# Unlocking the keyring can show a password prompt, so give the user time to answer it.
KEYRING_TIMEOUT = 120

KEYRING_ATTRIBUTES = ('application', 'io.github.natetronn.eventcalendar', 'type', 'google-oauth')
KEYRING_LABEL = 'Plasma Event Calendar: Google login'

SUCCESS_HTML = b"""<!DOCTYPE html><html><head><meta charset="utf-8"><title>Plasma Event Calendar</title></head>
<body style="font-family:sans-serif;text-align:center;margin-top:15%">
<h2>Login successful</h2><p>You can close this tab and return to the widget.</p>
</body></html>"""

ERROR_HTML = """<!DOCTYPE html><html><head><meta charset="utf-8"><title>Plasma Event Calendar</title></head>
<body style="font-family:sans-serif;text-align:center;margin-top:15%">
<h2>Login failed</h2><p>{}</p><p>You can close this tab and return to the widget.</p>
</body></html>"""


class KeyringError(Exception):
	"""The keyring couldn't be used. code is 'secret_tool_missing' or 'keyring'."""
	def __init__(self, code, detail=''):
		super().__init__(detail or code)
		self.code = code
		self.detail = detail


class NetworkError(Exception):
	pass


def one_line(text, limit=200):
	return ' '.join(str(text).split())[:limit]


#--- Keyring (Secret Service via secret-tool)
# The secret is passed on stdin, never on a command line, where other programs could read it.

def secret_tool():
	path = shutil.which('secret-tool')
	if not path:
		raise KeyringError('secret_tool_missing')
	return path


def run_secret_tool(args, stdin_text=None):
	try:
		return subprocess.run(
			[secret_tool()] + args,
			input=stdin_text,
			capture_output=True,
			text=True,
			timeout=KEYRING_TIMEOUT,
		)
	except subprocess.TimeoutExpired:
		raise KeyringError('keyring', 'timed out waiting for the keyring')
	except OSError as e:
		raise KeyringError('keyring', one_line(e))


def keyring_read():
	"""The saved login as a dict, or None if there is none."""
	result = run_secret_tool(['lookup'] + list(KEYRING_ATTRIBUTES))
	if result.returncode != 0:
		# secret-tool exits 1 without a message when nothing is saved, and prints one on errors.
		if result.stderr.strip():
			raise KeyringError('keyring', one_line(result.stderr))
		return None
	try:
		data = json.loads(result.stdout)
	except ValueError:
		return None
	return data if isinstance(data, dict) else None


def keyring_write(data):
	result = run_secret_tool(
		['store', '--label=' + KEYRING_LABEL] + list(KEYRING_ATTRIBUTES),
		stdin_text=json.dumps(data),
	)
	if result.returncode != 0:
		raise KeyringError('keyring', one_line(result.stderr) or 'secret-tool store failed')


#--- Google's OAuth endpoints

def post_form(url, fields):
	"""POST a form; returns (HTTP status, parsed JSON body or {})."""
	body = urllib.parse.urlencode(fields).encode('ascii')
	request = urllib.request.Request(url, data=body, headers={
		'Content-Type': 'application/x-www-form-urlencoded',
		'Accept': 'application/json',
	})
	try:
		with urllib.request.urlopen(request, timeout=HTTP_TIMEOUT) as response:
			status, raw = response.status, response.read()
	except urllib.error.HTTPError as e:
		status, raw = e.code, e.read()
	except (urllib.error.URLError, OSError) as e:
		raise NetworkError(one_line(getattr(e, 'reason', e)))
	try:
		data = json.loads(raw.decode('utf-8')) if raw else {}
	except ValueError:
		data = {}
	return status, data if isinstance(data, dict) else {}


def revoke(token):
	"""Best effort: True if Google confirmed the revocation."""
	try:
		status, _ = post_form(REVOKE_URL, {'token': token})
	except NetworkError:
		return False
	return status == 200


def missing_scopes(granted):
	"""Short names of the required scopes that the space-separated granted list lacks."""
	granted = set(granted.split())
	missing = []
	for scope in SCOPES:
		name, alternatives = SCOPE_ALTERNATIVES[scope]
		if not granted.intersection(alternatives):
			missing.append(name)
	return missing


def google_error(data, status):
	error = data.get('error') or 'http_{}'.format(status)
	if isinstance(error, dict): # API style errors: {"error": {"message": ...}}
		error = error.get('status') or error.get('message') or 'http_{}'.format(status)
	description = data.get('error_description') or ''
	return one_line(error), one_line(description)


#--- login

class RedirectHandler(http.server.BaseHTTPRequestHandler):
	# Give up on a connection that opens but sends nothing, so it can't hold the port.
	timeout = 10

	def do_GET(self):
		params = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
		state = params.get('state', [''])[0]
		if not secrets.compare_digest(state, self.server.oauth_state):
			# Not Google's redirect for this login attempt (another page or program, a favicon
			# request): ignore it, so it can neither inject a code nor end the login early.
			self.send_response(400)
			self.end_headers()
			return

		self.send_response(200)
		self.send_header('Content-Type', 'text/html; charset=utf-8')
		self.end_headers()
		if 'code' in params:
			self.server.oauth_code = params['code'][0]
			self.wfile.write(SUCCESS_HTML)
		else:
			error = params.get('error', ['unknown_error'])[0]
			self.server.oauth_error = error
			self.wfile.write(ERROR_HTML.format(html.escape(error)).encode('utf-8'))

	def log_message(self, format, *args):
		pass


def pkce_pair():
	verifier = secrets.token_urlsafe(64) # 86 characters, within RFC 7636's 43-128
	digest = hashlib.sha256(verifier.encode('ascii')).digest()
	challenge = base64.urlsafe_b64encode(digest).rstrip(b'=').decode('ascii')
	return verifier, challenge


def bind_loopback():
	try:
		return http.server.HTTPServer(('127.0.0.1', PREFERRED_PORT), RedirectHandler)
	except OSError:
		return http.server.HTTPServer(('127.0.0.1', 0), RedirectHandler)


def authorization_url(client_id, redirect_uri, state, challenge):
	return AUTH_URL + '?' + urllib.parse.urlencode({
		'client_id': client_id,
		'redirect_uri': redirect_uri,
		'response_type': 'code',
		'scope': ' '.join(SCOPES),
		'access_type': 'offline',
		# Always show the consent page, so Google always returns a refresh token and the user
		# sees (and can tick) every permission.
		'prompt': 'consent',
		'state': state,
		'code_challenge': challenge,
		'code_challenge_method': 'S256',
	})


def wait_for_redirect(server, timeout):
	deadline = time.monotonic() + timeout
	while server.oauth_code is None and server.oauth_error is None:
		remaining = deadline - time.monotonic()
		if remaining <= 0:
			break
		server.timeout = remaining
		server.handle_request()
	server.server_close()


def login(client_id, client_secret, timeout, open_browser=webbrowser.open):
	"""Returns 'OK' or 'ERROR:<code>[:<detail>]'."""
	try:
		saved = keyring_read() or {}
	except KeyringError as e:
		return error_line(e.code, e.detail)
	if not client_secret and saved.get('client_id') == client_id:
		client_secret = saved.get('client_secret') or ''
	if not client_secret:
		return 'ERROR:missing_client_secret'

	try:
		server = bind_loopback()
	except OSError as e:
		return error_line('listen', one_line(e))
	redirect_uri = 'http://127.0.0.1:{}'.format(server.server_address[1])
	server.oauth_state = secrets.token_urlsafe(32)
	server.oauth_code = None
	server.oauth_error = None
	verifier, challenge = pkce_pair()
	open_browser(authorization_url(client_id, redirect_uri, server.oauth_state, challenge))
	wait_for_redirect(server, timeout)

	if server.oauth_error:
		return error_line(server.oauth_error)
	if not server.oauth_code:
		return 'ERROR:timeout'

	try:
		status, data = post_form(TOKEN_URL, {
			'client_id': client_id,
			'client_secret': client_secret,
			'code': server.oauth_code,
			'code_verifier': verifier,
			'grant_type': 'authorization_code',
			'redirect_uri': redirect_uri,
		})
	except NetworkError as e:
		return error_line('network', str(e))
	if status != 200 or not data.get('access_token'):
		error, description = google_error(data, status)
		return error_line('token', description or error)
	refresh_token = data.get('refresh_token')
	if not refresh_token:
		return 'ERROR:no_refresh_token'

	missing = missing_scopes(data.get('scope', ''))
	if missing:
		# Don't keep a login that can't do its job; the user logs in again and ticks every box.
		revoke(refresh_token)
		return error_line('missing_scopes', ','.join(missing))

	try:
		keyring_write({
			'client_id': client_id,
			'client_secret': client_secret,
			'refresh_token': refresh_token,
		})
	except KeyringError as e:
		revoke(refresh_token) # It can't be kept safely, so don't leave it valid either.
		return error_line(e.code, e.detail)
	return 'OK'


def error_line(code, detail=''):
	line = 'ERROR:' + one_line(code, 80)
	if detail:
		line += ':' + one_line(detail)
	return line


def write_result_file(path, line):
	# Owner-only permissions, and never follow a symlink someone planted at this path.
	fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
	with os.fdopen(fd, 'w') as f:
		f.write(line + '\n')


#--- access-token, logout, status (print one JSON object)

def access_token():
	try:
		saved = keyring_read()
	except KeyringError as e:
		return {'error': e.code, 'detail': e.detail}
	if not saved or not saved.get('refresh_token'):
		return {'error': 'not_signed_in'}

	try:
		status, data = post_form(TOKEN_URL, {
			'client_id': saved.get('client_id', ''),
			'client_secret': saved.get('client_secret', ''),
			'refresh_token': saved['refresh_token'],
			'grant_type': 'refresh_token',
		})
	except NetworkError as e:
		return {'error': 'network', 'detail': str(e)}
	if status == 200 and data.get('access_token'):
		return {
			'access_token': data['access_token'],
			'expires_in': int(data.get('expires_in') or 3600),
			'token_type': data.get('token_type') or 'Bearer',
		}
	error, description = google_error(data, status)
	if error == 'invalid_grant': # Expired or revoked: only a new login helps.
		return {'error': 'invalid_grant'}
	return {'error': 'server', 'status': status, 'detail': description or error}


def logout():
	try:
		saved = keyring_read()
	except KeyringError as e:
		return {'error': e.code, 'detail': e.detail}
	if not saved or not saved.get('refresh_token'):
		return {'ok': True, 'revoked': False}
	revoked = revoke(saved['refresh_token'])
	# Keep the client ID and secret, so logging in again doesn't need them pasted again.
	remaining = {key: saved[key] for key in ('client_id', 'client_secret') if saved.get(key)}
	try:
		keyring_write(remaining)
	except KeyringError as e:
		return {'error': e.code, 'detail': e.detail, 'revoked': revoked}
	return {'ok': True, 'revoked': revoked}


def status():
	try:
		saved = keyring_read() or {}
	except KeyringError as e:
		return {'keyring': e.code, 'detail': e.detail, 'client_id': '', 'signed_in': False}
	return {
		'keyring': 'ok',
		'client_id': saved.get('client_id', ''),
		'signed_in': bool(saved.get('refresh_token')),
	}


def main(argv=None):
	parser = argparse.ArgumentParser(description='Google login for Plasma Event Calendar.')
	commands = parser.add_subparsers(dest='command', required=True)
	login_parser = commands.add_parser('login')
	login_parser.add_argument('--client-id', required=True)
	login_parser.add_argument('--client-secret', default='')
	login_parser.add_argument('--result-file', required=True)
	login_parser.add_argument('--timeout', type=int, default=180)
	commands.add_parser('access-token')
	commands.add_parser('logout')
	commands.add_parser('status')
	args = parser.parse_args(argv)

	if args.command == 'login':
		try:
			line = login(args.client_id.strip(), args.client_secret.strip(), args.timeout)
		except Exception as e: # Always leave a result for the widget, which is polling for one.
			line = error_line('internal', type(e).__name__)
		write_result_file(args.result_file, line)
		return 0

	handlers = {'access-token': access_token, 'logout': logout, 'status': status}
	try:
		result = handlers[args.command]()
	except Exception as e:
		result = {'error': 'internal', 'detail': type(e).__name__}
	sys.stdout.write(json.dumps(result) + '\n')
	return 0


if __name__ == '__main__':
	sys.exit(main())
