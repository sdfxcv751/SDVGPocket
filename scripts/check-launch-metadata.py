#!/usr/bin/env python3
"""Read official launcher metadata only. Never fetch the game or authenticate."""
import argparse
import hashlib
import json
import re
import urllib.error
import urllib.parse
import urllib.request

MANIFEST = 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'
MAX_METADATA = 8 * 1024 * 1024
HEX = re.compile(r'[a-f0-9]{40}')
ID = re.compile(r'[A-Za-z0-9][A-Za-z0-9_.-]{0,63}')


def validate_url(url, host, digest=None, basename=None):
    """Treat values from manifests as data, and restrict to the exact CDN."""
    if not isinstance(url, str) or any(ord(c) < 33 or ord(c) > 126 for c in url):
        raise ValueError('Malformed metadata URL')
    parsed = urllib.parse.urlsplit(url)
    if (parsed.scheme != 'https' or parsed.netloc != host
            or parsed.query or parsed.fragment):
        raise ValueError('Unexpected URL origin')
    if digest is not None:
        kind = 'packages' if host == 'piston-meta.mojang.com' else 'objects'
        if parsed.path != f'/v1/{kind}/{digest}/{basename}':
            raise ValueError('URL does not match the advertised artifact')
    return url


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def fetch(url):
    request = urllib.request.Request(url, headers={'User-Agent': 'SDVGPocket-Metadata-Check/1'})
    with urllib.request.build_opener(NoRedirect()).open(request, timeout=20) as response:
        data = response.read(MAX_METADATA + 1)
    if len(data) > MAX_METADATA:
        raise ValueError('Metadata exceeds the size limit')
    return data


def hex_digest(value):
    if not isinstance(value, str) or not HEX.fullmatch(value):
        raise ValueError('Invalid Mojang digest')
    return value


def size(value, minimum=1):
    if type(value) is not int or not minimum <= value <= 2**40:
        raise ValueError('Invalid advertised size')
    return value


def artifact(entry, host, basename):
    digest = hex_digest(entry['sha1'])
    return validate_url(entry['url'], host, digest, basename), digest


def read_checked(fetch_bytes, ref, expected_size=None):
    url, digest = ref
    raw = fetch_bytes(url)
    if expected_size is not None and len(raw) != expected_size:
        raise ValueError('Metadata size differs')
    # The upstream protocol specifies SHA-1 for content matching; HTTPS is mandatory.
    if hashlib.sha1(raw).hexdigest() != digest:
        raise ValueError('Metadata checksum differs')
    return json.loads(raw)


def plan(game_version, fetch_bytes=fetch):
    if not isinstance(game_version, str) or not ID.fullmatch(game_version):
        raise ValueError('Invalid version identifier')
    manifest = json.loads(fetch_bytes(MANIFEST))
    matches = [v for v in manifest['versions'] if v['id'] == game_version]
    if len(matches) != 1 or matches[0]['type'] != 'release':
        raise ValueError('Requested version is not a unique official release')
    version = read_checked(fetch_bytes, artifact(
        matches[0], 'piston-meta.mojang.com', game_version + '.json'))
    if version['id'] != game_version:
        raise ValueError('Version metadata identified a different version')
    client = version['downloads']['client']
    artifact(client, 'piston-data.mojang.com', 'client.jar')
    index = version['assetIndex']
    index_id = index['id']
    if not isinstance(index_id, str) or not ID.fullmatch(index_id):
        raise ValueError('Invalid index identifier')
    table = read_checked(fetch_bytes, artifact(
        index, 'piston-meta.mojang.com', index_id + '.json'), size(index['size']))
    unique = {}
    objects = table['objects']
    if not isinstance(objects, dict) or not objects:
        raise ValueError('Expected an asset table')
    for item in objects.values():
        digest, n = hex_digest(item['hash']), size(item['size'], 0)
        if unique.setdefault(digest, n) != n:
            raise ValueError('Conflicting sizes for the same asset')
    java = version['javaVersion']['majorVersion']
    if type(java) is not int or not 8 <= java <= 99:
        raise ValueError('Invalid Java version')
    return dict(version=game_version, java_major=java, client_bytes=size(client['size']),
                asset_entries=len(objects), unique_assets=len(unique),
                deduplicated_asset_bytes=sum(unique.values()),
                libraries_and_runtime_included=False)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('version', nargs='?', default='1.21.1')
    args = cli.parse_args()
    try:
        print(json.dumps(plan(args.version), indent=2))
    except (OSError, ValueError, TypeError, KeyError) as err:
        cli.exit(1, f'Metadata check failed: {err}\n')
