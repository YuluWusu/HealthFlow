import test from 'node:test';
import assert from 'node:assert/strict';
import { usdaProxy } from './usda.mjs';

test('Local startup without credentials uses the public demo on the server', async t => {
  const server = usdaProxy(undefined, async url => {
    assert.equal(new URL(url).searchParams.get('api_key'), 'DEMO_KEY');
    return Response.json({ foods: [] });
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  const res = await fetch('http://127.0.0.1:' + server.address().port + '/api/usda/search?query=rice');
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { foods: [] });
});

test('Local proxy validates input, uses server credentials and returns only foods', async t => {
  const server = usdaProxy('test-only', async url => {
    const upstream = new URL(url);
    assert.equal(upstream.hostname, 'api.nal.usda.gov');
    assert.equal(upstream.searchParams.get('api_key'), 'test-only');
    assert.equal(upstream.searchParams.get('query'), 'rice');
    return Response.json({ foods: [{ fdcId: 1, description: 'Rice' }], debug: url });
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  const url = 'http://127.0.0.1:' + server.address().port + '/api/v1/usda/foods/search';
  assert.equal((await fetch(url)).status, 400);
  assert.equal((await fetch(url + '?query=rice&api_key=ignored')).status, 400);
  const res = await fetch(url + '?query=rice');
  assert.deepEqual(await res.json(), { foods: [{ fdcId: 1, description: 'Rice', foodNutrients: [] }] });
});
