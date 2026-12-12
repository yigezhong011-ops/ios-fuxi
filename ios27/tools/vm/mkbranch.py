import json, os, sys, urllib.request
tok = os.environ['GH_TOKEN']; repo, new, sha = sys.argv[1], sys.argv[2], sys.argv[3]
req = urllib.request.Request(f'https://api.github.com/repos/{repo}/git/refs', method='POST',
    data=json.dumps({'ref': 'refs/heads/' + new, 'sha': sha}).encode(),
    headers={'Authorization': 'Bearer ' + tok, 'Accept': 'application/vnd.github+json'})
print(json.load(urllib.request.urlopen(req))['object']['sha'][:7])
