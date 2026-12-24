import test from 'node:test';
import assert from 'node:assert/strict';
import {
  parseBooleanFlag,
  resolveUniversityFeaturedFlag,
  mergeFeaturedWithSupabaseUniversities
} from './platformEnhancements';
import { paginateAndFilterUniversities } from './performanceOptimization';
import { resolveApiBaseUrl, apiUrl } from './apiConfig';
import { INITIAL_UNIVERSITIES } from '../data/mockData';

test('parseBooleanFlag safely handles booleans, strings, numbers, and empty values', () => {
  assert.equal(parseBooleanFlag(true), true);
  assert.equal(parseBooleanFlag('true'), true);
  assert.equal(parseBooleanFlag('TRUE'), true);
  assert.equal(parseBooleanFlag(1), true);
  assert.equal(parseBooleanFlag('1'), true);

  assert.equal(parseBooleanFlag(false), false);
  assert.equal(parseBooleanFlag('false'), false);
  assert.equal(parseBooleanFlag(0), false);
  assert.equal(parseBooleanFlag('0'), false);

  assert.equal(parseBooleanFlag(undefined), undefined);
  assert.equal(parseBooleanFlag(null), undefined);
  assert.equal(parseBooleanFlag('maybe'), undefined);
});

test('resolveUniversityFeaturedFlag preserves featured universities when unrelated overrides exist', () => {
  const featuredUni = {
    id: 'uni-feat-1',
    name: 'Test Featured University',
    isFeatured: true
  };
  const snakeFeaturedUni = {
    id: 'uni-feat-2',
    name: 'Snake Featured University',
    is_featured: 'true' as unknown as boolean
  };

  // No override for this specific university -> must stay featured!
  assert.equal(resolveUniversityFeaturedFlag(featuredUni, undefined), true);
  assert.equal(resolveUniversityFeaturedFlag(snakeFeaturedUni, null), true);

  // Explicit override turning it off -> must become false
  assert.equal(resolveUniversityFeaturedFlag(featuredUni, { isFeatured: false }), false);

  // Explicit override turning a non-featured university on -> must become true
  assert.equal(
    resolveUniversityFeaturedFlag({ id: 'uni-std', isFeatured: false }, { isFeatured: true }),
    true
  );
});

test('mergeFeaturedWithSupabaseUniversities preserves is_featured boolean and string flags without updatedBy/featuredAt', () => {
  const merged = mergeFeaturedWithSupabaseUniversities([], [
    { id: 'supa-a', name: 'Alpha Campus', location: 'Delhi', is_featured: true },
    { id: 'supa-b', name: 'Beta Campus', location: 'Pune', is_featured: 'true' as unknown as boolean },
    { id: 'supa-c', name: 'Gamma Campus', location: 'Mumbai', is_featured: false }
  ]);

  const alpha = merged.find((u) => u.id === 'supa-a');
  const beta = merged.find((u) => u.id === 'supa-b');
  const gamma = merged.find((u) => u.id === 'supa-c');

  assert.equal(alpha?.isFeatured, true);
  assert.equal(beta?.isFeatured, true);
  assert.equal(gamma?.isFeatured, false);

  const featuredPage = paginateAndFilterUniversities(merged, { featured: true, limit: 15 });
  assert.equal(featuredPage.total, 2);
});

test('seed INITIAL_UNIVERSITIES still defaults to 0 hardcoded featured universities', () => {
  const count = INITIAL_UNIVERSITIES.filter((u) => Boolean(u.isFeatured)).length;
  assert.equal(count, 0);
});

test('apiConfig resolves same-origin and explicit backend base URLs cleanly', () => {
  assert.equal(resolveApiBaseUrl(''), '');
  assert.equal(resolveApiBaseUrl('   '), '');
  assert.equal(resolveApiBaseUrl('https://api.unikhoj.com///'), 'https://api.unikhoj.com');
  assert.equal(resolveApiBaseUrl('invalid-relative-path'), '');

  assert.equal(apiUrl('/api/stories', ''), '/api/stories');
  assert.equal(apiUrl('api/stories', ''), '/api/stories');
  assert.equal(apiUrl('/api/stories', 'https://api.unikhoj.com/'), 'https://api.unikhoj.com/api/stories');
});
