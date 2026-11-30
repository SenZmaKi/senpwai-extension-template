// @ts-check
/// <reference path="../extension-api.d.ts" />

// An episode source for a made-up site: HTML search and anime pages, and a
// JSON API for episodes and links. Replace the URLs and selectors with your
// site's.

/** The `mirror` setting → base URL. Every host must be in manifest.json. */
const MIRRORS = {
  main: 'https://example.com',
  backup: 'https://example.org',
};

/** @param {Context} ctx */
const baseUrl = (ctx) =>
  MIRRORS[/** @type {keyof typeof MIRRORS} */ (ctx.settings.mirror)] ?? MIRRORS.main;

/** The anime id is the last segment of its `/anime/<id>` page. @param {string} href */
function animeId(href) {
  const match = /\/anime\/([^/?#]+)/.exec(href);
  return match ? match[1] : null;
}

/** @param {string} url @param {Context} ctx @param {HttpOptions} [options] */
async function fetchDocument(url, ctx, options) {
  const response = await ctx.http.get(url, options);
  return ctx.html.parse(response.body);
}

/** @type {Source} */
const example = {
  async search(query, ctx) {
    const document = await fetchDocument(`${baseUrl(ctx)}/search`, ctx, {
      query: { q: query },
      cache: 'liveSearch',
    });
    // `fields` reads every value in one round trip instead of a select per row.
    const rows = await document.select('.result', {
      fields: { href: 'a@href', title: 'a', year: '.year' },
    });
    /** @type {Anime[]} */
    const results = [];
    for (const { fields } of rows) {
      const id = animeId(fields.href ?? '');
      if (!id || !fields.title) continue;
      /** @type {Anime} */
      const anime = { id, title: fields.title };
      const year = Number(fields.year);
      if (Number.isInteger(year) && year > 0) anime.year = year;
      results.push(anime);
    }
    return results;
  },

  // Only called when no search result title matches exactly.
  async details(anime, ctx) {
    const document = await fetchDocument(`${baseUrl(ctx)}/anime/${anime.id}`, ctx, {
      cache: 'catalogue',
    });
    const titles = await document.select('.alt-titles li');
    return { altTitles: titles.map((title) => title.text).filter(Boolean) };
  },

  async episodes(anime, _range, ctx) {
    const response = await ctx.http.get(`${baseUrl(ctx)}/api/anime/${anime.id}/episodes`, {
      responseType: 'json',
    });
    const episodes = response.body?.episodes;
    if (!Array.isArray(episodes)) {
      throw new SourceError('Unexpected episode list', { anime: anime.id });
    }
    return episodes.map((episode) => ({ number: Number(episode.number), id: String(episode.id) }));
  },

  // One link per variant; the app picks one from the user's preferences.
  async links(_anime, episode, ctx) {
    const response = await ctx.http.get(`${baseUrl(ctx)}/api/episodes/${episode.id}/links`, {
      responseType: 'json',
    });
    /** @type {{ audio: Audio, resolution: Resolution, url: string }[]} */
    const links = response.body?.links ?? [];
    if (links.length === 0) {
      throw new UserError('No downloads', `Episode ${episode.number} has no download links yet.`);
    }
    return links.map(({ audio, resolution, url }) => ({
      // Stable across calls, since the app saves it to refresh the download.
      id: `${audio}-${resolution}`,
      url,
      audio,
      resolution,
    }));
  },
};

registerExtension({ sources: { example } });
