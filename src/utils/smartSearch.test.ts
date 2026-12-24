import test from 'node:test';
import assert from 'node:assert/strict';
import { INITIAL_UNIVERSITIES } from '../data/mockData.ts';
import { INTERNATIONAL_UNIVERSITIES } from '../data/internationalUniversities.ts';
import {
  normalizeUniversitySearchText,
  generateAutoUniversityAcronyms,
  getUniversitySearchAliases,
  scoreUniversitySearchMatch,
  filterUniversities
} from './matching.ts';

test('Swarrnim Startup & Innovation University and DIT University exist with complete metadata and aliases', () => {
  const swarrnim = INITIAL_UNIVERSITIES.find((u) => u.id === 'uni-swarrnim-gandhinagar');
  assert.ok(swarrnim, 'Expected Swarrnim Startup & Innovation University in INITIAL_UNIVERSITIES');
  assert.equal(swarrnim!.city, 'Gandhinagar');
  assert.equal(swarrnim!.state, 'Gujarat');
  assert.equal(swarrnim!.countryCode, 'IN');
  assert.ok(swarrnim!.courses.length >= 5, 'Expected multiple courses for Swarrnim');
  assert.ok(swarrnim!.aliases?.includes('SSIU'));
  assert.ok(swarrnim!.aliases?.includes('Swarrnim'));
  assert.ok(swarrnim!.shortNames?.includes('SSIU'));
  assert.equal(Boolean(swarrnim!.isFeatured), false, 'Seed records must default isFeatured=false');

  const dit = INITIAL_UNIVERSITIES.find((u) => u.id === 'uni-dit-dehradun');
  assert.ok(dit, 'Expected DIT University in INITIAL_UNIVERSITIES');
  assert.equal(dit!.city, 'Dehradun');
  assert.equal(dit!.state, 'Uttarakhand');
  assert.equal(dit!.naacGrade, 'A');
  assert.ok(dit!.aliases?.includes('DIT'));
  assert.ok(dit!.aliases?.includes('DITU'));
  assert.ok(dit!.shortNames?.includes('DIT'));
  assert.equal(Boolean(dit!.isFeatured), false, 'Seed records must default isFeatured=false');
});

test('Every university record in INITIAL_UNIVERSITIES has populated aliases and shortNames arrays', () => {
  assert.ok(INITIAL_UNIVERSITIES.length > 0);
  for (const uni of INITIAL_UNIVERSITIES) {
    assert.ok(Array.isArray(uni.aliases) && uni.aliases.length > 0, `Missing aliases on ${uni.id}`);
    assert.ok(Array.isArray(uni.shortNames) && uni.shortNames.length > 0, `Missing shortNames on ${uni.id}`);
  }
});

test('Search normalization treats M.I.T, M.I.T., mit, and MIT identically', () => {
  assert.equal(normalizeUniversitySearchText('M.I.T'), 'mit');
  assert.equal(normalizeUniversitySearchText('M.I.T.'), 'mit');
  assert.equal(normalizeUniversitySearchText('  MIT  '), 'mit');
  assert.equal(normalizeUniversitySearchText('S.S.I.U.'), 'ssiu');
  assert.equal(normalizeUniversitySearchText('Swarrnim Startup & Innovation University'), 'swarrnim startup innovation university');

  const combined = [...INITIAL_UNIVERSITIES, ...INTERNATIONAL_UNIVERSITIES];
  const variants = ['M.I.T', 'M.I.T.', 'mit', 'MIT'];
  const baseline = combined
    .map((u) => ({ id: u.id, score: scoreUniversitySearchMatch(u, variants[0]) }))
    .filter((x) => x.score > 0)
    .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id));

  assert.ok(baseline.length > 0, 'Expected MIT queries to match at least one university');
  for (const v of variants.slice(1)) {
    const result = combined
      .map((u) => ({ id: u.id, score: scoreUniversitySearchMatch(u, v) }))
      .filter((x) => x.score > 0)
      .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id));
    assert.deepEqual(result, baseline, `Variant "${v}" should return identical results to "${variants[0]}"`);
  }
});

