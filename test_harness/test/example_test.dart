import 'package:flutter_test/flutter_test.dart';
import 'package:senpwai/extensions/js/extension_source.dart';
import 'package:senpwai/extensions/js/js_extension.dart';

import 'support/harness.dart';

const _base = 'https://example.com';

void main() {
  late FixtureSite site;
  late JsExtension extension;
  late ExtensionSourceClient source;

  setUp(() {
    site = FixtureSite();
    extension = loadExtension('example', site: site);
    source = sourceOf(extension);
  });

  const frieren = ExtensionAnime(id: 'frieren', title: 'Frieren');

  group('search', () {
    test('reads result rows and their anime ids', () async {
      site.on('$_base/search', '''
        <div class="result"><a href="/anime/frieren">Frieren</a><span class="year">2023</span></div>
        <div class="result"><a href="/anime/frieren-2">Frieren Season 2</a></div>
        <div class="result"><a href="/news/1">Not an anime</a></div>
      ''');

      final results = await source.search('Frieren');

      expect(results.map((r) => r.id), ['frieren', 'frieren-2']);
      expect(results.map((r) => r.year), [2023, null]);
      expect(site.requests.single.uri.queryParameters, {'q': 'Frieren'});
    });

    test('uses the mirror the settings pick', () async {
      extension.settings = extension.manifest.settingValues({
        'mirror': 'backup',
      });
      site.on('https://example.org/search', '<div></div>');

      expect(await source.search('Frieren'), isEmpty);
    });
  });

  test('details reads alternative titles', () async {
    site.on('$_base/anime/frieren', '''
      <ul class="alt-titles"><li>Sousou no Frieren</li><li>葬送のフリーレン</li></ul>
    ''');

    final detailed = await source.details(frieren);

    expect(detailed.altTitles, ['Sousou no Frieren', '葬送のフリーレン']);
  });

  test('episodes come from the JSON API', () async {
    site.on('$_base/api/anime/frieren/episodes', {
      'episodes': [
        {'number': 1, 'id': 'e1'},
        {'number': 2, 'id': 'e2'},
      ],
    });

    final episodes = await source.episodes(frieren, from: 1, to: 2);

    expect(episodes.map((e) => e.number), [1, 2]);
    expect(episodes.map((e) => e.id), ['e1', 'e2']);
  });

  group('links', () {
    const episode = ExtensionEpisode(number: 1, id: 'e1');

    test('returns one link per variant', () async {
      site.on('$_base/api/episodes/e1/links', {
        'links': [
          {'audio': 'ja', 'resolution': 1080, 'url': 'https://cdn.test/1.mp4'},
          {'audio': 'en', 'resolution': 720, 'url': 'https://cdn.test/2.mp4'},
        ],
      });

      final links = await source.links(frieren, episode);

      expect(links.map((l) => l.id), ['ja-1080', 'en-720']);
      expect(links.first.url, 'https://cdn.test/1.mp4');
    });

    test('tells the user when there are no links', () async {
      site.on('$_base/api/episodes/e1/links', {'links': <Object>[]});

      await expectLater(
        source.links(frieren, episode),
        throwsFailure('No downloads'),
      );
    });
  });
}
