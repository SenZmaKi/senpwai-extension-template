// @ts-check
/// <reference path="../extension-api.d.ts" />

// A torrent index for a made-up site with a JSON search API. The app builds
// the queries, scores the results and picks files; the extension only
// searches.

const BASE_URL = 'https://torrents.example.com';

/** @type {Source} */
const exampleTorrents = {
  async searchTorrents(query, ctx) {
    const extraTerms = String(ctx.settings.extraTerms ?? '').trim();
    const response = await ctx.http.get(`${BASE_URL}/api/search`, {
      query: { q: extraTerms ? `${query} ${extraTerms}` : query, sort: 'seeders' },
      responseType: 'json',
      cache: 'liveSearch',
    });
    const items = response.body?.results;
    if (!Array.isArray(items)) throw new SourceError('Unexpected search response');
    /** @type {TorrentResult[]} */
    const results = [];
    for (const item of items) {
      if (typeof item.name !== 'string' || typeof item.id !== 'string') continue;
      /** @type {TorrentResult} */
      const result = {
        title: item.name,
        torrentUrl: `${BASE_URL}/download/${item.id}.torrent`,
        sizeBytes: Number(item.size),
        publishedAt: Date.parse(item.uploaded),
        seeders: Number(item.seeders),
        leechers: Number(item.leechers),
      };
      if (typeof item.magnet === 'string') result.magnet = item.magnet;
      if (Number.isFinite(result.publishedAt)) results.push(result);
    }
    return results;
  },
};

registerExtension({ sources: { 'example-torrents': exampleTorrents } });
