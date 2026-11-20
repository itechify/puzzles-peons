// Global font objects. FONT_DEFS (generated from the client's Blizzard_Fonts_Shared XML by
// scripts/gen-fontdefs.mjs) gives file, height, flags, colour, shadow and justification; DEFS below is the older
// hand-written list, used only for names the XML does not define.
import { Font } from './regions.js';
import { FONT_DEFS } from './fontdefs.generated.js';

const FRIZ = 'Fonts\\FRIZQT__.TTF';
const ARIALN = 'Fonts\\ARIALN.TTF';
const MORPHEUS = 'Fonts\\MORPHEUS.TTF';
const GOLD = [1, 0.82, 0, 1];
const WHITE = [1, 1, 1, 1];
const GRAY = [0.5, 0.5, 0.5, 1];

const DEFS = [
  ['GameFontNormal', FRIZ, 12, '', GOLD], ['GameFontNormalSmall', FRIZ, 10, '', GOLD], ['GameFontNormalSmall2', FRIZ, 11, '', GOLD],
  ['GameFontNormalMed1', FRIZ, 13, '', GOLD], ['GameFontNormalMed2', FRIZ, 14, '', GOLD], ['GameFontNormalMed3', FRIZ, 15, '', GOLD],
  ['GameFontNormalLarge', FRIZ, 16, '', GOLD], ['GameFontNormalLarge2', FRIZ, 18, '', GOLD], ['GameFontNormalHuge', FRIZ, 20, '', GOLD],
  ['GameFontNormalHuge2', FRIZ, 24, '', GOLD], ['GameFontNormalHuge3', FRIZ, 28, '', GOLD], ['GameFontNormalOutline', FRIZ, 12, 'OUTLINE', GOLD],
  ['GameFontNormalLargeOutline', FRIZ, 16, 'OUTLINE', GOLD], ['GameFontNormalHugeOutline', FRIZ, 20, 'OUTLINE', GOLD],
  ['GameFontHighlight', FRIZ, 12, '', WHITE], ['GameFontHighlightSmall', FRIZ, 10, '', WHITE], ['GameFontHighlightSmall2', FRIZ, 11, '', WHITE],
  ['GameFontHighlightMedium', FRIZ, 14, '', WHITE], ['GameFontHighlightMed2', FRIZ, 14, '', WHITE], ['GameFontHighlightLarge', FRIZ, 16, '', WHITE],
  ['GameFontHighlightLarge2', FRIZ, 18, '', WHITE], ['GameFontHighlightHuge', FRIZ, 20, '', WHITE], ['GameFontHighlightHuge2', FRIZ, 24, '', WHITE],
  ['GameFontHighlightOutline', FRIZ, 12, 'OUTLINE', WHITE], ['GameFontHighlightSmallOutline', FRIZ, 10, 'OUTLINE', WHITE],
  ['GameFontHighlightLeft', FRIZ, 12, '', WHITE, 'LEFT'], ['GameFontHighlightSmallLeft', FRIZ, 10, '', WHITE, 'LEFT'], ['GameFontNormalLeft', FRIZ, 12, '', GOLD, 'LEFT'],
  ['GameFontDisable', FRIZ, 12, '', GRAY], ['GameFontDisableSmall', FRIZ, 10, '', GRAY], ['GameFontDisableLarge', FRIZ, 16, '', GRAY],
  ['GameFontWhite', FRIZ, 12, '', WHITE], ['GameFontWhiteSmall', FRIZ, 10, '', WHITE], ['GameFontBlack', FRIZ, 12, '', [0, 0, 0, 1]],
  ['GameFontBlackMedium', FRIZ, 14, '', [0, 0, 0, 1]], ['GameFontRed', FRIZ, 12, '', [1, 0.1, 0.1, 1]], ['GameFontRedSmall', FRIZ, 10, '', [1, 0.1, 0.1, 1]],
  ['GameFontRedLarge', FRIZ, 16, '', [1, 0.1, 0.1, 1]], ['GameFontGreen', FRIZ, 12, '', [0.1, 1, 0.1, 1]], ['GameFontGreenSmall', FRIZ, 10, '', [0.1, 1, 0.1, 1]],
  ['GameFontGreenLarge', FRIZ, 16, '', [0.1, 1, 0.1, 1]],
  ['NumberFontNormal', ARIALN, 14, 'OUTLINE', WHITE], ['NumberFontNormalSmall', ARIALN, 12, 'OUTLINE', WHITE], ['NumberFontNormalLarge', ARIALN, 16, 'OUTLINE', WHITE],
  ['NumberFontNormalHuge', ARIALN, 30, 'THICKOUTLINE', WHITE], ['NumberFontNormalYellow', ARIALN, 14, 'OUTLINE', [1, 1, 0, 1]], ['NumberFontNormalRight', ARIALN, 14, 'OUTLINE', WHITE, 'RIGHT'],
  ['NumberFont_Outline_Med', ARIALN, 13, 'OUTLINE', WHITE], ['NumberFont_Outline_Large', ARIALN, 16, 'OUTLINE', WHITE], ['NumberFont_Outline_Huge', ARIALN, 30, 'THICKOUTLINE', WHITE],
  ['NumberFont_Shadow_Small', ARIALN, 12, '', WHITE], ['NumberFont_Shadow_Med', ARIALN, 14, '', WHITE], ['NumberFont_Shadow_Large', ARIALN, 20, '', WHITE],
  ['GameTooltipText', FRIZ, 12, '', WHITE, 'LEFT'], ['GameTooltipTextSmall', FRIZ, 10, '', WHITE, 'LEFT'], ['GameTooltipHeaderText', FRIZ, 14, '', WHITE, 'LEFT'],
  ['ChatFontNormal', ARIALN, 14, '', WHITE, 'LEFT'], ['ChatFontSmall', ARIALN, 12, '', WHITE, 'LEFT'],
  ['SystemFont_Small', FRIZ, 10, '', WHITE], ['SystemFont_Med1', FRIZ, 12, '', WHITE], ['SystemFont_Med2', FRIZ, 13, '', WHITE], ['SystemFont_Med3', FRIZ, 14, '', WHITE],
  ['SystemFont_Large', FRIZ, 16, '', WHITE], ['SystemFont_Huge1', FRIZ, 20, '', WHITE], ['SystemFont_Huge2', FRIZ, 24, '', WHITE],
  ['SystemFont_Outline', FRIZ, 13, 'OUTLINE', WHITE], ['SystemFont_Shadow_Med1', FRIZ, 12, '', WHITE], ['SystemFont_Shadow_Large', FRIZ, 16, '', WHITE],
  ['SystemFont_Shadow_Huge1', FRIZ, 20, '', WHITE], ['SystemFont_Shadow_Huge3', FRIZ, 25, '', WHITE],
  ['QuestFont', FRIZ, 13, '', [0.18, 0.12, 0.06, 1], 'LEFT'], ['QuestFontNormalSmall', FRIZ, 12, '', [0.18, 0.12, 0.06, 1], 'LEFT'],
  ['QuestTitleFont', MORPHEUS, 18, '', [0.18, 0.12, 0.06, 1], 'LEFT'], ['QuestFont_Large', FRIZ, 15, '', [0.18, 0.12, 0.06, 1], 'LEFT'],
  ['QuestFont_Huge', MORPHEUS, 18, '', [0.18, 0.12, 0.06, 1], 'LEFT'], ['QuestFont_Super_Huge', MORPHEUS, 24, '', [1, 0.82, 0, 1]],
  ['Fancy16Font', MORPHEUS, 16, '', WHITE], ['Fancy18Font', MORPHEUS, 18, '', WHITE], ['Fancy20Font', MORPHEUS, 20, '', WHITE],
  ['Fancy22Font', MORPHEUS, 22, '', WHITE], ['Fancy24Font', MORPHEUS, 24, '', WHITE], ['Fancy27Font', MORPHEUS, 27, '', WHITE],
  ['Fancy30Font', MORPHEUS, 30, '', WHITE], ['Fancy32Font', MORPHEUS, 32, '', WHITE], ['Fancy40Font', MORPHEUS, 40, '', WHITE], ['Fancy48Font', MORPHEUS, 48, '', WHITE],
  ['DialogButtonNormalText', FRIZ, 12, '', GOLD], ['DialogButtonHighlightText', FRIZ, 12, '', WHITE],
  ['ObjectiveFont', FRIZ, 12, '', WHITE, 'LEFT'], ['ZoneTextFont', MORPHEUS, 102, 'THICKOUTLINE', [1, 0.9, 0.5, 1]], ['SubZoneTextFont', MORPHEUS, 26, 'THICKOUTLINE', [1, 0.9, 0.5, 1]],
  ['PVPInfoTextFont', FRIZ, 20, 'OUTLINE', WHITE], ['ErrorFont', FRIZ, 16, '', [1, 0.1, 0.1, 1]], ['CombatTextFont', FRIZ, 25, 'OUTLINE', WHITE],
];

