import 'package:flutter_test/flutter_test.dart';
import 'package:senpwai/downloads/torrent_search.dart';
import 'package:senpwai/extensions/js/extension_source.dart';
import 'package:senpwai/extensions/js/js_extension.dart';

import 'support/harness.dart';

const _search = 'https://torrents.example.com/api/search';

void main() {
  late FixtureSite site;
  late JsExtension extension;
  late TorrentSearch torrents;

  setUp(() {
    site = FixtureSite();
    extension = loadExtension('example-torrents', site: site);
    torrents = ExtensionTorrentSearch(sourceOf(extension));
  });

  Map<String, Object?> item({String id = 'a1', Object? uploaded}) => {
    'id': id,
    'name': '[Group] Frieren - 01 [1080p]',
    'size': 1500000000,
    'uploaded': uploaded ?? '2023-11-14T22:13:20Z',
    'seeders': 20,
    'leechers': 3,
    'magnet': 'magnet:?xt=urn:btih:$id',
  };

  test('reads every field of a result', () async {
    site.on(_search, {
      'results': [item()],
    });

    final result = (await torrents.search('Frieren')).single;

    expect(result.title, '[Group] Frieren - 01 [1080p]');
    expect(
      result.torrentUrl,
      'https://torrents.example.com/download/a1.torrent',
    );
    expect(result.magnetUrl, 'magnet:?xt=urn:btih:a1');
    expect(result.sizeBytes, 1500000000);
    expect(result.publishedAt.millisecondsSinceEpoch, 1700000000000);
    expect(result.seeders, 20);
    expect(result.leechers, 3);
  });

  test('adds the extra terms setting to the query', () async {
    extension.settings = extension.manifest.settingValues({
      'extraTerms': ' SubsPlease ',
    });
    site.on(_search, {'results': <Object>[]});

    await torrents.search('Frieren');

    expect(site.requests.single.uri.queryParameters['q'], 'Frieren SubsPlease');
  });

  test('skips results without a valid upload date', () async {
    site.on(_search, {
      'results': [item(uploaded: 'yesterday'), item(id: 'a2')],
    });

    final results = await torrents.search('Frieren');

    expect(results.map((r) => r.torrentUrl), [endsWith('a2.torrent')]);
  });
}
