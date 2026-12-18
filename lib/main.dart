import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

void main() => runApp(Ecole(api: Api(http.Client())));

class Ecole extends StatefulWidget {
  const Ecole({super.key, required this.api});
  final Api api;

  @override
  State<Ecole> createState() => _EcoleState();
}

class _EcoleState extends State<Ecole> {
  String? utilisateur;
  String? erreur;
  String resultat = 'Choisissez une rubrique.';
  bool chargement = false;

  Future<void> executer(Future<void> Function() action) async {
    if (chargement) return;
    setState(() {
      erreur = null;
      chargement = true;
    });
    try {
      await action();
    } on ErreurApi catch (e) {
      if (e.sessionExpiree) fermerSession();
      erreur = e.message;
    } finally {
      if (mounted) setState(() => chargement = false);
    }
  }

  void fermerSession() {
    utilisateur = null;
    resultat = 'Choisissez une rubrique.';
  }

  void deconnexion() {
    executer(() async {
      try {
        await widget.api.deconnexion();
      } on ErreurApi {
        erreur = 'Déconnexion locale effectuée. Fermeture non confirmée par le serveur.';
      } finally {
        fermerSession();
      }
    });
  }

  void consulter(String chemin) {
    executer(() async {
      resultat = '';
      resultat = await widget.api.consulter(chemin);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xff0f5c3a),
        scaffoldBackgroundColor: const Color(0xfff8fafc),
      ),
      home: utilisateur == null
          ? Connexion(
              chargement: chargement,
              erreur: erreur,
              connecter: (id, mdp) => executer(() async {
                utilisateur = await widget.api.connexion(id, mdp);
              }),
            )
          : Scaffold(
              appBar: AppBar(
                title: Text(utilisateur!),
                actions: [
                  IconButton(
                    tooltip: 'Se déconnecter',
                    onPressed: chargement ? null : deconnexion,
                    icon: const Icon(Icons.logout),
                  ),
                ],
              ),
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: chargement ? null : () => consulter('message'),
                      icon: const Icon(Icons.forum_outlined),
                      label: const Text('Messages'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: chargement ? null : () => consulter('notes'),
                      icon: const Icon(Icons.school_outlined),
                      label: const Text('Mes notes'),
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: chargement
                          ? const Center(child: CircularProgressIndicator())
                          : SingleChildScrollView(
                              child: SelectableText(erreur ?? resultat),
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class Connexion extends StatefulWidget {
  const Connexion({
    super.key,
    required this.chargement,
    required this.erreur,
    required this.connecter,
  });

  final bool chargement;
  final String? erreur;
  final Future<void> Function(String, String) connecter;

  @override
  State<Connexion> createState() => _ConnexionState();
}

class _ConnexionState extends State<Connexion> {
  final formulaire = GlobalKey<FormState>();
  final identifiant = TextEditingController();
  final motDePasse = TextEditingController();
  bool masque = true;

  @override
  void dispose() {
    identifiant.dispose();
    motDePasse.dispose();
    super.dispose();
  }

  Future<void> envoyer() async {
    if (widget.chargement || !formulaire.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await widget.connecter(identifiant.text, motDePasse.text);
    if (mounted) motDePasse.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: formulaire,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.school, size: 56, color: theme.colorScheme.primary),
                    Text('École Indirecte', textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 6),
                    const Text('Espace élève', textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: identifiant,
                      enabled: !widget.chargement,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Identifiant',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v!.trim().isEmpty
                          ? 'Saisissez votre identifiant.' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: motDePasse,
                      enabled: !widget.chargement,
                      obscureText: masque,
                      autocorrect: false,
                      enableSuggestions: false,
                      onFieldSubmitted: (_) => envoyer(),
                      decoration: InputDecoration(
                        labelText: 'Mot de passe',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: masque ? 'Afficher' : 'Masquer',
                          icon: Icon(masque ? Icons.visibility : Icons.visibility_off),
                          onPressed: () => setState(() => masque = !masque),
                        ),
                      ),
                      validator: (v) => v!.isEmpty
                          ? 'Saisissez votre mot de passe.' : null,
                    ),
                    if (widget.erreur != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(widget.erreur!,
                            style: TextStyle(color: theme.colorScheme.error)),
                      ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: widget.chargement ? null : envoyer,
                      child: const Text('Se connecter'),
                    ),
                    if (widget.chargement) const LinearProgressIndicator(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
