package options;

class OptimizationSubState extends BaseOptionsMenu
{
  public function new()
  {
    title = 'Optimization';
    rpcTitle = 'Optimization Settings Menu'; // for Discord Rich Presence

    // ===== HCC chart binary cache =====
    final hccCache:Option = new Option('Chart Binary Cache (HCC)',
      'If checked, charts load from .hcc binary cache in mods/cache/<folder>__<song>/' +
      '\nwhen available. Skips JSON parsing for huge charts.',
      'hccCacheEnabled', 'bool', false);
    addOption(hccCache);

    // ===== Super Performance =====
    // 只削减每帧重复计算，不改吞噬（skippedCount / noteLimit）与判定语义
    final spMain:Option = new Option('Super Performance Mode',
      'Cuts per-frame repeated work instead of changing how notes are culled.\n' +
      'Swallow behaviour (note spawn limit / skip counting) stays exactly the same.\n' +
      'Turns on: render-sort throttling, HUD text throttling,\n' +
      'linear key lookup (no array alloc per press), sustain clip merging.',
      'superPerf', 'bool', false);
    addOption(spMain);

    final spSort:Option = new Option('SP: Sort Every N Frames',
      'How often the note render order is re-sorted while Super Performance is on.\n1 = every frame (same as vanilla).',
      'spSortEvery', 'int', 6);
    addOption(spSort);
    spSort.scrollSpeed = 100;
    spSort.minValue = 1;
    spSort.maxValue = 60;
    spSort.displayFormat = '%v frames';

    final spHud:Option = new Option('SP: HUD Text Every N Frames',
      'How often the Rendered/Skipped debug text refreshes while Super Performance is on.',
      'spHudEvery', 'int', 12);
    addOption(spHud);
    spHud.scrollSpeed = 100;
    spHud.minValue = 1;
    spHud.maxValue = 120;
    spHud.displayFormat = '%v frames';

    final spSplash:Option = new Option('SP: No Note Splash',
      'While Super Performance is on, hitting a note will not spawn a splash.',
      'spNoSplash', 'bool', false);
    addOption(spSplash);

    final spSing:Option = new Option('SP: No Character Sing',
      'While Super Performance is on, characters will not play sing animations.',
      'spNoCharSing', 'bool', false);
    addOption(spSing);

    final spBulk:Option = new Option('SP: Bulk Judge (all perfect)',
      'Notes past the strum line are NOT judged one by one.\n' +
      'They are counted in bulk and scored as perfect (500 each), exactly like\n' +
      'the big-engine "super performance" mode.\n\n' +
      'WARNING: with this on you get no judgement, no character singing,\n' +
      'no splash, no onNoteHit Lua calls, and pressing keys does not judge either.\n' +
      'Note spawning and swallow limit stay exactly the same.',
      'spBulkJudge', 'bool', false);
    addOption(spBulk);

    // I'd suggest using "Chars & BG" as an example for making your own option since it is the simplest here
    final option:Option = new Option('Chars & BG', // Name
      'If unchecked, gameplay will only show the HUD.', // Description
      'charsAndBG', // Save data variable name
      'bool', // Variable type
      true); // Default value
    addOption(option);

    final option:Option = new Option('Enable GC',
      "If checked, then the game will be allowed to garbage collect, reducing RAM usage I suppose.\nIf you experience memory leaks, turn this on, and\nif you experience lag with it on then turn it off.",
      'enableGC', 'bool', true);
    addOption(option);

    final option:Option = new Option('Light Opponent Strums', "If this is unchecked, the Opponent strums won't light up when the Opponent hits a note.",
      'opponentLightStrum', 'bool', true);
    addOption(option);

    final option:Option = new Option('Light Botplay Strums', "If this is unchecked, the Player strums won't light when Botplay is active.", 'botLightStrum',
      'bool', true);
    addOption(option);

    final option:Option = new Option('Light Player Strums', "If this is unchecked, then uh.. the player strums won't light up.\nit's as simple as that.",
      'playerLightStrum', 'bool', true);
    addOption(option);

    final option:Option = new Option('Show Ratings', "If unchecked, the game will not show a rating sprite when hitting a note.", 'ratingPopups', 'bool', true);
    addOption(option);

    final option:Option = new Option('Show Combo Numbers', "If unchecked, the game will not show combo numbers when hitting a note.", 'comboPopups', 'bool',
      true);
    addOption(option);

    final option:Option = new Option('Show MS Popup', "If checked, hitting a note will also show how late/early you hit it.", 'showMS', 'bool', false);
    addOption(option);

    final option:Option = new Option('Disable onSpawnNote Lua Calls',
      "If checked, the game will not call onSpawnNote when a note is spawned.\nIf you have a script that uses that, maybe leave it on.", 'noSpawnFunc',
      'bool', false);
    addOption(option);

    final option:Option = new Option('Disable Hit Lua Calls', "If checked, the game will not call note hit functions when a note is hit.", 'noHitFuncs',
      'bool', false);
    addOption(option);

    final option:Option = new Option('Disable Skip Lua Calls', "If checked, the game will not call note hit functions for skipped notes.", 'noSkipFuncs',
      'bool', false);
    addOption(option);

    final option:Option = new Option('Even LESS Botplay Lag', "Reduce Botplay lag even further.", 'lessBotLag', 'bool', false);
    addOption(option);

    final option:Option = new Option('Max Rendered Notes: ', "The max amount of notes that the game can render onscreen.\nTo remove this limit, set it to 0.",
      'maxNotes', 'int', 0);
    addOption(option);

    option.scrollSpeed = 2000;
    option.minValue = 0;
    option.maxValue = 99999;
    option.displayFormat = '%v Notes';

    cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

    super();
  }
}
