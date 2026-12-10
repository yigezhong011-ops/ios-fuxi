#!/usr/bin/env python3
"""One commit of several files to a GitHub branch through the Git Data API (Claude 2026-12-10).
usage: gh-commit-tree.py <owner/repo> <branch> <message> <root> <path>...   GH_TOKEN in env. Prints the new commit sha."""
import base64, json, os, sys, urllib.request
repo, branch, message, root, paths = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5:]
H = {'Authorization': 'Bearer ' + os.environ['GH_TOKEN'], 'User-Agent': 'generic-client', 'Accept': 'application/vnd.github+json'}
def api(method, url, body=None):
    req = urllib.request.Request('https://api.github.com/repos/' + repo + url, method=method, headers=H,
                                 data=json.dumps(body).encode() if body is not None else None)
    with urllib.request.urlopen(req) as r: return json.load(r)
head = api('GET', '/git/ref/heads/' + branch)['object']['sha']
base_tree = api('GET', '/git/commits/' + head)['tree']['sha']
tree = []
for p in paths:
    blob = api('POST', '/git/blobs', {'content': base64.b64encode(open(os.path.join(root, p), 'rb').read()).decode(), 'encoding': 'base64'})
    tree.append({'path': p, 'mode': '100644', 'type': 'blob', 'sha': blob['sha']})
t = api('POST', '/git/trees', {'base_tree': base_tree, 'tree': tree})
c = api('POST', '/git/commits', {'message': message, 'tree': t['sha'], 'parents': [head]})
api('PATCH', '/git/refs/heads/' + branch, {'sha': c['sha']})
print(c['sha'])
