# The states that were still missing, and the tight layouts in Russian.
# Every sentence is the app's own (ClipboardPane, Translator, TranslateLayout, LyricsStage,
# UpdatePresentation, ru.lproj) unless the caption says it is new copy.
from b_settings import *
oh = 316
def pill_btn(t, primary=False): return f'<span style="height: 24px; padding: 0 12px; border-radius: 12px; background: {ACCENT if primary else W(.16)}; display: inline-flex; align-items: center; font-size: 12px; font-weight: 600; color: #fff; white-space: nowrap">{t}</span>'
SPIN = f'<svg width="16" height="16" viewBox="0 0 16 16" aria-label="in progress"><circle cx="8" cy="8" r="6" fill="none" stroke="{W(.2)}" stroke-width="2"/><path d="M8 2a6 6 0 0 1 6 6" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/></svg>'

# ---------------------------------------------------------------- Clipboard
def clip_controls(query=None):
    q = (f'<span style="flex: 1; font-size: 13px; color: {W(.9)}">{query}</span>{G("closeCircleFilled", 14, "#fff", .5)}' if query else f'<span style="font-size: 13px; color: {W(.5)}">Search</span>')
    s = ab(sh+16, 46, 270, 28, f'<div style="width: 270px; height: 28px; border-radius: 8px; background: {W(.10)}; display: flex; align-items: center; gap: 6px; padding: 0 8px; box-sizing: border-box">{G("search", 14, "#fff", .5)}{q}</div>')
    s += ab(sh+298, 46, bw-16-298, 28, f'<div style="height: 28px; border-radius: 8px; background: {W(.08)}; display: flex; align-items: center; padding: 2px; box-sizing: border-box; gap: 2px">' + ''.join(f'<span style="flex: 1; height: 24px; border-radius: 6px; display: flex; align-items: center; justify-content: center; font-size: 12px; font-weight: 500; {"background: " + W(.26) + ";" if i==0 else "color: " + W(.6)}">{t}</span>' for i, t in enumerate(['All','Text','Links','Images'])) + '</div>')
    return s
# off: the empty pattern with its one action
oh_ = 212
inner = header(bw, sh, 'clipboardListFilled', 'Clipboard')
inner += ab(sh, 58, bw, 130, f'<div style="display: flex; flex-direction: column; align-items: center; gap: 6px">{G("clipboardListFilled", 30, "#fff", .35)}<span style="margin-top: 4px; font-size: 13px; font-weight: 600; color: {W(.85)}">Clipboard History</span><span style="font-size: 12px; color: {W(FLOOR)}">Clipboard history is off in Settings.</span><span style="margin-top: 8px">{pill_btn("Turn On")}</span></div>')
inner += DOTS(ow, oh_, 2)
board('PanelClipboardOff.dc.html', 'Clipboard, history off', 760, 268, ow, oh_, 34, 44, inner,
  'Clipboard History is off: the empty pattern (glyph 30 at 0.35, title, one line) with its one action, Turn On, 24 tall, which switches the setting without a trip to Settings. Nothing is read from the pasteboard while it is off. No search row: there is nothing to search.' + TGT + ' The app shows this in a panel 316 tall.')
# blocked: macOS refuses the read
inner = header(bw, sh, 'clipboardListFilled', 'Clipboard') + clip_controls()
inner += ab(sh+16, 82, bw-32, 40, f'<div style="height: 40px; border-radius: 9px; background: rgba(255,159,10,0.14); display: flex; align-items: center; gap: 8px; padding: 0 6px 0 10px; box-sizing: border-box">{G("warning", 16, ORANGE)}<span style="flex: 1; font-size: 12px; line-height: 15px; font-weight: 500; color: {W(.9)}">macOS is not letting Isla read what you copy, so nothing new is kept.</span>{pill_btn("Open Privacy Settings")}</div>')
for i, (g, t, d, a) in enumerate([('link','github.com/ctimothe/isla-mac','Safari','2h'),('documentText','Meeting notes for Thursday','48 characters','3h'),('photo','Image','1280 × 800','5h'),('documentText','Где ближайшая станция?','Notes','1d')]):
    inner += ab(sh+16, 130 + i*34, bw-32, 30, clip_row(bw-32, g, t, d, a))
