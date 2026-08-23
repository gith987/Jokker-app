import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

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

  List<Tirage> baseTirages = [];
  String _resultat = '';
  Database? _database;
  bool _isLoading = false;

  final String opapGameId = '5104';

  @override
  void initState() {
    super.initState();
    _initDatabaseAndSync();
  }

  Future<void> _initDatabaseAndSync() async {
    String databasesPath = await getDatabasesPath();
    String dbPath = p.join(databasesPath, 'jokker_opap.db');

    _database = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE tirages (
            id INTEGER PRIMARY KEY,
            numero_ordre INTEGER,
            date_tirage TEXT,
            n1 INTEGER, n2 INTEGER, n3 INTEGER, n4 INTEGER, n5 INTEGER,
            joker INTEGER
          )
        ''');
      },
    );

    await _chargerTiragesLocal();
  }

  Future<void> _chargerTiragesLocal() async {
    if (_database == null) return;
    final List<Map<String, dynamic>> maps =
        await _database!.query('tirages', orderBy: 'numero_ordre DESC');

    setState(() {
      baseTirages = maps.map((map) {
        return Tirage(
          id: map['id'],
          numeroOrdre: map['numero_ordre'],
          dateTirage: map['date_tirage'] ?? '',
          numeros: [
            map['n1'] ?? 0,
            map['n2'] ?? 0,
            map['n3'] ?? 0,
            map['n4'] ?? 0,
            map['n5'] ?? 0,
          ],
          joker: map['joker'] ?? 0,
        );
      }).toList();
    });
  }

  Future<void> _synchroniserOpap() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final url = Uri.parse('https://api.opap.gr/draws/v3.0/$opapGameId/last-page/get-draws/3180');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List draws = data['content'] ?? data ?? [];

        Batch batch = _database!.batch();

        for (var draw in draws) {
          int drawId = draw['drawId'] ?? 0;
          int drawNo = draw['drawNo'] ?? drawId;

          int drawTime = draw['drawTime'] ?? 0;
          String formattedDate = '';
          if (drawTime > 0) {
            DateTime dt = DateTime.fromMillisecondsSinceEpoch(drawTime);
            formattedDate = "${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}";
          }

          List winningList = draw['winningNumbers']['list'] ?? [];
          List bonusList = draw['winningNumbers']['bonus'] ?? [];

          if (winningList.length >= 5) {
            batch.insert(
              'tirages',
              {
                'id': drawId,
                'numero_ordre': drawNo,
                'date_tirage': formattedDate,
                'n1': winningList[0],
                'n2': winningList[1],
                'n3': winningList[2],
                'n4': winningList[3],
                'n5': winningList[4],
                'joker': bonusList.isNotEmpty ? bonusList[0] : 0,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }

        await batch.commit(noResult: true);
        await _chargerTiragesLocal();
      }
    } catch (e) {
      debugPrint('Erreur OPAP: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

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
          '• 5 numéros + Joker : $count6WithJoker fois';
    });
  }

  Future<void> _ajouterTirageManuel() async {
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

    int id = DateTime.now().millisecondsSinceEpoch;
    
    // Sauvegarde physique dans le stockage du téléphone
    await _database!.insert('tirages', {
      'id': id,
      'numero_ordre': ordre ?? (baseTirages.length + 1),
      'date_tirage': date.isNotEmpty ? date : 'Saisie manuelle',
      'n1': numeros[0],
      'n2': numeros[1],
      'n3': numeros[2],
      'n4': numeros[3],
      'n5': numeros[4],
      'joker': joker,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    await _chargerTiragesLocal();
    _numerosController.clear();
    _jokerController.clear();
    _ordreController.clear();
    _dateController.clear();
  }

  Future<void> _supprimerTirage(int id) async {
    if (_database != null) {
      await _database!.delete('tirages', where: 'id = ?', whereArgs: [id]);
      await _chargerTiragesLocal();
    }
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
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Tirages sauvegardés : ${baseTirages.length}',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        ElevatedButton.icon(
                          onPressed: _isLoading ? null : _synchroniserOpap,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.sync, size: 18),
                          label: Text(_isLoading ? 'Syncing...' : 'Sync OPAP'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => DatabaseScreen(
                                tirages: baseTirages,
                                onDelete: _supprimerTirage,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.storage, size: 18),
                        label: const Text('Voir Base BDD'),
                      ),
                    ),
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
                    onPressed: _ajouterTirageManuel,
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
        title: Text('Base OPAP (${widget.tirages.length})'),
        backgroundColor: Colors.deepPurple.shade100,
      ),
      body: widget.tirages.isEmpty
          ? const Center(child: Text('Chargement ou aucun tirage.'))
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
                        '#${item.numeroOrdre}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    title: Text(
                      '${item.numeros.join(" - ")}   [Joker: ${item.joker}]',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('Date: ${item.dateTirage}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () {
                        if (item.id != null) {
                          widget.onDelete(item.id!);
                          setState(() {
                            widget.tirages.removeAt(index);
                          });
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
