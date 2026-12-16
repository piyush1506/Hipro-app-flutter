const prisma = require('../prisma');

function cleanCityName(raw) {
  if (raw === null || raw === undefined) return '';
  return String(raw).trim().replace(/\s+/g, ' ');
}

/**
 * Resolves a raw city input against the City master table (case-insensitive).
 * Returns { name, id, all, exists } where name is the canonical DB spelling.
 */
async function resolveCity(raw) {
  const cleaned = cleanCityName(raw);
  if (!cleaned) return { name: '', id: null, all: false, exists: false };
  if (cleaned.toLowerCase() === 'all') {
    return { name: 'All', id: null, all: true, exists: false };
  }
  try {
    const city = await prisma.city.findFirst({
      where: { name: { equals: cleaned, mode: 'insensitive' } },
      select: { id: true, name: true },
    });
    if (city) return { name: city.name, id: city.id, all: false, exists: true };
  } catch (err) {
    console.warn('City lookup warning:', err.message);
  }
  return { name: cleaned, id: null, all: false, exists: false };
}

/**
 * Resolves an array (or comma-separated string) of city names into canonical
 * City table spellings. Unknown entries are kept as trimmed input.
 */
async function resolveCityList(raw) {
  let list = [];
  if (Array.isArray(raw)) list = raw;
  else if (typeof raw === 'string' && raw.trim()) {
    list = raw.split(',').map((s) => s.trim());
  }
  const names = [];
  for (const item of list) {
    const resolved = await resolveCity(item);
    if (!resolved.name || resolved.all) continue;
    if (!names.some((n) => n.toLowerCase() === resolved.name.toLowerCase())) {
      names.push(resolved.name);
    }
  }
  return names;
}

/**
 * Checks whether a record's cities array applies to the requested city.
 * Empty arrays mean "available everywhere".
 */
function cityMatches(cities, cityName) {
  if (!Array.isArray(cities) || cities.length === 0) return true;
  if (!cityName) return true;
  const target = cleanCityName(cityName).toLowerCase();
  if (!target || target === 'all') return true;
  return cities.some((c) => cleanCityName(c).toLowerCase() === target);
}

module.exports = {
  cleanCityName,
  resolveCity,
  resolveCityList,
  cityMatches,
};
