import assert from 'node:assert/strict';
import { test } from 'node:test';
import { refresh, sources, structuredPlans, updatedService } from './refresh_catalog.mjs';

const day = '2026-12-08';
const ld = doc => `<script type="application/ld+json">${JSON.stringify(doc)}</script>`;
const offer = (name, price, unitCode = 'MON', extra = {}) => ({
  '@type': 'Offer', name,
  priceSpecification: {'@type': 'UnitPriceSpecification', priceCurrency: 'KRW', price,
    referenceQuantity: {value: 1, unitCode}, ...extra},
});

test('MYBOX 개인 요금표에서 용량별 월·연 가격을 읽는다', () => {
  const html = '<h2>개인용 MYBOX</h2><script>var x = "1TB 고정 월 1원 연 1원";</script>' +
    '<li><b>30GB</b> 고정 <span>월 1,650원</span> <span>연 16,500원</span></li>' +
    '<li><b>2TB</b>&nbsp;고정 월 19,800원 연 198,000원</li>';
  assert.deepEqual(sources.mybox.parse(html), [
    {id: '30gb', name: 'MYBOX+ 30GB', capacity: '30GB', prices: {monthly: 1650, yearly: 16500}},
    {id: '2tb', name: 'MYBOX+ 2TB', capacity: '2TB', prices: {monthly: 19800, yearly: 198000}},
  ]);
  assert.throws(() => sources.mybox.parse('<p>팀용 MYBOX</p>'), /개인용 상품표 없음/);
});

test('YES24 크레마클럽 요금제를 읽는다', () => {
  const html = '<dl><dt>스탠다드 55요금제 <em>월 5,500원</em></dt><dd>설명</dd>' +
    '<dt>이벤트 안내</dt><dt>프리미엄 99요금제 월 9,900원</dt></dl>';
  assert.deepEqual(sources.yes24.parse(html), [
    {id: 'plan-55', name: '스탠다드 55요금제', prices: {monthly: 5500}},
    {id: 'plan-99', name: '프리미엄 99요금제', prices: {monthly: 9900}},
  ]);
});

test('라프텔 결제 경로별 멤버십 요금을 읽고 미제공은 건너뛴다', () => {
  const body = '<table><tr><th>안내</th></tr></table>' +
    '<table><tr><th>멤버십</th><th>라프텔 웹사이트</th><th>Google 인앱</th><th>Apple 인앱</th></tr>' +
    '<tr><td>베이직</td><td>월 9,900원</td><td>월 11,650원</td><td>월 14,500원</td></tr>' +
    '<tr><td>프리미엄</td><td>월 14,900원</td><td>월 17,530원</td><td>미제공</td></tr></table>';
  const raw = JSON.stringify({article: {id: 6011122310671, draft: false, body}});
  const plans = sources.laftel.parse(raw);
  assert.equal(plans.length, 5);
  assert.deepEqual(plans[0], {id: '베이직-웹', name: '베이직 · 웹', prices: {monthly: 9900}});
  assert.ok(!plans.some(p => p.id === '프리미엄-App Store'));

  const draft = JSON.stringify({article: {id: 6011122310671, draft: true, body}});
  assert.throws(() => sources.laftel.parse(draft), /공식 요금 안내가 아님/);
  const odd = JSON.stringify({article: {id: 6011122310671, draft: false,
    body: body.replace('월 9,900원', '첫 달 무료')}});
  assert.throws(() => sources.laftel.parse(odd), /멤버십 월 요금 확인 필요/);
});

test('벅스는 자동결제 금액만 읽는다', () => {
  const html = '<div class="productItem__name"> <strong>무제한 듣기</strong></div>' +
    '<span class="productItem__subscriptionType">자동결제</span> <strong class="productItem__totalPrice">8,690원</strong>' +
    '<div class="productItem__name"><strong>30일 이용권</strong></div>' +
    '<span class="productItem__subscriptionType">1회 결제</span> <strong class="productItem__totalPrice">9,900원</strong>';
  assert.deepEqual(sources.bugs.parse(html), [{id: '무제한 듣기', name: '무제한 듣기', prices: {monthly: 8690}}]);
});

test('리디셀렉트와 Uber One 안내 문구를 읽는다', () => {
  assert.deepEqual(sources.ridiselect.parse('<p>국내 / 해외카드로 월 4,900원에 이용</p>'),
    [{id: 'domestic', name: '리디셀렉트 · 국내 카드', prices: {monthly: 4900}}]);
  assert.deepEqual(sources.uberone.parse('<p>월 4,990원 또는 연 49,900원</p>'),
    [{id: 'membership', name: 'Uber One', prices: {monthly: 4990, yearly: 49900}}]);
});

test('금액 형식이 이상하면 거부한다', () => {
  assert.throws(() => sources.ridiselect.parse('<p>국내 / 해외카드로 월 4,90,0원</p>'), /금액 형식 오류/);
  assert.throws(() => sources.uberone.parse('<p>월 0원 또는 연 1원</p>'), /금액 형식 오류/);
});

