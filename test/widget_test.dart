import 'dart:convert';

import 'package:ecole_indirecte/api.dart';
import 'package:ecole_indirecte/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  Future<void> saisir(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).first, ' lea.test ');
    await tester.enterText(find.byType(TextFormField).last, ' secret ');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
  }

  testWidgets('Validation locale et refus des mauvais identifiants', (tester) async {
    var appels = 0;
    final api = Api(MockClient((requete) async {
      appels++;
      return http.Response('refus', 401);
    }));
    await tester.pumpWidget(Ecole(api: api));
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(appels, 0);
    expect(find.text('Saisissez votre identifiant.'), findsOneWidget);
    await saisir(tester);
    expect(appels, 1);
    expect(find.text('Identifiant ou mot de passe incorrect.'), findsOneWidget);
    expect(find.text('Mes notes'), findsNothing);
  });

  http.Response succes() => http.Response(
    '{"success":true,"identifiant":"Lea.test","redirectUrl":"/accueil"}',
    200,
    headers: {'set-cookie': 'PHPSESSID=abc123; Path=/; HttpOnly'},
  );

  testWidgets('Session Symfony, pages Twig puis déconnexion', (tester) async {
    final chemins = <String>[];
    final api = Api(MockClient((requete) async {
      final route = requete.url.path;
      chemins.add(requete.url.pathSegments.last);
      expect(requete.followRedirects, isFalse);
      if (route.endsWith('/authentification')) {
        expect(requete.method, 'POST');
        expect(requete.headers['accept'], 'application/json');
        expect(jsonDecode(requete.body), {
          'identifiant': 'lea.test',
          'motDePasse': ' secret ',
        });
        return succes();
      }
      expect(requete.headers['cookie'], 'PHPSESSID=abc123');
      if (route.endsWith('/deconnexion')) {
        expect(requete.method, 'POST');
        return http.Response('', 302, headers: {'location': '/authentification'});
      }
      expect(requete.method, 'GET');
      if (route.endsWith('/notes/Lea.test')) {
        return http.Response('''
          <article class="ei-note-card">
            <div class="ei-note-matiere">Maths</div>
            <div class="ei-note-val">15 / 20</div>
            <div class="ei-note-coef">Coefficient : 2</div>
          </article>''', 200);
      }
      expect(route, endsWith('/message/Lea.test'));
      return http.Response('''
        <article class="reader-panel">
          <h2 class="reader-subject">Sortie</h2>
          <p class="reader-body">A &amp; B</p>
        </article>''', 200);
    }));
    await tester.pumpWidget(Ecole(api: api));
    await saisir(tester);
    expect(find.text('Lea.test'), findsOneWidget);
    for (final rubrique in ['Mes notes', 'Messages']) {
      await tester.tap(find.text(rubrique));
      await tester.pumpAndSettle();
      final texte = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(texte.data, rubrique == 'Mes notes'
          ? 'Maths\n15 / 20\nCoefficient : 2' : 'Sortie\nA & B');
    }
    await tester.tap(find.byTooltip('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(chemins, ['authentification', 'Lea.test', 'Lea.test', 'deconnexion']);
    expect(find.text('Se connecter'), findsOneWidget);
    await expectLater(api.consulter('notes'), throwsA(isA<ErreurApi>()));
  });

  testWidgets('Session expirée et redirection Symfony', (tester) async {
    final api = Api(MockClient((requete) async => requete.method == 'POST'
        ? succes()
        : http.Response('', 302, headers: {
            'location': '/AP/Ecole_Indirecte/public/authentification',
          })));
    await tester.pumpWidget(Ecole(api: api));
    await saisir(tester);
    await tester.tap(find.text('Mes notes'));
    await tester.pumpAndSettle();
    expect(find.text('Session expirée. Reconnectez-vous.'), findsOneWidget);
    expect(find.text('Messages'), findsNothing);
    await expectLater(api.consulter('message'), throwsA(isA<ErreurApi>()));
  });

  test('Refuser les réponses sans cookie ou sans succès', () async {
    for (final reponse in [
      http.Response('{"success":true,"identifiant":"lea.test"}', 200),
      http.Response('{"success":false,"identifiant":"lea.test"}', 200,
          headers: {'set-cookie': 'PHPSESSID=abc; HttpOnly'}),
      http.Response('<html>Erreur</html>', 200),
    ]) {
      final api = Api(MockClient((_) async => reponse));
      await expectLater(api.connexion('lea.test', 'test'), throwsA(isA<ErreurApi>()));
      await expectLater(api.consulter('notes'), throwsA(isA<ErreurApi>()));
    }
  });
}
