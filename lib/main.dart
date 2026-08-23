import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class Tirage {
  final int? id;
  final int? numeroOrdre;
  final String dateTirage;
  final List<int> numeros;
  final int joker;

  Tirage({
    this.id,
    this.numeroOrdre,
    required this.dateTirage,
    required this.numeros,
    required this.joker,
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jokker App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _numerosController = TextEditingController();
  final TextEditingController _jokerController = TextEditingController();
  final TextEditingController _ordreController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();

  List<Tirage> baseTirages = [
    Tirage(id: 1, numeroOrdre: 3108, dateTirage: '22/08/2026', numeros: [12, 34, 26, 15, 18], joker: 5),
    Tirage(id: 2, numeroOrdre: 3107, dateTirage: '20/08/2026', numeros: [5, 12, 18, 24, 30], joker: 2),
    Tirage(id: 3, numeroOrdre: 3106, dateTirage: '18/08/2026', numeros: [1, 9, 14, 26, 33], joker: 8),
  ];

  String _resultat = '';

  void _comparer() {
    String rawNumeros = _numerosController.text.trim();
    String rawJoker = _jokerController.text.trim();

    if (rawNumeros.isEmpty) return;

    List<int> saisie = rawNumeros
        .split(RegExp(r'[\s,]+'))
        .map((e) => int.tryParse(e))
        .whereType<int>()
        .toList();

    int? jokerSaisi = int.tryParse(rawJoker);

    if (saisie.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez entrer au moins 5 numéros')),
      );
      return;
    }

    int count3 = 0;
    int count4 = 0;
    int count5 = 0;
    int count6WithJoker = 0;

    for (var t in baseTirages) {
      int matches = t.numeros.where((n) => saisie.contains(n)).length;
      bool jokerMatch = (jokerSaisi != null && t.joker == jokerSaisi);

      if (matches == 5 && jokerMatch) {
        count6WithJoker++;
      } else if (matches == 5) {
        count5++;
      } else if (matches == 4) {
        count4++;
      } else if (matches == 3) {
        count3++;
      }
    }

    setState(() {
      _resultat = '• 3 numéros : $count3 fois\n'
          '• 4 numéros : $count4 fois\n'
          '• 5 numéros : $count5 fois\n'
          '• 5 numéros + Joker (6 chiffres) : $count6WithJoker fois';
    });
  }

  void _ajouterTirage() {
    String rawNumeros = _numerosController.text.trim();
    String rawJoker = _jokerController.text.trim();
    int? ordre = int.tryParse(_ordreController.text.trim());
    String date = _dateController.text.trim();

    List<int> numeros = rawNumeros
        .split(RegExp(r'[\s,]+'))
        .map((e) => int.tryParse(e))
        .whereType<int>()
        .toList();

    int joker = int.tryParse(rawJoker) ?? 0;

    if (numeros.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entrez 5 numéros pour ajouter un tirage')),
      );
      return;
    }

    setState(() {
      baseTirages.insert(
        0,
        Tirage(
          id: DateTime.now().millisecondsSinceEpoch,
          numeroOrdre: ordre ?? (baseTirages.length + 1),
          dateTirage: date.isNotEmpty ? date : 'Non renseignée',
          numeros: numeros.sublist(0, 5),
          joker: joker,
        ),
      );
    });

    _numerosController.clear();
    _jokerController.clear();
    _ordreController.clear();
    _dateController.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tirage ajouté à la base !')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jokker App'),
        backgroundColor: Colors.deepPurple.shade100,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tirages en base : ${baseTirages.length}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => DatabaseScreen(
                              tirages: baseTirages,
                              onDelete: (id) {
                                setState(() {
                                  baseTirages.removeWhere((t) => t.id == id);
                                });
                              },
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.storage),
                      label: const Text('Base BDD'),
                    )
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ordreController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'N° d\'ordre',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _dateController,
                    decoration: const InputDecoration(
                      labelText: 'Date (ex: 23/08/2026)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _numerosController,
              decoration: const InputDecoration(
                labelText: '5 Numéros (ex: 12 34 26 15 18)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _jokerController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Joker / 6ème chiffre (ex: 5)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _comparer,
                    icon: const Icon(Icons.search),
                    label: const Text('Comparer'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _ajouterTirage,
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade100,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            if (_resultat.isNotEmpty) ...[
              const Text(
                'Résultats de la comparaison :',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                _resultat,
                style: const TextStyle(fontSize: 15, height: 1.5),
              ),
            ]
          ],
        ),
      ),
    );
  }
}

class DatabaseScreen extends StatefulWidget {
  final List<Tirage> tirages;
  final Function(int id) onDelete;

  const DatabaseScreen({
    super.key,
    required this.tirages,
    required this.onDelete,
  });

  @override
  State<DatabaseScreen> createState() => _DatabaseScreenState();
}

class _DatabaseScreenState extends State<DatabaseScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Base de Données (${widget.tirages.length})'),
        backgroundColor: Colors.deepPurple.shade100,
      ),
      body: widget.tirages.isEmpty
          ? const Center(child: Text('Aucun tirage en base'))
          : ListView.builder(
              itemCount: widget.tirages.length,
              itemBuilder: (context, index) {
                final item = widget.tirages[index];
                return Card(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.deepPurple.shade50,
                      child: Text(
                        item.numeroOrdre != null ? '#${item.numeroOrdre}' : '${index + 1}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    title: Text(
                      '${item.numeros.join(" - ")}  [Joker: ${item.joker}]',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('Date: ${item.dateTirage}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () {
                        if (item.id != null) {
                          widget.onDelete(item.id!);
                          setState(() {});
                        }
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
