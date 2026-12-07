import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:raye/app.dart';
import 'package:raye/pages/Auth/auth_provider.dart';
import 'package:raye/pages/profile/account_provider.dart';
import 'package:raye/theme/theme_mode_provider.dart';

void main() {
  testWidgets('RAYE login screen builds', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ThemeModeProvider>(
            create: (_) => ThemeModeProvider(),
          ),
          ChangeNotifierProvider<AccountProvider>(
            create: (context) => AccountProvider(
              authProvider: context.read<AuthProvider>(),
            ),
          ),
        ],
        child: const App(),
      ),
    );

    expect(find.text('Welcome Back'), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