inner += DOTS(ow, oh, 2)
board('PanelClipboardBlocked.dc.html', 'Clipboard, macOS blocks reading', 760, 372, ow, oh, 34, 44, inner,
  'macOS refuses Isla the pasteboard (the paste permission of macOS 15.4 and later): a 40 pt bar in warning orange at 0.14 under the search row says so in the app\'s sentence and offers the one way out, Open Privacy Settings. What was kept before stays listed under it. The bar leaves when the permission returns.' + TGT + ' The app draws the bar with a raised-hand symbol, which Hugeicons\' set here lacks; the warning triangle stands in.')
# no results
inner = header(bw, sh, 'clipboardListFilled', 'Clipboard') + clip_controls('invoice')
inner += ab(sh, 150, bw, 60, f'<div style="display: flex; flex-direction: column; align-items: center; gap: 6px">{G("search", 26, "#fff", .35)}<span style="font-size: 13px; font-weight: 600; color: {W(.85)}">No Results for “invoice”</span></div>')
inner += DOTS(ow, oh, 2)
board('PanelClipboardNoResults.dc.html', 'Clipboard, no results', 760, 372, ow, oh, 34, 44, inner,
  'A search that matches nothing: the query stays in the field with its clear button, and the list\'s place says No Results for the query in quotes. The panel keeps its height, so clearing the search does not move it.')

# ---------------------------------------------------------------- Translate
half = bw/2
def translate(source, result_html, counter):
    s = header(bw, sh, 'translateBubbleFilled', 'Translate', ab(sh+bw-76, 6, 26, 26, header_well('history')) + ab(sh+bw-46, 6, 26, 26, header_well('gear')))
    s += ab(sh+16, 46, half-24-16, 26, f'<div style="display: flex; height: 26px; align-items: center">{popup("Detect language")}</div>')
    s += ab(sh+half-14, 46, 28, 26, G('swap', 16, '#fff', .55), 'display: flex; align-items: center; justify-content: center')
    s += ab(sh+half+30, 46, bw-16-half-30, 26, f'<div style="display: flex; height: 26px; align-items: center">{popup("Russian")}</div>')
    ch = 300 - 38 - 46 - 24
    s += ab(sh+16, 84, half-24, ch, f'<div style="width: 100%; height: 100%; border-radius: 14px; background: {W(.07)}; box-shadow: inset 0 0 0 0.5px {W(.08)}; box-sizing: border-box; padding: 12px 14px; font-size: 15px; line-height: 1.35; position: relative">{source}<div style="position: absolute; left: 14px; bottom: 10px; font-size: 11px; color: {W(.5)}">{counter}</div></div>')
    s += ab(sh+half+10, 84, bw-16-half-10, ch, result_html)
    return s + DOTS(ow, oh, 3)
def alert(glyph, text, btns=()):
    b = f'<span style="display: flex; gap: 8px; margin-top: 4px">{"".join(btns)}</span>' if btns else ''
    return f'<div style="width: 100%; height: 100%; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; text-align: center">{glyph}<span style="max-width: 220px; font-size: 13px; line-height: 17px; font-weight: 500; color: {W(.85)}">{text}</span>{b}</div>'
board('PanelTranslateEmpty.dc.html', 'Translate, nothing typed', 760, 372, ow, oh, 34, 44,
  translate(f'<span style="color: {W(.35)}">Type or paste text</span>', '', '0 / 5000'),
  'Nothing typed: the prompt in the source card at 0.35, the result side empty, the counter at 0. The page takes the keyboard as it opens, so typing starts a translation.')