export function createFonts(world) {
  const make = (name, font, size, flags, color, justifyH) => {
    const f = new Font(world, name, { font, size, flags, color: color.slice(), justifyH, shadowOffset: flags ? [0, 0] : [1, -1] });
    world.fonts.set(name, f);
    world.vm.setGlobal(name, f);
    return f;
  };
  for (const [name, [font, size, flags, color, shadowOffset, shadowColor, justifyH, justifyV, spacing]] of Object.entries(FONT_DEFS)) {
    const f = new Font(world, name, { font, size, flags, color: color.slice(), shadowOffset: shadowOffset.slice(), shadowColor: shadowColor.slice(), justifyH, justifyV });
    f.spacing = spacing || 0;
    world.fonts.set(name, f);
    world.vm.setGlobal(name, f);
  }
  for (const d of DEFS) if (!world.fonts.has(d[0])) make(...d);
  for (const n of [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 22, 24, 25, 27, 28, 30, 32, 36, 40, 46, 48, 52, 58, 64, 69, 72]) {
    if (!world.fonts.has(`Game${n}Font`)) make(`Game${n}Font`, FRIZ, n, '', WHITE);
    if (!world.fonts.has(`Game${n}Font_Shadow`)) make(`Game${n}Font_Shadow`, FRIZ, n, '', WHITE);
    if (!world.fonts.has(`Game${n}Font_Outline`)) make(`Game${n}Font_Outline`, FRIZ, n, 'OUTLINE', WHITE);
  }
}

export function createFontObject(world, name) {
  const f = new Font(world, name || null, { font: FRIZ, size: 12, color: WHITE.slice() });
  if (name) { world.fonts.set(name, f); world.vm.setGlobal(name, f); }
  return f;
}
