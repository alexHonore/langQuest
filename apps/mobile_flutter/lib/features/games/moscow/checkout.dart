part of 'apartment.dart';

// Nominative nouns are used in the showroom. A customer orders in the accusative.
const _orders = {
  Fixture.sofa: ['синий диван', 'зелёный диван', 'малиновый диван'],
  Fixture.carpet: ['ковёр с узором', 'синий ковёр', 'зелёный ковёр'],
  Fixture.walls: ['зелёную краску', 'сиреневую краску', 'тёмно-синюю краску'],
  Fixture.floor: ['берёзовый паркет', 'ореховый паркет', 'плитку в клетку'],
  Fixture.plants: ['фикус', 'тюльпаны', 'лимонное дерево'],
  Fixture.bed: ['оранжевую кровать', 'фиолетовую кровать', 'розовую кровать'],
  Fixture.table: ['дубовый стол', 'белый стол', 'чёрный стол'],
  Fixture.books: ['сосновый шкаф', 'белый шкаф', 'книжный шкаф «Академия»'],
  Fixture.art: ['картину с парком', 'картину с закатом', 'картину с северным сиянием'],
  Fixture.lamp: ['зелёную лампу', 'коралловую лампу', 'фиолетовую лампу'],
};

String _roubles(int n) {
  const ones = ['', 'один', 'два', 'три', 'четыре', 'пять', 'шесть', 'семь', 'восемь', 'девять'];
  const tens = ['', 'десять', 'двадцать', 'тридцать', 'сорок', 'пятьдесят', 'шестьдесят', 'семьдесят', 'восемьдесят', 'девяносто'];
  // Store prices are multiples of five below three hundred.
  return [
    if (n >= 200) 'двести' else if (n >= 100) 'сто',
    if (n % 100 == 15) 'пятнадцать' else ...[if (n % 100 >= 10) tens[n ~/ 10 % 10], if (n % 10 != 0) ones[n % 10]],
    'рублей',
  ].join(' ');
}

class _Checkout extends StatefulWidget {
  const _Checkout(this.f, this.id, this.level, this.script);
  final int level;
  final ScriptDisplay script;
  final Fixture f;
  final int id;
  @override
  State<_Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends State<_Checkout> {
  bool paying = false, translation = false, hint = false, wrong = false, writing = false;
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void answer(String value, String expected) {
    final model = _orders[widget.f]![widget.id - 1];
    final amount = _roubles(widget.f.options[widget.id].price);
    final answers = [
      expected,
      if (paying) ...[
        amount,
        'Вот, пожалуйста, $amount',
        '$amount, пожалуйста',
      ] else ...[
        'Я хочу купить $model',
        'Дайте мне $model, пожалуйста',
        'Мне $model, пожалуйста',
        'Можно $model',
        '$model, пожалуйста',
      ],
    ];
    // Typed in Cyrillic or in Latin letters: only Cyrillic used to count, so
    // a learner who reads Latin letters could not write their order.
    if (!answers.any((model) => saysRussian(value, model))) {
      setState(() => wrong = true);
      return;
    }
    if (paying) {
      Navigator.pop(context, true);
      return;
    }
    input.clear();
    setState(() {
      paying = true;
      wrong = hint = translation = writing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.f, id = widget.id, finish = f.options[id], price = finish.price;
    final simple = widget.level <= 2;
    String w(String s) => cityLabel(widget.script, s);
    String noun(Fixture item) => item == Fixture.books ? 'Шкаф' : item.ru;
    String phrase(int i) {
      if (!simple) return paying ? 'Вот ${_roubles(f.options[i].price)}.' : 'Мне, пожалуйста, ${_orders[f]![i - 1]}.';
      if (paying) return '${f.options[i].price} ₽';
      if (widget.level == 1) return noun(i == id ? f : Fixture.values[(f.index + 1) % Fixture.values.length]);
      return _orders[f]![i - 1];
    }

    final expected = phrase(id);
    final choices = simple ? [expected, phrase(id % 3 + 1)] : [for (int i = 1; i <= 3; i++) phrase(i)];
    if ((f.index + id).isOdd != paying) choices.insert(0, choices.removeLast());
    // What the seller says, in the letters the learner reads.
    final said = cityLine(
      widget.script,
      simple
          ? (paying ? '$price ₽' : expected)
          : paying
          ? 'С вас ${_roubles(price)}.'
          : 'Здравствуйте! Что вы хотите купить?',
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xffe8e1ff),
                  child: Icon(Icons.storefront, color: purple),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(w('Мебель · ${paying ? 2 : 1}/2'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
                ),
                IconButton(tooltip: 'Annuler', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            Text('${f.fr} · ${finish.label} · $price ₽', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(color: const Color(0xff302560), borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(said.lead, style: const TextStyle(fontSize: 19, color: Colors.white, fontWeight: FontWeight.w600)),
                  if (said.under case final under?) Text(under, style: const TextStyle(fontSize: 14, color: Color(0xffd9d2f5), height: 1.3)),
                ],
              ),
            ),
            if (!simple && translation)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(paying ? 'Ça vous fera $price roubles.' : 'Bonjour ! Que souhaitez-vous acheter ?')),
            Wrap(
              children: [
                if (!simple) ...[
                  TextButton(onPressed: () => setState(() => translation = !translation), child: const Text('Traduire')),
                  TextButton(onPressed: () => setState(() => hint = !hint), child: const Text('Indice')),
                ],
                TextButton(onPressed: () => setState(() => writing = !writing), child: Text(writing ? 'Choisir' : 'Écrire')),
              ],
            ),
            if (wrong) Text(simple ? 'Réessayez !' : w('Не совсем… Vérifiez le modèle ou le montant et réessayez.'), style: const TextStyle(color: Color(0xffae3b22))),
            if (hint)
              Text(
                w('Modèle de réponse · $expected'),
                style: const TextStyle(fontWeight: FontWeight.bold, color: purple),
              ),
            Text(
              simple
                  ? (paying ? 'Confirmez le prix pour acheter.' : 'Retrouvez le mot pour « ${f.fr.toLowerCase()} ».')
                  : paying
                  ? 'Réglez le montant exact pour confirmer l’achat.'
                  : 'Commandez le modèle choisi en russe.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (writing) ...[
              TextField(
                controller: input,
                autofocus: true,
                keyboardType: simple && paying ? TextInputType.number : TextInputType.text,
                decoration: InputDecoration(hintText: simple ? (paying ? 'Prix en roubles' : 'En russe') : w('Ответьте по-русски')),
                onSubmitted: (s) => answer(s, expected),
              ),
              FilledButton(onPressed: () => answer(input.text, expected), child: Text(paying ? 'Confirmer · $price ₽' : 'Répondre')),
            ] else
              for (final choice in choices)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), padding: const EdgeInsets.all(10)),
                    onPressed: () => answer(choice, expected),
                    child: Text(w(choice), textAlign: TextAlign.center),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
