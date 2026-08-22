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
  final TextEditingController _controller = TextEditingController();
  String _resultText = 'Entrez un tirage et appuyez sur Comparer.';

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

    _updateDrawCount();
  }

  Future<void> _updateDrawCount() async {
    if (_db == null) return;
    final count = Sqflite.firstIntValue(
      await _db!.rawQuery('SELECT COUNT(*) FROM draws'),
    );
    setState(() {
      _totalDraws = count ?? 0;
    });
  }

  Future<void> _importFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
    );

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

      await _updateDrawCount();
      setState(() {
        _resultText = 'Base mise à jour avec succès !';
      });
    }
  }

  // Nettoyage intelligent de la saisie (espaces, tirets, virgules)
  List<int> _parseNumbers(String input) {
    final cleaned = input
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
        _resultText = 'Veuillez entrer au moins 5 numéros.';
      });
      return;
    }

    final List<Map<String, dynamic>> maps = await _db!.query('draws');
    int matches3 = 0;
    int matches4 = 0;
    int matches5 = 0;

    for (var row in maps) {
      final dbNumbers = _parseNumbers(row['numbers'] as String);
      final common = userNumbers.where((n) => dbNumbers.contains(n)).length;

      if (common == 3) matches3++;
      if (common == 4) matches4++;
      if (common >= 5) matches5++;
    }

    setState(() {
      if (matches3 == 0 && matches4 == 0 && matches5 == 0) {
        _resultText = 'Aucune correspondance avec au moins 3 chiffres en commun.';
      } else {
        _resultText = 'Résultats de la comparaison :\n'
            '• 3 numéros : $matches3 fois\n'
            '• 4 numéros : $matches4 fois\n'
            '• 5 numéros : $matches5 fois';
      }
    });
  }

  Future<void> _addDraw() async {
    if (_db == null) return;

    final userNumbers = _parseNumbers(_controller.text);
    if (userNumbers.length < 5) {
      setState(() {
        _resultText = 'Veuillez entrer 5 numéros à ajouter.';
      });
      return;
    }

    final formattedText = userNumbers.join(' ');
    await _db!.insert('draws', {'numbers': formattedText});
    await _updateDrawCount();

    setState(() {
      _resultText = 'Tirage ajouté avec succès à la base !';
      _controller.clear();
    });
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
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tirages en base : $_totalDraws',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _importFile,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Importer File'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Entrer un tirage (ex: 5 12 18 24 30)',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _compareDraw,
                    icon: const Icon(Icons.search),
                    label: const Text('Comparer'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _addDraw,
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter à la base'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade100,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
            Expanded(
              child: Center(
                child: Text(
                  _resultText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
