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
  int _totalCombinaisons = 0;

  final TextEditingController _saisieController = TextEditingController();
  List<Map<String, dynamic>> _resultatsComparaison = [];
  bool _aCompare = false;

  @override
  void initState() {
    super.initState();
    _initDatabase();
  }

  // Initialisation de la base SQLite
  Future<void> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'jokker.db');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) {
        return db.execute(
          'CREATE TABLE combinaisons(id INTEGER PRIMARY KEY AUTOINCREMENT, chiffres TEXT)',
        );
      },
    );
    _rafraichirCompteur();
  }

  // Compter le nombre de tirages enregistrés
  Future<void> _rafraichirCompteur() async {
    if (_db == null) return;
    final count = Sqflite.firstIntValue(
      await _db!.rawQuery('SELECT COUNT(*) FROM combinaisons'),
    );
    setState(() {
      _totalCombinaisons = count ?? 0;
    });
  }

  // 1. Importer des combinaisons depuis un fichier TXT/CSV
  Future<void> _importerFichier() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'csv'],
    );

    if (result != null && result.files.single.path != null && _db != null) {
      File file = File(result.files.single.path!);
      List<String> lignes = await file.readAsLines();

      Batch batch = _db!.batch();
      for (String ligne in lignes) {
        String propre = ligne.trim();
        if (propre.isNotEmpty) {
          batch.insert('combinaisons', {'chiffres': propre});
        }
      }
      await batch.commit(noResult: true);
      await _rafraichirCompteur();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${lignes.length} combinaisons importées avec succès !')),
        );
      }
    }
  }

  // 2. Ajouter un nouveau tirage saisi au clavier dans la base
  Future<void> _ajouterNouveauTirage() async {
    String tirage = _saisieController.text.trim();
    if (tirage.isEmpty) return;

    if (_db != null) {
      await _db!.insert('combinaisons', {'chiffres': tirage});
      await _rafraichirCompteur();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nouveau tirage ajouté à la base !')),
        );
      }
    }
  }

  // 3. Comparer la saisie clavier avec la base (minimum 3 chiffres en commun)
  Future<void> _comparerAvecBase() async {
    String saisie = _saisieController.text.trim();
    if (saisie.isEmpty || _db == null) return;

    // Découpage des chiffres saisis (séparés par espace ou virgule)
    Set<String> chiffresSaisis = saisie
        .replaceAll(',', ' ')
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toSet();

    final List<Map<String, dynamic>> toutesCombis = await _db!.query('combinaisons');
    List<Map<String, dynamic>> correspondances = [];

    for (var row in toutesCombis) {
      String combiStr = row['chiffres'] as String;
      Set<String> chiffresBase = combiStr
          .replaceAll(',', ' ')
          .split(RegExp(r'\s+'))
          .where((e) => e.isNotEmpty)
          .toSet();

      // Trouve l'intersection (chiffres communs)
      Set<String> communs = chiffresSaisis.intersection(chiffresBase);

      // Règle : Ignorer si moins de 3 chiffres en commun
      if (communs.length >= 3) {
        correspondances.add({
          'combinaison': combiStr,
          'communs': communs.toList(),
          'nbCommuns': communs.length,
        });
      }
    }

    // Trier pour afficher les meilleures correspondances en premier
    correspondances.sort((a, b) => b['nbCommuns'].compareTo(a['nbCommuns']));

    setState(() {
      _resultatsComparaison = correspondances;
      _aCompare = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jokker App'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Statut de la base
            Card(
              color: Colors.deepPurple.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  mainAxisAlignment: MainAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tirages en base : $_totalCombinaisons',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    ElevatedButton.icon(
                      onPressed: _importerFichier,
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Importer File'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),

            // Champ de saisie
            TextField(
              controller: _saisieController,
              decoration: const InputDecoration(
                labelText: 'Entrer un tirage (ex: 5 12 18 24 30)',
                border: OutlineInputBorder(),
                hintText: 'Séparer les chiffres par un espace ou une virgule',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),

            // Boutons d'action
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _comparerAvecBase,
                    icon: const Icon(Icons.search),
                    label: const Text('Comparer'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade100),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _ajouterNouveauTirage,
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter à la base'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade100),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),

            // Résultats de la comparaison
            Expanded(
              child: !_aCompare
                  ? const Center(child: Text('Entrez un tirage et appuyez sur Comparer.'))
                  : _resultatsComparaison.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucune correspondance avec au moins 3 chiffres en commun.',
                            style: TextStyle(color: Colors.grey, fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.builder(
                          itemCount: _resultatsComparaison.length,
                          itemBuilder: (context, index) {
                            final res = _resultatsComparaison[index];
                            return Card(
                              elevation: 2,
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Colors.deepPurple,
                                  child: Text(
                                    '${res['nbCommuns']}',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                title: Text('Base: ${res['combinaison']}'),
                                subtitle: Text(
                                  'Chiffres coïncidents : ${res['communs'].join(', ')}',
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