test('구조화 요금표는 조건 없는 원화 월·연 요금만 읽는다', () => {
  const html = ld({'@context': 'https://schema.org', '@graph': [
    {'@type': 'Service', offers: [
      offer('Pro', '10,000'),
      offer('Pro', '100,000', 'ANN'),
      offer('Student', '5,000', 'MON', {}),
      {...offer('Trial', '1,000'), validThrough: '2027-01-01'},
      offer('USD', '10', 'MON', {priceCurrency: 'USD'}),
      offer('Week', '3,000', 'WEE'),
      offer('Intro', '2,000', 'MON', {billingDuration: 3}),
    ]},
    {'@type': 'Product', offers: [offer('Device', '990,000')]},
  ]});
  assert.deepEqual(structuredPlans(html), [
    {id: 'offer-Pro', name: 'Pro', prices: {monthly: 10000, yearly: 100000}},
    {id: 'offer-Student', name: 'Student', prices: {monthly: 5000}},
  ]);
  const conflict = ld({'@type': 'Service', offers: [offer('Pro', '10,000'), offer('Pro', '11,000')]});
  assert.throws(() => structuredPlans(conflict), /중복 요금 충돌/);
  assert.deepEqual(structuredPlans('<p>가격 없음</p>'), []);
});

const service = (id, plans = [], extra = {}) => ({id, name: id, source: 'https://example.com/' + id, plans, ...extra});
const page = plans => plans.map(p => `<p>${p}</p>`).join('');
const fakeSource = {url: 'https://example.com/official', parse: raw =>
  Array.from(raw.matchAll(/<p>(\w+) (\d+)<\/p>/g), ([, id, price]) => ({id, name: id, prices: {monthly: Number(price)}}))};

test('새 요금제를 추가하고 출처와 확인일을 기록한다', () => {
  const prior = service('x', [{id: 'basic', name: 'basic', prices: {monthly: 1000}}], {collected: true, checkedAt: '2026-01-01'});
  const next = updatedService(prior, fakeSource, page(['basic 1100', 'max 3000']), day);
  assert.equal(next.checkedAt, day);
  assert.equal(next.source, fakeSource.url);
  assert.equal(next.collected, true);
  assert.deepEqual(next.plans.map(p => [p.id, p.prices.monthly]), [['basic', 1100], ['max', 3000]]);
});

test('기존 요금제나 결제 주기가 사라지면 갱신하지 않는다', () => {
  const prior = service('x', [{id: 'basic', name: 'basic', prices: {monthly: 1000}},
    {id: 'max', name: 'max', prices: {monthly: 3000}}], {collected: true});
  assert.throws(() => updatedService(prior, fakeSource, page(['basic 1100']), day), /검토 필요/);
  const yearly = service('x', [{id: 'basic', name: 'basic', prices: {monthly: 1000, yearly: 10000}}]);
  assert.throws(() => updatedService(yearly, fakeSource, page(['basic 1100']), day), /검토 필요/);
  assert.throws(() => updatedService(service('x'), fakeSource, '<p>없음</p>', day), /확인 가능한 정기 요금 없음/);
});

test('조회 실패한 서비스는 직전 요금표와 확인일을 유지한다', async () => {
  const kept = {id: 'mybox', name: 'MYBOX', source: sources.mybox.url, collected: true, checkedAt: '2026-11-01',
    plans: [{id: '30gb', name: 'MYBOX+ 30GB', capacity: '30GB', prices: {monthly: 1650, yearly: 16500}}]};
  const catalog = {schemaVersion: 1, services: [
    structuredClone(kept),
    service('fresh'),
    service('manual', [{id: 'p', name: 'p', prices: {monthly: 1}}]),
    service('broken'),
  ]};
  const requested = [];
  const result = await refresh(catalog, async url => {
    requested.push(url);
    if (url === sources.mybox.url) throw new Error('HTTP 503');
    if (url.endsWith('/fresh')) return ld({'@type': 'Service', offers: [offer('Plus', '7,900')]});
    return '<p>요금 정보 없음</p>';
  }, day);

  assert.deepEqual(result.updated, ['fresh']);
  assert.deepEqual(result.pending, [
    {id: 'broken', reason: '확인 가능한 정기 요금 없음'},
    {id: 'mybox', reason: 'HTTP 503'},
  ]);
  assert.ok(!requested.some(url => url.endsWith('/manual')), '수동 관리 요금표는 조회하지 않는다');
  assert.deepEqual(catalog.services[0], kept);
  assert.deepEqual(catalog.services[1].plans, [{id: 'offer-Plus', name: 'Plus', prices: {monthly: 7900}}]);
  assert.equal(catalog.services[1].checkedAt, day);
  assert.deepEqual(catalog.services[3], service('broken'));
});

test('지원하지 않는 카탈로그는 거부한다', async () => {
  await assert.rejects(refresh({schemaVersion: 2, services: [service('x')]}, async () => '', day), /지원하지 않는 카탈로그/);
  await assert.rejects(refresh({schemaVersion: 1, services: []}, async () => '', day), /지원하지 않는 카탈로그/);
});
