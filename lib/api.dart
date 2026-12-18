import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

class ErreurApi implements Exception {
  const ErreurApi(this.message, {this.sessionExpiree = false});
  final String message;
  final bool sessionExpiree;

  @override
  String toString() => message;
}

class Api {
  Api(this.client);

  final http.Client client;
  static const _base = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://172.16.200.254/AP/Ecole_Indirecte/public',
  );
  static const _nomCookie = String.fromEnvironment(
    'SESSION_COOKIE',
    defaultValue: 'PHPSESSID',
  );

  String? _cookie;
  String? _identifiant;

  void _effacer() {
    _cookie = null;
    _identifiant = null;
  }

  Future<http.Response> _envoyer(String chemin, {Object? corps}) async {
    final base = kIsWeb ? '${Uri.base.origin}/api' : _base.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse('$base/$chemin');
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty ||
        uri.hasQuery || uri.hasFragment) {
      throw const ErreurApi('Vérifiez la configuration API_URL.');
    }
    final reseauDeTest = kDebugMode && uri.scheme == 'http' &&
        uri.host == '172.16.200.254';
    final local = kIsWeb && uri.scheme == 'http' &&
        (uri.host == '127.0.0.1' || uri.host == 'localhost');
    if (uri.scheme != 'https' && !reseauDeTest && !local) {
      throw const ErreurApi('Une adresse HTTPS est nécessaire.');
    }
    final requete = http.Request(corps == null ? 'GET' : 'POST', uri)
      ..followRedirects = false
      ..headers['Accept'] = corps == null ? 'text/html' : 'application/json';
    if (!kIsWeb && _cookie != null) requete.headers['Cookie'] = _cookie!;
    if (corps != null) {
      requete.headers['Content-Type'] = 'application/json; charset=utf-8';
      requete.body = jsonEncode(corps);
    }
    try {
      final reponse = await client.send(requete).then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (kIsWeb && reponse.statusCode == 502) {
        throw const ErreurApi('Connexion à Symfony impossible. Vérifiez FortiClient et le terminal.');
      }
      if (kIsWeb && reponse.statusCode == 503) {
        throw const ErreurApi('Session absente. Vérifiez le nom du cookie PHP sur le serveur.');
      }
      return reponse;
    } on ErreurApi {
      rethrow;
    } on Exception {
      throw const ErreurApi('Serveur inaccessible. Vérifiez le réseau et API_URL.');
    }
  }

  Future<String> connexion(String identifiant, String motDePasse) async {
    _effacer();
    final reponse = await _envoyer('authentification', corps: {
      'identifiant': identifiant.trim(),
      'motDePasse': motDePasse,
    });
    if ([401, 403].contains(reponse.statusCode)) {
      throw const ErreurApi('Identifiant ou mot de passe incorrect.');
    }
    if (reponse.statusCode == 404) {
      throw const ErreurApi('Route /authentification introuvable. Vérifiez API_URL et la version du Léger.');
    }
    if (reponse.statusCode != 200) {
      throw const ErreurApi('Connexion indisponible. Réessayez plus tard.');
    }

    final Object? donnees;
    try {
      donnees = jsonDecode(utf8.decode(reponse.bodyBytes));
    } on FormatException {
      throw const ErreurApi('Réponse de connexion invalide. Vérifiez API_URL.');
    }
    if (donnees is! Map || donnees['success'] != true) {
      throw const ErreurApi('Connexion refusée.');
    }
    final id = donnees['identifiant'];
    if (id is! String || id.trim().isEmpty || id == '.' || id == '..' ||
        id.contains('/') || id.contains('\\')) {
      throw const ErreurApi('Identifiant de session invalide.');
    }

    // Sur le Web, le navigateur conserve le cookie HttpOnly du relais.
    if (!kIsWeb) {
      // Symfony peut régénérer le cookie pendant la connexion.
      final cookies = RegExp(
        '(?:^|,\\s*)(${RegExp.escape(_nomCookie)}=[A-Za-z0-9,-]+)(?=;|,\\s|\$)',
      ).allMatches(reponse.headers['set-cookie'] ?? '');
      if (cookies.isEmpty) {
        throw const ErreurApi('Cookie de session absent. Vérifiez SESSION_COOKIE.');
      }
      _cookie = cookies.last.group(1);
    }
    _identifiant = id;
    return id;
  }

  bool _versConnexion(http.Response reponse) {
    final cible = Uri.tryParse(reponse.headers['location'] ?? '');
    return [301, 302, 303, 307, 308].contains(reponse.statusCode) &&
        cible != null && cible.pathSegments.isNotEmpty &&
        cible.pathSegments.last == 'authentification';
  }

  Never _expiration() {
    _effacer();
    throw const ErreurApi('Session expirée. Reconnectez-vous.',
        sessionExpiree: true);
  }

  Future<String> consulter(String chemin) async {
    final id = _identifiant;
    if (id == null || (!kIsWeb && _cookie == null)) {
      throw const ErreurApi('Connexion requise.');
    }
    if (chemin != 'notes' && chemin != 'message') {
      throw const ErreurApi('Rubrique inconnue.');
    }
    final reponse = await _envoyer('$chemin/${Uri.encodeComponent(id)}');
    if (_versConnexion(reponse) || [401, 403].contains(reponse.statusCode)) {
      _expiration();
    }
    if (reponse.statusCode != 200) {
      throw const ErreurApi('Impossible de charger les données.');
    }

    // Les contrôleurs de sqlversion renvoient des vues Twig.
    // Extraire uniquement leur texte, sans exécuter de scripts.
    final page = html.parse(utf8.decode(reponse.bodyBytes, allowMalformed: true));
    if (page.querySelector('#form-authentification') != null) _expiration();
    final notes = chemin == 'notes';
    final cartes = page.querySelectorAll(
      notes ? 'article.ei-note-card' : 'article.reader-panel',
    );
    if (cartes.isEmpty) {
      final vide = page.querySelector(
        notes ? '.ei-empty' : '#messagesList .empty-state:not([hidden])',
      );
      if (vide != null) return vide.text.trim();
      throw const ErreurApi('Format de page inattendu. Vérifiez la version du Léger.');
    }
    final champs = notes
        ? ['.ei-note-matiere', '.ei-note-val', '.ei-note-coef']
        : ['.reader-subject', '.reader-sender', '.reader-sub', '.reader-body'];
    return cartes.map((carte) {
      return champs.map((s) => carte.querySelector(s)?.text.trim() ?? '')
          .where((texte) => texte.isNotEmpty).join('\n');
    }).join('\n\n');
  }

  Future<void> deconnexion() async {
    try {
      final reponse = await _envoyer('deconnexion', corps: {});
      if (!_versConnexion(reponse) && reponse.statusCode != 204) {
        throw const ErreurApi('Déconnexion serveur non confirmée.');
      }
    } finally {
      _effacer();
    }
  }
}
