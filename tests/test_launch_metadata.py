import hashlib
import json
from pathlib import Path
import runpy
import unittest

mod = runpy.run_path(str(Path(__file__).resolve().parents[1] / 'scripts/check-launch-metadata.py'))
META = 'https://piston-meta.mojang.com'
V = '1.21.1'
A = 'a' * 40


def setup(index_objects=None, version_id=V, client_sha=A, client_host='piston-data.mojang.com'):
    cache = {}

    def add(name, value):
        raw = json.dumps(value).encode()
        digest = hashlib.sha1(raw).hexdigest()
        url = f'{META}/v1/packages/{digest}/{name}'
        cache[url] = raw
        return dict(url=url, sha1=digest, size=len(raw))

    assets = index_objects if index_objects is not None else {
        'one': dict(hash=A, size=47),
        'two': dict(hash=A, size=47),
        'empty': dict(hash='b' * 40, size=0),
    }
    game = add(f'{V}.json', dict(id=version_id,
        assetIndex=dict(id='17', **add('17.json', dict(objects=assets))),
        javaVersion=dict(majorVersion=21),
        downloads=dict(client=dict(url=f'https://{client_host}/v1/objects/{A}/client.jar',
                                   sha1=client_sha, size=89))))
    cache[mod['MANIFEST']] = json.dumps(dict(versions=[dict(id=V, type='release', **game)])).encode()
    return cache, game


class MetadataTest(unittest.TestCase):
    def test_deduplicates_and_only_reads_metadata(self):
        cache, _ = setup()
        seen = []
        def read(url):
            seen.append(url)
            return cache[url]
        plan = mod['plan'](V, read)
        self.assertEqual(len(seen), 3)
        self.assertEqual(plan['deduplicated_asset_bytes'], 47)
        self.assertEqual(plan['asset_entries'], 3)
        self.assertEqual(plan['unique_assets'], 2)
        self.assertEqual(plan['java_major'], 21)
        self.assertFalse(plan['libraries_and_runtime_included'])

    def test_rejects_modified_metadata(self):
        cache, game = setup()
        cache[game['url']] += b' '
        with self.assertRaisesRegex(ValueError, 'checksum'):
            mod['plan'](V, cache.__getitem__)

    def test_rejects_wrong_game_id(self):
        cache, _ = setup(version_id='1.21.0')
        with self.assertRaisesRegex(ValueError, 'different version'):
            mod['plan'](V, cache.__getitem__)

    def test_rejects_foreign_cdn_and_mismatched_paths(self):
        for kwargs in (dict(client_host='piston-data.mojang.com.evil.example'),
                       dict(client_host='evil.example@piston-data.mojang.com'),
                       dict(client_sha='b' * 40)):
            with self.subTest(kwargs=kwargs):
                cache, _ = setup(**kwargs)
                with self.assertRaises(ValueError):
                    mod['plan'](V, cache.__getitem__)

    def test_rejects_invalid_assets(self):
        for objects in (dict(x=dict(hash='../bad', size=0)),
                        dict(x=dict(hash=A, size=True)),
                        dict(x=dict(hash=A, size=1), y=dict(hash=A, size=2))):
            with self.subTest(objects=objects):
                cache, _ = setup(index_objects=objects)
                with self.assertRaises(ValueError):
                    mod['plan'](V, cache.__getitem__)

    def test_rejects_absent_duplicate_and_snapshot_versions(self):
        for rows in ([], [dict(id=V, type='snapshot')], [dict(id=V, type='release')] * 2):
            with self.subTest(rows=rows):
                with self.assertRaisesRegex(ValueError, 'unique official release'):
                    mod['plan'](V, lambda _: json.dumps(dict(versions=rows)).encode())

    def test_redirect_handler_does_not_follow(self):
        self.assertIsNone(mod['NoRedirect']().redirect_request(None, None, 302, '', {}, 'https://example.com'))


if __name__ == '__main__':
    unittest.main()
