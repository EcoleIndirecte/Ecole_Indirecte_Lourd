import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Accueil(),
  ));
}

class Accueil extends StatefulWidget {
  const Accueil({super.key});

  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  String resultat = "Sélectionnez un traitement";
  bool chargement = false;

  
  String lien1 =
      "http://172.16.200.254/AP/Ecole_Indirecte/public/message/lucas.david16";
  String lien2 =
      "http://172.16.200.254/AP/Ecole_Indirecte/public/notes/lucas.david16";

  Future<void> recupererDonnees(String lien) async {
    setState(() {
      chargement = true;
    });

    try {
      final response = await http.get(
        Uri.parse(lien),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      final corpsBrut = utf8.decode(response.bodyBytes);

      if (response.statusCode == 200) {
        try {
          final donnees = jsonDecode(corpsBrut);
          resultat = const JsonEncoder.withIndent('  ').convert(donnees);
        } on FormatException {
          resultat = "Réponse non-JSON reçue du serveur :\n\n$corpsBrut";
        }
      } else {
        resultat = "Erreur HTTP ${response.statusCode} :\n\n$corpsBrut";
      }
    } catch (e) {
      resultat = "Erreur de connexion : $e";
    }

    if (!mounted) return;

    setState(() {
      chargement = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Projet AP"),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              onPressed: chargement ? null : () => recupererDonnees(lien1),
              child: const Text("Traitement 1"),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: chargement ? null : () => recupererDonnees(lien2),
              child: const Text("Traitement 2"),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: chargement 
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : SingleChildScrollView(
                      child: SelectableText(resultat),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
