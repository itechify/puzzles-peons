// Built-in (FrameXML) templates the emulator knows. Anything else warns once and is ignored.
import { Frame, Button, CheckButton, Slider, EditBox, ScrollFrame, BackdropMethods } from './frames.js';
import { FontString } from './regions.js';

function needs(world, f, cls, tpl) {
  if (!(f instanceof cls)) {
    world.warnOnce(`tplType:${tpl}:${f.objectType}`, `Template '${tpl}' expects a ${cls.luaType} but was applied to a ${f.objectType}`);
    return false;
  }
  return true;
}

function fontString(world, parent, name, layer, font) {
  const fs = new FontString(world, name, parent, layer || 'ARTWORK');
  fs.fontObject = world.fontObject(font);
  if (name) world.vm.setGlobal(name, fs);
  return fs;
}

function closeButton(world, f) {
  f.skin = 'closeButton';
  if (!f.width) { f.width = 24; f.height = 24; }
  f.SetScript('OnClick', function closeParent(self) { if (self.parent) self.parent.Hide(); });
}

const TEMPLATES = {
  BackdropTemplate(world, f) {
    world.mixinFunctions(f, BackdropMethods);
  },
  TooltipBackdropTemplate(world, f) {
    world.mixinFunctions(f, BackdropMethods);
    f.backdrop = { info: { bgFile: 'Interface\\Tooltips\\UI-Tooltip-Background', edgeFile: 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize: 16, insets: { left: 4, right: 4, top: 4, bottom: 4 } }, color: [0.06, 0.06, 0.1, 0.92], borderColor: [0.6, 0.6, 0.6, 1] };
  },
  UIPanelButtonTemplate(world, f, tpl) {
    if (!needs(world, f, Button, tpl)) return;
    f.skin = 'panelButton';
    f.fonts.normal = world.fontObject('GameFontNormal');
    f.fonts.highlight = world.fontObject('GameFontHighlight');
    f.fonts.disabled = world.fontObject('GameFontDisable');
    f.ensureFontString();
    world.vm.setField(f, 'Text', f.fontString);
  },
  UIPanelCloseButton(world, f, tpl) { if (needs(world, f, Button, tpl)) closeButton(world, f); },
  UIPanelCloseButtonNoScripts(world, f, tpl) {
    if (!needs(world, f, Button, tpl)) return;
    f.skin = 'closeButton';
    if (!f.width) { f.width = 24; f.height = 24; }
  },
  UIPanelCloseButtonDefaultAnchors(world, f, tpl) {
    if (!needs(world, f, Button, tpl)) return;
    closeButton(world, f);
    f.SetPoint('TOPRIGHT', f.parent, 'TOPRIGHT', -1, -1);
  },
  UICheckButtonTemplate(world, f, tpl) {
    if (!needs(world, f, CheckButton, tpl)) return;
    f.skin = 'checkbox';
    if (!f.width) { f.width = 26; f.height = 26; }
    const t = fontString(world, f, f.name ? `${f.name}Text` : null, 'ARTWORK', 'GameFontHighlight');
    t.SetPoint('LEFT', f, 'RIGHT', 0, 1);
    world.vm.setField(f, 'Text', t);
    world.vm.setField(f, 'text', t);
  },
  OptionsSliderTemplate(world, f, tpl) {
    if (!needs(world, f, Slider, tpl)) return;
    f.skin = 'slider';
    f.orientation = 'HORIZONTAL';
    if (!f.width) { f.width = 144; f.height = 17; }
    f.SetThumbTexture('Interface\\Buttons\\UI-SliderBar-Button-Horizontal');
    f.thumb.width = 32; f.thumb.height = 32;
    const mk = (suffix, key, point, rel, x, y, font) => {
      const fs = fontString(world, f, f.name ? `${f.name}${suffix}` : null, 'ARTWORK', font);
      fs.SetPoint(point, f, rel, x, y);
      world.vm.setField(f, key, fs);
      return fs;
    };
    mk('Text', 'Text', 'BOTTOM', 'TOP', 0, 0, 'GameFontNormalSmall');
    mk('Low', 'Low', 'TOPLEFT', 'BOTTOMLEFT', -4, 3, 'GameFontHighlightSmall');
    mk('High', 'High', 'TOPRIGHT', 'BOTTOMRIGHT', 4, 3, 'GameFontHighlightSmall');
  },
  MinimalSliderTemplate(world, f, tpl) {
    if (!needs(world, f, Slider, tpl)) return;
    f.skin = 'slider'; f.orientation = 'HORIZONTAL';
    if (!f.width) { f.width = 200; f.height = 20; }
    f.SetThumbTexture('Interface\\Buttons\\UI-SliderBar-Button-Horizontal');
    f.thumb.width = 20; f.thumb.height = 20;
  },
  InputBoxTemplate(world, f, tpl) {
    if (!needs(world, f, EditBox, tpl)) return;
    f.skin = 'inputBox';
    f.fontObject = world.fontObject('ChatFontNormal');
    f.SetScript('OnEscapePressed', function clearFocus(self) { self.ClearFocus(); });
    f.SetScript('OnEditFocusLost', function lost() {});
  },
  InputBoxInstructionsTemplate(world, f, tpl) { TEMPLATES.InputBoxTemplate(world, f, tpl); },
  SearchBoxTemplate(world, f, tpl) { TEMPLATES.InputBoxTemplate(world, f, tpl); },
  UIPanelScrollFrameTemplate(world, f, tpl) {
    if (!needs(world, f, ScrollFrame, tpl)) return;
    world.warnOnce('scrollbar', `${tpl}: the emulator draws no scroll bar; mouse wheel scrolling works`);
    f.mouseWheelEnabled = true;
    f.SetScript('OnMouseWheel', function wheel(self, delta) {
      const max = self.GetVerticalScrollRange();
      self.SetVerticalScroll(Math.max(0, Math.min(max, self.vScroll - delta * 20)));
    });
  },
  ScrollFrameTemplate(world, f, tpl) { TEMPLATES.UIPanelScrollFrameTemplate(world, f, tpl); },
  BasicFrameTemplate(world, f, tpl, inset) {
    if (!needs(world, f, Frame, tpl)) return;
    f.skin = 'basicFrame';
    const title = fontString(world, f, null, 'OVERLAY', 'GameFontHighlight');
    title.SetPoint('TOP', f, 'TOP', 0, -5);
    world.vm.setField(f, 'TitleText', title);
    const close = world.createFrame('Button', f.name ? `${f.name}CloseButton` : null, f, 'UIPanelCloseButton');
    close.SetPoint('TOPRIGHT', f, 'TOPRIGHT', 2, 1);
    world.vm.setField(f, 'CloseButton', close);
    world.mixinFunctions(f, { SetTitle: (self, t) => title.SetText(t) });
    if (inset) {
      const i = world.createFrame('Frame', null, f);
      i.skin = 'inset';
      i.SetPoint('TOPLEFT', f, 'TOPLEFT', 4, -24);
      i.SetPoint('BOTTOMRIGHT', f, 'BOTTOMRIGHT', -4, 4);
      world.vm.setField(f, 'Inset', i);
    }
  },
  BasicFrameTemplateWithInset(world, f, tpl) { TEMPLATES.BasicFrameTemplate(world, f, tpl, true); },
  PortraitFrameTemplate(world, f, tpl) { TEMPLATES.BasicFrameTemplate(world, f, tpl, false); },
  ButtonFrameTemplate(world, f, tpl) { TEMPLATES.BasicFrameTemplate(world, f, tpl, true); },
  DefaultPanelTemplate(world, f, tpl) { TEMPLATES.BasicFrameTemplate(world, f, tpl, false); },
  DefaultPanelFlatTemplate(world, f, tpl) { TEMPLATES.BasicFrameTemplate(world, f, tpl, false); },
  InsetFrameTemplate(world, f) { f.skin = 'inset'; },
  GameTooltipTemplate() {},
  SharedTooltipTemplate() {},
};

export function applyTemplate(world, f, name) {
  const fn = TEMPLATES[name];
  if (!fn) {
    world.warnOnce(`tpl:${name}`, `Template '${name}' is not emulated (XML templates are not loaded); ignored`);
    return;
  }
  fn(world, f, name);
}