test('Auto-generated acronyms and aliases match SSIU, Swarrnim, DIT, DITU, LPU, VIT, SRM, CU, KIIT at top', () => {
  const swarrnimAcronyms = generateAutoUniversityAcronyms({
    name: 'Swarrnim Startup & Innovation University',
    shortName: 'SSIU Gandhinagar'
  });
  assert.ok(swarrnimAcronyms.includes('ssiu'), `Expected auto-acronym "ssiu", got ${swarrnimAcronyms.join(', ')}`);

  const ditAcronyms = generateAutoUniversityAcronyms({
    name: 'DIT University',
    shortName: 'DIT Dehradun'
  });
  assert.ok(ditAcronyms.includes('dit'), `Expected auto-acronym "dit", got ${ditAcronyms.join(', ')}`);
  assert.ok(ditAcronyms.includes('ditu'), `Expected auto-acronym "ditu", got ${ditAcronyms.join(', ')}`);

  const pairs: Array<[string, string]> = [
    ['SSIU', 'uni-swarrnim-gandhinagar'],
    ['S.S.I.U.', 'uni-swarrnim-gandhinagar'],
    ['Swarrnim', 'uni-swarrnim-gandhinagar'],
    ['DIT', 'uni-dit-dehradun'],
    ['D.I.T.', 'uni-dit-dehradun'],
    ['DITU', 'uni-dit-dehradun'],
    ['LPU', 'uni-lpu-punjab'],
    ['VIT', 'uni-vit-vellore'],
    ['SRM', 'uni-srm-chennai'],
    ['CU', 'uni-chandigarh-cu'],
    ['KIIT', 'uni-kiit-bhubaneswar']
  ];

  for (const [query, expectedId] of pairs) {
    const res = filterUniversities(INITIAL_UNIVERSITIES, { search: query });
    assert.ok(res.length > 0, `Expected results for "${query}"`);
    assert.equal(res[0].id, expectedId, `Expected "${query}" to rank ${expectedId} first, got ${res[0].id}`);
  }
});

test('City, state, and fuzzy typo queries match Swarrnim and DIT correctly with proper ranking order', () => {
  const gandhinagarRes = filterUniversities(INITIAL_UNIVERSITIES, { search: 'Gandhinagar' });
  assert.ok(gandhinagarRes.some((u) => u.id === 'uni-swarrnim-gandhinagar'));

  const gujaratRes = filterUniversities(INITIAL_UNIVERSITIES, { search: 'Gujarat' });
  assert.ok(gujaratRes.some((u) => u.id === 'uni-swarrnim-gandhinagar'));

  const swarrnimUni = INITIAL_UNIVERSITIES.find((u) => u.id === 'uni-swarrnim-gandhinagar')!;
  const exactScore = scoreUniversitySearchMatch(swarrnimUni, 'SSIU');
  const startsWithScore = scoreUniversitySearchMatch(swarrnimUni, 'Swarr');
  const partialScore = scoreUniversitySearchMatch(swarrnimUni, 'Innovation');
  const fuzzyScore = scoreUniversitySearchMatch(swarrnimUni, 'Swarnim'); // 1 missing 'r'

  assert.ok(exactScore > startsWithScore, `Expected exact (${exactScore}) > startsWith (${startsWithScore})`);
  assert.ok(startsWithScore >= partialScore, `Expected startsWith (${startsWithScore}) >= partial (${partialScore})`);
  assert.ok(partialScore > fuzzyScore, `Expected partial (${partialScore}) > fuzzy (${fuzzyScore})`);
  assert.ok(fuzzyScore > 0, 'Expected 1-edit typo "Swarnim" to still match Swarrnim');

  // Verify international MIT university exposes mit alias
  const mitIntl = INTERNATIONAL_UNIVERSITIES.find((u) => u.id === 'intl-us-mit');
  if (mitIntl) {
    const mitAliases = getUniversitySearchAliases(mitIntl);
    assert.ok(mitAliases.includes('mit'), 'Expected intl-us-mit to have "mit" alias');
  }
});
