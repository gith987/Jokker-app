import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Jokker App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const JokkerHomePage(),
    );
  }
}

class JokkerHomePage extends StatefulWidget {
  const JokkerHomePage({super.key});

  @override
  State<JokkerHomePage> createState() => _JokkerHomePageState();
}

class _JokkerHomePageState extends State<JokkerHomePage> {
  Database? _db;
  int _totalDraws = 0;
  List<Map<String, dynamic>> _drawsList = [];
  final TextEditingController _controller = TextEditingController();
  String _resultText = 'Entrez un tirage et appuyez sur Comparer.';
  bool _showBase = false; // Contrôle l'affichage de la base

  @override
  void initState() {
    super.initState();
    _initDatabase();
  }

  Future<void> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'jokker.db');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE draws (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            numbers TEXT
          )
        ''');
      },
    );

    _refreshData();
  }

  Future<void> _refreshData() async {
    if (_db == null) return;
    final list = await _db!.query('draws', orderBy: 'id DESC');
    setState(() {
      _drawsList = list;
      _totalDraws = list.length;
    });
  }

  Future<void> _importFile() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.any);

    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final lines = await file.readAsLines();

      await _db?.transaction((txn) async {
        await txn.delete('draws');
        for (var line in lines) {
          if (line.trim().isNotEmpty) {
            await txn.insert('draws', {'numbers': line.trim()});
          }
        }
      });

      await _refreshData();
      setState(() {
        _resultText = 'Base importée avec succès !';
      });
    }
  }

  List<int> _parseNumbers(String input) {
    final cleaned = input
        .replaceAll('+', ' ')
        .replaceAll('-', ' ')
        .replaceAll(',', ' ')
        .replaceAll(';', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.isEmpty) return [];

    return cleaned
        .split(' ')
        .map((e) => int.tryParse(e))
        .whereType<int>()
        .toList();
  }

  Future<void> _compareDraw() async {
    if (_db == null) return;

    final userNumbers = _parseNumbers(_controller.text);

    if (userNumbers.length < 5) {
      setState(() {
        _resultText = 'Veuillez entrer au moins 5 numéros (+ 1 Joker optionnel).';
      });
      return;
    }

    final mainUserNumbers = userNumbers.sublist(0, 5);
    final userJoker = userNumbers.length >= 6 ? userNumbers[5] : null;

    int matches3 = 0;
    int matches4 = 0;
    int matches5 = 0;
    int jokerMatches = 0;

    for (var row in _drawsList) {
      final dbNumbers = _parseNumbers(row['numbers'] as String);
      if (dbNumbers.length < 5) continue;

      final dbMain = dbNumbers.sublist(0, 5);
      final common = mainUserNumbers.where((n) => dbMain.contains(n)).length;

      if (common == 3) matches3++;
      if (common == 4) matches4++;
      if (common >= 5) matches5++;

      if (userJoker != null && dbNumbers.length >= 6) {
        if (dbNumbers[5] == userJoker && common >= 3) {
          jokerMatches++;
        }
      }
    }

    setState(() {
      String jokerInfo = userJoker != null
          ? '\n• Joker ($userJoker) trouvé avec 3+ numéros : $jokerMatches fois'
          : '';

      if (matches3 == 0 && matches4 == 0 && matches5 == 0) {
        _resultText = 'Aucune correspondance avec au moins 3 chiffres en commun.';
      } else {
        _resultText = 'Résultats de la comparaison :\n'
            '• 3 numéros : $matches3 fois\n'
            '• 4 numéros : $matches4 fois\n'
            '• 5 numéros : $matches5 fois'
            '$jokerInfo';
      }
    });
  }

  Future<void> _addDraw() async {
    if (_db == null) return;

    final userNumbers = _parseNumbers(_controller.text);
    if (userNumbers.length < 5) {
      setState(() {
        _resultText = 'Veuillez entrer au moins 5 numéros à ajouter.';
      });
      return;
    }

    final formattedText = userNumbers.join(' ');
    await _db!.insert('draws', {'numbers': formattedText});
    await _refreshData();

    setState(() {
      _resultText = 'Tirage ajouté directement à la base !';
      _controller.clear();
    });
  }

  Future<void> _deleteDraw(int id) async {
    if (_db == null) return;
    await _db!.delete('draws', where: 'id = ?', whereArgs: [id]);
    await _refreshData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jokker App'),
        backgroundColor: Colors.deepPurple.shade100,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tirages en base : $_totalDraws',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _importFile,
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: const Text('Importer File', style: TextStyle(fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Tirage (ex: 2 14 36 44 45 + 12)',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _compareDraw,
                    icon: const Icon(Icons.search),
                    label: const Text('Comparer'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _addDraw,
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter Direct'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade100,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Bouton pour afficher/masquer la base
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _showBase = !_showBase;
                });
              },
              icon: Icon(_showBase ? Icons.visibility_off : Icons.list),
              label: Text(_showBase ? 'Masquer Base' : 'Afficher Base'),
            ),
            const SizedBox(height: 12),
            Text(
              _resultText,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
            if (_showBase) ...[
              const Divider(height: 25),
              Expanded(
                child: _drawsList.isEmpty
                    ? const Center(child: Text('Aucun tirage en base.'))
                    : ListView.builder(
                        itemCount: _drawsList.length,
                        itemBuilder: (context, index) {
                          final item = _drawsList[index];
                          final id = item['id'];
                          final displayIndex = _totalDraws - index;

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: ListTile(
                              dense: true,
                              leading: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.deepPurple.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '#$displayIndex',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.deepPurple,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              title: Text(
                                item['numbers'] ?? '',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
                                onPressed: () => _deleteDraw(id as int),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ] else
              const Spacer(),
          ],
        ),
      ),
    );
  }
}
