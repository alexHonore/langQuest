import '../../core/content/content_models.dart';

/// The order is shared with the visuals. Each set introduces 2–4 words
/// before testing them in both directions.
enum AbcTopic {
  numbers([3, 4, 4]),
  days([3, 4]),
  colors([4, 4]),
  directions([2, 2]);

  const AbcTopic(this.groups);
  final List<int> groups;
  int get count => groups.reduce((a, b) => a + b);
  int start(int group) => groups.take(group).fold(0, (a, b) => a + b);
  List<int> indices(int group) => List.generate(groups[group], (i) => start(group) + i);

  List<Expression> words(String track) {
    final target = _vocabulary[_shared[track] ?? track]![index].split('|');
    final fr = _vocabulary['french']![index].split('|');
    final en = _vocabulary['english']![index].split('|');
    assert(target.length == count && en.length == count && fr.length == count);
    return List.generate(count, (i) {
      final parts = target[i].split('~');
      final id = 'abc/$track/$name/$i';
      return Expression(
        id: id,
        key: id,
        intentKey: id,
        slotId: null,
        speaker: Speaker.learner,
        text: parts.first,
        forms: [if (parts.length == 2) ExpressionForm(script: 'Latn', scheme: 'transliteration', text: parts.last)],
        register: 'neutral',
        meanings: {
          'fr': Meaning(meaning: fr[i]),
          'en': Meaning(meaning: en[i]),
        },
      );
    });
  }
}

bool hasAbcs(String track) => _vocabulary.containsKey(_shared[track] ?? track);

const _shared = {'spanish-spain': 'spanish-latin-american', 'chinese-mandarin': 'chinese-simplified', 'portuguese-european': 'portuguese-brazilian'};

