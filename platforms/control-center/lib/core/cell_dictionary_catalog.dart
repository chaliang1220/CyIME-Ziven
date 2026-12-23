// Curated catalog shared with the Android client (no word data bundled).
class MacBuiltinCellDictionary {
  const MacBuiltinCellDictionary({required this.id, required this.name, required this.category, required this.sourceUrl, required this.defaultOn});
  final String id; final String name; final String category; final String sourceUrl; final bool defaultOn;
  String get fileId => 'cell_$id';
}

class MacCellDictionaryOffer {
  const MacCellDictionaryOffer({required this.id, required this.sourceId, required this.name, required this.category, required this.entryCount, required this.downloadBytes, required this.aliases});
  final String id; final int sourceId; final String name; final String category; final int entryCount; final int downloadBytes; final String aliases;
  String get sourceUrl => 'https://pinyin.sogou.com/dict/detail/index/$sourceId';
  String get downloadUrl => 'https://pinyin.sogou.com/d/dict/download_cell.php?id=$sourceId&name=$id';
}

const macDictionaryCatalogSourceUrl = 'https://pinyin.sogou.com/dict/';

const macBuiltinCellDictionaries = <MacBuiltinCellDictionary>[
  MacBuiltinCellDictionary(id: 'builtin_arknights', name: '明日方舟', category: '电子游戏', sourceUrl: 'https://wiki.arkrec.com/', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_dota2', name: 'Dota2', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_cs2', name: 'CS2 / CSGO', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_gacha', name: '抽卡游戏', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_genshin', name: '原神', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_hsr', name: '崩坏：星穹铁道', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_wuwa', name: '鸣潮', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_endfield', name: '明日方舟：终末地', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_zzz', name: '绝区零', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_honkai3', name: '崩坏3', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_bluearchive', name: '蔚蓝档案', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_onmyoji', name: '阴阳师', category: '电子游戏', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_programming', name: '编程常用', category: 'AI_CATEGORY', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_llm', name: '大模型', category: 'AI_CATEGORY', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_ml', name: '机器学习', category: 'AI_CATEGORY', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_math', name: '数学', category: '自然科学', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_wenshi', name: '文史', category: '人文科学', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_movie', name: '电影', category: '娱乐', sourceUrl: '', defaultOn: false),
  MacBuiltinCellDictionary(id: 'builtin_anime', name: '动漫', category: '娱乐', sourceUrl: '', defaultOn: false),
];

const macCellDictionaryOffers = <MacCellDictionaryOffer>[
  MacCellDictionaryOffer(id: 'sogou_807', sourceId: 807, name: '全国省市区县地名', category: '城市信息大全', entryCount: 2595, downloadBytes: 77674, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_11508', sourceId: 11508, name: '风景名胜精选', category: '城市信息大全', entryCount: 1279, downloadBytes: 53140, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_73918', sourceId: 73918, name: '王者荣耀', category: '电子游戏', entryCount: 740, downloadBytes: 33810, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_53593', sourceId: 53593, name: '英雄联盟', category: '电子游戏', entryCount: 1173, downloadBytes: 45970, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_78390', sourceId: 78390, name: '碧蓝航线', category: '电子游戏', entryCount: 3375, downloadBytes: 128008, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_83081', sourceId: 83081, name: '少女前线', category: '电子游戏', entryCount: 433, downloadBytes: 23892, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_169094', sourceId: 169094, name: '恋与深空', category: '电子游戏', entryCount: 385, downloadBytes: 22206, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_171456', sourceId: 171456, name: '无限暖暖', category: '电子游戏', entryCount: 961, downloadBytes: 44810, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_158615', sourceId: 158615, name: '光·遇', category: '电子游戏', entryCount: 378, downloadBytes: 21480, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_83711', sourceId: 83711, name: '第五人格', category: '电子游戏', entryCount: 326, downloadBytes: 19556, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_135643', sourceId: 135643, name: '永劫无间', category: '电子游戏', entryCount: 119, downloadBytes: 13178, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_177368', sourceId: 177368, name: '三角洲行动', category: '电子游戏', entryCount: 323, downloadBytes: 19484, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_174142', sourceId: 174142, name: '守望先锋：归来', category: '电子游戏', entryCount: 596, downloadBytes: 29308, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_172302', sourceId: 172302, name: '金铲铲之战', category: '电子游戏', entryCount: 464, downloadBytes: 25162, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_72606', sourceId: 72606, name: '炉石传说', category: '电子游戏', entryCount: 2032, downloadBytes: 80850, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_171005', sourceId: 171005, name: '魔兽世界', category: '电子游戏', entryCount: 48687, downloadBytes: 1796992, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_61481', sourceId: 61481, name: '我的世界（Minecraft）', category: '电子游戏', entryCount: 1576, downloadBytes: 64688, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15203', sourceId: 15203, name: '物理词汇大全', category: '自然科学', entryCount: 13107, downloadBytes: 455528, aliases: '物理学'),
  MacCellDictionaryOffer(id: 'sogou_15205', sourceId: 15205, name: '化学化工词汇大全', category: '自然科学', entryCount: 13264, downloadBytes: 479284, aliases: '化学 化工'),
  MacCellDictionaryOffer(id: 'sogou_15124', sourceId: 15124, name: '生物词汇大全', category: '自然科学', entryCount: 43514, downloadBytes: 1551662, aliases: '生物学 生理 生理学 微生物 病毒 解剖 解剖学'),
  MacCellDictionaryOffer(id: 'sogou_15204', sourceId: 15204, name: '天文词汇大全', category: '自然科学', entryCount: 2383, downloadBytes: 89866, aliases: '天文学'),
  MacCellDictionaryOffer(id: 'sogou_15208', sourceId: 15208, name: '地理地质词汇大全', category: '自然科学', entryCount: 3124, downloadBytes: 116362, aliases: '地理学 地质学'),
  MacCellDictionaryOffer(id: 'sogou_15120', sourceId: 15120, name: '气象词汇大全', category: '自然科学', entryCount: 1230, downloadBytes: 48112, aliases: '大气 大气科学 气象学'),
  MacCellDictionaryOffer(id: 'sogou_15206', sourceId: 15206, name: '动物词汇大全', category: '自然科学', entryCount: 37092, downloadBytes: 1365112, aliases: '动物学'),
  MacCellDictionaryOffer(id: 'sogou_15207', sourceId: 15207, name: '植物词汇大全', category: '自然科学', entryCount: 27245, downloadBytes: 936602, aliases: '植物学 本草'),
  MacCellDictionaryOffer(id: 'sogou_1389', sourceId: 1389, name: '古生物学常用词汇', category: '自然科学', entryCount: 125, downloadBytes: 13706, aliases: '化石'),
  MacCellDictionaryOffer(id: 'sogou_15097', sourceId: 15097, name: '成语俗语', category: '人文科学', entryCount: 46785, downloadBytes: 1645056, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_2', sourceId: 2, name: '古诗词名句', category: '人文科学', entryCount: 16948, downloadBytes: 632054, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15128', sourceId: 15128, name: '法律词汇大全', category: '社会科学', entryCount: 4560, downloadBytes: 171542, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15127', sourceId: 15127, name: '财经金融词汇大全', category: '社会科学', entryCount: 11379, downloadBytes: 408968, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15117', sourceId: 15117, name: '计算机词汇大全', category: '工程与应用科学', entryCount: 10300, downloadBytes: 363014, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15118', sourceId: 15118, name: '建筑词汇大全', category: '工程与应用科学', entryCount: 7479, downloadBytes: 260250, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_20660', sourceId: 20660, name: '测绘词汇大全', category: '工程与应用科学', entryCount: 2586, downloadBytes: 103312, aliases: '测绘学'),
  MacCellDictionaryOffer(id: 'sogou_65759', sourceId: 65759, name: 'GIS行业词库', category: '工程与应用科学', entryCount: 1800, downloadBytes: 84182, aliases: '地理信息 地理信息系统 测绘'),
  MacCellDictionaryOffer(id: 'sogou_15152', sourceId: 15152, name: '船舶港口词汇大全', category: '工程与应用科学', entryCount: 4277, downloadBytes: 153392, aliases: '船舶工程 港口 航运'),
  MacCellDictionaryOffer(id: 'sogou_15121', sourceId: 15121, name: '电力词汇大全', category: '工程与应用科学', entryCount: 19133, downloadBytes: 738802, aliases: '电气 电气工程'),
  MacCellDictionaryOffer(id: 'sogou_15122', sourceId: 15122, name: '电子词汇大全', category: '工程与应用科学', entryCount: 5596, downloadBytes: 202236, aliases: '电子工程 电子学'),
  MacCellDictionaryOffer(id: 'sogou_15154', sourceId: 15154, name: '道路词汇大全', category: '工程与应用科学', entryCount: 4237, downloadBytes: 143036, aliases: '公路 公路运输 交通'),
  MacCellDictionaryOffer(id: 'sogou_15149', sourceId: 15149, name: '农业词汇大全', category: '农林渔畜', entryCount: 8874, downloadBytes: 289030, aliases: '三农 农学 种植 农业'),
  MacCellDictionaryOffer(id: 'sogou_1345', sourceId: 1345, name: '林业树种名词库', category: '农林渔畜', entryCount: 4111, downloadBytes: 143186, aliases: '林业 树木'),
  MacCellDictionaryOffer(id: 'sogou_8165', sourceId: 8165, name: '常见畜禽品种', category: '农林渔畜', entryCount: 363, downloadBytes: 21994, aliases: '畜牧 畜牧业 家畜 家禽 养殖 三农'),
  MacCellDictionaryOffer(id: 'sogou_12947', sourceId: 12947, name: '兽药饲料', category: '农林渔畜', entryCount: 224, downloadBytes: 17700, aliases: '兽医 兽医学 兽药 畜牧 饲料'),
  MacCellDictionaryOffer(id: 'sogou_24696', sourceId: 24696, name: '动物疫病病名', category: '农林渔畜', entryCount: 155, downloadBytes: 15998, aliases: '兽医 兽医学 传染病 传染病学 动物疫病 畜牧'),
  MacCellDictionaryOffer(id: 'sogou_15125', sourceId: 15125, name: '医学词汇大全', category: '医学', entryCount: 90047, downloadBytes: 3747198, aliases: '解剖 解剖学 生理 生理学 病理 病毒 传染病 传染病学 临床'),
  MacCellDictionaryOffer(id: 'sogou_20666', sourceId: 20666, name: '中外药品名称大全', category: '医学', entryCount: 49952, downloadBytes: 1861020, aliases: '药学 西药 药物 药品 兽药'),
  MacCellDictionaryOffer(id: 'sogou_20664', sourceId: 20664, name: '中医中药大全', category: '医学', entryCount: 28428, downloadBytes: 994272, aliases: '中草药 中药 本草 中药材 方剂'),
  MacCellDictionaryOffer(id: 'sogou_173496', sourceId: 173496, name: '医学中常见寄生虫', category: '医学', entryCount: 972, downloadBytes: 41476, aliases: '寄生虫 寄生虫学 传染病'),
  MacCellDictionaryOffer(id: 'sogou_15141', sourceId: 15141, name: '绘画美术词汇大全', category: '艺术', entryCount: 6317, downloadBytes: 199374, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_20649', sourceId: 20649, name: '摄影大全', category: '艺术', entryCount: 19627, downloadBytes: 711412, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15191', sourceId: 15191, name: '篮球', category: '运动休闲', entryCount: 2237, downloadBytes: 89004, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15188', sourceId: 15188, name: '足球', category: '运动休闲', entryCount: 8929, downloadBytes: 333554, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15201', sourceId: 15201, name: '饮食大全', category: '生活', entryCount: 6918, downloadBytes: 251884, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15183', sourceId: 15183, name: '旅游词汇大全', category: '生活', entryCount: 2902, downloadBytes: 110862, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_20656', sourceId: 20656, name: '日剧、动漫大全', category: '娱乐', entryCount: 15544, downloadBytes: 539902, aliases: ''),
  MacCellDictionaryOffer(id: 'sogou_15153', sourceId: 15153, name: '汽车词汇大全', category: '娱乐', entryCount: 2401, downloadBytes: 93744, aliases: ''),
];
