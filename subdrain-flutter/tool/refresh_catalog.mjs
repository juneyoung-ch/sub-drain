import { readFile, rename, writeFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';

function visible(html) {
  return html.replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1>/gi, ' ')
    .replace(/<!--[\s\S]*?-->|<[^>]+>/g, ' ')
    .replace(/&nbsp;|&#160;|&#xA0;/gi, ' ').replace(/\s+/g, ' ').trim();
}

function won(value) {
  if (!/^(?:[1-9]\d*|[1-9]\d{0,2}(?:,\d{3})+)$/.test(String(value))) {
    throw new Error('금액 형식 오류');
  }
  const n = Number(String(value).replaceAll(',', ''));
  if (!Number.isSafeInteger(n) || n > 100000000) throw new Error('금액 범위 오류');
  return n;
}

export const sources = {
  mybox: {
    url: 'https://mybox.naver.com/about/product?tab=mybox',
    note: '개인용 MYBOX+ 웹 결제 기준이에요. 네이버플러스 멤버십 업그레이드는 별도 상품이에요.',
    parse(html) {
      const text = visible(html);
      if (!text.includes('개인용 MYBOX')) throw new Error('개인용 상품표 없음');
      return Array.from(text.matchAll(/(\d+(?:\.\d+)?(?:GB|TB))\s*고정\s*월\s*([\d,]+)원\s*연\s*([\d,]+)원/g),
        ([, capacity, m, y]) => ({id: capacity.toLowerCase(), name: 'MYBOX+ ' + capacity, capacity,
          prices: {monthly: won(m), yearly: won(y)}}));
    },
  },
  yes24: {
    url: 'https://cremaclub.yes24.com/BookClub/Guide',
    parse(html) {
      return Array.from(html.matchAll(/<dt\b[^>]*>([\s\S]*?)<\/dt>/gi)).flatMap(([, dt]) => {
        const m = /^(.+?(\d+)요금제)\s*월\s*([\d,]+)원$/.exec(visible(dt));
        return m ? [{id: 'plan-' + m[2], name: m[1], prices: {monthly: won(m[3])}}] : [];
      });
    },
  },
  laftel: {
    url: 'https://help.laftel.net/hc/ko/articles/6011122310671',
    api: 'https://help.laftel.net/api/v2/help_center/ko/articles/6011122310671.json',
    parse(raw) {
      const article = JSON.parse(raw).article;
      if (article.id !== 6011122310671 || article.draft) throw new Error('공식 요금 안내가 아님');
      const table = Array.from(article.body.matchAll(/<table\b[^>]*>([\s\S]*?)<\/table>/gi))
        .find(([, body]) => visible(body).includes('라프텔 웹사이트'));
      if (!table) throw new Error('결제 경로 표 없음');
      const rows = Array.from(table[1].matchAll(/<tr\b[^>]*>([\s\S]*?)<\/tr>/gi),
        ([, row]) => Array.from(row.matchAll(/<t[hd]\b[^>]*>([\s\S]*?)<\/t[hd]>/gi), ([, cell]) => visible(cell)));
      const headers = rows.shift();
      const channels = [['웹', '라프텔 웹사이트'], ['Google Play', 'Google 인앱'], ['App Store', 'Apple 인앱']];
      const plans = [];
      for (const [label, header] of channels) {
        const col = headers.findIndex(h => h.includes(header));
        if (col < 0 || headers[0] !== '멤버십') throw new Error('결제 경로 확인 필요');
        for (const row of rows) {
          if (row[col] === '미제공') continue;
          const price = /^월\s*([\d,]+)원$/.exec(row[col]);
          if (!price || !row[0]) throw new Error('멤버십 월 요금 확인 필요');
          plans.push({id: row[0] + '-' + label, name: row[0] + ' · ' + label, prices: {monthly: won(price[1])}});
        }
      }
      return plans;
    },
  },
  bugs: {
    url: 'https://music.bugs.co.kr/pay/public?productType=streaming',
    note: '벅스 일반 듣기 이용권의 웹 자동결제 금액이에요.',
    parse(html) {
      const plans = [];
      for (const item of html.split('<div class="productItem__name">').slice(1)) {
        const name = /^\s*<strong>([\s\S]*?)<\/strong>/.exec(item);
        const price = /class="productItem__subscriptionType">\s*자동결제\s*<\/span>\s*<strong class="productItem__totalPrice">([\d,]+)원<\/strong>/.exec(item);
        if (name && price) {
          const label = visible(name[1]);
          plans.push({id: label, name: label, prices: {monthly: won(price[1])}});
        }
      }
      return plans;
    },
  },
  ridiselect: {
    url: 'https://ridihelp.ridibooks.com/support/solutions/articles/154000208053',
    parse(html) {
      const m = /국내\s*\/\s*해외카드로 월\s*([\d,]+)원|국내 및 해외카드로 월\s*([\d,]+)원/.exec(visible(html));
      return m ? [{id: 'domestic', name: '리디셀렉트 · 국내 카드', prices: {monthly: won(m[1] ?? m[2])}}] : [];
    },
  },
  uberone: {
    url: 'https://www.uber.com/kr/ko/uber-one/',
    parse(html) {
      return Array.from(visible(html).matchAll(/월\s*([\d,]+)원\s*또는\s*연\s*([\d,]+)원/g),
        ([, m, y]) => ({id: 'membership', name: 'Uber One', prices: {monthly: won(m), yearly: won(y)}}));
    },
  },
};

// Read only named service offers that explicitly quote one month or year in KRW.
export function structuredPlans(html) {
  const plans = new Map();
  for (const [, raw] of html.matchAll(/<script\b[^>]*\btype=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi)) {
    const doc = JSON.parse(raw);
    const nodes = Array.isArray(doc) ? doc : (doc?.['@graph'] ?? [doc]);
    for (const node of nodes) {
      if (node?.['@type'] !== 'Service') continue;
      for (const offer of [node.offers ?? []].flat()) {
        if (offer?.['@type'] !== 'Offer' || typeof offer.name !== 'string' ||
            ['eligibleCustomerType', 'eligibleRegion', 'validFrom', 'validThrough', 'availabilityStarts',
             'availabilityEnds', 'eligibleQuantity', 'eligibleTransactionVolume', 'validForMemberTier']
              .some(key => key in offer)) continue;
        for (const spec of [offer.priceSpecification ?? []].flat()) {
          if (spec?.['@type'] !== 'UnitPriceSpecification' || spec.priceCurrency !== 'KRW' ||
              spec.priceType || spec.priceComponentType || spec.billingStart || spec.eligibleQuantity ||
              spec.validForMemberTier || spec.validThrough || spec.billingDuration) continue;
          const unit = spec.referenceQuantity;
          const cycle = {MON: 'monthly', ANN: 'yearly'}[unit?.unitCode];
          if (!cycle || Number(unit.value) !== 1 || spec.validFrom || spec.membershipPointsEarned) continue;
          const name = String(offer.name).trim();
          const plan = plans.get(name) ?? {id: 'offer-' + name, name, prices: {}};
          const value = won(spec.price);
          if (plan.prices[cycle] && plan.prices[cycle] !== value) throw new Error('중복 요금 충돌');
          plan.prices[cycle] = value;
          plans.set(name, plan);
        }
      }
    }
  }
  return [...plans.values()];
}

export function updatedService(service, source, raw, day) {
  const plans = new Map();
  for (const p of source.parse(raw)) {
    if (!p.name || p.name.length > 60 || !p.id || !Object.keys(p.prices).length) throw new Error('요금제 형식 오류');
    const old = plans.get(p.id);
    if (old && JSON.stringify(old) !== JSON.stringify(p)) throw new Error('중복 요금 충돌');
    plans.set(p.id, p);
  }
  if (!plans.size) throw new Error('확인 가능한 정기 요금 없음');
  // A missing row or column can be a partial response. Keep the last good table.
  for (const prior of service.plans) {
    if (!Object.keys(prior.prices).every(cycle => plans.get(prior.id)?.prices[cycle])) {
      throw new Error('기존 상품 또는 결제 주기가 사라져 검토 필요');
    }
  }
  return {...service, source: source.url, ...(source.note && {note: source.note}),
    collected: true, checkedAt: day, plans: [...plans.values()]};
}

async function loadOfficial(url) {
  const uri = new URL(url);
  if (uri.protocol !== 'https:') throw new Error('HTTPS 필요');
  const res = await fetch(uri, {signal: AbortSignal.timeout(15000), headers: {'Accept-Language': 'ko-KR,ko;q=0.9'}});
  if (!res.ok) throw new Error('HTTP ' + res.status);
  if (new URL(res.url).hostname.replace(/^www\./, '') !== uri.hostname.replace(/^www\./, '')) throw new Error('공식 출처 변경');
  const chunks = [];
  let size = 0;
  for await (const chunk of res.body) {
    size += chunk.length;
    if (size > 6000000) throw new Error('응답 크기 초과');
    chunks.push(chunk);
  }
  const encoding = /euc-kr/i.test(res.headers.get('content-type')) ? 'euc-kr' : 'utf-8';
  return new TextDecoder(encoding).decode(Buffer.concat(chunks));
}

export async function refresh(catalog, fetchPage = loadOfficial, day = new Intl.DateTimeFormat('sv-SE', {
  timeZone: 'Asia/Seoul', year: 'numeric', month: '2-digit', day: '2-digit',
}).format(new Date())) {
  if (catalog.schemaVersion !== 1 || !Array.isArray(catalog.services) || !catalog.services.length) throw new Error('지원하지 않는 카탈로그');
  const updated = [], pending = [];
  const targets = catalog.services.filter(s => s.collected || s.plans.length === 0);
  for (let i = 0; i < targets.length; i += 4) {
    await Promise.all(targets.slice(i, i + 4).map(async service => {
      const source = sources[service.id] ?? {url: service.source, parse: structuredPlans};
      try {
        const next = updatedService(service, source, await fetchPage(source.api ?? source.url), day);
        Object.assign(service, next);
        updated.push(service.id);
      } catch (error) {
        pending.push({id: service.id, reason: error.message});
      }
    }));
  }
  return {updated: updated.sort(), pending: pending.sort((a,b) => a.id.localeCompare(b.id))};
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [file, mode, seedPath] = process.argv.slice(2);
  if (!file || !['--write', '--preview'].includes(mode)) throw new Error('usage: refresh_catalog.mjs <catalog.json> --preview|--write');
  const catalog = JSON.parse(await readFile(file, 'utf8'));
  // An older live feed may predate the first verified snapshot shipped with the app.
  let seeded = 0;
  if (seedPath) {
    const seed = JSON.parse(await readFile(seedPath, 'utf8'));
    for (const service of catalog.services) {
      if (service.plans.length || service.collected) continue;
      const saved = seed.services.find(s => s.id === service.id && s.collected);
      if (!saved?.plans.length) continue;
      Object.assign(service, {plans: saved.plans, source: saved.source, checkedAt: saved.checkedAt, collected: true});
      if (saved.note) service.note = saved.note;
      seeded++;
    }
  }
  const result = await refresh(catalog);
  console.log(JSON.stringify(result));
  if (mode === '--preview') {
    for (const service of catalog.services.filter(s => result.updated.includes(s.id))) {
      const {id, source, note, checkedAt, plans} = service;
      console.log(JSON.stringify({id, source, note, checkedAt, plans}));
    }
  }
  if (!result.updated.length && !seeded) throw new Error('공식 요금표 확인 실패');
  if (mode === '--write') {
    const data = JSON.stringify(catalog, null, 2) + '\n';
    if (Buffer.byteLength(data) > 1000000) throw new Error('앱 카탈로그 크기 한도 초과');
    await writeFile(file + '.tmp', data);
    await rename(file + '.tmp', file);
  }
}