board('PanelTranslateWorking.dc.html', 'Translate, translating', 760, 372, ow, oh, 34, 44,
  translate('Where is the nearest station?', alert(SPIN, 'Translating…'), '28 / 5000'),
  'While the answer is on its way: a small spinner and "Translating…" in the result\'s place. Nothing shows for the first fifth of a second, so a quick answer does not flicker.')
board('PanelTranslateFailed.dc.html', 'Translate, could not reach the service', 760, 372, ow, oh, 34, 44,
  translate('Where is the nearest station?', alert(G('warning', 22, ORANGE), 'Online translation is not reachable right now.', (pill_btn('Try Again'),)), '28 / 5000'),
  'A failure is said once, in the result card, never as a toast as well: the glyph, the sentence Translator already worded, and the remedy under it. Try Again is offered only where a second try can succeed; "Today\'s free online translations are used up." carries no button.')
board('PanelTranslateNeedsOnline.dc.html', 'Translate, this pair needs online', 760, 372, ow, oh, 34, 44,
  translate('Where is the nearest station?', alert(G('globe', 22, '#fff', .6), 'The translation could not be completed.', (pill_btn('Use Online'), pill_btn('Turn On Translate Online'))), '28 / 5000'),
  'The Mac cannot translate this pair by itself and Translate Online is off: two remedies. Use Online sends this text and what is typed next for this pair, without changing the setting; Turn On Translate Online switches it for good. Both leave the Mac, so neither happens unasked. Where the pair only needs a language download, the button is Translation Languages… instead.')

# ---------------------------------------------------------------- Lyrics stage
def stage(center):
    s = header(bw, sh, None, 'Lyrics')
    s += ab(sh, 38, bw, 276, f'<div style="width: 100%; height: 100%; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; text-align: center">{center}</div>')
    s += ab(sh+20, 314, bw-40, 0.5, '', 'background: rgba(255,255,255,0.12)')
    s += ab(sh+24, 330, 40, 40, cover_well(40, 8, 22)) + T(sh+76, 344, 13, 'Song title', 600, .9) + T(sh+76, 362, 12, 'Artist', 500, .55)
    tw = 32+34+32+12; tx = sh + (bw - tw)/2
    for i, (g, w_) in enumerate((('previousTrack', 32), ('pause', 34), ('nextTrack', 32))):
        s += ab(tx + sum((32,34,32)[:i]) + 6*i, 334, w_, 30, G(g, 22 if g != 'pause' else 20), 'display: flex; align-items: center; justify-content: center')
    for i, g in enumerate(('lyricsFilled', 'audioOutput', 'airPlay', 'more')):
        s += ab(sh + bw - 26 - 28 - i*(28+6), 336, 28, 28, G(g, 16, '#fff', .55), 'display: flex; align-items: center; justify-content: center')
    return s + ab(sh+24, 384, bw-48, 3, scrubber(bw-48, .4, 3, 1.5, .18, .9))
line = lambda t: f'<span style="font-size: 15px; font-weight: 600; color: {W(.85)}">{t}</span>'
note = lambda t: f'<span style="font-size: 11px; color: {W(FLOOR)}">{t}</span>'
board('PanelLyricsLooking.dc.html', 'Lyrics, looking', 760, 456, ow, 400, 34, 44, stage(SPIN + line('Looking for lyrics…')),
  'The stage while lyrics are being found: a small spinner and one line where the lyrics will be. Nothing shows while the answer is still quick. The player strip under it works as usual.')
board('PanelLyricsNone.dc.html', 'Lyrics, none for this song', 760, 456, ow, 400, 34, 44,
  stage(G('lyrics', 28, '#fff', .35) + line('No lyrics for this song') + f'<span style="display: flex; gap: 8px; margin-top: 4px">{pill_btn("Import LRC…")}{pill_btn("Search Online")}</span>' + note('Sends the title, artist, album and length to LRCLIB.')),
  'No local file matches and the online lookup is off: a glyph, one sentence, and the two ways forward. Search Online is the same informed choice as the switch in Settings, so the line under it says what is sent. With the lookup already on and nothing found, only Import LRC… remains.')