// Numbers 0–10, Monday–Sunday, red/blue/yellow/green/orange/purple/black/white,
// then left/right/up/down. A tilde separates the native script from its reading.
const _vocabulary = <String, List<String>>{
  'french': [
    'zéro|un|deux|trois|quatre|cinq|six|sept|huit|neuf|dix',
    'lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche',
    'rouge|bleu|jaune|vert|orange|violet|noir|blanc',
    'à gauche|à droite|en haut|en bas',
  ],
  'english': [
    'zero|one|two|three|four|five|six|seven|eight|nine|ten',
    'Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday',
    'red|blue|yellow|green|orange|purple|black|white',
    'left|right|up|down',
  ],
  'russian': [
    'ноль~nol’|один~odin|два~dva|три~tri|четыре~chetyre|пять~pyat’|шесть~shest’|семь~sem’|восемь~vosem’|девять~devyat’|десять~desyat’',
    'понедельник~ponedel’nik|вторник~vtornik|среда~sreda|четверг~chetverg|пятница~pyatnitsa|суббота~subbota|воскресенье~voskresen’ye',
    'красный~krasnyy|синий~siniy|жёлтый~zhyoltyy|зелёный~zelyonyy|оранжевый~oranzhevyy|фиолетовый~fioletovyy|чёрный~chyornyy|белый~belyy',
    'налево~nalevo|направо~napravo|вверх~vverkh|вниз~vniz',
  ],
  'lingala': [
    'zéro|moko|mibale|misato|minei|mitano|motoba|sambo|mwambe|libwa|zomi',
    'mokolo ya yambo|mokolo ya mibale|mokolo ya misato|mokolo ya minei|mokolo ya mitano|mokolo ya poso|mokolo ya lomingo',
    'motane|bleu|jaune|vert|orange|violet|moindo|mpembe',
    'na loboko ya mwasi|na loboko ya mobali|likoló|na nse',
  ],
  'swahili': [
    'sifuri|moja|mbili|tatu|nne|tano|sita|saba|nane|tisa|kumi',
    'Jumatatu|Jumanne|Jumatano|Alhamisi|Ijumaa|Jumamosi|Jumapili',
    'nyekundu|bluu|njano|kijani|machungwa|zambarau|nyeusi|nyeupe',
    'kushoto|kulia|juu|chini',
  ],
  'arabic-moroccan': [
    'صفر~sfer|واحد~wa7ed|جوج~juj|ثلاثة~tlata|ربعة~reb3a|خمسة~khamsa|ستة~setta|سبعة~seb3a|تمنية~tmenya|تسعود~tes3ud|عشرة~3eshra',
    'التنين~tnin|التلات~tlat|لربع~lerbe3|الخميس~lkhmis|الجمعة~jem3a|السبت~sebt|الحد~l7edd',
    'حمر~7mer|زرق~zre9|صفر~sfer|خضر~khder|ليموني~limuni|بنفسجي~banafsaji|كحل~k7el|بيض~byed',
    'على ليسر~3la lisr|على ليمن~3la limn|الفوق~lfu9|التحت~lte7t',
  ],
  'chinese-simplified': [
    '零~líng|一~yī|二~èr|三~sān|四~sì|五~wǔ|六~liù|七~qī|八~bā|九~jiǔ|十~shí',
    '星期一~xīngqīyī|星期二~xīngqī’èr|星期三~xīngqīsān|星期四~xīngqīsì|星期五~xīngqīwǔ|星期六~xīngqīliù|星期日~xīngqīrì',
    '红色~hóngsè|蓝色~lánsè|黄色~huángsè|绿色~lǜsè|橙色~chéngsè|紫色~zǐsè|黑色~hēisè|白色~báisè',
    '左边~zuǒbian|右边~yòubian|上面~shàngmian|下面~xiàmian',
  ],
  'spanish-latin-american': [
    'cero|uno|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez',
    'lunes|martes|miércoles|jueves|viernes|sábado|domingo',
    'rojo|azul|amarillo|verde|naranja|morado|negro|blanco',
    'a la izquierda|a la derecha|arriba|abajo',
  ],
  'danish': [
    'nul|en|to|tre|fire|fem|seks|syv|otte|ni|ti',
    'mandag|tirsdag|onsdag|torsdag|fredag|lørdag|søndag',
    'rød|blå|gul|grøn|orange|lilla|sort|hvid',
    'til venstre|til højre|op|ned',
  ],
  'german': [
    'null|eins|zwei|drei|vier|fünf|sechs|sieben|acht|neun|zehn',
    'Montag|Dienstag|Mittwoch|Donnerstag|Freitag|Samstag|Sonntag',
    'rot|blau|gelb|grün|orange|lila|schwarz|weiß',
    'links|rechts|oben|unten',
  ],
  'haitian-creole': [
    'zewo|youn|de|twa|kat|senk|sis|sèt|uit|nèf|dis',
    'lendi|madi|mèkredi|jedi|vandredi|samdi|dimanch',
    'wouj|ble|jòn|vèt|zoranj|vyolèt|nwa|blan',
    'agoch|adwat|anwo|anba',
  ],
  'italian': [
    'zero|uno|due|tre|quattro|cinque|sei|sette|otto|nove|dieci',
    'lunedì|martedì|mercoledì|giovedì|venerdì|sabato|domenica',
    'rosso|blu|giallo|verde|arancione|viola|nero|bianco',
    'a sinistra|a destra|in alto|in basso',
  ],
  'kinyarwanda': [
    'zeru|rimwe|kabiri|gatatu|kane|gatanu|gatandatu|karindwi|umunani|icyenda|icumi',
    'ku wa mbere|ku wa kabiri|ku wa gatatu|ku wa kane|ku wa gatanu|ku wa gatandatu|ku cyumweru',
    'umutuku|ubururu|umuhondo|icyatsi kibisi|icunga|umuyugubwe|umukara|umweru',
    'ibumoso|iburyo|hejuru|hasi',
  ],
  'portuguese-brazilian': [
    'zero|um|dois|três|quatro|cinco|seis|sete|oito|nove|dez',
    'segunda-feira|terça-feira|quarta-feira|quinta-feira|sexta-feira|sábado|domingo',
    'vermelho|azul|amarelo|verde|laranja|roxo|preto|branco',
    'à esquerda|à direita|em cima|em baixo',
  ],
  'romanian': [
    'zero|unu|doi|trei|patru|cinci|șase|șapte|opt|nouă|zece',
    'luni|marți|miercuri|joi|vineri|sâmbătă|duminică',
    'roșu|albastru|galben|verde|portocaliu|mov|negru|alb',
    'la stânga|la dreapta|sus|jos',
  ],
  'swedish': [
    'noll|ett|två|tre|fyra|fem|sex|sju|åtta|nio|tio',
    'måndag|tisdag|onsdag|torsdag|fredag|lördag|söndag',
    'röd|blå|gul|grön|orange|lila|svart|vit',
    'vänster|höger|upp|ner',
  ],
  'vietnamese': [
    'không|một|hai|ba|bốn|năm|sáu|bảy|tám|chín|mười',
    'thứ hai|thứ ba|thứ tư|thứ năm|thứ sáu|thứ bảy|chủ nhật',
    'đỏ|xanh dương|vàng|xanh lá cây|cam|tím|đen|trắng',
    'bên trái|bên phải|phía trên|phía dưới',
  ],
  'ukrainian': [
    'нуль~nul’|один~odyn|два~dva|три~try|чотири~chotyry|п’ять~pyat’|шість~shist’|сім~sim|вісім~visim|дев’ять~devyat’|десять~desyat’',
    'понеділок~ponedilok|вівторок~vivtorok|середа~sereda|четвер~chetver|п’ятниця~pyatnytsya|субота~subota|неділя~nedilya',
    'червоний~chervonyy|синій~syniy|жовтий~zhovtyy|зелений~zelenyy|помаранчевий~pomaranchevyy|фіолетовий~fioletovyy|чорний~chornyy|білий~bilyy',
    'ліворуч~livoruch|праворуч~pravoruch|вгору~vhoru|вниз~vnyz',
  ],
  'greek': [
    'μηδέν~midén|ένα~éna|δύο~dýo|τρία~tría|τέσσερα~téssera|πέντε~pénte|έξι~éxi|επτά~eptá|οκτώ~októ|εννέα~ennéa|δέκα~déka',
    'Δευτέρα~Deftéra|Τρίτη~Tríti|Τετάρτη~Tetárti|Πέμπτη~Pémpti|Παρασκευή~Paraskeví|Σάββατο~Sávvato|Κυριακή~Kyriakí',
    'κόκκινο~kókkino|μπλε~ble|κίτρινο~kítrino|πράσινο~prásino|πορτοκαλί~portokalí|μοβ~mov|μαύρο~mávro|άσπρο~áspro',
    'αριστερά~aristerá|δεξιά~dexiá|πάνω~páno|κάτω~káto',
  ],
  'hindi': [
    'शून्य~shoonya|एक~ek|दो~do|तीन~teen|चार~chaar|पाँच~paanch|छह~chhah|सात~saat|आठ~aath|नौ~nau|दस~das',
    'सोमवार~somvaar|मंगलवार~mangalvaar|बुधवार~budhvaar|गुरुवार~guruvaar|शुक्रवार~shukravaar|शनिवार~shanivaar|रविवार~ravivaar',
    'लाल~laal|नीला~neela|पीला~peela|हरा~hara|नारंगी~naarangi|बैंगनी~baingani|काला~kaala|सफ़ेद~safed',
    'बाएँ~baayen|दाएँ~daayen|ऊपर~oopar|नीचे~neeche',
  ],
  'hebrew': [
    'אפס~efes|אחת~akhat|שתיים~shtayim|שלוש~shalosh|ארבע~arba|חמש~khamesh|שש~shesh|שבע~sheva|שמונה~shmone|תשע~tesha|עשר~eser',
    'יום שני~yom sheni|יום שלישי~yom shlishi|יום רביעי~yom revi’i|יום חמישי~yom khamishi|יום שישי~yom shishi|שבת~shabat|יום ראשון~yom rishon',
    'אדום~adom|כחול~kakhol|צהוב~tsahov|ירוק~yarok|כתום~katom|סגול~sagol|שחור~shakhor|לבן~lavan',
    'שמאלה~smola|ימינה~yamina|למעלה~lemala|למטה~lemata',
  ],
  'arabic-msa': [
    'صفر~sifr|واحد~wāḥid|اثنان~ithnān|ثلاثة~thalātha|أربعة~arbaʿa|خمسة~khamsa|ستة~sitta|سبعة~sabʿa|ثمانية~thamāniya|تسعة~tisʿa|عشرة~ʿashara',
    'الاثنين~al-ithnayn|الثلاثاء~ath-thulāthāʾ|الأربعاء~al-arbiʿāʾ|الخميس~al-khamīs|الجمعة~al-jumʿa|السبت~as-sabt|الأحد~al-aḥad',
    'أحمر~aḥmar|أزرق~azraq|أصفر~aṣfar|أخضر~akhḍar|برتقالي~burtuqālī|بنفسجي~banafsajī|أسود~aswad|أبيض~abyaḍ',
    'يسار~yasār|يمين~yamīn|فوق~fawq|تحت~taḥt',
  ],
  'arabic-eastern': [
    'صفر~sifer|واحد~wāḥad|تنين~tnēn|تلاتة~tlāte|أربعة~arbaʿa|خمسة~khamse|ستة~sitte|سبعة~sabʿa|تمانية~tmānye|تسعة~tisʿa|عشرة~ʿashara',
    'التنين~et-tnēn|التلاتا~et-tlāta|الأربعا~el-arbaʿa|الخميس~el-khamīs|الجمعة~ej-jumʿa|السبت~es-sabt|الأحد~el-aḥad',
    'أحمر~aḥmar|أزرق~azraʾ|أصفر~aṣfar|أخضر~akhḍar|برتقالي~burtuʾāli|بنفسجي~banafsaji|أسود~aswad|أبيض~abyaḍ',
    'شمال~shmāl|يمين~yamīn|فوق~fōʾ|تحت~taḥt',
  ],
  'arabic-egyptian': [
    'صفر~sefr|واحد~wāḥed|اتنين~etnēn|تلاتة~talāta|أربعة~arbaʿa|خمسة~khamsa|ستة~setta|سبعة~sabʿa|تمانية~tamānya|تسعة~tesʿa|عشرة~ʿashara',
    'الاتنين~el-etnēn|التلات~et-talāt|الأربع~el-arbaʿ|الخميس~el-khamīs|الجمعة~eg-gomʿa|السبت~es-sabt|الحد~el-ḥadd',
    'أحمر~aḥmar|أزرق~azraʾ|أصفر~aṣfar|أخضر~akhḍar|برتقاني~bortoʾāni|بنفسجي~banafsagi|أسود~eswed|أبيض~abyaḍ',
    'شمال~shemāl|يمين~yemīn|فوق~fōʾ|تحت~taḥt',
  ],
  'chinese-cantonese': [
    '零~ling4|一~jat1|二~ji6|三~saam1|四~sei3|五~ng5|六~luk6|七~cat1|八~baat3|九~gau2|十~sap6',
    '星期一~sing1 kei4 jat1|星期二~sing1 kei4 ji6|星期三~sing1 kei4 saam1|星期四~sing1 kei4 sei3|星期五~sing1 kei4 ng5|星期六~sing1 kei4 luk6|星期日~sing1 kei4 jat6',
    '紅色~hung4 sik1|藍色~laam4 sik1|黃色~wong4 sik1|綠色~luk6 sik1|橙色~caang2 sik1|紫色~zi2 sik1|黑色~hak1 sik1|白色~baak6 sik1',
    '左邊~zo2 bin1|右邊~jau6 bin1|上面~soeng6 min6|下面~haa6 min6',
  ],
  'japanese': [
    'ゼロ~zero|一~ichi|二~ni|三~san|四~yon|五~go|六~roku|七~nana|八~hachi|九~kyū|十~jū',
    '月曜日~getsuyōbi|火曜日~kayōbi|水曜日~suiyōbi|木曜日~mokuyōbi|金曜日~kin’yōbi|土曜日~doyōbi|日曜日~nichiyōbi',
    '赤~aka|青~ao|黄色~kiiro|緑~midori|オレンジ~orenji|紫~murasaki|黒~kuro|白~shiro',
    '左~hidari|右~migi|上~ue|下~shita',
  ],
  'korean': [
    '영~yeong|일~il|이~i|삼~sam|사~sa|오~o|육~yuk|칠~chil|팔~pal|구~gu|십~sip',
    '월요일~woryoil|화요일~hwayoil|수요일~suyoil|목요일~mogyoil|금요일~geumyoil|토요일~toyoil|일요일~iryoil',
    '빨간색~ppalgansaek|파란색~paransaek|노란색~noransaek|초록색~choroksaek|주황색~juhwangsaek|보라색~borasaek|검은색~geomeunsaek|흰색~huinsaek',
    '왼쪽~oenjjok|오른쪽~oreunjjok|위~wi|아래~arae',
  ],
};
