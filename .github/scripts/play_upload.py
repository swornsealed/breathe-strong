"""Uploads an app bundle to Google Play's internal testing track.

Uses only the Python standard library and openssl. The service account key
(JSON) is read from the PLAY_SERVICE_ACCOUNT_JSON environment variable.

  python3 play_upload.py <package name> <path to .aab>
"""
import base64
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

API = 'https://androidpublisher.googleapis.com'


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b'=')


def token(key):
    """Swaps the service account key for a short-lived access token."""
    now = int(time.time())
    head = b64(json.dumps({'alg': 'RS256', 'typ': 'JWT'}).encode())
    claim = b64(json.dumps({
        'iss': key['client_email'],
        'scope': 'https://www.googleapis.com/auth/androidpublisher',
        'aud': key['token_uri'],
        'iat': now,
        'exp': now + 600,
    }).encode())
    signing = head + b'.' + claim
    with tempfile.NamedTemporaryFile('w', suffix='.pem', delete=False) as f:
        f.write(key['private_key'])
        pem = f.name
    try:
        sig = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', pem],
                             input=signing, capture_output=True, check=True).stdout
    finally:
        os.remove(pem)
    body = ('grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer'
            '&assertion=' + (signing + b'.' + b64(sig)).decode()).encode()
    with urllib.request.urlopen(urllib.request.Request(key['token_uri'], data=body)) as r:
        return json.load(r)['access_token']


def call(tok, method, url, data=None, ctype='application/json'):
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header('Authorization', 'Bearer ' + tok)
    if data is not None:
        req.add_header('Content-Type', ctype)
    try:
        with urllib.request.urlopen(req, timeout=600) as r:
            return r.status, json.load(r)
    except urllib.error.HTTPError as e:
        text = e.read().decode('utf-8', 'replace')
        try:
            return e.code, json.loads(text)
        except ValueError:
            return e.code, {'error': {'message': text[:500]}}


def need(what, status, body):
    if status >= 300:
        sys.exit('%s failed (%s): %s' % (what, status, body.get('error', {}).get('message', body)))
    return body


def release(tok, package, aab, status):
    """One edit: upload the bundle, put it on internal testing, commit."""
    base = '%s/androidpublisher/v3/applications/%s/edits' % (API, package)
    edit = need('Opening an edit', *call(tok, 'POST', base, b'{}'))['id']
    with open(aab, 'rb') as f:
        data = f.read()
    up = need('Uploading the bundle', *call(
        tok, 'POST',
        '%s/upload/androidpublisher/v3/applications/%s/edits/%s/bundles?uploadType=media'
        % (API, package, edit), data, 'application/octet-stream'))
    code = up['versionCode']
    track = json.dumps({'track': 'internal', 'releases': [
        {'versionCodes': [str(code)], 'status': status}]}).encode()
    need('Setting the internal track', *call(
        tok, 'PUT', '%s/%s/tracks/internal' % (base, edit), track))
    st, body = call(tok, 'POST', '%s/%s:commit' % (base, edit))
    return code, st, body


def main():
    package, aab = sys.argv[1], sys.argv[2]
    tok = token(json.loads(os.environ['PLAY_SERVICE_ACCOUNT_JSON']))
    code, st, body = release(tok, package, aab, 'completed')
    message = str(body.get('error', {}).get('message', ''))
    if st >= 300 and 'draft' in message.lower():
        # Until the app has been through its first review, Google only takes
        # draft releases this way: it is uploaded, and rolled out by hand.
        code, st, body = release(tok, package, aab, 'draft')
        need('Saving the draft release', st, body)
        print('Build %s uploaded to internal testing as a DRAFT. '
              'Roll it out in Play Console.' % code)
        return
    need('Publishing to internal testing', st, body)
    print('Build %s is on internal testing.' % code)


if __name__ == '__main__':
    main()
