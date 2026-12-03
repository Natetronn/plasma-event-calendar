#!/usr/bin/python3
# Google's device authorization flow (urn:ietf:params:oauth:grant-type:device_code) only
# accepts an allowlisted subset of scopes - it rejects the Google Tasks scope outright
# ("Invalid device flow scope"), confirmed by live testing, not just documentation. Since
# this widget needs both Calendar and Tasks scopes under one login, it uses the loopback
# redirect flow instead (the one Google recommends generally for desktop apps), which has
# no such scope restriction: https://developers.google.com/identity/protocols/oauth2/native-app
#
# This script binds http://127.0.0.1:<port>, THEN opens the browser to Google's consent URL
# itself (rather than QML opening the browser separately and hoping this script wins the
# race to bind the port first - confirmed by testing that Google can redirect back fast
# enough, eg. if already logged in, to beat a separately-launched Python process starting up),
# and waits for exactly one incoming request (Google's redirect after the user approves/
# denies access).
#
# The result is written to --result-file as one line, not just printed to stdout: Plasma's
# "executable" DataSource engine only reports a command's output once the process exits, and
# in testing it never reliably delivered that for this specifically long-running/blocking
# script (every other command in this app is near-instant) - QML instead launches this
# backgrounded and polls the result file with quick, separate commands.
#   CODE:<authorization code> VERIFIER:<PKCE code verifier>
#   ERROR:access_denied|port_in_use|timeout|<whatever Google's ?error= param said>
#
# Security: this script generates the OAuth "state" value and the PKCE code verifier itself
# (QML has no secure random generator or SHA-256), adds them to the consent URL, and only
# accepts a redirect carrying the matching state. Anything else that hits the port (another
# web page, another local program, a favicon request) gets a 400 and is otherwise ignored,
# so it can neither inject its own authorization code nor end the login early. The verifier
# goes back to QML for the token exchange, so an intercepted code is useless on its own.
# https://datatracker.ietf.org/doc/html/rfc8252 , https://datatracker.ietf.org/doc/html/rfc7636
import argparse
import base64
import hashlib
import html
import http.server
import os
import secrets
import time
import urllib.parse
import webbrowser

SUCCESS_HTML = b"""<!DOCTYPE html><html><head><meta charset="utf-8"><title>Plasma Event Calendar</title></head>
<body style="font-family:sans-serif;text-align:center;margin-top:15%">
<h2>Login successful</h2><p>You can close this tab and return to the widget.</p>
</body></html>"""

ERROR_HTML = """<!DOCTYPE html><html><head><meta charset="utf-8"><title>Plasma Event Calendar</title></head>
<body style="font-family:sans-serif;text-align:center;margin-top:15%">
<h2>Login failed</h2><p>{}</p><p>You can close this tab and return to the widget.</p>
</body></html>"""


class RedirectHandler(http.server.BaseHTTPRequestHandler):
	# Give up on a connection that opens but sends nothing, so it can't hold the port past the deadline.
	timeout = 10

	def do_GET(self):
		query = urllib.parse.urlparse(self.path).query
		params = urllib.parse.parse_qs(query)
		state = params.get('state', [''])[0]
		if not secrets.compare_digest(state, self.server.oauth_state):
			# Not Google's redirect for this login attempt: ignore it and keep waiting.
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
		pass # Don't spam stderr; ExecUtil only cares about our final stdout line.


def pkce_pair():
	verifier = secrets.token_urlsafe(64) # 86 chars, within RFC 7636's 43-128
	digest = hashlib.sha256(verifier.encode('ascii')).digest()
	challenge = base64.urlsafe_b64encode(digest).rstrip(b'=').decode('ascii')
	return verifier, challenge


def main():
	parser = argparse.ArgumentParser(description='One-shot local HTTP listener for Google OAuth loopback redirects.')
	parser.add_argument('--port', type=int, required=True)
	parser.add_argument('--auth-url', required=True, help="Opened in the browser only after the port is bound, so Google can never redirect back before we're listening.")
	parser.add_argument('--result-file', required=True)
	parser.add_argument('--timeout', type=int, default=180)
	args = parser.parse_args()

	def write_result(line):
		# Owner-only permissions, and never follow a symlink someone planted at this path.
		fd = os.open(args.result_file, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
		with os.fdopen(fd, 'w') as f:
			f.write(line + '\n')

	try:
		server = http.server.HTTPServer(('127.0.0.1', args.port), RedirectHandler)
	except OSError:
		write_result('ERROR:port_in_use')
		return

	server.oauth_state = secrets.token_urlsafe(32)
	server.oauth_code = None
	server.oauth_error = None
	verifier, challenge = pkce_pair()
	auth_url = args.auth_url + '&' + urllib.parse.urlencode({
		'state': server.oauth_state,
		'code_challenge': challenge,
		'code_challenge_method': 'S256',
	})
	webbrowser.open(auth_url)

	# Handle requests until Google's redirect (with our state) arrives, or time runs out.
	deadline = time.monotonic() + args.timeout
	while server.oauth_code is None and server.oauth_error is None:
		remaining = deadline - time.monotonic()
		if remaining <= 0:
			break
		server.timeout = remaining
		server.handle_request()
	server.server_close()

	if server.oauth_code:
		write_result('CODE:' + server.oauth_code + ' VERIFIER:' + verifier)
	elif server.oauth_error:
		write_result('ERROR:' + server.oauth_error)
	else:
		write_result('ERROR:timeout')


if __name__ == '__main__':
	main()