board('PanelLyricsOff.dc.html', 'Lyrics, switched off', 760, 456, ow, 400, 34, 44,
  stage(G('lyrics', 28, '#fff', .35) + line('Lyrics are off.') + f'<span style="margin-top: 4px">{pill_btn("Show Lyrics")}</span>'),
  'The stage opened while Show Lyrics is off: it says so and offers the switch in place.')

# ---------------------------------------------------------------- the update, in progress on the island
uw, uh = 336, 158
def update_alert(title, detail, frac):
    s = ab(45.5, 56, 38, 38, G('download', 38, BLUE)) + T(105, 64, 14, title, 600) + T(105, 81.5, 11, detail, 500, FLOOR, 'font-variant-numeric: tabular-nums')
    s += ab(35, 127, uw-70, 6, f'<div style="height: 6px; border-radius: 3px; background: {W(.18)}; overflow: hidden"><div style="width: {frac*100:.0f}%; height: 100%; border-radius: 3px; background: {ACCENT}"></div></div>')
    return s
board('AlertUpdateDownloading.dc.html', 'Update, downloading', 640, 230, uw, uh, 24, 36, update_alert('Downloading Isla 0.5.1…', '3.1 MB of 6.2 MB', .5),
  'After Install: the same shape, the two buttons replaced in place by a 6 pt progress bar in the accent, the title and line by UpdatePresentation\'s ("Downloading Isla 0.5.1…", "3.1 MB of 6.2 MB", tabular digits). The outline does not change size, so nothing jumps under the pointer.' + TGT + ' The app closes the alert and shows progress in Settings › About only.')
board('AlertUpdateInstalling.dc.html', 'Update, installing', 640, 230, uw, uh, 24, 36, update_alert('Installing…', 'Isla restarts when it is done.', 1),
  'Downloaded and verified: "Installing…" with the bar full, then Isla restarts into the new version. A failure returns to the Update ready alert\'s shape with what happened on its second line and Try Again in Install\'s place.' + TGT)

# ---------------------------------------------------------------- Russian: the tight layouts
RU = ' Russian strings are ru.lproj\'s unless marked new.'
# update ready: the title does not fit one line beside the glyph
inner = ab(45.5, 56, 38, 38, G('download', 38, BLUE))
inner += ab(105, 40, uw-105-35, 70, f'<div style="height: 100%; display: flex; flex-direction: column; justify-content: center; gap: 4px"><span style="font-size: 14px; line-height: 17px; font-weight: 600">Isla 0.5.1 готова к установке</span><span style="font-size: 11px; line-height: 13px; font-weight: 500; color: {W(FLOOR)}">Когда всё будет готово, Isla перезапустится.</span></div>')
inner += ab(35, 113, 128, 35, '<div style="height: 35px; border-radius: 17.5px; background: rgba(142,142,147,0.22); display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600">Позже</div>')
inner += ab(uw-35-128, 113, 128, 35, f'<div style="height: 35px; border-radius: 17.5px; background: {ACCENT}; display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600; color: #fff">Установить</div>')
board('AlertUpdateRu.dc.html', 'Update ready, Russian', 640, 230, uw, uh, 24, 36, inner,
  'In Russian the line under the title, "Когда всё будет готово, Isla перезапустится.", does not fit one line beside the glyph, and the title has little room to spare, so a longer version number will wrap it too. The text block therefore flows instead of sitting on fixed baselines: the title may take two lines (17 pt leading), the line two (13 pt), centred on the glyph in the 70 pt above the buttons; the worst case, two and two, takes 64. Позже and Установить fit their 128 pt buttons.' + RU + TGT + ' The app gives each one line.')
