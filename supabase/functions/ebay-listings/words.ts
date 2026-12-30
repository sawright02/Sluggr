// Words that tell cards apart in listings' titles, all as fold in listings.ts
// leaves them.

// Words that mark a parallel or other version of the base card.
export const notBaseCard = [
  'gold',
  'refractor',
  'logofractor',
  'superfractor',
  'parallel',
  'variation',
  'printing plate',
  'sparkle',
  'rainbow',
  'foil',
  'diamond',
  'anniversary',
  'cognac',
  'platinum',
  'chrome',
  'mini',
  'sapphire',
  'vintage stock',
  'independence day',
  'camo',
];
// Words that mark more than one card, or not the original card: lots,
// reprints, and later sets that reuse old designs such as Topps Project 2020.
export const notOneRealCard = [
  'lot',
  'reprint',
  'custom',
  'digital',
  'rp',
  'facsimile',
  'replica',
  'novelty',
  'aceo',
  'project',
  'project70',
  'archives',
  // Large copies, which sell for a tenth of the price.
  'oversized',
  'oversize',
  'jumbo',
  'box topper',
  // A whole set, titled with the card people want most.
  'complete',
];

// Signed copies are priced apart, and their grade is often the autograph's, as
// in "Authentic PSA 10 Auto".
export const signedWords = ['auto', 'autograph', 'autographed', 'signed', 'signature'];

/**
 * Football and other Panini inserts, as they are saved: a card's variant. Many
 * are numbered from 1, as the base cards are, so only the name tells a
 * Downtown #8 from the base #8, at a hundredth of the price.
 */
export const insertNames = [
  'Action All Pros',
  'Blank Slate',
  'Bomb Squad',
  'Catalysts',
  'Color Blast',
  'Craftsmen',
  'Crunch Time',
  'Dominators',
  'Downtown',
  'Elite Series',
  'Emergent',
  'Explosive',
  'Fireworks',
  'Genesis',
  'Gridiron Kings',
  'Jersey Kings',
  'Kaboom',
  'Legends of the Fall',
  'Light It Up',
  'Magicians',
  'Manga',
  'Micro Mosaic',
  'My House',
  'Night Moves',
  'Portals',
  'Prizm Break',
  'Production Line',
  'Retro Series',
  'Rookie Gridiron Kings',
  'Rookie Kings',
  'Stained Glass',
  'Super Bowl Downtown',
  'The Rookies',
  'Throwback',
  'Unleashed',
  'Uptown',
  'Uptowns',
  'Vortex',
  'White Hot Rookies',
  'Zero Gravity',
];

/**
 * Words from the names of sets. One the title has but the set found lacks
 * means the card is from some other set, as "Chrome" does for Topps.
 */
export const setWords = [
  'absolute',
  'allen',
  'best',
  'bowman',
  'chrome',
  'chronicles',
  'club',
  'contenders',
  'cosmic',
  'debut',
  'donruss',
  'draft',
  'finest',
  'fleer',
  'gallery',
  'ginter',
  'heritage',
  'holiday',
  'illusions',
  'immaculate',
  'inception',
  'leaf',
  'luminance',
  'mosaic',
  'museum',
  'national treasures',
  'now',
  'obsidian',
  'opening',
  'optic',
  'origins',
  'phoenix',
  'platinum',
  'prestige',
  'prizm',
  'sapphire',
  'score',
  'select',
  'sp',
  'spectra',
  'stadium',
  'sterling',
  'tek',
  'topps',
  'traded',
  'tribute',
  'ultra',
  'update',
  'upper',
];

/** Words for parallels and inserts, beyond those in [notBaseCard]. */
export const variantWords = [
  ...notBaseCard,
  ...insertNames.map((name) => name.toLowerCase()),
  'aqua',
  'atomic',
  'black',
  'blue',
  'bronze',
  'checkerboard',
  'crackle',
  'cracked ice',
  'die cut',
  'disco',
  'fast break',
  'green',
  'holo',
  'hyper',
  'laser',
  'lava',
  'lazer',
  'mojo',
  'negative',
  'neon',
  'no huddle',
  'orange',
  'pink',
  'press proof',
  'prism',
  'pulsar',
  'purple',
  'pyramids',
  'reactive',
  'red',
  'scope',
  'shimmer',
  'silver',
  'snakeskin',
  'speckle',
  'ssp',
  'teal',
  'tie dye',
  'variations',
  'velocity',
  'wave',
  'white',
  'xfractor',
  'yellow',
  'zebra',
];

/** Teams and places whose names have colors in them. */
export const teams = /\b(red sox|white sox|blue jays|green bay|red raiders)\b/g;

/** A print run: "/99", "25/99", "1/1". */
export const printRun = /\/\s?\d{1,4}(?!\d)/;

/** Set names that are also everyday words in titles. */
export const vagueSetWords = ['now', 'score', 'select', 'sp', 'topps'];

/** Phrases with a parallel's color in them that don't mark a parallel. */
export const notParallels =
  /\b(black label|gold label|gold glove|silver slugger|white whale)\b/g;
