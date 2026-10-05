#!/usr/bin/env node
// check-xcstrings.mjs — localization gate for Embr (Soren `l10n` suite).
//
// Fails (exit 1) when:
//   1. any key in Embr/Localizable.xcstrings that should be translated lacks a
//      `translated` string for one of the 8 shipped non-English locales
//      (including every plural/device variation);
//   2. a translation's format specifiers (%@, %lld, %1$@, %.2f …) differ from
//      the source string's — the classic positional-specifier crash;
//   3. the catalog is not a member of all four targets that show text
//      (Embr, EmbrWatch, EmbrWidgets, EmbrWatchWidgets) in project.pbxproj;
//   4. a shipped locale is missing from the project's knownRegions.
//
// Usage: node scripts/check-xcstrings.mjs [path/to/repo]

import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = process.argv[2] ?? join(dirname(fileURLToPath(import.meta.url)), '..');
const LOCALES = ['zh-Hans', 'ja', 'de', 'fr', 'es', 'ko', 'pt-BR', 'it'];
const SHIPPED = ['en', ...LOCALES];
const TEXT_TARGETS = ['EmbrWatch', 'EmbrWidgets', 'EmbrWatchWidgets'];

const errors = [];
const catalog = JSON.parse(readFileSync(join(root, 'Embr/Localizable.xcstrings'), 'utf8'));
const source = catalog.sourceLanguage ?? 'en';

// %[n$][flags][width][.precision][length]conversion, excluding "%%".
const SPEC = /%(?:(\d+)\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|z|t|j|L)?([@dDiuUxXoOfeEgGcCsSpaA])/g;
function specifiers(text) {
  const out = [];
  for (const m of text.replaceAll('%%', '').matchAll(SPEC)) {
    // Normalise integer widths: %d, %ld, %lld are interchangeable for review purposes.
    const conv = 'dDiuU'.includes(m[2]) ? 'd' : m[2];
    out.push(conv);
  }
  return out.sort().join(',');
}

// Every leaf stringUnit under a localization (plain, or nested variations).
function leaves(entry, path = []) {
  if (!entry || typeof entry !== 'object') return [];
  if (entry.stringUnit) return [{ path: path.join('/'), unit: entry.stringUnit }];
  const out = [];
  if (entry.variations) {
    for (const [kind, cases] of Object.entries(entry.variations)) {
      for (const [name, sub] of Object.entries(cases)) out.push(...leaves(sub, [...path, kind, name]));
    }
  }
  return out;
}

let checked = 0;
for (const [key, value] of Object.entries(catalog.strings)) {
  if (value.shouldTranslate === false || key.trim() === '') continue;
  checked++;
  const locs = value.localizations ?? {};
  const sourceLeaves = leaves(locs[source]);
  const sourceSpec = specifiers(sourceLeaves[0]?.unit.value ?? key);
  for (const loc of LOCALES) {
    const ls = leaves(locs[loc]);
    if (ls.length === 0) {
      errors.push(`[missing] ${loc}: ${JSON.stringify(key)}`);
      continue;
    }
    for (const { path, unit } of ls) {
      const where = `${loc}${path ? ' ' + path : ''}: ${JSON.stringify(key)}`;
      if (unit.state !== 'translated') errors.push(`[state=${unit.state}] ${where}`);
      if (!unit.value || !unit.value.trim()) errors.push(`[empty] ${where}`);
      else if (specifiers(unit.value) !== sourceSpec) {
        errors.push(`[specifiers ${sourceSpec || 'none'} → ${specifiers(unit.value) || 'none'}] ${where}`);
      }
    }
  }
}

// Target membership. The catalog lives in the Embr folder (synchronized root
// group of the Embr target); the other three targets get it through
// membershipExceptions on that folder.
const pbx = readFileSync(join(root, 'Embr.xcodeproj/project.pbxproj'), 'utf8');
for (const target of TEXT_TARGETS) {
  const re = new RegExp(`Exceptions for "Embr" folder in "${target}" target \\*/ = \\{[^}]*membershipExceptions = \\(([^)]*)\\)`, 's');
  const m = pbx.match(re);
  if (!m || !m[1].includes('Localizable.xcstrings')) errors.push(`[membership] Localizable.xcstrings is not in the ${target} target`);
}
const own = pbx.match(/Exceptions for "Embr" folder in "Embr" target \*\/ = \{[^}]*membershipExceptions = \(([^)]*)\)/s);
if (own && own[1].includes('Localizable.xcstrings')) errors.push('[membership] Localizable.xcstrings is excluded from the Embr app target');

const regions = pbx.match(/knownRegions = \(([^)]*)\)/s)?.[1] ?? '';
for (const loc of SHIPPED) {
  if (!regions.replaceAll('"', '').split(/[\s,]+/).includes(loc)) errors.push(`[knownRegions] ${loc} missing`);
}

if (errors.length) {
  console.error(`✗ Localizable.xcstrings: ${errors.length} problem(s) across ${checked} keys`);
  for (const e of errors.slice(0, 200)) console.error('  ' + e);
  process.exit(1);
}
console.log(`✓ Localizable.xcstrings: ${checked} keys × ${LOCALES.length} locales translated, specifiers consistent, in all 4 targets`);