# welcome
rows_ = ''.join(f'<div style="display: flex; gap: 12px; align-items: center; min-height: 34px"><span style="width: 28px; height: 28px; border-radius: 8px; background: {W(.10)}; display: flex; align-items: center; justify-content: center; flex: none">{G(g, 16, "#fff", .9)}</span><span style="font-size: 13px; line-height: 17px; font-weight: 500; color: {W(.85)}">{t}</span></div>' for g, t in (
  ('pointerClick', 'Нажмите на остров, чтобы открыть его.'), ('swap', 'Смахните в сторону, чтобы сменить страницу.'), ('download', 'Перетащите файлы к вырезу, чтобы сохранить их.')))
oh_ = 208
inner = header(bw, sh, None, 'Добро пожаловать').replace('<span style="width: 14px; height: 14px; border-radius: 3.5px; background: linear-gradient(180deg,#FF5E6E,#F9304A); display: inline-block"></span>', '')
inner += ab(sh+24, 46, 300, 130, f'<div style="display: flex; flex-direction: column; gap: 10px">{rows_}</div>')
inner += ab(sh+340, 46, bw-340-24, 150, f'''<div style="display: flex; flex-direction: column; gap: 6px; align-items: stretch"><span style="font-size: 16px; font-weight: 600">Isla работает.</span>
<span style="font-size: 12px; line-height: 16px; color: {W(FLOOR)}">Значка в Dock и строке меню нет. Нажмите на вырез, чтобы вернуться.</span>
<a href="#" style="margin-top: 8px; height: 32px; border-radius: 16px; background: {ACCENT}; color: #fff; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600; text-decoration: none">Начать</a></div>''')
board('PanelWelcomeRu.dc.html', 'Welcome, Russian', 760, 264, ow, oh_, 34, 44, inner,
  'The welcome in Russian keeps its 208 pt body only if each of the three lines may wrap to two (17 pt leading, rows at least 34) and the block starts at 46 instead of 50; the right column\'s sentence takes three lines. The first two lines are the target\'s shortened copy in Russian (new, need a review); the third, the title, the sentence and Начать are ru.lproj\'s.' + TGT)
# Settings · General
lpm_ru = 'Низкий заряд включает энергосбережение'
general_ru = [H('Общее'),
  Grp(('Запускать при входе', switch(False)), ('Открывать при наведении', switch(True)), ('Задержка открытия', slider(.02, '0,05 с')), ('Открывать и закрывать смахиванием', switch(True)), ('Ширина панели', slider(.57, '560 пт', 52))),
  F('Нажмите на вырез, чтобы открыть панель. «Открывать при наведении» открывает её, когда указатель задерживается на нём.'),
  H('Остров показывает'),
  Grp(('Подключение зарядки', switch(True)), ('Предупреждение о низком заряде', switch(True)), (lpm_ru, switch(False)), ('Полная зарядка', switch(True)), ('Подключение наушников', switch(True)),
      ('Новые треки', switch(True)), ('Микрофон и камера', switch(False)), ('Загрузки', switch(False)), ('Громкость и яркость', switch(False))),
  F('«Громкость и яркость» заменяет системное окно Mac и требует разрешения универсального доступа.'),
  H('Сочетания клавиш'),
  Grp(('Открыть панель', keys('⌃⌥⌘I')), ('Показать буфер обмена', keys('⌃⌥⌘V')), ('Показать текст песни', keys('⌃⌥⌘L')), ('Перевести из буфера обмена', keys('⌃⌥⌘T'))),
  F('Записывает новое сочетание. Delete — очистить, Escape — отменить.'),
  B(push('Вернуть стандартные сочетания'))]
settings_board('PanelSettingsRu.dc.html', 'Settings · General, Russian', 0, general_ru,
  'Settings in Russian. The sidebar\'s label column is 88 pt: "Приватность" fits, "Инструменты" (Tools) does not, so the section is "Утилиты" (new copy, needs a review). In the form every label fits beside its control, the longest being "Открывать и закрывать смахиванием" beside a switch; the footnotes take a line more than in English. The new row is shortened to "' + lpm_ru + '" (new copy, needs a review), since the full "режим энергосбережения" leaves no room for the switch.' + RU + TGT, names=SECS_RU, head='Настройки', side='Весь раздел')
print('states ok')
